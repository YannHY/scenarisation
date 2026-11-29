# Préférences de collaboration

- Dans la réponse finale après toute modification de fichiers, lister systématiquement les fichiers modifiés au cours de la tâche, avec un lien cliquable vers chacun.
- Ne pas inclure dans cette liste les modifications préexistantes qui n'ont pas été effectuées au cours de la tâche.

# Préférences rédactionnelles

- Dans les contenus français destinés à l’affichage, toujours insérer une espace insécable avant les points-virgules et les deux-points afin que ces signes ne se retrouvent jamais seuls en début de ligne. Dans le HTML, utiliser `&nbsp;` avant `;` et `:`.

# Préférences visuelles

- Tous les styles doivent être placés dans des fichiers du dossier `css/`. Ne pas ajouter de blocs `<style>` ni d’attributs `style` dans les fichiers PHP ou HTML. Lors d’une modification de styles intégrés existants, les déplacer dans un fichier CSS et charger celui-ci depuis la page.
- Ne jamais ajouter de fond bleuté dans l’interface, y compris sur les pages, cartes, encarts, liens ou boutons secondaires et leurs états de survol ou de focus. Utiliser des arrière-plans neutres adaptés au thème clair ou sombre. Cette préférence est impérative, sauf demande explicite contraire de l’utilisateur.
- Pour les encarts d’icônes, utiliser des icônes noires sur fond blanc ou gris neutre en mode clair, et des icônes blanches sur fond noir en mode sombre.
- Éviter les cadres imbriqués (« cadre dans un cadre »). Limiter les bordures aux conteneurs structurels ou interactifs qui en ont réellement besoin et organiser les sous-sections avec l’espacement, l’alignement ou des séparateurs simples. Une zone de dépôt, un champ ou une carte autonome peut conserver sa propre bordure lorsqu’elle clarifie l’interaction.
- Toute interface, et particulièrement une fenêtre modale dense, doit présenter une hiérarchie visuelle immédiatement perceptible : un titre principal dominant, des titres de section secondaires et sobres, des groupes fonctionnels clairement séparés et des actions dont l’importance est identifiable. Éviter que plusieurs niveaux de titres, champs et boutons aient un poids visuel comparable.
- Préserver une respiration suffisante entre les sections, les libellés et les contrôles. Ne pas compenser un manque de hiérarchie par l’ajout de cadres, de grands aplats ou de boutons surdimensionnés ; privilégier les espaces, l’alignement et un séparateur neutre unique lorsque nécessaire.
- Sur les pages de contenu, faire occuper aux textes toute la largeur utile de leur conteneur. Ne pas imposer de largeur maximale arbitraire ni réserver une colonne latérale qui rétrécit durablement le contenu, sauf lorsque la mise en page ou la lisibilité l’exige explicitement.
- Les libellés des boutons doivent rester courts et directs. Éviter d’y répéter le contexte déjà donné par la page ou la section ; utiliser une icône accompagnée d’un verbe bref lorsque cela suffit à rendre l’action compréhensible.
- Toujours styliser explicitement les chevrons des menus déroulants et prévoir un espacement intérieur suffisant à droite afin qu’ils ne soient jamais collés à la bordure du contrôle.
- Avant de considérer une retouche d’interface terminée, vérifier visuellement l’ensemble de la composition dans ses états principaux, notamment les états vide, chargé et en erreur. Une modification à peine perceptible ne répond pas à une critique portant sur la densité, la confusion ou le manque de hiérarchie.
- Le fil d’Ariane doit être correctement positionné et aligné horizontalement sur le contenu principal situé juste en dessous. Par exemple, lorsqu’une page affiche un cadre de contenu, le début du fil d’Ariane doit s’aligner avec le bord gauche de ce cadre, comme sur `conditions-utilisation.php`.

# Captures d’écran

Les captures d’iPhone et d’iPad du site sont encadrées avec le CLI Frames de MacStories (`frames`, installé dans `~/.local/bin`). Il ajoute le cadre de l’appareil : ne pas le composer à la main. Pour le Mac, le cadre reste facultatif.

- Prendre la capture à la taille native d’un simulateur que Frames reconnaît. `frames list` donne les tailles, `frames info capture.png` vérifie l’appareil détecté, et `-d "<appareil>"` impose un cadre précis.
- Encadrer avec `frames capture.png -o <dossier>`, puis convertir en WebP pour le site. En cas d’erreur, lancer `frames doctor`.
- Les captures d’un même ensemble (par exemple les variantes clair et sombre) utilisent le même cadre et la même couleur : fixer `-d` et `-c <couleur>`.

# Mise en ligne

La mise en ligne se fait en SFTP avec le CLI de Cyberduck, `duck`. L’adresse du serveur, l’utilisateur et le chemin de la racine du site figurent dans les instructions locales de l’utilisateur, pas dans ce dépôt public. Le mot de passe est dans le trousseau : ne pas le demander.

- Avant chaque envoi, montrer à l’utilisateur la liste des fichiers et leur destination, puis attendre son accord.
- Utiliser des chemins absolus depuis la racine du compte : les chemins relatifs et `~/…` ne fonctionnent pas.
- Envoyer avec `duck --upload <url distante> <fichier local> --existing overwrite`, puis vérifier avec `duck -L <url du dossier>`. Ne pas utiliser `--synchronize`.
- Avant de supprimer un fichier distant, en télécharger une copie de sauvegarde.
- Pages du site : envoyer les fichiers qui ont changé depuis la dernière mise en ligne (comparer avec `git diff` et avec les dates de `duck -L`). Une page qui charge un nouveau script ou une nouvelle feuille de style part avec ce fichier. Ne jamais envoyer :
  - `data/*.sqlite*` : le site utilise la base MySQL du serveur ; ces fichiers ne servent qu’en local et contiennent des données personnelles ;
  - `learning-design-secret.php` : sur le serveur, il se trouve hors de la racine du site ;
  - les sources et outils : `app/`, `frames-cli/`, `tests/`, `scripts/`, `skills/`, `bin/`, `references/`, `output/`, `build-search-index.sh`, `pagefind.yml`, `install.sh`, `install-skill.sh` (les scripts d’installation sont servis par GitHub) ;
  - les fichiers du dépôt et des outils : `.git/`, `.gitignore`, `.claude/`, `.playwright-cli/`, `.DS_Store` ;
  - la documentation et la licence : `AGENTS.md`, `README.md`, `TURNSTILE.md`, `LICENSE`.
- Mise à jour Mac (Sparkle) : `app/scripts/publish-update.sh` prépare tout dans `app/dist/mac`. Envoyer le DMG, les fichiers `.delta` et les notes de version (`.html`) dans le dossier `mac/` du site, puis `appcast.xml` **en dernier**.
- Les versions iPhone et iPad passent par TestFlight : leur envoi reste à la charge de l’utilisateur.
