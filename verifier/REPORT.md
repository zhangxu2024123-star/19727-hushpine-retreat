# 19727 verifier report

- `verify.py`独立评测：复制候选到scratch、恢复其控制legacy frozen regression并叠加自身逻辑/UI测试、离线pubget、真实flutter test --no-pub --machine，解析测试事件生成report。不读候选私有实现/不依候选自测（旧基线测试由verifier自带副本冻结）。 
- Categories：acceptance units20 = logic N01–N10 + real Widget UI A11–A20；new regression R01–R05,R08=6；legacy frozen regression L01–L14=14；共graded40 tests。 
- Final results (`verifier/reports/*.json`): initial FAIL **21.0/100**, acceptance0/20,new regression0/6,legacy14/14; reference PASS **100.0/100**, acceptance20/20,new regression6/6,legacy14/14, graded40/40; alternative (different correct StringBuffer money formatting) PASS **100.0/100**40/40. 
- Fix audit: initial reference report at first was96.5 due independent verifier test typos in A18: expected `$772.80` though correct frozen total is779.80; `findsNothing` for '1 night' conflicted with legitimate HP-1003 one-night stay. Corrected only those expectations to `$779.80` and forbidding ungrammatical '1 nights'; reran reference/alternative real tests to100. No production code changed to fit tests; source data legacy totalCents=77980 confirmed. 
- Limitations: flutter_tester widget tests/rendered goldens not real Android device; no human evaluation; automated 40 tests not formal proof. All reports/runs real.
