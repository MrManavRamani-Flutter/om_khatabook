# Google Drive Backup & Sync Setup (`OM Mavtar KhataBook`)

## 1. Google Cloud Project Configuration
- **Project ID:** `om-mavtar-khatabook`
- **Authorized Backup Gmail:** `productionpulsee@gmail.com`
- **OAuth Scope:** `https://www.googleapis.com/auth/drive.file`
- **Publishing Status:** `In production` (prevents 7-day Testing refresh token expiry)
- **Android Package Name:** `com.ommavtargroup.om_khatabook`

## 2. Google Drive Folder Isolation
All backups are isolated inside:
- `OM_Mavtar_KhataBook_Backups/`
  - `LiveSync/` (`om_khatabook_latest.enc`, `om_khatabook_meta.json`, `om_khatabook_users.enc`)
  - `ActivityLogs/`
  - `Daily/<YYYY>/<MM>/`
  - `Weekly/`
  - `Monthly/`
  - `Yearly/`

## 3. Desktop OAuth Credentials
Desktop OAuth2 `client_id` and `client_secret` are stored locally in:
- `docs/GOOGLE_DRIVE_CREDENTIALS.local.md` *(gitignored so secrets are never pushed to GitHub)*

Pass them at build/run time via `--dart-define`:
```bash
flutter build macos --release \
  --dart-define=GOOGLE_DESKTOP_CLIENT_ID=<CLIENT_ID> \
  --dart-define=GOOGLE_DESKTOP_CLIENT_SECRET=<CLIENT_SECRET>
```

