# gigtrack

Open-source Android app for gig drivers (Uber, Lyft, Favor) to track business mileage and expenses, built to cost nothing to run.

> **Status: early development.** Trip recording, trip classification, receipt scanning, the dashboard and exports are built and pass automated tests, but have not yet been field-tested on a phone. Trip addresses, the optional AI fallback and Google Drive sync are built too (sync needs your own free OAuth client). See the [roadmap](#roadmap).

## Why

Gig drivers can deduct business miles and expenses, but most mileage apps are subscription-based and many sell location data. gigtrack keeps your data on your phone, needs no server, and doesn't charge a subscription.

## Features (planned MVP)

- **Mileage tracking:** background GPS trips with a large Start/Stop button. Tag trips as Business or Personal, by platform (Uber, Lyft, Favor, or your own), and by phase (waiting, heading to pickup, with passenger). Manual trip entry for forgotten trips.
- **Receipt scanning:** photograph a receipt or pick a screenshot. Text is read on the phone with Google ML Kit, then the vendor, date, total and category are pre-filled for you to confirm. No manual typing for most receipts, and the app learns your category corrections.
- **Dashboard:** miles, expenses and estimated mileage deduction by week, month and year, using an editable standard mileage rate.
- **Reports:** CSV and PDF mileage logs with the details the IRS expects (date, start and end, miles, business purpose) and an expense report with receipt images.
- **Free sync:** optional sync through a hidden app-data folder in your own Google Drive. No server, and the app can't see any of your other files.
- **Built for a foldable:** layouts for folded and unfolded screens, and a foreground service built to run all day.
- **Optional AI fallback:** off by default. If the on-device parser isn't confident, it can send only the recognized text (never the photo) to an AI model using your own API key.

Income tracking is intentionally left out for now.

## Cost and privacy

| Item | How it's handled |
|---|---|
| Receipt reading, database, GPS | On the phone, free |
| Sync and backup | Your own Google Drive, within the free storage |
| Server | None |
| AI fallback | Optional and off by default. Sends only OCR text, using your own Anthropic key (Claude Haiku 5.5, a fraction of a cent per scan), stored encrypted on the phone |
| Trip addresses | Android's geocoder, which asks Google; one Settings switch turns it off |

No analytics and no ads. The only network use is address lookup (switchable), Drive sync (if you turn it on) and the AI fallback (if you turn it on).

## Tech

Flutter and Dart, Android only (`minSdk` 34), Drift (SQLite), Riverpod, go_router, Google ML Kit text recognition, and Material 3.

## Getting started

Requirements: Flutter (stable), the Android SDK, and JDK 17 or newer. Run `flutter doctor` to check your setup.

```
git clone https://github.com/TheSaltyKorean/gigtrack.git
cd gigtrack
flutter pub get
flutter run        # use a real device; GPS needs hardware
```

Other commands:

```
flutter analyze    # must be clean
flutter test
flutter build apk --release
```

### Sideloading

Enable developer options on your phone, connect it, and run `flutter install`, or copy the APK from `build/app/outputs/flutter-apk/` and open it on the device.

### Running a fork with Drive sync

Drive sync needs a Google Cloud OAuth client (free), tied to the app's package name and signing key. Follow [docs/SYNC_SETUP.md](docs/SYNC_SETUP.md), then build with `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`. Don't commit client IDs, secrets or keystores.

## Setting up your phone for all-day tracking

Android and Samsung's battery management can stop background apps. For reliable tracking, give the app location "Allow all the time", set its battery usage to **Unrestricted**, and remove it from "Sleeping apps" and "Deep sleeping apps" in Samsung's battery settings. The app will walk you through this on first run.

## Roadmap

- [x] Project scaffold, CI and branch protection
- [x] Database, vehicles, mileage rate and platform settings
- [x] Trip recording (background GPS) and classification, manual trips
- [x] Receipt scanning (on-device OCR) and expenses
- [x] Dashboard and CSV/PDF exports
- [ ] Field-test GPS tracking and receipt reading on a real phone
- [x] Start and end addresses for trips (free on-device geocoder)
- [x] Google Drive sync (needs your own OAuth client, see [docs/SYNC_SETUP.md](docs/SYNC_SETUP.md))
- [x] Optional AI fallback for receipts the parser can't read

## Contributing

Issues and pull requests are welcome. Read [AGENTS.md](AGENTS.md) for conventions and [MEMORY.md](MEMORY.md) for the decisions behind the project. `main` is protected: open a pull request and wait for CI to pass. PRs are squash-merged.

## Disclaimer

gigtrack is not tax advice. Check your deductions and record-keeping requirements with a tax professional or the IRS.

## License

[MIT](LICENSE)
