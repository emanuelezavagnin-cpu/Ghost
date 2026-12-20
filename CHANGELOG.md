# Changelog

All notable changes to **Ghost** are documented in this file.

## [1.1.0] - 2026-12-20
### Added
* **Ghost for Android (`Ghost_Android.html`):** dedicated Android edition with 10 customizable Android app slots (package name -> `intent://` launcher), 8 quick Android system actions (Phone, SMS, Email, Maps, Camera, Alarm, Wi-Fi, Settings), real battery status, Wake Lock (keep screen awake), haptic feedback, and native Android Web Share API.
* **PWA Support (`manifest.json`, `ghost-icon.svg`):** installable to the Android Home Screen from Google Chrome via HTTPS.
* **GitHub Pages Portal (`index.html`):** multilingual launcher page (FR/IT/ES/EN) with automatic OS detection (Windows, Android, iOS).
* **Open Source Community Files:** added `CONTRIBUTING.md`, `SECURITY.md`, and `CHANGELOG.md`.

### Changed
* Unified open-source MIT branding across Windows, Android, and iOS releases.
* Updated `.gitignore` and `.gitattributes` to cover Android JSON backups and `.svg` files.

## [1.0.0] - 2026-12-17
### Added
* Initial MIT Open Source release of **Ghost** (`Ghost.bat` + `Ghost_iOS.html`).
* Local token-protected PowerShell HTTP server with smart Windows target-window tracking and automatic `ghost_data.json` persistence.
* 4 built-in languages (IT, FR, ES, EN), 12 quick voice commands, calculator, automotive/general unit converter, timer, voice notepad, and Markdown-to-Word text cleaner.