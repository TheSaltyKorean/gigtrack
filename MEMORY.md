# MEMORY.md

Durable decisions only. Update or delete when they change; don't log history.

- Scope: mileage + expenses. Income tracking deferred. Platforms: Uber, Lyft, Favor.
- Owner uses a Samsung Galaxy Z Fold 6; app must run 24/7 and be exempt from battery optimization.
- Cost: must run free. OCR is on-device (ML Kit). AI fallback is optional, user's own API key, text only.
- Sync: Google Drive `appDataFolder`, last-write-wins per row with tombstones. No server.
- Datetimes are stored as ISO text (build.yaml) for millisecond precision; drift's default is whole seconds, which breaks LWW ordering.
- Forks need their own Google Cloud OAuth client (package name + signing SHA-1).
- Repo: github.com/TheSaltyKorean/gigtrack, public, MIT, `main` protected, squash merge only.
