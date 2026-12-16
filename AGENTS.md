# AGENTS.md

Flutter (Dart) Android app: gig-driver mileage and expense tracker. Open source, MIT.

## Commands
- `flutter pub get`
- `flutter analyze` (must be clean)
- `flutter test`
- `dart run build_runner build --delete-conflicting-outputs` (after changing Drift tables or generated code)
- `flutter run` (real device; GPS needs hardware)

## Architecture
- `lib/data/`: Drift database, repositories. Every row has a UUID id, `updated_at` and `deleted_at` (sync needs them).
- `lib/features/<name>/`: UI plus Riverpod providers per feature (trips, expenses, dashboard, settings, sync).
- `lib/core/`: pure-Dart logic with no Flutter imports (receipt parser, distance math, sync merge) so it is unit-testable.
- Routing: go_router. Theme: Material 3, light and dark.

## Rules
- Android only, `minSdk` 34, target the latest stable SDK. UI must work on a Galaxy Z Fold 6 folded and unfolded.
- Privacy: no network calls except Google Drive sync (`drive.appdata` scope only), the optional AI fallback (OCR text only, user's own key) and the switchable address lookup (Android geocoder).
- Keep running cost at zero: no paid services, no hosted backend.
- Never commit secrets, keystores or OAuth client config.
- Add a test for every new `lib/core/` function.

## Workflow
- Never push to `main`. Branch `feat/<name>`, small commits, open a PR.
- CI (`analyze`, `test`, debug build) must pass. Squash-merge when green.
- After merging: `git switch main && git pull --ff-only && git fetch --prune`, delete the merged local branch.

## Gotchas
- `pubspec.yaml` pins `analyzer: 14.7.0` via `dependency_overrides`: build_runner 2.16.x crashes with analyzer 14.8.0. Remove when build_runner supports it.
- Generated `*.g.dart` files are committed; regenerate after editing `lib/data/tables.dart`.
- This repo uses SHA-256 git hashes; CI needs `actions/checkout@v7` or newer.
