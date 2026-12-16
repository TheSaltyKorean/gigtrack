# MEMORY.md

Durable decisions only. Update or delete when they change; don't log history.

- Scope: mileage + expenses. Income tracking deferred. Platforms: Uber, Lyft, Favor.
- Owner uses a Samsung Galaxy Z Fold 6; app must run 24/7 and be exempt from battery optimization.
- Cost: must run free. OCR is on-device (ML Kit). AI fallback is optional (off by default), user's own Anthropic key in secure storage, OCR text only, default model claude-haiku-5-5 (cheapest; raw HTTP since Dart has no SDK).
- Sync: Google Drive `appDataFolder`, one JSON snapshot merged last-write-wins per row (tombstones), receipts as `receipt-<name>`, no GPS points. Runs at app start and "Sync now" (no WorkManager). Needs the user's OAuth client: `--dart-define=GOOGLE_SERVER_CLIENT_ID`, see docs/SYNC_SETUP.md. Release builds need the INTERNET permission (in the main manifest).
- Datetimes are stored as ISO text (build.yaml) for millisecond precision; drift's default is whole seconds, which breaks LWW ordering.
- Forks need their own Google Cloud OAuth client (package name + signing SHA-1).
- Repo: github.com/TheSaltyKorean/gigtrack, public, MIT, `main` protected, squash merge only.
- Tax logic: the standard mileage rate already covers gas, maintenance, insurance, car payments and car washes; only tolls, parking, phone, supplies and rider amenities are added (see `isVehicleCost`). Default rate 72.5 cents (2026) is from memory, not verified.
- Widget tests: sqlite and file I/O are real async and hang inside testWidgets; use `settle()` in `test/test_helpers.dart` and stub file I/O.
- Not yet verified on a real device: GPS tracking, ML Kit receipt reading, share sheet.
