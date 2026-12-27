# Hushpine Cat Retreat — counter app (v1.4 baseline)

A small, offline-first Flutter app for the front desk of a fictional cats-only
boarding house. The overnight staff use it on a phone-sized counter tablet to
take reservations, look up guests and cancel stays.

All businesses, people, cats, prices and bookings in this repository are
original fiction written for this exercise. There is no network code, no
backend and no real customer data.

## What v1.4 already does

* **Board** — tonight's confirmed stays and how many rooms are in use.
* **New booking** — pick one guest, one suite, a date range, optional care
  services per night and an optional complimentary trial.
* **Bookings ledger** — every booking including cancelled ones, with its total.
* **Booking detail** — room, dates, price lines and cancellation.
* **Persistence** — one JSON document through `DocumentStore`; on a device it is
  a file under `%LOCALAPPDATA%\hushpine_retreat\retreat.json`, overridable with
  `HUSHPINE_DATA_DIR`.

The baseline is feature-frozen. Its contract is documented in the task brief;
the comments in `lib/services/` describe the rules as they stand today.

## Layout

```
lib/
  main.dart                    app shell + file store adapter
  theme.dart                   palette, text theme, bundled-font loader
  models/                      room, cat_profile, care_option, booking, price_breakdown, retreat_state
  data/                        seed_data (roster), store (JSON document)
  services/                    pricing_service, booking_engine
  screens/                     home_screen, new_booking_screen, booking_detail_screen
  widgets/atoms.dart           money formatting and small presentational widgets
test/legacy_baseline_test.dart the baseline's own tests
windows/                       generated Windows runner (flutter create)
```

## Run it

```powershell
# from this folder; offline, using the machine's pub cache
$env:FLUTTER_ROOT = 'D:\dev\flutter_windows_3.35.5-stable\flutter'
$env:PUB_CACHE = "$env:LOCALAPPDATA\Pub\Cache"
& "$env:FLUTTER_ROOT\bin\cache\dart-sdk\bin\dart.exe" pub get --offline
& "$env:FLUTTER_ROOT\bin\flutter.bat" test --no-pub
& "$env:FLUTTER_ROOT\bin\flutter.bat" analyze --no-pub
```

Desktop run (if a Windows toolchain is present):
`flutter run -d windows --no-pub` from this folder.

## Baseline test status

`flutter test --no-pub` passes the baseline suite in `test/legacy_baseline_test.dart`.
The tests use the in-memory store only; see `test/` for examples of driving the
real UI with `WidgetTester`.
