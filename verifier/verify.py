#!/usr/bin/env python3
"""Independent verifier for order 19727, Hushpine Cat Retreat release 2.0.

What it does, per invocation:
  1. Copies the candidate workspace into a fresh temporary directory
     (outside the deliverable tree unless --workdir is given).
  2. Restores the verifier-owned baseline regression test and adds its own
     black-box acceptance/regression suites. Candidate edits to tests are
     therefore irrelevant.
  3. Runs offline dependency resolution (cached packages only), then
     `flutter test --no-pub --machine` on three suites and parses the real
     JSON event stream: every expected test id must report success.
  4. Writes a JSON report (default: verifier/reports/<label>.json) with
     per-check results, raw counts and log paths. Exit 0 only when every
     check passed.

The verifier never inserts itself into the candidate's lib/ code and never
inspects implementation details: it calls the public API promised in
TASK.md and drives the real Flutter widget tree through public keys.

Usage:
  python verify.py --candidate ../solution/workspace --label reference
  python verify.py --candidate ../initial --label initial
  python verify.py --candidate ../variants/alt_room_profile --label alt_room_profile
  python verify.py --candidate ../variants/... --label ... --workdir D:/some/temp
"""
from __future__ import annotations

import argparse
import datetime as _dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEFAULT_FLUTTER_ROOT = r"D:\dev\flutter_windows_3.35.5-stable\flutter"

# Expected checks: id -> (suite, required). The suite lists map test names to ids.
ACCEPTANCE_IDS = [
    "N01_quote_matrix",
    "N02_companion_pricing_edges",
    "N03_catalog_berths",
    "N04_duo_booking_and_persistence",
    "N05_bond_rules_reject",
    "N06_companion_occupancy_conflicts",
    "N07_duo_cancel_releases_both",
    "N08_migration_and_frozen_legacy",
    "N09_legacy_stays_after_reopen_and_cancel",
    "N10_schema_guards",
    "A11_ui_duo_quote_preview",
    "A12_ui_submit_bonded_duo_receipt",
    "A13_ui_duo_board_and_detail",
    "A14_ui_duo_cancel_via_ui",
    "A15_ui_one_berth_no_companion",
    "A16_ui_ineligible_companions_hidden",
    "A17_ui_room_switch_drops_companion",
    "A18_ui_migrated_legacy_frozen_detail",
    "A19_ui_duplicate_bonded_blocked_with_message",
    "A20_ui_long_stay_duo_quote_and_persisted_breakdown",
]
REGRESSION_V1_IDS = ["L%02d" % i for i in range(1, 15)]
REGRESSION_V2_IDS = ["R01", "R02", "R03", "R04", "R05", "R08"]
# The verifier's own copies of baseline tests are separate from the G tests.


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def make_env(flutter_root: str) -> dict:
    env = os.environ.copy()
    env["FLUTTER_SUPPRESS_ANALYTICS"] = "true"
    env["FLUTTER_ROOT"] = flutter_root
    env.setdefault("PUB_CACHE", os.path.join(os.environ.get("LOCALAPPDATA", ""), "Pub", "Cache"))
    return env


def run(cmd, cwd, env, log: Path, timeout=900):
    started = time.time()
    proc = subprocess.run(cmd, cwd=str(cwd), env=env, capture_output=True, timeout=timeout)
    raw = proc.stdout + proc.stderr
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError:
        text = raw.decode("utf-8", "replace")
    log.write_text(text, encoding="utf-8")
    return proc.returncode, text, round(time.time() - started, 2)


def parse_machine(text: str, suite: str):
    """Parse `flutter test --machine` JSON lines into per-test results.

    Returns a list of dicts: {suite, test, id, result, hidden}. A test's id is
    the first token before whitespace in its description. Print-based VCHECK
    markers are ignored on purpose: only the test runner's own result counts.
    """
    tests: dict[int, dict] = {}
    results: dict[int, dict] = {}
    errors: dict[int, list] = {}
    done = False
    success = None
    for line in text.splitlines():
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            ev = json.loads(line)
        except json.JSONDecodeError:
            continue
        t = ev.get("type")
        if t == "testStart":
            test = ev.get("test", {})
            tid = test.get("id")
            name = test.get("name", "")
            meta = test.get("metadata", {}) or {}
            skip = bool(meta.get("skip"))
            tests[tid] = {"name": name, "skip": skip, "hidden": name.startswith("loading "), "url": test.get("url")}
        elif t == "testDone":
            tid = ev.get("testID")
            info = tests.get(tid, {})
            if info.get("hidden"):
                continue
            res = ev.get("result")
            if ev.get("skipped") or info.get("skip"):
                res = "skipped"
            results[tid] = {"name": info.get("name", "?"), "result": res, "hidden": ev.get("hidden", False)}
        elif t == "error":
            tid = ev.get("testID")
            errors.setdefault(tid, []).append(str(ev.get("error", ""))[:1600])
        elif t == "done":
            done = bool(ev.get("success"))
            success = ev.get("success")
    out = []
    for tid, r in results.items():
        name = r["name"]
        parts = name.split()
        if parts and parts[0].startswith("ACCEPTANCE"):
            group, ident = "ACCEPTANCE", parts[1] if len(parts) > 1 else name
        elif parts and parts[0].startswith("REGRESSION"):
            # "REGRESSION R01_pricing_..." -> unit id "R01"
            group, ident = "REGRESSION", parts[1].split("_")[0] if len(parts) > 1 else name
        else:
            # legacy suite: plain test name starting with its id, e.g. "L01 pricing ..."
            group, ident = "LEGACY", parts[0] if parts else name
        out.append({
            "suite": suite,
            "group": group,
            "name": name,
            "id": ident,
            "result": r["result"],
            "error": "\n".join(errors.get(tid, []))[:1600],
        })
    return {"tests": out, "done": done, "success": success, "count": len(out),
            "passed": sum(1 for r in out if r["result"] == "success")}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--candidate", required=True, help="workspace to grade")
    ap.add_argument("--label", default="candidate")
    ap.add_argument("--report", default=None)
    ap.add_argument("--workdir", default=None, help="parent dir for the throw-away copy; default system temp")
    ap.add_argument("--flutter-root", default=os.environ.get("FLUTTER_ROOT", DEFAULT_FLUTTER_ROOT))
    ap.add_argument("--keep", action="store_true", help="do not delete the throw-away workspace")
    ap.add_argument("--skip-analyze", action="store_true")
    args = ap.parse_args()

    candidate = Path(args.candidate).resolve()
    if not (candidate / "pubspec.yaml").is_file():
        print(f"FATAL: no pubspec.yaml under {candidate}", file=sys.stderr)
        return 2
    flutter_root = Path(args.flutter_root)
    dart = flutter_root / "bin" / "cache" / "dart-sdk" / "bin" / "dart.exe"
    flutter = flutter_root / "bin" / "flutter.bat"
    if not dart.is_file() or not flutter.is_file():
        print(f"FATAL: Flutter SDK not at {flutter_root}", file=sys.stderr)
        return 2
    env = make_env(str(flutter_root))
    cmd_prefix = ["cmd.exe", "/d", "/c", str(flutter)] if os.name == "nt" else [str(flutter)]
    dart_prefix = [str(dart)]

    stamp = _dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    reports_dir = HERE / "reports"
    reports_dir.mkdir(exist_ok=True)
    report_path = Path(args.report).resolve() if args.report else reports_dir / f"{args.label}.json"
    logs_dir = reports_dir / "logs" / args.label
    if logs_dir.exists():
        shutil.rmtree(logs_dir)
    logs_dir.mkdir(parents=True)

    parent = Path(args.workdir).resolve() if args.workdir else Path(tempfile.gettempdir())
    parent.mkdir(parents=True, exist_ok=True)
    work = parent / f"verify_{args.label}_{stamp}"
    if work.exists():
        shutil.rmtree(work)
    started = time.time()
    report = {
        "order": 19727,
        "label": args.label,
        "candidate": str(candidate),
        "candidate_pubspec_sha256": sha256(candidate / "pubspec.yaml"),
        "candidate_lib_dart_files": sorted(str(p.relative_to(candidate)).replace("\\", "/") for p in (candidate / "lib").rglob("*.dart")) if (candidate / "lib").exists() else [],
        "started_at": _dt.datetime.now().isoformat(timespec="seconds"),
        "tools": {"flutter_root": str(flutter_root)},
        "steps": {},
        "checks": {},
        "counts": {},
        "score": 0.0,
        "verdict": "FAIL",
        "green": False,
    }
    try:
        # ---- isolated copy: source only; never copy build caches ----
        def ignore(dirpath, names):
            drop = {".dart_tool", "build", "ephemeral", ".idea", ".git", "__pycache__"}
            return [n for n in names if n in drop or n.endswith(".iml")]
        shutil.copytree(candidate, work, ignore=ignore)

        # ---- offline resolve (cached packages only) ----
        rc, text, secs = run(dart_prefix + ["pub", "get", "--offline"], work, env, logs_dir / "01_pub_get.log")
        report["steps"]["pub_get_offline"] = {"exit": rc, "seconds": secs, "log": f"logs/{args.label}/01_pub_get.log"}
        if rc != 0:
            report["failure_reason"] = "offline dependency resolution failed"
            return finish(report, report_path, logs_dir)

        # ---- static analysis of the candidate's own source tree ----
        # Diagnostic only (reported, never a hard gate on its own).
        if not args.skip_analyze:
            rc, text, secs = run(cmd_prefix + ["analyze", "--no-pub"], work, env, logs_dir / "02_analyze.log")
            issues = [ln.strip() for ln in text.splitlines() if re.search(r"^\s*(error|warning|info)\s+-", ln)]
            errors = [ln for ln in issues if re.match(r"^\s*error\s+-", ln)]
            warnings = [ln for ln in issues if re.match(r"^\s*warning\s+-", ln)]
            report["steps"]["analyze"] = {"exit": rc, "seconds": secs, "issues": issues, "error_count": len(errors), "warning_count": len(warnings), "log": f"logs/{args.label}/02_analyze.log"}
            report["analyze_clean"] = rc == 0 and len(errors) == 0 and len(warnings) == 0
            report["analyze_notes_only"] = rc != 0 and len(errors) == 0 and len(warnings) == 0
            report["analyze_errors"] = errors[:20]
            report["analyze_warnings"] = warnings[:20]
        else:
            report["analyze_clean"] = None

        # ---- inject verifier-owned tests; candidate tests are replaced ----
        (work / "test").mkdir(exist_ok=True)
        for old in (work / "test").glob("*.dart"):
            old.unlink()
        injected = {}
        for filename in ("verifier_suite_test.dart", "verifier_ui_test.dart", "verifier_legacy_frozen_test.dart"):
            src = HERE / "tests" / filename
            shutil.copyfile(src, work / "test" / filename)
            injected[filename] = sha256(src)
        report["graded_tests_sha256"] = injected

        # ---- graded suites ----
        all_tests: list[dict] = []
        suites = [
            ("verifier_suite_test.dart", "logic", ACCEPTANCE_IDS + REGRESSION_V2_IDS),
            ("verifier_ui_test.dart", "ui", ACCEPTANCE_IDS),
            ("verifier_legacy_frozen_test.dart", "legacy", REGRESSION_V1_IDS),
        ]
        for idx, (filename, suite, expected) in enumerate(suites, start=3):
            log = logs_dir / f"{idx:02d}_{suite}.log"
            rc, text, secs = run(cmd_prefix + ["test", "--no-pub", "--machine", "--concurrency=1", f"test/{filename}"], work, env, log)
            parsed = parse_machine(text, suite)
            report["steps"][f"suite_{suite}"] = {"file": filename, "exit": rc, "seconds": secs, "count": parsed["count"], "passed": parsed["passed"], "done": parsed["done"], "success": parsed["success"], "log": f"logs/{args.label}/{idx:02d}_{suite}.log"}
            all_tests.extend(parsed["tests"])

        # ---- scoring: per-check all-of across suites ----
        by_id: dict[str, list] = {}
        for t in all_tests:
            by_id.setdefault(t["id"], []).append(t)

        expected_all = [
            ("ACCEPT", i, "logic+ui") for i in ACCEPTANCE_IDS
        ] + [("REGRESS_v2", i, "logic") for i in REGRESSION_V2_IDS] + [("REGRESS_v1", i, "legacy") for i in REGRESSION_V1_IDS]

        # Map logical groups. A check passes only if every graded test with that
        # id passed and no expected id is missing.
        group_results = {"acceptance_units": {}, "regression_v2_units": {}, "regression_v1_units": {}}
        for group, ident, where in expected_all:
            entries = by_id.get(ident, [])
            if group == "ACCEPT":
                # logic + ui suites both carry acceptance ids; each is a unit.
                for e in entries:
                    if e["suite"] in ("logic", "ui"):
                        group_results["acceptance_units"][f"{e['suite']}:{ident}"] = e["result"] == "success"
                if not entries:
                    group_results["acceptance_units"][f"missing:{ident}"] = False
            elif group == "REGRESS_v2":
                ok = any(e["suite"] == "logic" and e["result"] == "success" for e in entries)
                group_results["regression_v2_units"][ident] = ok
            else:
                ok = any(e["suite"] == "legacy" and e["result"] == "success" for e in entries)
                group_results["regression_v1_units"][ident] = ok
        # Any unexpected graded tests (ids outside the manifest) are surfaced, not counted.
        known = set(ACCEPTANCE_IDS) | set(REGRESSION_V1_IDS) | set(REGRESSION_V2_IDS)
        report["unexpected_tests"] = sorted({t["name"] for t in all_tests if t["id"] not in known})
        report["graded_tests"] = [{"suite": t["suite"], "name": t["name"], "result": t["result"]} for t in all_tests]

        acc_units = group_results["acceptance_units"]
        r2_units = group_results["regression_v2_units"]
        r1_units = group_results["regression_v1_units"]
        acc_total = len(acc_units)
        acc_pass = sum(1 for v in acc_units.values() if v)
        r2_total = len(r2_units)
        r2_pass = sum(1 for v in r2_units.values() if v)
        r1_total = len(r1_units)
        r1_pass = sum(1 for v in r1_units.values() if v)

        # Hard gates: every acceptance unit and every regression unit must pass.
        tests_ok = acc_pass == acc_total and r2_pass == r2_total and r1_pass == r1_total
        report["checks"] = {
            "acceptance_units": acc_units,
            "regression_new_units": r2_units,
            "regression_legacy_units": r1_units,
        }
        report["counts"] = {
            "graded_tests_seen": len(all_tests),
            "graded_tests_passed": sum(1 for t in all_tests if t["result"] == "success"),
            "acceptance_units_passed": acc_pass,
            "acceptance_units_total": acc_total,
            "regression_new_passed": r2_pass,
            "regression_new_total": r2_total,
            "regression_legacy_passed": r1_pass,
            "regression_legacy_total": r1_total,
        }
        report["suite_counts"] = {k: {"exit": v["exit"], "count": v["count"], "passed": v["passed"]} for k, v in report["steps"].items() if k.startswith("suite_")}
        report["failed_tests"] = [
            {"suite": t["suite"], "name": t["name"], "error": t["error"]}
            for t in all_tests if t["result"] != "success"
        ]
        report["acceptance_units_total"] = acc_total
        report["regression_v2_units_total"] = r2_total
        report["regression_v1_units_total"] = r1_total

        # Weighted score (diagnostic): acceptance 70, regression 30. Verdict is all-or-nothing.
        frac_acc = acc_pass / acc_total if acc_total else 0.0
        frac_r = (r2_pass + r1_pass) / (r2_total + r1_total) if (r2_total + r1_total) else 0.0
        report["score"] = round(70.0 * frac_acc + 30.0 * frac_r, 2)
        report["green"] = bool(tests_ok)
        report["acceptance_all_passed"] = acc_pass == acc_total
        report["regression_all_passed"] = (r2_pass == r2_total) and (r1_pass == r1_total)
        report["verdict"] = "PASS" if tests_ok else "FAIL"
        return finish(report, report_path, logs_dir)
    finally:
        report["seconds_total"] = round(time.time() - started, 2)
        if args.keep:
            report["kept_workspace"] = str(work)
        else:
            shutil.rmtree(work, ignore_errors=True)


def finish(report, report_path: Path, logs_dir: Path) -> int:
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    c = report.get("counts", {})
    print(f"[verifier] label={report['label']} verdict={report['verdict']} score={report['score']} "
          f"acceptance={c.get('acceptance_units_passed', 0)}/{c.get('acceptance_units_total', 0)} "
          f"regression_new={c.get('regression_new_passed', 0)}/{c.get('regression_new_total', 0)} "
          f"regression_legacy={c.get('regression_legacy_passed', 0)}/{c.get('regression_legacy_total', 0)} "
          f"tests={c.get('graded_tests_passed', 0)}/{c.get('graded_tests_seen', 0)} seconds={report.get('seconds_total')}")
    for t in report.get("failed_tests", [])[:12]:
        first = (t["error"] or "").strip().splitlines()
        msg = next((ln.strip() for ln in first if ln.strip() and not ln.strip().startswith("#")), "")
        print(f"    FAIL [{t['suite']}] {t['name']}: {msg[:160]}")
    if report.get("failure_reason"):
        print(f"    reason: {report['failure_reason']}")
    print(f"[verifier] report={report_path}")
    return 0 if report.get("verdict") == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
