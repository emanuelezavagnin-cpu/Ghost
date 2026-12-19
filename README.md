# Ghost — Assistant Vocal & Contrôle Windows / iOS

![License: MIT](https://img.shields.io/badge/License-MIT-CC1D24.svg?style=flat-square)
![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20iOS-09090B.svg?style=flat-square)
![API Keys](https://img.shields.io/badge/API%20Keys-Zero-16A34A.svg?style=flat-square)
![Languages](https://img.shields.io/badge/Langues-FR%20%7C%20IT%20%7C%20ES%20%7C%20EN-222228.svg?style=flat-square)

**Ghost** est une application vocale locale, gratuite et open source (licence MIT), conçue pour faciliter le contrôle de Windows et d'iOS sans installation lourde et sans aucune clé API.

---

## 🇫🇷 Présentation (Français)

### Fonctionnalités principales
* **Zéro installation & zéro clé API :** un seul fichier `Ghost.bat` lance un serveur local protégé (`localhost` avec jeton de session et requêtes `POST`) et ouvre l'interface dans Chrome ou Edge.
* **4 langues intégrées :** Français, Italien, Espagnol et Anglais, avec interface à fort contraste (noir, blanc, rouge) et synthèse vocale du système.
* **Contrôle vocal Windows :**
  * Ouverture rapide des applications épinglées dans la barre des tâches (`Win + 1` à `9` et `0`).
  * Gestion des fenêtres avec suivi intelligent de la fenêtre cible (réduire, agrandir, bureau, changer de fenêtre, vue tâches, ancrer à gauche/droite, fermer).
  * Contrôles audio/média, capture d'écran, raccourcis de productivité (`Copier`, `Coller`, `Annuler`, `Enregistrer`, `Verrouiller`) et lancement rapide (Word, Explorateur, Bloc-notes, Calculatrice, Edge, Paramètres).
* **Mode iOS intégré :** fichier `Ghost_iOS.html` autonome (exportable en un clic depuis les paramètres), compatible avec les *URL Schemes* et les *Raccourcis Apple*.
* **Assistant & Studio Word :** mode mains libres, calculs, conversions d'unités (`cv`/`kW`, `Nm`/`lb-ft`, `km/h`/`mph`, `°C`/`°F`, etc.), minuteur, bloc-notes dicté à la voix, lecture vocale du presse-papiers et nettoyeur de texte Markdown prêt pour Microsoft Word.
* **Données en local :** les notes, réglages et l'historique sont enregistrés localement dans `ghost_data.json` (généré automatiquement sur votre PC, jamais partagé en ligne).

### Exemples de commandes vocales

| Catégorie | Exemples (FR) | Action |
| :--- | :--- | :--- |
| **Barre des tâches** | `ouvre 1` … `ouvre 9`, `ouvre 0` | Ouvre l'application épinglée (`Win + 1..0`) |
| **Fenêtres** | `bureau`, `réduis`, `agrandis`, `ancrer droite`, `ferme` | Pilote la fenêtre active ciblée |
| **Audio & Productivité** | `monte le volume`, `capture`, `copier texte`, `coller`, `verrouiller` | Raccourcis système Windows |
| **Assistant & Studio** | `quelle heure est-il`, `minuteur 3 minutes`, `350 cv en kw`, `note ...`, `nettoie presse-papiers` | Calculs, minuteur, dictée et nettoyage Word |

### Démarrage rapide
* **Sur Windows :** téléchargez `Ghost.bat` depuis la section [Releases](https://github.com/emanuelezavagnin-ops/Ghost/releases) et faites un double-clic dessus (Google Chrome ou Microsoft Edge recommandés pour la reconnaissance vocale).
* **Sur iPhone / iPad :** ouvrez directement la version web sur Safari via [GitHub Pages](https://emanuelezavagnin-ops.github.io/Ghost/Ghost_iOS.html) ou exportez `Ghost_iOS.html` depuis les paramètres de Ghost sur Windows.

### Contenu du dépôt
* `Ghost.bat` — Application complète Windows (serveur local PowerShell sécurisé + interface Web).
* `Ghost_iOS.html` — Version autonome dédiée à Safari sur iPhone / iPad.
* `README.md` — Documentation bilingue (Français / Italien).
* `LICENSE` — Licence MIT.
* `.gitignore` & `.gitattributes` — Protection des données locales (`ghost_data.json`) et gestion des fins de ligne Windows (`CRLF`).

### Transparence & Confidentialité
* **Avertissement Windows SmartScreen :** s'agissant d'un script `.bat` non signé commercialement, Windows peut afficher une alerte lors du premier lancement. L'intégralité du code source est lisible en clair dans `Ghost.bat` pour vérification.
* **Reconnaissance vocale :** Ghost utilise l'API *Web Speech* intégrée au navigateur (Chrome, Edge ou Safari), qui nécessite une connexion Internet selon le navigateur utilisé. Ghost ne collecte ni n'envoie aucune donnée personnelle vers des serveurs tiers.

---

## 🇮🇹 Presentazione (Italiano)

### Funzionalità principali
* **Zero installazione e nessuna chiave API:** un unico file `Ghost.bat` avvia un server locale protetto (`localhost` con token di sessione) e apre l'interfaccia in modalità app.
* **4 lingue integrate:** Italiano, Francese, Spagnolo e Inglese, con interfaccia ad alto contrasto (nero, bianco, rosso).
* **Controllo vocale Windows e iOS:** barra delle applicazioni (`Win + 1..9, 0`), gestione finestre con tracciamento intelligente del focus, controlli audio/media, avvio rapido app e versione autonoma `Ghost_iOS.html` per iPhone/iPad tramite *URL Scheme* e *Comandi Rapidi Apple*.
* **Assistente & Studio Word:** ascolto continuo mani libere, calcoli, conversioni di unità, timer, blocco note vocale, lettura appunti e pulitore Markdown per Microsoft Word.
* **Dati locali:** salvataggio automatico in `ghost_data.json` nella cartella dell'app (creato localmente sul PC, escluso dal repository tramite `.gitignore`).

### Esempi di comandi vocali

| Categoria | Esempi (IT) | Azione |
| :--- | :--- | :--- |
| **Barra applicazioni** | `apri 1` … `apri 9`, `apri 0` | Apre l'app fissata (`Win + 1..0`) |
| **Finestre** | `desktop`, `riduci`, `ingrandisci`, `affianca destra`, `chiudi` | Controlla la finestra target |
| **Audio & Produttività** | `alza volume`, `screenshot`, `copia testo`, `incolla`, `blocca pc` | Scorciatoie di sistema Windows |
| **Assistente & Word** | `che ore sono`, `timer 3 minuti`, `350 cv in kw`, `nota ...`, `pulisci appunti` | Calcoli, timer, note e pulizia Word |

### Avvio rapido
* **Windows:** scarica `Ghost.bat` dalla sezione [Releases](https://github.com/emanuelezavagnin-ops/Ghost/releases) e fai doppio clic (consigliati Chrome o Edge).
* **iOS:** apri la pagina in Safari tramite [GitHub Pages](https://emanuelezavagnin-ops.github.io/Ghost/Ghost_iOS.html) oppure apri `Ghost_iOS.html`.

---

## Licence / Licenza

Distribué sous licence **MIT**. Libre d'utilisation, de modification et de partage.
Créé avec gratitude et solidarité pour être utile au plus grand nombre.
