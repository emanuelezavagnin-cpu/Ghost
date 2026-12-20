# Security & Privacy Policy

## Security Architecture
Ghost is designed to be auditable, local-first, and transparent:

1. **Localhost Session Token (`Ghost.bat`):**
   * On every launch, Ghost generates a random 128-bit cryptographic session token.
   * All control endpoints (`/open`, `/action`, `/launch`, `/state`, `/setclipboard`, `/shutdown`) require HTTP `POST` (where applicable), validate the `Origin` header against `localhost`/`127.0.0.1`, and verify the `X-Ghost-Token` header.
   * Exported mobile files (`Ghost_iOS.html`, `Ghost_Android.html`) never include any session token.
2. **Zero Telemetry & Local Data:**
   * Ghost does not connect to any proprietary server and requires zero API keys.
   * Notes, chat history, and shortcuts are stored locally in `ghost_data.json` (Windows) or browser `localStorage` (Android/iOS).
3. **Browser Web Speech API:**
   * Voice recognition relies on the browser's native Web Speech API (Google Chrome, Microsoft Edge, or Apple Safari), which may process voice audio using the browser vendor's speech service according to your browser settings.
4. **Windows SmartScreen Notice:**
   * Because `Ghost.bat` is a free, community open-source script without a paid code-signing certificate, Windows SmartScreen may display a warning on first run.
   * The entire source code is plain text inside `Ghost.bat` and can be inspected in any text editor before running.

## Reporting a Vulnerability
If you discover a security issue (for example in the local PowerShell HTTP listener or input sanitization), please open a private security advisory on GitHub or report it via the repository's Issues page with steps to reproduce.