[gemini-code-1798080072878.md](https://github.com/user-attachments/files/36787093/gemini-code-1798080072878.md)
# Ghost — Open Source Voice Assistant & Control (Windows · Android · iOS)

![License: MIT](https://img.shields.io/badge/License-MIT-CC1D24.svg?style=flat-square)
![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Android%20%7C%20iOS-09090B.svg?style=flat-square)
![Version](https://img.shields.io/badge/Version-1.1.0-E1252C.svg?style=flat-square)
![API Keys](https://img.shields.io/badge/API%20Keys-Zero-16A34A.svg?style=flat-square)
![Languages](https://img.shields.io/badge/Languages-FR%20%7C%20IT%20%7C%20ES%20%7C%20EN-222228.svg?style=flat-square)

**Ghost** is a free, local, **Open Source (MIT License)** voice assistant and rapid controller for **Windows, Android, and iOS** — built to run with **zero installation, zero accounts, and zero API keys**.

[gemini-code-1798080072878.md](https://github.com/user-attachments/files/36787122/gemini-code-1798080072878.md)

- **Live Portal (GitHub Pages):** https://emanuelezavagnin-cpu.github.io/Ghost/
- **Author:** Emanuele & Marisol Zavagnin (2026)
* 

---

## 🇫🇷 Présentation (Français)

### Fonctionnalités principales
* **Multi-plateforme (Windows · Android · iOS) :**
  * **Windows (`Ghost.bat`) :** un seul fichier lance un serveur local protégé (`localhost` avec jeton de session aléatoire + requêtes `POST`), pilote la barre des tâches (`Win + 1..9, 0`), gère les fenêtres avec suivi intelligent du focus, contrôle le volume/média et sauvegarde automatiquement vos données dans `ghost_data.json`.
  * **Android (`Ghost_Android.html` + `manifest.json`) :** installable sur l'écran d'accueil (PWA) via Google Chrome, avec 10 applications rapides (noms de packages Android & `intent://`), 8 actions système (Téléphone, SMS, Email, Cartes, Caméra, Réveil, Wi-Fi, Paramètres), lecture de la batterie, maintien d'écran (`Wake Lock`), retour haptique et partage natif Android.
  * **iOS (`Ghost_iOS.html`) :** version autonome pour Safari sur iPhone/iPad, compatible avec les *URL Schemes* et *Apple Raccourcis*.
  * **Portail d'accueil (`index.html`) :** détecte automatiquement votre appareil sur GitHub Pages pour lancer ou télécharger la bonne version en un clic.
* **4 langues intégrées :** Français, Italien, Espagnol et Anglais, avec interface à fort contraste (noir, blanc, rouge).
* **Assistant & Studio Word :** mode mains libres, calculs, conversions d'unités (`cv`/`kW`, `Nm`/`lb-ft`, `km/h`/`mph`, `°C`/`°F`), minuteur, bloc-notes dicté à la voix, lecture vocale du presse-papiers et nettoyeur Markdown prêt pour Microsoft Word.

### Démarrage rapide
* **Windows :** téléchargez `Ghost.bat` et faites un double-clic (Chrome ou Edge recommandés).
* **Android :** ouvrez `Ghost_Android.html` sur GitHub Pages dans Google Chrome → menu **⋮ → Installer l'application / Ajouter à l'écran d'accueil**.
* **iOS :** ouvrez `Ghost_iOS.html` sur GitHub Pages dans Safari → **Partager → Sur l'écran d'accueil**.

---

## 🇮🇹 Presentazione (Italiano)

### Funzionalità principali
* **Multipiattaforma (Windows · Android · iOS):**
  * **Windows (`Ghost.bat`):** un unico file avvia un server locale protetto (`localhost` con token di sessione + richieste `POST`), gestisce barra applicazioni (`Win + 1..9, 0`), finestre con tracciamento intelligente del focus, controlli audio/media, avvio app e salvataggio automatico in `ghost_data.json`.
  * **Android (`Ghost_Android.html` + `manifest.json`):** installabile come app sulla schermata Home (PWA) da Chrome, con 10 app rapide via nome package Android (`com.whatsapp`, `com.microsoft.office.word`, ecc.) o `intent://`, 8 azioni sistema (Telefono, SMS, Email, Mappe, Fotocamera, Sveglia, Wi-Fi, Impostazioni), lettura batteria reale, schermo sempre acceso (`Wake Lock`), vibrazione aptica e condivisione nativa Android.
  * **iOS (`Ghost_iOS.html`):** versione autonoma per Safari su iPhone e iPad con *URL Scheme* e *Comandi Rapidi Apple*.
  * **Portale (`index.html`):** pagina principale per GitHub Pages che riconosce automaticamente il dispositivo e propone subito la versione corretta.
* **4 lingue integrate:** Italiano, Francese, Spagnolo e Inglese, con interfaccia ad alto contrasto (nero, bianco, rosso).
* **Assistente & Studio Word:** ascolto continuo mani libere, calcoli, conversioni di unità, timer, blocco note vocale, lettura appunti e pulitore Markdown per Microsoft Word.

### Avvio rapido
* **Windows:** scarica `Ghost.bat` e fai doppio clic (consigliati Chrome o Edge).
* **Android:** apri `Ghost_Android.html` su GitHub Pages in Google Chrome → **⋮ → Installa app / Aggiungi a schermata Home**.
* **iOS:** apri `Ghost_iOS.html` su GitHub Pages in Safari → **Condividi → Aggiungi alla schermata Home**.

---

## 🇬🇧 Quick Overview (English)

* **Zero setup & zero API keys:** Single-file local Windows server (`Ghost.bat`) + standalone web/PWA apps for Android (`Ghost_Android.html`) and iOS (`Ghost_iOS.html`).
* **Local-first privacy:** Settings, notes, and chat history stay locally on your device (`ghost_data.json` on Windows, `localStorage` on mobile, with JSON backup/restore).
* **Full transparency:** 100% readable source code (Batch/PowerShell/C#/HTML/CSS/JS) with no minified blobs, no trackers, and no external dependencies.

---

## Repository Structure

| File | Description |
| :--- | :--- |
| `index.html` | Multi-language GitHub Pages portal with automatic OS detection |
| `Ghost.bat` | Standalone Windows app (local token-protected PowerShell server + web UI) |
| `Ghost_Android.html` | Standalone Android app (Chrome intents, Wake Lock, battery, Web Share API) |
| `Ghost_iOS.html` | Standalone iOS app (Safari, URL Schemes & Apple Shortcuts) |
| `manifest.json` & `ghost-icon.svg` | PWA manifest & vector icon for Android/mobile Home Screen install |
| `README.md` | Multilingual project documentation |
| `CONTRIBUTING.md` | Guidelines for contributing translations, features, and fixes |
| `SECURITY.md` | Security architecture, Windows SmartScreen note & vulnerability reporting |
| `CHANGELOG.md` | Release history |
| `BIGLIETTO_REGALO.txt` | Bilingual Gift Card & Quick-Start Guide (IT / FR) |
| `LICENSE` | MIT License (`Copyright (c) 2026 Emanuele Zavagnin`) |
| `.gitignore` & `.gitattributes` | Excludes local user data & enforces `CRLF` on `.bat` / `LF` on web files |

---

## License

Released under the **MIT License** — see [`LICENSE`](LICENSE) for details.
Free to use, study, modify, and share.
