# Setting up Google Drive sync

Drive sync is free and needs no server. It keeps a snapshot and your receipt photos in the hidden **app data folder** of your own Google Drive. The app asks for one permission, `drive.appdata`, which can't see any of your other files and counts against your free 15 GB.

Google ties sign-in to an OAuth client that you create (free, about 10 minutes). Without one the app builds and runs fine; sync just shows "Not set up in this build". No client IDs or secrets are committed to the repo.

## 1. Create the project

1. Open the [Google Cloud Console](https://console.cloud.google.com/) and create a project (any name).
2. **APIs & Services → Library**: search for **Google Drive API** and enable it.

## 2. Consent screen

1. **APIs & Services → OAuth consent screen** (shown as *Google Auth Platform* in newer consoles).
2. User type **External**. Fill in the app name and your email.
3. **Data access / Scopes**: add `.../auth/drive.appdata` only.
4. **Publishing status**: choose **In production**. `drive.appdata` is a non-sensitive scope, so Google doesn't require a review. If you stay in *Testing*, Google expires your sign-in every 7 days.

## 3. Two OAuth clients

Under **Credentials → Create credentials → OAuth client ID**:

**a) Android client** (this is what Google checks the app against)
- Package name: `dev.gigtrack.gigtrack`
- SHA-1 certificate fingerprint of the key the APK is signed with. For debug builds:
  ```
  keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
  ```
  Release builds are signed with a different key, so add its SHA-1 as a second Android client.

**b) Web application client** (no redirect URIs needed). Copy its **Client ID**, which looks like `1234-abc.apps.googleusercontent.com`. This is the "server client ID" the sign-in library requires on Android.

## 4. Build with the web client ID

```
flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=1234-abc.apps.googleusercontent.com
flutter build apk --release --dart-define=GOOGLE_SERVER_CLIENT_ID=1234-abc.apps.googleusercontent.com
```

Then open **Settings → Google Drive sync**, turn it on, pick your account and accept the single permission.

## How it behaves

- One file, `gigtrack-sync.json`, holds trips, expenses, vehicles and learned vendor rules. Each phone merges it with its own data and writes it back. When two phones changed the same record, the newest edit wins; deletions are remembered so they don't come back.
- Receipt photos upload once each, as `receipt-<name>`, and download on phones that don't have them.
- GPS breadcrumbs aren't synced. A trip's distance and addresses are.
- It syncs when the app opens and when you tap **Sync now**. Phones that sync at the exact same moment can lose one of two simultaneous edits; the next sync heals everything else.
- Turning sync off signs you out and leaves the Drive copy alone. To wipe it, remove the app's data under Google Drive → Settings → Manage apps.

## Troubleshooting

- **"Could not sign in"**: the package name or SHA-1 on the Android client doesn't match the APK you installed, or `GOOGLE_SERVER_CLIENT_ID` wasn't passed at build time.
- **"Google rejected the request"**: sign out and back in; check the Drive API is enabled.
