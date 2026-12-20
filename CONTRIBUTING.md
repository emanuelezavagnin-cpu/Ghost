# Contributing to Ghost

Thank you for your interest in contributing to **Ghost**! This project is open source under the **MIT License** and welcomes improvements from everyone.

---

## 🇮🇹 Come contribuire / 🇫🇷 Comment contribuer / 🇬🇧 How to Contribute

1. **Segnalare un bug o proporre un'idea (Issues):**
   Apri una *Issue* su GitHub descrivendo sistema operativo (Windows / Android / iOS), browser utilizzato (Chrome / Edge / Safari) e passi per riprodurre il problema.
2. **Aggiungere una lingua o nuovi comandi vocali:**
   * Le traduzioni sono centralizzate nell'oggetto `I18N` dentro `Ghost.bat`, `Ghost_iOS.html`, `Ghost_Android.html` e `index.html`.
   * Ricorda di mantenere sincronizzati i blocchi HTML/JS tra `Ghost.bat` e `Ghost_iOS.html`.
3. **Inviare una Pull Request (PR):**
   * Fai il fork del repository e crea un branch descrittivo (es. `feat/german-language` o `fix/android-intent`).
   * Verifica i fine riga: `Ghost.bat` usa `CRLF`, tutti i file `.html`, `.md`, `.json`, `.svg` usano `LF` (gestito automaticamente da `.gitattributes`).
   * **Non committare mai** il file locale `ghost_data.json` o backup personali.
   * Mantieni la filosofia del progetto: **zero dipendenze esterne, zero chiavi API, codice leggibile in chiaro, 100% locale**.

---

## Code Principles
* **Zero API Keys & Zero Telemetry:** Do not introduce external tracking scripts, analytics, or mandatory cloud APIs.
* **Single-File Simplicity:** Keep `Ghost.bat`, `Ghost_iOS.html`, and `Ghost_Android.html` self-contained and easy to audit.
* **Accessibility:** Preserve high contrast (black, white, red) and keyboard/voice usability.