# Ghost — Assistant Vocal & Contrôle Windows / iOS

**Ghost** est une application vocale locale, gratuite et open source (licence MIT), conçue pour faciliter le contrôle de Windows et d'iOS sans installation lourde et sans aucune clé API.

---

## 🇫🇷 Présentation (Français)

### Fonctionnalités principales
* **Zéro installation & zéro clé API :** un seul fichier `Ghost.bat` lance un serveur local protégé (`localhost` avec jeton de session) et ouvre l'interface dans Chrome ou Edge.
* **4 langues intégrées :** Français, Italien, Espagnol et Anglais, avec interface à fort contraste (noir, blanc, rouge) et synthèse vocale du système.
* **Contrôle vocal Windows :**
  * Ouverture rapide des applications épinglées dans la barre des tâches (`Win + 1` à `9` et `0`).
  * Gestion des fenêtres avec suivi intelligent de la fenêtre cible (réduire, agrandir, bureau, changer de fenêtre, ancrer à gauche/droite, fermer).
  * Contrôles audio/média, capture d'écran, raccourcis de productivité (`Copier`, `Coller`, `Annuler`, `Enregistrer`, `Verrouiller`) et lancement rapide (Word, Explorateur, Bloc-notes, Calculatrice, Edge, Paramètres).
* **Mode iOS intégré :** fichier `Ghost_iOS.html` autonome (également exportable en un clic depuis les paramètres), compatible avec les *URL Schemes* et les *Raccourcis Apple*.
* **Assistant & Studio Word :** mode mains libres, calculs, conversions d'unités, minuteur, bloc-notes dicté à la voix, lecture vocale du presse-papiers et nettoyeur de texte Markdown prêt pour Microsoft Word.
* **Données en local :** les notes, réglages et l'historique sont enregistrés localement dans `ghost_data.json` (avec sauvegarde et restauration manuelles).

### Démarrage rapide
* **Sur Windows :** téléchargez `Ghost.bat` depuis la section *Releases* et faites un double-clic dessus. Utilisez Google Chrome ou Microsoft Edge pour la reconnaissance vocale.
* **Sur iPhone / iPad :** ouvrez `Ghost_iOS.html` dans Safari (ou exportez-le depuis les paramètres de Ghost sur Windows).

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
* **Dati locali:** salvataggio automatico in `ghost_data.json` nella cartella dell'app (con backup e ripristino JSON).

### Avvio rapido
* **Windows:** scarica `Ghost.bat` dalla sezione *Releases* e fai doppio clic (consigliati Chrome o Edge).
* **iOS:** apri `Ghost_iOS.html` in Safari.

---

## Licence / Licenza

Distribué sous licence **MIT**. Libre d'utilisation, de modification et de partage.
Créé avec gratitude et solidarité pour être utile au plus grand nombre.
