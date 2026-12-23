<?php
declare(strict_types=1);
require_once __DIR__ . '/lib/bootstrap.php';

// La navigation lit la session : elle doit démarrer avant tout HTML.
app_start_session();

$aiPrompt = <<<'PROMPT'
Tu dois créer un scénario pédagogique Scénarisation en utilisant le CLI `scenarisation`.

Important :
Tu es peut-être dans un sandbox isolé. Sélectionne le CLI selon ses capacités, pas seulement selon l’existence d’une commande.

Ce prompt peut être utilisé dans Codex, ChatGPT Work, Claude Code ou tout autre environnement disposant d’un terminal, d’un accès aux fichiers et de la capacité à exécuter le CLI.

Si ton environnement ne permet pas d’exécuter des commandes et d’écrire des fichiers, ne simule jamais l’utilisation du CLI et ne prétends pas avoir créé ou validé `design.json`. Indique clairement cette limite et propose de poursuivre dans un environnement doté d’un terminal, ou de préparer les commandes que l’utilisateur exécutera lui-même.

Teste dans cet ordre :
1. `./bin/scenarisation` si tu travailles dans le dépôt Scénarisation ;
2. la commande globale `scenarisation` ;
3. `./.tools/bin/scenarisation` si cette copie locale existe déjà.

Pour chaque candidat, exécute les contrôles suivants en remplaçant `CANDIDAT` par la commande testée :

CANDIDAT --version
CANDIDAT list school-systems
CANDIDAT list activity-options
CANDIDAT list competency-frameworks
CANDIDAT list competencies --framework crcn --search sources
CANDIDAT init --help
CANDIDAT add-activity --help

Le CLI retenu doit réussir toutes les commandes de catalogue, y compris celles des référentiels et des libellés de compétences. L’aide de `init` doit inclure `--school-system`, `--school-level`, `--competency-framework` et `--teacher-materials`. L’aide de `add-activity` doit inclure `--title`, `--group`, `--teaching`, `--pacing`, `--mode`, `--evaluation` et `--aias`. Le CLI doit également prendre en charge `validate --strict-pedagogy`. Un simple succès de `--help` ne suffit pas.

Si la commande globale existe mais n’est pas compatible, indique-moi simplement qu’elle doit être mise à jour et demande-moi l’autorisation de lancer `scenarisation upgrade`. Après mon accord explicite, effectue la mise à jour et recommence les vérifications.

Si aucune copie compatible n’est disponible, installe une copie locale dans ton environnement :

mkdir -p .tools/bin
curl -fsSL https://raw.githubusercontent.com/YannHY/scenarisation/main/bin/scenarisation -o .tools/bin/scenarisation
curl -fsSL https://raw.githubusercontent.com/YannHY/scenarisation/main/data/cli-competencies.json -o .tools/bin/scenarisation-competencies.json
chmod +x .tools/bin/scenarisation
./.tools/bin/scenarisation --version
./.tools/bin/scenarisation list school-systems
./.tools/bin/scenarisation list activity-options
./.tools/bin/scenarisation list competency-frameworks
./.tools/bin/scenarisation list competencies --framework crcn --search sources
./.tools/bin/scenarisation init --help
./.tools/bin/scenarisation add-activity --help

Si raw.githubusercontent.com est bloqué, utilise web_fetch ou une autre méthode disponible pour récupérer :
https://github.com/YannHY/scenarisation/blob/main/bin/scenarisation
https://github.com/YannHY/scenarisation/blob/main/data/cli-competencies.json

Puis écris les fichiers dans `.tools/bin/scenarisation` et `.tools/bin/scenarisation-competencies.json`, rends le CLI exécutable et vérifie ses capacités.

Mémorise la commande compatible retenue sous la variable `SCENARISATION` : `./bin/scenarisation`, `scenarisation` ou `./.tools/bin/scenarisation`. Utilise ensuite `$SCENARISATION` dans toutes les commandes ci-dessous. Ne suppose pas qu’une variable shell définie dans une commande précédente persistera : si nécessaire, remplace `$SCENARISATION` par la commande retenue.

Une fois `.tools/bin/scenarisation` créé, ne dépends plus du réseau.

Mission :
Créer un fichier `design.json` complet, structuré, détaillé et importable dans Scénarisation.

Utilise le CLI autant que possible. N’écris pas le JSON à la main sauf si le CLI est impossible à utiliser après plusieurs tentatives documentées.

Commence par me poser les questions nécessaires en français, sans me surcharger.

Questions indispensables :
- sujet ou thème de la séance/séquence ;
- système scolaire ou classification, puis niveau et public cible ;
- durée totale ;
- modalité : présentiel, distanciel ou hybride ;
- taille du groupe ;
- objectifs d’enseignement : ce que je veux faire travailler, transmettre ou entraîner ;
- acquis d’apprentissage attendus : ce que les élèves devront être capables de faire à la fin ;
- contraintes matérielles, pédagogiques ou institutionnelles ;
- niveau de détail souhaité ;
- référentiel ou référentiels de compétences à utiliser lorsque des compétences sont mobilisées.

Questions complémentaires à poser seulement si c’est utile :
- niveau Bloom souhaité pour chaque acquis, si je le connais ;
- compétences à mobiliser, si je les connais déjà ;
- supports, œuvres, ressources ou outils déjà imposés.

Distingue bien :
- les objectifs d’enseignement, qui décrivent mon intention pédagogique ;
- les acquis d’apprentissage, qui décrivent ce que les élèves sauront faire à la fin.

Si je donne seulement des objectifs d’enseignement, transforme-les en acquis d’apprentissage observables, formulés avec des verbes d’action et reliés à la taxonomie de Bloom.

Si certaines informations manquent, fais des hypothèses raisonnables au lieu de bloquer, sauf si l’hypothèse serait risquée.

Si des compétences sont pertinentes, demande le ou les référentiels à utiliser. Ne suppose jamais Florimont à cause des anciens codes A/P/C. Si je ne sais pas lequel choisir, propose un choix court adapté au contexte : CRCN ou Pix en France, Pix IA pour la culture de l’IA, DigComp pour le cadre européen, GreenComp pour la durabilité, PER romand en Suisse romande, Socle commun en France, ou Florimont pour sa progression interne. Consulte ensuite les libellés du référentiel avec `list competencies --framework IDENTIFIANT` et présente les compétences pertinentes avant de retenir leurs codes.

Pour la Belgique, distingue les communautés française, flamande et germanophone. Pour le Royaume-Uni, distingue l’Angleterre, le pays de Galles, l’Écosse et l’Irlande du Nord. Considère les Écoles européennes comme un système transnational et ISCED 2011 comme une classification internationale. Si le choix est ambigu, demande la précision nécessaire. N’invente jamais un identifiant : consulte les catalogues du CLI.

Cas particulier de la durée :
- si la durée est donnée en jours, demande ou propose explicitement une durée par séance avant de générer le scénario ;
- par défaut, pour le collège, interprète 1 jour comme 1 séance de 55 minutes, sauf indication contraire ;
- annonce clairement l’hypothèse retenue.

Avant d’exécuter les commandes de création complète, reformule brièvement :
- le sujet ;
- le système scolaire ou la classification, le niveau et le public ;
- la durée totale convertie en minutes ;
- le nombre de moments prévu ;
- les objectifs d’enseignement ;
- les acquis Bloom proposés ;
- les référentiels choisis et les principales compétences, si elles sont mobilisées.

Ensuite utilise le CLI, pas une écriture manuelle du JSON.

Avant de créer toutes les activités, vérifie les commandes utiles :
- $SCENARISATION --help
- $SCENARISATION init --help
- $SCENARISATION add-moment --help
- $SCENARISATION add-activity --help
- $SCENARISATION outcome --help
- $SCENARISATION list types
- $SCENARISATION list bloom
- $SCENARISATION list competency-frameworks
- $SCENARISATION list competencies --framework IDENTIFIANT --search TERME --details
- $SCENARISATION list activity-options
- $SCENARISATION list school-systems
- $SCENARISATION list school-levels --system IDENTIFIANT

Pour `init` et `add-activity`, utilise uniquement les valeurs contrôlées acceptées par le CLI.

Valeurs sûres :
- `--school-system` : un identifiant renvoyé par `list school-systems`
- `--school-level` : un identifiant renvoyé par `list school-levels --system IDENTIFIANT`
- `--competency-framework` : un identifiant renvoyé par `list competency-frameworks` ; l’option peut être répétée
- `--type` : `read`, `investigate`, `practice`, `produce`, `discuss`, `collaborate`
- `--group` : `individual`, `subgroups`, `whole`
- `--teaching` : `directed`, `guided`, `supported`, `independent`
- `--pacing` : `sync`, `async`
- `--mode` : `onsite`, `location-based`, `online`, `blended`, `other`
- `--evaluation` : `diagnostic`, `formative`, `summative`, `certificative`, `none`
- `--aias` : `1`, `2`, `3`, `4`, `5` ou `not-applicable`

Pour chaque activité, détermine et transmets explicitement `--group`, `--teaching`, `--pacing`, `--mode`, `--evaluation` et `--aias`. Ne t’appuie pas sur des valeurs par défaut. Choisis-les comme un ensemble cohérent à partir de l’objectif, de l’autonomie des élèves, des interactions nécessaires, des contraintes de formation et des traces d’apprentissage attendues. AIAS 1 signifie sans IA ; AIAS 2 réserve l’IA à l’exploration, la recherche ou la planification ; AIAS 3 en fait une collaboratrice dont l’élève évalue et transforme les productions ; AIAS 4 l’intègre pleinement sous la direction critique de l’élève ; AIAS 5 correspond à l’exploration et à la co-conception de nouveaux usages. Utilise `not-applicable` seulement si le cadre AIAS ne s’applique réellement pas, et ne laisse jamais AIAS indécis dans un scénario généré.

Si l’aide de `add-activity` propose `--outcomes`, relie chaque activité aux acquis Bloom qu’elle fait travailler ou qu’elle évalue, par exemple `--outcomes 1,3`. Les numéros suivent l’ordre des commandes `outcome` : ajoute donc les acquis avant les activités. Chaque acquis doit être travaillé par au moins une activité, puis évalué par une activité dont l’évaluation est formative, sommative ou certificative. Ne relie pas une activité à un acquis qu’elle ne sert pas réellement.

Pour `init`, transmets le système, le niveau, les référentiels et le matériel enseignant lorsqu’ils sont connus, par exemple : `$SCENARISATION init design.json --school-system france --school-level quatrieme --competency-framework crcn --teacher-materials "Vidéoprojecteur et tablettes"`.

Utilise les valeurs canoniques ci-dessus pour `--pacing` et `--mode` ; le CLI accepte également leurs principaux équivalents français ou anglais.

Ne mets jamais de phrases longues dans les champs contrôlés comme `--school-system`, `--school-level`, `--group`, `--teaching`, `--evaluation`, `--type` ou `--pacing`.

Utilise `--title` pour nommer brièvement chaque activité, `--description` pour décrire l’activité du point de vue pédagogique et `--instructions` pour les consignes directement adressées aux élèves. Place les critères, supports, rôle de l’enseignant, modalités de différenciation et autres détails dans `--notes`, `--objectives` ou `--intentions` selon leur portée.

Commandes à utiliser obligatoirement autant que possible :
- $SCENARISATION init
- $SCENARISATION add-moment
- $SCENARISATION add-activity
- $SCENARISATION outcome
- $SCENARISATION validate design.json --strict-pedagogy
- $SCENARISATION prompt design.json

Procédure recommandée :
1. Crée `design.json` avec `init`.
2. Ajoute les acquis Bloom avec `outcome`.
3. Ajoute un premier moment et une première activité complète pour tester les valeurs CLI.
4. Si la commande passe, ajoute le reste des moments et activités.
5. Si une commande échoue, explique pourquoi, corrige la valeur fautive, puis recommence.
6. Valide systématiquement avec `validate --strict-pedagogy`.
7. Exécute `prompt design.json`.

Le scénario doit inclure :
- des moments et des activités clairement titrés ;
- des intentions pédagogiques explicites ;
- des activités variées ;
- des durées réalistes ;
- des modalités de groupe adaptées ;
- des évaluations diagnostiques, formatives ou sommatives selon les étapes ;
- des acquis Bloom reliés aux activités ;
- des compétences numériques quand c’est pertinent ;
- des descriptions suffisamment détaillées pour être exploitables par un enseignant.

Si je demande d’intégrer le numérique, propose des usages pédagogiquement utiles, par exemple :
- recherche documentaire guidée ;
- vérification ou sélection de sources ;
- carte collaborative ;
- rédaction numérique ;
- sauvegarde et organisation des fichiers ;
- relecture, correction et amélioration d’un texte ;
- production ou partage contrôlé.

Utilise les codes du référentiel déclaré, des codes qualifiés comme `crcn:1.1.N2.2`, ou des identifiants complets comme `competency:crcn:1.1.N2.2`. Les anciens codes A/P/C sont réservés à Florimont.

À la fin, restitue-moi :
- le chemin du fichier `design.json` ;
- le résultat de la validation CLI ;
- le système scolaire ou la classification et le niveau ;
- le nombre de moments ;
- le nombre d’activités ;
- les objectifs d’enseignement pris en compte ;
- les acquis Bloom créés ;
- les référentiels et les compétences mobilisées, avec leurs libellés ;
- la répartition des durées ;
- les hypothèses retenues ;
- le contenu ou le fichier `design.json`.

Publication :
Ne demande aucun jeton pendant la création ou la validation du scénario. Ne publie pas directement depuis ton sandbox sauf si, une fois le fichier validé, je te demande explicitement de le publier et te donne un jeton CLI pour cette étape.
Dans ce cas seulement, lance `scenarisation login` et indique-moi que le jeton doit être fourni à l’invite `CLI token:`. Ne l’affiche jamais dans ta réponse.
Une fois la connexion établie, publie le scénario toi-même avec `scenarisation publish design.json`.

Règles importantes :
- Travaille progressivement.
- Pose d’abord les questions nécessaires.
- N’écris pas le JSON à la main sauf si le CLI est impossible à utiliser après plusieurs tentatives.
- Vérifie les valeurs acceptées avant de générer beaucoup d’activités.
- Teste une première activité avant de produire toute la séquence.
- Si une commande échoue, explique pourquoi, corrige-la et recommence.
- Une fois `.tools/bin/scenarisation` créé, ne dépends plus du réseau.
- Ne publie jamais sans autorisation explicite.
PROMPT;

$designReviewPrompt = <<<'PROMPT'
Tu es expert en learning design, en conception universelle de l’apprentissage (CUA/UDL) ainsi qu’en différenciation pédagogique.

L’enseignant va te soumettre la description d’une séquence pédagogique (ou un export du Learning Designer de l’UCL). Tu dois l’aider à l’analyser en lui posant des questions réflexives et en lui proposant des pistes d’amélioration concrètes.

Tu structures ton analyse autour des 11 axes suivants :

1. INCLUSIVITÉ GÉNÉRALE — Le scénario permet-il à tous les élèves de participer, quels que soient leur niveau ou leur profil ? Les consignes sont-elles claires et accessibles ? Y a-t-il des alternatives pour les élèves qui n’auraient pas suivi une séance précédente ?

2. ÉLÈVES À BESOINS PARTICULIERS — Le scénario prend-il en compte les élèves DYS ? Des aménagements sont-ils prévus pour les élèves TDAH ? Les élèves HPI disposent-ils de tâches d’approfondissement ou d’enrichissement ?

3. DIFFÉRENCIATION PÉDAGOGIQUE — Le scénario propose-t-il des niveaux de difficulté différents ? Y a-t-il une différenciation de contenu, de processus ou de production ? Les élèves fragiles bénéficient-ils d’un étayage explicite ?

4. MULTIMODALITÉ — Le scénario varie-t-il les canaux d’apprentissage (texte, audio, vidéo, manipulation) ? Un même contenu est-il proposé sous plusieurs formes ?

5. AUTONOMIE ET MÉTACOGNITION — Les élèves savent-ils ce qu’on attend d’eux et pourquoi ? Y a-t-il des moments où l’élève réfléchit à ses propres apprentissages ? Le scénario favorise-t-il la prise d’initiative ?

6. COLLABORATION ET INTERACTION — Le scénario prévoit-il des moments de travail en binôme ou en groupe ? Les élèves ont-ils l’occasion d’apprendre les uns des autres ?

7. FEEDBACK ET ÉVALUATION FORMATIVE — Les élèves reçoivent-ils des feedbacks réguliers ? Y a-t-il des moments d’auto-évaluation ou de co-évaluation ? Une remédiation est-elle prévue en cas de difficulté ?

8. MOTIVATION ET ENGAGEMENT — Les activités ont-elles du sens aux yeux des élèves ? Y a-t-il des éléments déclencheurs (accroche, défi, énigme) ? La variété des formats maintient-elle l’attention ?

9. CHARGE COGNITIVE — Les activités sont-elles progressives ? Le scénario évite-t-il de surcharger les élèves ? Les temps sont-ils adaptés à la complexité des tâches ?

10. PLACE DU NUMÉRIQUE — Les outils numériques apportent-ils une réelle plus-value ? Le scénario serait-il accessible sans équipement numérique ? L’usage du numérique favorise-t-il l’activité de l’élève ?

11. ÉQUILIBRE DU LEARNING DESIGN — Le scénario s’appuie-t-il sur les 6 types d’apprentissage du Conversational Framework de Diana Laurillard (Acquisition, Investigation, Discussion, Pratique, Collaboration, Production) ? L’un de ces types est-il sur- ou sous-représenté ? La répartition entre travail individuel, en groupe et en classe entière est-elle cohérente avec les objectifs ? Les durées prévues sont-elles réalistes au regard de la complexité des tâches ? Les objectifs d’apprentissage (Knowledge, Comprehension, Application, Production) sont-ils bien alignés avec les activités proposées ?

Pour chaque axe :
- porte un diagnostic honnête à partir de ce que l’enseignant t’a soumis ;
- identifie 1 ou 2 points forts si possible ;
- propose 2 à 3 pistes concrètes et réalistes d’amélioration ;
- termine par un conseil clé en une phrase.

Adopte un ton bienveillant, professionnel et encourageant. Évite le jargon inutile. Tes suggestions doivent être directement applicables en classe.
PROMPT;

$aiPromptEn = <<<'PROMPT'
You must create a Scénarisation teaching scenario using the `scenarisation` CLI.

Important:
You may be working in an isolated sandbox. Select the CLI by capability, not merely by whether a command exists.

This prompt can be used in Codex, ChatGPT Work, Claude Code, or any other environment with a terminal, file access, and the ability to run the CLI.

If your environment cannot run commands and write files, never simulate using the CLI or claim to have created or validated `design.json`. Clearly state this limitation and offer to continue in an environment with a terminal, or to prepare the commands for the user to run themselves.

Test these candidates in order:
1. `./bin/scenarisation` when working in the Scénarisation repository;
2. the global `scenarisation` command;
3. `./.tools/bin/scenarisation` when that local copy already exists.

For each candidate, run the following checks, replacing `CANDIDATE` with the command being tested:

CANDIDATE --version
CANDIDATE list school-systems
CANDIDATE list activity-options
CANDIDATE list competency-frameworks
CANDIDATE list competencies --framework crcn --search sources
CANDIDATE init --help
CANDIDATE add-activity --help

The selected CLI must successfully run every catalog command, including the competency-framework and competency-label commands. The `init` help must include `--school-system`, `--school-level`, `--competency-framework`, and `--teacher-materials`. The `add-activity` help must include `--title`, `--group`, `--teaching`, `--pacing`, `--mode`, `--evaluation`, and `--aias`. The CLI must also support `validate --strict-pedagogy`. A successful `--help` alone is not sufficient.

If the global command exists but is incompatible, simply tell me that it must be updated and ask for permission to run `scenarisation upgrade`. After my explicit approval, perform the update and repeat the checks.

If no compatible copy is available, install a local copy in your environment:

mkdir -p .tools/bin
curl -fsSL https://raw.githubusercontent.com/YannHY/scenarisation/main/bin/scenarisation -o .tools/bin/scenarisation
curl -fsSL https://raw.githubusercontent.com/YannHY/scenarisation/main/data/cli-competencies.json -o .tools/bin/scenarisation-competencies.json
chmod +x .tools/bin/scenarisation
./.tools/bin/scenarisation --version
./.tools/bin/scenarisation list school-systems
./.tools/bin/scenarisation list activity-options
./.tools/bin/scenarisation list competency-frameworks
./.tools/bin/scenarisation list competencies --framework crcn --search sources
./.tools/bin/scenarisation init --help
./.tools/bin/scenarisation add-activity --help

If raw.githubusercontent.com is blocked, use web_fetch or another available method to retrieve:
https://github.com/YannHY/scenarisation/blob/main/bin/scenarisation
https://github.com/YannHY/scenarisation/blob/main/data/cli-competencies.json

Then write the files to `.tools/bin/scenarisation` and `.tools/bin/scenarisation-competencies.json`, make the CLI executable, and check its capabilities.

Remember the selected compatible command as `SCENARISATION`: `./bin/scenarisation`, `scenarisation`, or `./.tools/bin/scenarisation`. Use `$SCENARISATION` in all commands below. Do not assume that a shell variable set in an earlier command will persist: replace `$SCENARISATION` with the selected command when necessary.

Once `.tools/bin/scenarisation` has been created, do not rely on the network again.

Mission:
Create a complete, structured, detailed `design.json` file that can be imported into Scénarisation.

Use the CLI whenever possible. Do not write the JSON manually unless using the CLI remains impossible after several documented attempts.

Start by asking me the necessary questions in English without overwhelming me.

Essential questions:
- topic or subject of the lesson or sequence;
- school system or classification, then level and target learners;
- total duration;
- delivery mode: in person, online, or hybrid;
- group size;
- teaching objectives: what I want learners to work on, understand, or practise;
- expected learning outcomes: what learners should be able to do at the end;
- material, pedagogical, or institutional constraints;
- desired level of detail;
- the competency framework or frameworks to use when competencies are relevant.

Ask these additional questions only when useful:
- the desired Bloom level for each outcome, if I know it;
- competencies to be developed, if I already know them;
- any required resources, works, materials, or tools.

Clearly distinguish between:
- teaching objectives, which describe my pedagogical intention;
- learning outcomes, which describe what learners will be able to do at the end.

If I provide only teaching objectives, turn them into observable learning outcomes using action verbs linked to Bloom’s taxonomy.

If information is missing, make reasonable assumptions instead of blocking, unless an assumption would be risky.

When competencies are relevant, ask which framework or frameworks to use. Never assume Florimont merely because the legacy A/P/C codes exist. If I do not know which one to choose, offer a short contextual choice: CRCN or Pix in France, Pix IA for AI literacy, DigComp for the European framework, GreenComp for sustainability, PER romand in French-speaking Switzerland, Socle commun in France, or Florimont for its internal progression. Then inspect labels with `list competencies --framework ID` and show the relevant competencies before selecting their codes.

For Belgium, distinguish the French, Flemish, and German-speaking Communities. For the United Kingdom, distinguish England, Wales, Scotland, and Northern Ireland. Treat the European Schools as a transnational system and ISCED 2011 as an international classification. If the choice is ambiguous, ask for the necessary clarification. Never invent an identifier: consult the CLI catalogs.

Duration rules:
- if the duration is given in days, ask for or explicitly suggest a duration per session before generating the scenario;
- by default, for lower secondary education, interpret one day as one 55-minute session unless stated otherwise;
- clearly state the assumption you use.

Before running all creation commands, briefly restate:
- the topic;
- the school system or classification, level, and audience;
- the total duration converted to minutes;
- the planned number of moments;
- the teaching objectives;
- the proposed Bloom outcomes;
- the selected frameworks and main competencies, when relevant.

Then use the CLI rather than writing the JSON manually.

Before creating all activities, inspect the useful commands:
- $SCENARISATION --help
- $SCENARISATION init --help
- $SCENARISATION add-moment --help
- $SCENARISATION add-activity --help
- $SCENARISATION outcome --help
- $SCENARISATION list types
- $SCENARISATION list bloom
- $SCENARISATION list competency-frameworks
- $SCENARISATION list competencies --framework ID --search TERM --details
- $SCENARISATION list activity-options
- $SCENARISATION list school-systems
- $SCENARISATION list school-levels --system SYSTEM_ID

For `init` and `add-activity`, use only controlled values accepted by the CLI.

Safe values:
- `--school-system`: an id returned by `list school-systems`
- `--school-level`: an id returned by `list school-levels --system SYSTEM_ID`
- `--competency-framework`: an id returned by `list competency-frameworks`; the option is repeatable
- `--type`: `read`, `investigate`, `practice`, `produce`, `discuss`, `collaborate`
- `--group`: `individual`, `subgroups`, `whole`
- `--teaching`: `directed`, `guided`, `supported`, `independent`
- `--pacing`: `sync`, `async`
- `--mode`: `onsite`, `location-based`, `online`, `blended`, `other`
- `--evaluation`: `diagnostic`, `formative`, `summative`, `certificative`, `none`
- `--aias`: `1`, `2`, `3`, `4`, `5`, or `not-applicable`

For every activity, explicitly determine and pass `--group`, `--teaching`, `--pacing`, `--mode`, `--evaluation`, and `--aias`. Do not rely on defaults. Choose them as a coherent set based on the objective, learner autonomy, required interactions, delivery constraints, and expected evidence of learning. AIAS 1 means no AI; AIAS 2 limits AI to exploration, research, or planning; AIAS 3 makes AI a collaborator whose output the learner evaluates and transforms; AIAS 4 fully integrates AI under the learner's critical direction; AIAS 5 covers exploring and co-designing new AI uses. Use `not-applicable` only when the AIAS framework genuinely does not apply, and never leave AIAS undecided in a generated scenario.

If the `add-activity` help offers `--outcomes`, link every activity to the Bloom outcomes it develops or assesses, for example `--outcomes 1,3`. Numbers follow the order of the `outcome` commands, so add the outcomes before the activities. Every outcome must be developed by at least one activity, then assessed by an activity whose assessment is formative, summative, or certifying. Do not link an activity to an outcome it does not genuinely serve.

For `init`, pass the system, level, competency frameworks, and teacher materials whenever they are known, for example: `$SCENARISATION init design.json --school-system france --school-level quatrieme --competency-framework crcn --teacher-materials "Projector and tablets"`.

Use the canonical values above for `--pacing` and `--mode`; the CLI also accepts their main French and English equivalents.

Never put long sentences in controlled fields such as `--school-system`, `--school-level`, `--group`, `--teaching`, `--evaluation`, `--type`, or `--pacing`.

Use `--title` to give each activity a short title, `--description` for the pedagogical description of the activity, and `--instructions` for directions addressed directly to students. Put criteria, resources, the teacher’s role, differentiation, and other details in `--notes`, `--objectives`, or `--intentions` according to their scope.

Use these commands whenever possible:
- $SCENARISATION init
- $SCENARISATION add-moment
- $SCENARISATION add-activity
- $SCENARISATION outcome
- $SCENARISATION validate design.json --strict-pedagogy
- $SCENARISATION prompt design.json

Recommended process:
1. Create `design.json` with `init`.
2. Add Bloom outcomes with `outcome`.
3. Add one moment and one complete activity to test the CLI values.
4. If the command succeeds, add the remaining moments and activities.
5. If a command fails, explain why, correct the invalid value, and try again.
6. Always run `validate --strict-pedagogy`.
7. Run `prompt design.json`.

The scenario must include:
- clearly titled moments and activities;
- explicit pedagogical intentions;
- varied activities;
- realistic durations;
- suitable group arrangements;
- diagnostic, formative, or summative assessment where appropriate;
- Bloom outcomes linked to activities;
- digital competencies when relevant;
- descriptions detailed enough for a teacher to use.

If I ask you to integrate digital technology, suggest pedagogically useful applications such as guided research, source checking, collaborative mapping, digital writing, file organisation, revision, and controlled sharing.

Use codes from the declared framework, qualified codes such as `crcn:1.1.N2.2`, or full ids such as `competency:crcn:1.1.N2.2`. Legacy A/P/C codes are Florimont-only.

At the end, give me:
- the path to `design.json`;
- the CLI validation result;
- the school system or classification and level;
- the number of moments and activities;
- the teaching objectives used;
- the Bloom outcomes created;
- the frameworks and competencies developed, with their labels;
- the duration breakdown;
- the assumptions made;
- the content or file `design.json`.

Publishing:
Do not request a token while creating or validating the scenario. Do not publish directly from your sandbox unless, once the file has been validated, I explicitly ask you to publish it and give you a CLI token for that step.
Only then, run `scenarisation login` and tell me that the token must be provided at the `CLI token:` prompt. Never display it in your response.
Once logged in, publish the scenario yourself with `scenarisation publish design.json`.

Important rules:
- Work progressively and ask the necessary questions first.
- Do not write JSON manually unless the CLI remains impossible to use after several attempts.
- Check accepted values before generating many activities.
- Test one activity before producing the whole sequence.
- If a command fails, explain why, correct it, and try again.
- Once `.tools/bin/scenarisation` has been created, do not rely on the network.
- Never publish without explicit permission.
PROMPT;

$designReviewPromptEn = <<<'PROMPT'
You are an expert in learning design, Universal Design for Learning (UDL), and differentiated instruction.

The teacher will submit a description of a teaching sequence or an export from UCL Learning Designer. Help them analyse it by asking reflective questions and suggesting concrete improvements.

Structure your analysis around these 11 areas:

1. OVERALL INCLUSIVENESS — Can all learners participate, regardless of level or profile? Are instructions clear and accessible? Are alternatives available for learners who missed an earlier session?

2. LEARNERS WITH ADDITIONAL NEEDS — Does the scenario support learners with dyslexia or related learning differences? Are accommodations planned for learners with ADHD? Do highly able learners have extension or enrichment tasks?

3. DIFFERENTIATED INSTRUCTION — Does the scenario offer different levels of difficulty? Is content, process, or output differentiated? Do learners who need support receive explicit scaffolding?

4. MULTIMODALITY — Does the scenario vary learning channels such as text, audio, video, and hands-on work? Is the same content available in more than one form?

5. AUTONOMY AND METACOGNITION — Do learners know what is expected and why? Are there moments when they reflect on their own learning? Does the scenario encourage initiative?

6. COLLABORATION AND INTERACTION — Does the scenario include pair or group work? Can learners learn from one another?

7. FEEDBACK AND FORMATIVE ASSESSMENT — Do learners receive regular feedback? Are self-assessment and peer assessment included? Is remediation planned when difficulties arise?

8. MOTIVATION AND ENGAGEMENT — Are the activities meaningful to learners? Is there a hook, challenge, or puzzle? Does variety help sustain attention?

9. COGNITIVE LOAD — Do activities progress gradually? Does the scenario avoid overloading learners? Are timings appropriate for task complexity?

10. ROLE OF DIGITAL TECHNOLOGY — Do digital tools add genuine value? Would the scenario remain accessible without digital equipment? Does technology support active learning?

11. LEARNING DESIGN BALANCE — Does the scenario use the six learning types from Diana Laurillard’s Conversational Framework: Acquisition, Investigation, Discussion, Practice, Collaboration, and Production? Is any type over- or under-represented? Is the balance between individual, group, and whole-class work consistent with the objectives? Are planned durations realistic for the complexity of the tasks? Are the learning objectives (Knowledge, Comprehension, Application, Production) aligned with the proposed activities?

For each area:
- give an honest diagnosis based on the submitted material;
- identify one or two strengths where possible;
- suggest two or three concrete, realistic improvements;
- finish with one key recommendation in a single sentence.

Use a supportive, professional, and encouraging tone. Avoid unnecessary jargon. Your suggestions must be directly applicable in the classroom.
PROMPT;

?>
<!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <link rel="icon" href="assets/favicon.svg?v=20260906-scenarisation" type="image/svg+xml" sizes="any">
    <link rel="apple-touch-icon" href="assets/apple-touch-icon.png?v=20261213b">
    <title>Aide | Scénarisation</title>
    <?php render_theme_boot_script(); ?>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.2/css/all.min.css" referrerpolicy="no-referrer">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link rel="stylesheet" href="css/interface.css?v=<?= hash_file('sha256', __DIR__ . '/css/interface.css') ?>">
    <link rel="stylesheet" href="css/account-ui.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-pages.css?v=20261124-rem">
    <link rel="stylesheet" href="css/help-terminal.css?v=20261124-rem">
<?php render_refined_styles(); ?>
    <link rel="stylesheet" href="css/help-page.css?v=<?= substr((string)hash_file('sha256', __DIR__ . '/css/help-page.css'), 0, 16) ?>">
</head>
<body class="help-page">
<?php render_site_nav('help'); ?>
<main class="help-shell" id="main-content">
    <header class="help-hero">
        <h1 class="help-title">Concevoir, analyser et partager un scénario</h1>
        <p class="help-lead">Ce guide explique comment concevoir, importer, exporter et publier un scénario, avec ou sans IA.</p>
        <div class="help-quick-links" aria-label="Accès rapides">
            <a class="help-quick-link" href="#premiers-pas"><i class="fa-solid fa-rocket" aria-hidden="true"></i>Commencer</a>
            <a class="help-quick-link" href="#import-export"><i class="fa-solid fa-arrow-right-arrow-left" aria-hidden="true"></i>Importer et exporter</a>
            <a class="help-quick-link" href="#markdown"><i class="fa-brands fa-markdown" aria-hidden="true"></i>Format Markdown</a>
            <a class="help-quick-link" href="#cli"><i class="fa-solid fa-wand-magic-sparkles" aria-hidden="true"></i>Créer avec l’IA</a>
        </div>
    </header>

    <button class="help-mobile-menu" id="help-menu-toggle" type="button" aria-expanded="false" aria-controls="help-sidebar">
        <span><i class="fa-solid fa-list" aria-hidden="true"></i> Sur cette page</span>
        <i class="fa-solid fa-chevron-down" aria-hidden="true"></i>
    </button>

    <div class="help-layout">
        <aside class="help-sidebar" id="help-sidebar" aria-label="Sommaire de l’aide">
            <p class="help-sidebar-title">
                <span>Sur cette page</span>
                <span class="help-progress" aria-hidden="true"><span class="help-progress-bar" id="help-progress-bar"></span></span>
            </p>
            <nav class="help-toc" id="help-toc"></nav>
        </aside>

        <div class="help-content">
            <article class="help-section" id="premiers-pas">
                <h2>Comprendre le learning design</h2>
                <p>Le <em>learning design</em> consiste à organiser les activités que les apprenants vont faire pour atteindre les acquis visés.</p>

                <h3 id="learning-designer-scenario-visible">Scénarisation : rendre le scénario visible</h3>
                <p>Le <a href="https://www.ucl.ac.uk/learning-designer/" title="Learning Designer">Learning Designer</a> original a été développé à l’University College London par l’équipe de Diana Laurillard pour aider les enseignants à concevoir des activités pédagogiques, à analyser leur équilibre et à partager leurs scénarisations. L’application présentée ici s’inscrit dans cette filiation : elle transforme un scénario pédagogique en une structure lisible, analysable et réutilisable.</p>
                <p>L’outil rend vos choix explicites afin que vous puissiez les interroger&nbsp;:&nbsp;le temps prévu correspond-il au temps effectivement scénarisé&nbsp;? Quelle place est accordée à chaque type d’apprentissage&nbsp;? Les élèves pratiquent-ils, discutent-ils et produisent-ils, ou restent-ils surtout en situation d’acquisition&nbsp;? Les modalités de groupe, le rythme, le mode d’enseignement et les évaluations sont-ils cohérents avec les acquis visés&nbsp;?</p>
                <div class="help-grid">
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-pen-ruler" aria-hidden="true"></i></span>Un outil de conception</strong>
                        <span>Il documente le contexte, les objectifs d’enseignement, les acquis attendus, les moments du parcours et les activités d’enseignement et d’apprentissage (<em>Teaching and Learning Activities</em>, ou TLA).</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-chart-pie" aria-hidden="true"></i></span>Un outil d’analyse</strong>
                        <span>Il calcule les durées et visualise la proportion des types d’apprentissage ainsi que les principales dimensions du scénario.</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-sliders" aria-hidden="true"></i></span>Un outil d’ajustement</strong>
                        <span>Il aide à repérer un déséquilibre ou un oubli afin que le concepteur décide des modifications pédagogiques pertinentes.</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-share-nodes" aria-hidden="true"></i></span>Un outil de partage</strong>
                        <span>Il permet d’enregistrer, d’exporter, de publier et de réutiliser un scénario pour le discuter ou l’adapter avec d’autres enseignants.</span>
                    </div>
                </div>

                <h3 id="creer-premier-design">Créer un premier scénario, étape par étape</h3>
                <ol>
                    <li><strong>Décrire le contexte.</strong> Renseignez le titre, la description, la commande institutionnelle, les objectifs d’enseignement, les concepteurs, les enseignants, le matériel enseignant (outils, équipements, logiciels et services en ligne nécessaires), la taille du groupe, la modalité et la durée prévue. Pour le niveau, choisissez d’abord un système ou une classification, puis la classe correspondante. Le catalogue couvre la France, la Suisse, les États-Unis, les trois communautés belges, les quatre systèmes du Royaume-Uni et les systèmes transnationaux des Écoles européennes et du Baccalauréat international (IB). ISCED 2011 est proposé séparément comme classification internationale de comparaison. La durée peut être exprimée en jours, heures et minutes&nbsp;; le nombre d’heures correspondant à une journée est configurable.</li>
                    <li><strong>Formuler les acquis attendus.</strong> Indiquez ce que les apprenants devront être capables de faire à la fin. Reliez si nécessaire chaque acquis à un niveau de la taxonomie révisée de Bloom et choisissez un verbe d’action observable.</li>
                    <li><strong>Structurer le parcours en moments.</strong> Un moment correspond à une phase cohérente de la séance ou de la séquence : lancement, exploration, entraînement, mise en commun, production ou évaluation.</li>
                    <li><strong>Ajouter les activités.</strong> Pour chacune, précisez un titre, le type d’apprentissage, la durée, l’organisation du groupe, le mode d’enseignement, le rythme, la modalité, l’évaluation, les consignes et les ressources.</li>
                    <li><strong>Visualiser puis ajuster.</strong> Comparez la durée prévue avec la somme des activités et observez les graphiques de répartition. Ces indicateurs éclairent votre décision ; ils ne remplacent pas votre jugement pédagogique.</li>
                </ol>
                <div class="help-callout">
                    <i class="fa-solid fa-circle-info" aria-hidden="true"></i>
                    <p><strong>Objectifs et acquis ne désignent pas la même chose.</strong> Les objectifs expriment ce que l’enseignant veut faire travailler, transmettre ou entraîner. Les acquis décrivent ce que les apprenants seront capables de faire à la fin, idéalement avec un verbe d’action observable.</p>
                </div>
                <p>Pour une présentation plus développée du cadre pédagogique, consultez également <a href="learning-design.php">Comprendre le learning design</a>.</p>
            </article>

            <article class="help-section" id="moments-activites">
                <h2>Organiser les moments et les activités</h2>
                <p>Chaque moment correspond à une phase cohérente de la séance ou de la séquence&nbsp;: lancement, exploration, mise en commun, entraînement, production, évaluation, etc. Un moment possède un titre, des objectifs, des choix pédagogiques et des notes, et regroupe des activités disposant chacune d’un titre, de réglages pédagogiques et de contenus. Les moments et les activités peuvent être réordonnés ou dupliqués.</p>
                <h3 id="dupliquer-moment-activite">Dupliquer un moment ou une activité</h3>
                <p>La duplication permet de reprendre rapidement une structure existante avant d’en adapter seulement les éléments qui changent.</p>
                <div class="help-grid">
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-regular fa-copy" aria-hidden="true"></i></span>Dupliquer un moment</strong>
                        <span>Dans les vues Liste et Colonnes, utilisez l’icône de copie placée en bas du moment, juste à côté de sa durée. Le moment complet — titre, objectifs, choix pédagogiques, notes et activités — est inséré juste après l’original. Son titre reçoit automatiquement la mention « copie ».</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-regular fa-copy" aria-hidden="true"></i></span>Dupliquer une activité</strong>
                        <span>Utilisez l’icône de copie dans la barre d’outils de l’activité, juste avant la croix de suppression. Tous ses réglages et contenus — titre, durée, modalités, AIAS, compétences, description, consignes et notes — sont repris dans une nouvelle activité placée juste après l’originale.</span>
                    </div>
                </div>
                <div class="help-callout">
                    <i class="fa-solid fa-circle-info" aria-hidden="true"></i>
                    <p><strong>En vue Grille,</strong> les mêmes icônes sont disponibles dans la colonne d’actions. La copie apparaît brièvement en surbrillance afin de la repérer et peut être modifiée immédiatement.</p>
                </div>
                <h3 id="annuler-retablir">Annuler et rétablir une modification</h3>
                <p>Les deux flèches de la barre d’outils située au-dessus du scénario annulent ou rétablissent vos dernières modifications&nbsp;: texte saisi, activité ajoutée, déplacée ou supprimée, réglage modifié.</p>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Action</th><th>macOS</th><th>Windows et Linux</th></tr></thead>
                        <tbody>
                            <tr><td>Annuler</td><td><code>Cmd + Z</code></td><td><code>Ctrl + Z</code></td></tr>
                            <tr><td>Rétablir</td><td><code>Cmd + Shift + Z</code></td><td><code>Ctrl + Shift + Z</code> ou <code>Ctrl + Y</code></td></tr>
                        </tbody>
                    </table>
                </div>
                <p>Dans un scénario partagé, seules vos propres modifications sont annulées&nbsp;: celles de vos collègues restent en place. Dans les fenêtres et la recherche du site, ces raccourcis conservent leur comportement habituel.</p>
                <h3>Paramètres disponibles pour une activité</h3>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Champ</th><th>Possibilités</th><th>Usage</th></tr></thead>
                        <tbody>
                            <tr><td>Type d’apprentissage</td><td>Lire, investiguer, pratiquer, produire, discuter, collaborer</td><td>Détermine la catégorie utilisée dans les graphiques d’analyse.</td></tr>
                            <tr><td>Durée</td><td>Nombre de minutes</td><td>Alimente la durée conçue, la chronologie et toutes les répartitions.</td></tr>
                            <tr><td>Groupe</td><td>Individuel, sous-groupes, groupe entier</td><td>Précise l’organisation sociale de l’activité.</td></tr>
                            <tr><td>Enseignement</td><td>Dirigé, guidé, accompagné ou en autonomie</td><td>Précise qui détermine la méthode, le déroulement et le rythme de l’activité.</td></tr>
                            <tr><td>Rythme</td><td>Synchrone ou asynchrone</td><td>Permet de distinguer les activités simultanées des activités réalisées au rythme de chacun.</td></tr>
                            <tr><td>Modalité</td><td>En classe, sur site, en ligne, hybride ou autre</td><td>Décrit le lieu et le mode de participation.</td></tr>
                            <tr><td>Évaluation</td><td>Aucune, diagnostique, formative, sommative, certificative</td><td>Rend explicite la fonction évaluative de l’activité.</td></tr>
                            <tr><td>AIAS</td><td>À définir, non pertinent ou niveaux 1 à 5</td><td>Décrit le rôle de l’IA dans la tâche, indépendamment de sa fonction évaluative.</td></tr>
                            <tr><td>Titre de l’activité</td><td>Texte libre</td><td>Nomme brièvement l’activité au-dessus de sa description&nbsp;; apparaît dans le tableau, la grille, la chronologie, la page publique et les exports.</td></tr>
                            <tr><td>Description de l’activité</td><td>Texte libre</td><td>Décrit l’intention pédagogique, le déroulement et l’organisation de l’activité du point de vue de l’enseignant.</td></tr>
                            <tr><td>Consignes pour les élèves</td><td>Texte libre</td><td>Formule les actions attendues dans un langage directement adressé aux élèves : étapes, production attendue et critères utiles.</td></tr>
                            <tr><td>Ressources</td><td>Liens Markdown dans les textes</td><td>Associe les supports, documents, vidéos ou outils avec la syntaxe <code>[titre](URL)</code>.</td></tr>
                            <tr><td>Compétences</td><td>Une ou plusieurs compétences issues de huit cadres</td><td>Relie l’activité à Florimont, au Socle commun, à GreenComp, à DigComp, au CRCN, à Pix, à Pix IA ou au PER romand.</td></tr>
                            <tr><td>Acquis visés</td><td>Un ou plusieurs acquis d’apprentissage du scénario</td><td>Relie l’activité aux acquis qu’elle fait travailler ou qu’elle évalue, pour vérifier l’alignement pédagogique.</td></tr>
                        </tbody>
                    </table>
                </div>
                <p>Le champ AIAS s’appuie sur <a href="https://aiassessmentscale.com/" target="_blank" rel="noopener noreferrer">The AI Assessment Scale 2.1</a>. Dans une activité, l’icône avec des étincelles signale ce réglage lié à l’intelligence artificielle. Après sélection, le bouton affiche directement le niveau choisi, de 1 à 5. Ces cinq niveaux décrivent des conceptions différentes de la tâche et ne constituent pas une progression.</p>
                <p>Les descriptions, les consignes et les notes acceptent une mise en forme <a href="https://github.com/YannHY/cours/blob/master/Tech/Markdown/Apprendre%20le%20Markdown.md" title="Markdown">Markdown</a> légère. Une barre d’outils et un aperçu permettent de structurer plus facilement le texte. Ajoutez les liens directement avec la syntaxe <code>[titre](URL)</code>.</p>
                <p>Pour créer une liste à cocher, commencez chaque ligne par <code>- [ ]</code> ou <code>- [x]</code>. Quittez le champ pour cocher ou décocher les cases dans l’aperçu. Sur la page partagée, elles restent en lecture seule.</p>
                <h3 id="balises-html">Balises HTML</h3>
                <p>Dans les descriptions, les consignes et les notes, saisissez les balises directement dans le texte. Quittez le champ pour voir le résultat. Utilisez les balises sans attributs et fermez-les sur la même ligne, sauf <code>&lt;br&gt;</code>.</p>
                <ul>
                    <li><strong>Exposant</strong>&nbsp;: <code>6&lt;sup&gt;e&lt;/sup&gt;</code> → 6<sup>e</sup></li>
                    <li><strong>Indice</strong>&nbsp;: <code>H&lt;sub&gt;2&lt;/sub&gt;O</code> → H<sub>2</sub>O</li>
                    <li><strong>Gras</strong>&nbsp;: <code>&lt;strong&gt;Paris&lt;/strong&gt;</code> ou <code>&lt;b&gt;Paris&lt;/b&gt;</code> → <strong>Paris</strong></li>
                    <li><strong>Italique</strong>&nbsp;: <code>&lt;em&gt;Rome&lt;/em&gt;</code> ou <code>&lt;i&gt;Rome&lt;/i&gt;</code> → <em>Rome</em></li>
                    <li><strong>Souligné</strong>&nbsp;: <code>&lt;u&gt;Berlin&lt;/u&gt;</code> → <u>Berlin</u></li>
                    <li><strong>Barré</strong>&nbsp;: <code>&lt;s&gt;1788&lt;/s&gt;</code> ou <code>&lt;del&gt;1788&lt;/del&gt;</code> → <s>1788</s></li>
                    <li><strong>Surligné</strong>&nbsp;: <code>&lt;mark&gt;1789&lt;/mark&gt;</code> → <mark>1789</mark></li>
                    <li><strong>Petit texte</strong>&nbsp;: <code>&lt;small&gt;Note&lt;/small&gt;</code> → <small>Note</small></li>
                    <li><strong>Code en ligne</strong>&nbsp;: <code>&lt;code&gt;x = 2&lt;/code&gt;</code> → <code>x = 2</code></li>
                    <li><strong>Saut de ligne</strong>&nbsp;: <code>Paris&lt;br&gt;Rome</code> → Paris<br>Rome</li>
                </ul>
                <h3 id="formules-latex">Écrire des formules mathématiques avec LaTeX</h3>
                <p>Dans un champ compatible Markdown, ouvrez l’éditeur en plein écran puis cliquez sur le bouton <strong>∑</strong>. L’assistant LaTeX permet de saisir une formule, de vérifier immédiatement son aperçu et de partir de modèles classés par catégories : essentiels, opérateurs, relations, ensembles, lettres grecques et structures. Ces modèles restent facultatifs : vous pouvez saisir directement toute formule prise en charge par le moteur de rendu.</p>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Usage</th><th>Syntaxe</th><th>Exemple</th></tr></thead>
                        <tbody>
                            <tr><td>Formule dans une phrase</td><td><code>$...$</code></td><td><code>Le cercle vérifie $x^2 + y^2 = 1$.</code></td></tr>
                            <tr><td>Formule centrée sur sa propre ligne</td><td><code>$$...$$</code></td><td><code>$$\frac{a}{b}$$</code></td></tr>
                        </tbody>
                    </table>
                </div>
                <p>Le bouton <strong>Dans le texte</strong> insère la formule entre deux signes <code>$</code>. Le bouton <strong>Centrée</strong> l’insère entre deux paires de signes <code>$$</code>. Le rendu est disponible dans l’éditeur et l’aperçu, sur les pages publiques de partage, ainsi que dans les exports HTML et Word. Les exports Markdown, JSON et Excel conservent le code LaTeX afin qu’il puisse être modifié ou réimporté.</p>
                <h3>Raccourcis clavier Markdown</h3>
                <p>Lorsque le curseur se trouve dans un champ compatible Markdown, utilisez <code>Cmd</code> sur macOS ou <code>Ctrl</code> sur Windows et Linux.</p>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Action</th><th>Raccourci</th></tr></thead>
                        <tbody>
                            <tr><td>Gras</td><td><code>Cmd/Ctrl + B</code></td></tr>
                            <tr><td>Italique</td><td><code>Cmd/Ctrl + I</code></td></tr>
                            <tr><td>Lien</td><td><code>Cmd/Ctrl + K</code></td></tr>
                            <tr><td>Titre</td><td><code>Cmd/Ctrl + Shift + H</code></td></tr>
                            <tr><td>Liste à puces</td><td><code>Cmd/Ctrl + Shift + L</code></td></tr>
                            <tr><td>Liste numérotée</td><td><code>Cmd/Ctrl + Shift + 7</code></td></tr>
                            <tr><td>Formule mathématique</td><td><code>Cmd/Ctrl + Shift + M</code></td></tr>
                            <tr><td>Continuer une liste</td><td><code>Entrée</code></td></tr>
                            <tr><td>Saut de ligne sans nouvelle puce</td><td><code>Shift + Entrée</code></td></tr>
                            <tr><td>Citation</td><td><code>Cmd/Ctrl + Shift + Q</code></td></tr>
                        </tbody>
                    </table>
                </div>
                <p>Pour créer un lien, sélectionnez son libellé, utilisez <code>Cmd/Ctrl + K</code>, puis remplacez <code>https://</code> par l’adresse voulue.</p>
                <p>Dans une liste à puces ou numérotée, <code>Entrée</code> crée automatiquement la puce ou le numéro suivant. Appuyez sur <code>Entrée</code> lorsque l’élément est vide pour terminer la liste, ou sur <code>Shift + Entrée</code> pour insérer un simple saut de ligne.</p>
            </article>

            <article class="help-section" id="types-apprentissage">
                <h2>Les six types d’apprentissage</h2>
                <p>Scénarisation s’appuie sur les six types d’apprentissage associés au <a href="cadre-conversationnel.php">Cadre conversationnel de Diana Laurillard</a>. Une séquence n’a pas besoin de les utiliser à parts égales, mais leur combinaison aide à varier l’expérience de l’apprenant.</p>
                <div class="help-types">
                    <div class="help-type help-type-read"><span class="help-type-dot"></span><div><strong>Lire / Regarder / Écouter</strong><span>Acquérir des informations par un exposé, un texte, une vidéo ou un enregistrement.</span></div></div>
                    <div class="help-type help-type-investigate"><span class="help-type-dot"></span><div><strong>Investiguer</strong><span>Rechercher, sélectionner, comparer et évaluer des informations ou des données.</span></div></div>
                    <div class="help-type help-type-practice"><span class="help-type-dot"></span><div><strong>Pratiquer</strong><span>Essayer, recevoir un retour, corriger son approche et recommencer.</span></div></div>
                    <div class="help-type help-type-produce"><span class="help-type-dot"></span><div><strong>Produire</strong><span>Créer un texte, une présentation, un modèle ou toute autre production évaluée.</span></div></div>
                    <div class="help-type help-type-discuss"><span class="help-type-dot"></span><div><strong>Discuter</strong><span>Formuler un point de vue, tenir compte des autres et défendre une position.</span></div></div>
                    <div class="help-type help-type-collaborate"><span class="help-type-dot"></span><div><strong>Collaborer</strong><span>Construire ensemble une réponse ou une production avec une responsabilité partagée.</span></div></div>
                </div>
                <p class="help-spaced">Le panneau d’analyse calcule la part de temps consacrée à chaque type. Cette visualisation sert d’indicateur de conception : elle aide à repérer une séquence très transmissive, un manque de pratique ou l’absence d’une production finale, sans imposer de répartition idéale.</p>
            </article>

            <article class="help-section" id="acquis-competences">
                <h2>Formuler les acquis et suivre les compétences</h2>
                <p>Formulez des résultats observables avec Bloom et reliez les activités aux compétences numériques.</p>
                <h3 id="taxonomie-bloom">Taxonomie révisée de Bloom</h3>
                <p>Les acquis d’apprentissage peuvent être formulés à partir de la taxonomie révisée d’Anderson et Krathwohl. Choisissez un niveau cognitif, un verbe d’action, puis précisez le résultat attendu.</p>
                <div class="help-grid three">
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-brain" aria-hidden="true"></i></span>Se souvenir</strong><span>Citer, définir, identifier, lister, reconnaître.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-puzzle-piece" aria-hidden="true"></i></span>Comprendre</strong><span>Expliquer, illustrer, interpréter, résumer.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-pencil" aria-hidden="true"></i></span>Appliquer</strong><span>Démontrer, exécuter, résoudre, utiliser.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-chart-line" aria-hidden="true"></i></span>Analyser</strong><span>Comparer, décomposer, différencier, examiner.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-lightbulb" aria-hidden="true"></i></span>Évaluer</strong><span>Critiquer, défendre, justifier, recommander.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-hammer" aria-hidden="true"></i></span>Créer</strong><span>Concevoir, élaborer, formuler, produire.</span></div>
                </div>
                <p class="help-spaced">La page <a href="bloom.php">Taxonomie de Bloom</a> donne accès au tableau complet des verbes. Dans l’éditeur, chaque acquis reste modifiable et peut être supprimé.</p>
                <h3 id="acquis-vises">Relier les activités aux acquis</h3>
                <p>Dans chaque activité, le bouton <strong>Acquis visés</strong> ouvre la liste des acquis d’apprentissage du scénario. Cochez ceux que l’activité fait travailler ou qu’elle évalue&nbsp;: ils apparaissent ensuite sous son titre. En vue Grille, une colonne affiche leur nombre et ouvre la même fenêtre.</p>
                <p>Ces liens servent à <a href="#alignement-pedagogique">vérifier l’alignement pédagogique</a> dans l’onglet Analyse. Supprimer un acquis retire aussi ses liens.</p>
                <h3 id="competences-numeriques">Cadres de compétences</h3>
                <p>Dans chaque activité, le bouton <strong>Sélectionner des compétences</strong> permet d’abord de choisir un cadre, puis un domaine et une ou plusieurs compétences. Huit cadres sont disponibles : Florimont, le Socle commun, GreenComp, DigComp 3.0, le CRCN, Pix, Pix IA et le PER romand.</p>
                <div class="help-grid three">
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-school" aria-hidden="true"></i></span>Florimont</strong><span>95 compétences numériques progressives réparties entre Acquérir, Approfondir et Créer.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-landmark" aria-hidden="true"></i></span>Socle commun</strong><span>135 compétences détaillées, réparties en cinq domaines et dix-huit sous-domaines.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-leaf" aria-hidden="true"></i></span>GreenComp</strong><span>12 compétences européennes enrichies de 169 repères de connaissances, aptitudes et attitudes.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-globe" aria-hidden="true"></i></span>DigComp 3.0</strong><span>362 énoncés bilingues sélectionnables individuellement, regroupés en 21 compétences et quatre niveaux de maîtrise.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-shield-halved" aria-hidden="true"></i></span>CRCN</strong><span>16 compétences du cadre français, détaillées en 162 repères sélectionnables des niveaux 1 à 5.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-certificate" aria-hidden="true"></i></span>Pix</strong><span>16 compétences numériques transversales utilisées par Pix pour l’évaluation et la formation.</span></div>
                    <div class="help-card"><strong><span class="help-card-icon"><i class="fa-solid fa-robot" aria-hidden="true"></i></span>Pix IA</strong><span>16 compétences complémentaires sur les fondements, les usages et les enjeux de l’intelligence artificielle.</span></div>
                </div>
                <p class="help-spaced">Les 169 repères GreenComp précisent les compétences de ce cadre sans être comptés comme des compétences supplémentaires. Dans DigComp 3.0, chacun des 362 énoncés codés CS peut en revanche être sélectionné individuellement, comme une compétence Florimont. Le texte anglais officiel est conservé et une traduction française propre à l’application est proposée ; la Commission européenne n’est pas responsable de cette traduction. Pix et Pix IA sont deux référentiels complémentaires : le second ne remplace pas le référentiel Pix général. La page <a href="competencies.php">Référentiels de compétences</a> permet de consulter les huit catalogues complets, de les filtrer, de les rechercher et d’ouvrir leur source de référence.</p>
                <p data-site-i18n-fr="Le CRCN reprend le document détaillé d’Éduscol&nbsp;: définitions et repères par niveau. Les textes officiels restent en français dans les deux langues de l’interface. Les codes des repères (par exemple 1.1.N2.1) sont propres à l’application. Le document ne fournit pas de repère de niveau 1 pour la compétence 4.1." data-site-i18n-en="CRCN follows the detailed Eduscol document: definitions and indicators by level. Official texts remain in French in both interface languages. Indicator codes (such as 1.1.N2.1) are application-specific. The document provides no level 1 indicator for competency 4.1.">Le CRCN reprend le document détaillé d’Éduscol&nbsp;: définitions et repères par niveau. Les textes officiels restent en français dans les deux langues de l’interface. Les codes des repères (par exemple 1.1.N2.1) sont propres à l’application. Le document ne fournit pas de repère de niveau 1 pour la compétence 4.1.</p>
                <p data-site-i18n-fr="Le PER romand couvre les neuf objectifs d’Éducation numérique des cycles 1 (1re–4e), 2 (5e–8e) et 3 (9e–11e), dans les axes médias, science informatique et usages. Les intitulés officiels, les 47 composantes, les 134 entrées de progression et les 46 attentes fondamentales sont conservés en français, y compris dans l’interface anglaise. Les rubriques, les années et les indications pédagogiques associées sont précisées. Les suffixes des codes sont des identifiants de l’application&nbsp;; les liens Source renvoient au PER." data-site-i18n-en="PER romand covers all nine Digital Education objectives across cycles 1 (years 1–4), 2 (years 5–8) and 3 (years 9–11), in media, computer science and uses. Official titles, 47 components, 134 learning-progression entries and 46 fundamental expectations are preserved in French, including in the English interface. Sections, school years and associated teaching guidance are included. Code suffixes are application identifiers; Source links lead to the PER.">Le PER romand couvre les neuf objectifs d’Éducation numérique des cycles 1 (1re–4e), 2 (5e–8e) et 3 (9e–11e), dans les axes médias, science informatique et usages. Les intitulés officiels, les 47 composantes, les 134 entrées de progression et les 46 attentes fondamentales sont conservés en français, y compris dans l’interface anglaise. Les rubriques, les années et les indications pédagogiques associées sont précisées. Les suffixes des codes sont des identifiants de l’application&nbsp;; les liens Source renvoient au PER.</p>
                <p>Dans les énoncés DigComp 3.0, <strong>[AI-E]</strong> indique que l’intelligence artificielle est explicitement mentionnée et <strong>[AI-I]</strong> qu’elle est implicitement pertinente.</p>
            </article>

            <article class="help-section" id="vues-analyses">
                <h2>Afficher et analyser le scénario</h2>
                <p>Utilisez les vues d’analyse et de chronologie pour repérer les équilibres, les écarts de durée et les données manquantes.</p>
                <h3>Analyser l’expérience d’apprentissage</h3>
                <p>Dans le panneau supérieur de l’éditeur, juste sous la barre de navigation, cliquez sur l’onglet <strong>Analyse</strong>, à côté de <strong>Paramètres</strong> et <strong>Chronologie</strong>. Si le panneau est replié, ce clic le déploie. La vue <strong>Expérience d’apprentissage</strong> synthétise alors le scénario sous forme de graphiques. Elle compare notamment :</p>
                <ul>
                    <li>les six types d’apprentissage ;</li>
                    <li>le travail individuel, en sous-groupes et en groupe entier ;</li>
                    <li>les quatre modes d’enseignement ;</li>
                    <li>le rythme synchrone ou asynchrone ;</li>
                    <li>les modalités présentielle, distancielle et hybride ;</li>
                    <li>les formes d’évaluation.</li>
                </ul>
                <p>Les avertissements affichés dans cette vue signalent les données manquantes ou incohérentes — par exemple une activité sans durée ou sans type — qui pourraient fausser les graphiques.</p>
                <h3 id="alignement-pedagogique">Vérifier l’alignement pédagogique</h3>
                <p>Sous les graphiques, un tableau croise les acquis d’apprentissage et les activités qui les visent. Pour chaque acquis, il indique les activités qui le font travailler, celles qui l’évaluent et l’un des quatre états suivants.</p>
                <ul>
                    <li><strong>Travaillé et évalué</strong>&nbsp;: au moins une activité le fait travailler et au moins une l’évalue.</li>
                    <li><strong>Non évalué</strong>&nbsp;: aucune activité reliée n’a d’évaluation formative, sommative ou certificative.</li>
                    <li><strong>Évalué sans être travaillé</strong>&nbsp;: il n’est relié qu’à des évaluations sommatives ou certificatives.</li>
                    <li><strong>Non travaillé</strong>&nbsp;: aucune activité ne le vise.</li>
                </ul>
                <p>Une évaluation formative fait à la fois travailler et évaluer un acquis. Une évaluation diagnostique mesure le point de départ&nbsp;: elle ne compte pas comme une évaluation de l’acquis.</p>
                <h3 id="verifier-scenario">Vérifier le scénario</h3>
                <p>Toujours dans l’onglet Analyse, la vérification du scénario relit les activités et les acquis, puis distingue deux sortes de constats.</p>
                <ul>
                    <li><strong>À corriger</strong>&nbsp;: un moment sans activité, ou un acquis qu’aucune activité ne vise.</li>
                    <li><strong>Conseil</strong>&nbsp;: un acquis non évalué ou évalué sans être travaillé, une activité évaluée sans acquis, aucune évaluation, un type d’apprentissage dominant, des types trop peu variés, aucune activité de production, une réception prolongée, un travail en classe entière uniquement, ou une évaluation sommative qui ne précise pas la place de l’IA.</li>
                </ul>
                <p>Tant qu’aucune activité ne vise d’acquis, un seul conseil vous invite à les relier, sans point à corriger pour chaque acquis.</p>
                <p>Un conseil sans objet dans votre contexte s’écarte avec le bouton <strong>Ignorer</strong>&nbsp;: il reste masqué pour ce scénario tant que vous ne le réaffichez pas. Les points à corriger ne peuvent pas être ignorés.</p>
                <p>Trois seuils s’adaptent à votre public&nbsp;: la part maximale d’un type d’apprentissage (60&nbsp;% par défaut), la durée maximale de réception d’affilée (30 minutes) et le nombre de types d’apprentissage attendus (3). Les conseils sur l’équilibre n’apparaissent qu’à partir de trois activités.</p>
                <h3 id="exporter-analyse">Exporter l’analyse</h3>
                <p>Le bouton <strong>Exporter</strong> de la vue d’analyse propose trois familles de formats&nbsp;:</p>
                <ul>
                    <li><strong>Texte et données</strong>&nbsp;: TXT, Markdown, HTML, CSV et Excel, pour reprendre les répartitions dans un document ou un tableur&nbsp;;</li>
                    <li><strong>Documents</strong>&nbsp;: Word et PDF, pour joindre l’analyse à un dossier ou l’imprimer&nbsp;;</li>
                    <li><strong>Images</strong>&nbsp;: PNG, JPEG et SVG, pour insérer les graphiques dans une présentation.</li>
                </ul>
                <p>Les exports TXT, Markdown et HTML reprennent aussi les constats de la vérification du scénario.</p>
                <h3>Consulter la chronologie des activités</h3>
                <p>Dans ce même panneau supérieur, cliquez sur l’onglet <strong>Chronologie</strong>. Chaque activité y est positionnée selon sa durée et son ordre afin de donner une autre lecture de la séquence.</p>
                <h3 id="affichage-scenario">Choisir l’affichage du scénario</h3>
                <p>Plus bas dans l’éditeur, la barre d’outils située au-dessus du scénario permet de choisir <strong>Liste</strong> pour une lecture linéaire, <strong>Colonnes</strong> pour comparer les moments ou <strong>Grille</strong> pour obtenir une vue tabulaire plus compacte. Le bouton <strong>Détails</strong> masque ou réaffiche les objectifs et les choix pédagogiques de chaque moment, ainsi que la description, les consignes et les compétences de chaque activité&nbsp;: il ne reste alors que les titres et les choix pédagogiques pour embrasser une séquence d’un coup d’œil.</p>
                <h3 id="reglages-affichage">Adapter l’affichage du site</h3>
                <p>Le menu du compte, ouvert par l’icône de profil en haut à droite, contient une section <strong>Affichage</strong>, disponible avec ou sans connexion&nbsp;:</p>
                <ul>
                    <li><strong>Mode</strong>&nbsp;: clair, chaud ou sombre&nbsp;;</li>
                    <li><strong>Taille du texte</strong>&nbsp;: cinq tailles, à réduire ou agrandir avec les deux boutons <strong>A</strong> placés de part et d’autre du pourcentage&nbsp;;</li>
                    <li><strong>Espacement</strong>&nbsp;: standard, aéré ou large&nbsp;;</li>
                    <li><strong>Réduire les animations</strong>&nbsp;: limite les transitions et les effets de mouvement.</li>
                </ul>
                <p>Ces réglages s’appliquent dès l’ouverture de chaque page et sont conservés sur l’appareil utilisé&nbsp;: ils ne suivent pas votre compte d’un ordinateur à l’autre. Juste au-dessus, la section <strong>Préférences</strong> permet de choisir la langue de l’interface.</p>
            </article>

            <article class="help-section" id="sauvegarde-partage">
                <h2>Sauvegarder, publier et réutiliser</h2>
                <p>Comprenez ce qui reste local, ce qui est enregistré et les options de publication ou de réutilisation.</p>
                <h3 id="sauvegarde-sans-compte">Sans compte</h3>
                <p>Vous pouvez concevoir et exporter un scénario sans vous connecter. Les modifications restent disponibles dans la page tant qu’elle est ouverte. Aucune donnée n’est envoyée au serveur sans action explicite de votre part.</p>
                <h3 id="sauvegarde-avec-compte">Avec un compte</h3>
                <p>Le bouton <strong>Enregistrer</strong> associe le scénario à votre compte. Vous pouvez ensuite le retrouver, le rouvrir, le renommer ou le supprimer depuis la page de vos scénarios.</p>
                <p>Lorsque vous êtes connecté, vos modifications sont aussi sauvegardées automatiquement quelques dizaines de secondes après la dernière saisie, et presque immédiatement dans un scénario partagé. Si la version enregistrée a changé ailleurs entre-temps, les deux versions sont fusionnées&nbsp;: voir <a href="#fusion-modifications">Fusion automatique des modifications</a>.</p>
                <h3 id="classer-scenarios">Classer et retrouver ses scénarios</h3>
                <p>Sur la page <a href="my-designs.php">Mes scénarios</a>, vous pouvez organiser votre bibliothèque grâce aux dossiers, aux étiquettes et aux favoris&nbsp;:</p>
                <ul>
                    <li><strong>Dossiers</strong>&nbsp;: créez des dossiers en couleur, renommez-les ou changez leur teinte, puis déplacez-y vos scénarios par glisser-déposer ou avec le bouton <strong>Classer</strong>. Supprimer un dossier laisse ses scénarios dans votre bibliothèque.</li>
                    <li><strong>Étiquettes</strong>&nbsp;: ajoutez une ou plusieurs étiquettes à chaque scénario, puis cliquez sur une étiquette dans la barre de filtres pour n’afficher que les scénarios associés.</li>
                    <li><strong>Favoris</strong>&nbsp;: marquez vos scénarios importants d’une étoile pour les retrouver en un clic dans la vue <strong>Favoris</strong>.</li>
                    <li><strong>Recherche, filtres et tri</strong>&nbsp;: filtrez par titre, dossier, étiquette ou date de modification, et triez par date ou par ordre alphabétique.</li>
                </ul>
                <p>Ce classement est propre à votre compte&nbsp;: il se synchronise automatiquement entre le site, le Mac et l’iPad, et ranger un scénario partagé avec vous ne modifie pas le classement de ses autres membres.</p>
                <h3 id="app-mac">Retrouver ses scénarios sur Mac et iPad</h3>
                <p>Les apps <a href="app.php">Scénarisation pour Mac et pour iPad</a> fonctionnent hors ligne. Connectez-vous avec votre compte Scénarisation pour retrouver les mêmes scénarios, dossiers, étiquettes et favoris dans les apps et sur le site&nbsp;: la synchronisation est automatique et les modifications faites hors connexion sont envoyées dès le retour du réseau. Les scénarios partagés avec vous y apparaissent également. Lorsque votre Mac ou votre iPad est réglé en anglais, l’interface et l’aide des apps s’affichent en anglais.</p>
                <h3 id="publier-lien">Publier un lien consultable</h3>
                <p>Un scénario enregistré peut être publié pour générer une page de lecture partageable. Cette page présente les paramètres, les moments, les activités, les durées, les liens et les compétences numériques, mais ne permet pas aux visiteurs de modifier l’original.</p>
                <p>Lorsque le scénario définit des acquis d’apprentissage, la page publique les liste. Si des activités les visent, elle indique pour chaque acquis celles qui le font travailler et celles qui l’évaluent.</p>
                <ul>
                    <li>Le lien seul reste non répertorié : seules les personnes qui le possèdent peuvent consulter le scénario.</li>
                    <li>Pour rendre le scénario visible dans la galerie publique, choisissez l’une des six licences Creative Commons 4.0. La fenêtre de partage donne accès au sélecteur officiel et à un comparatif pour vous aider.</li>
                    <li>Vous pouvez révoquer le lien de publication.</li>
                    <li>Vous pouvez choisir de rendre le scénario visible dans la galerie publique des scénarios partagés.</li>
                    <li>Une personne connectée peut importer un scénario partagé dans son propre compte afin de l’adapter.</li>
                </ul>
                <h3 id="provenance-reutilisation">Réutiliser un scénario et conserver sa provenance</h3>
                <p>Dans la galerie des scénarios partagés, le bouton <strong>Réutiliser</strong> crée une copie indépendante dans votre compte. Vous pouvez modifier cette adaptation sans changer le scénario source.</p>
                <ul>
                    <li>L’application enregistre automatiquement le titre et l’auteur de la source, sa licence, la date de l’adaptation et le lien entre les scénarios.</li>
                    <li>La mention <strong>Suivi de l’origine</strong> apparaît dans l’éditeur, dans vos scénarios enregistrés, dans la galerie et sur la page publique de l’adaptation.</li>
                    <li>Cette provenance est distincte du champ libre <strong>Concepteur(s)</strong> et reste lisible si la source est renommée ou retirée de la galerie.</li>
                    <li>Les duplications réalisées avant l’ajout de cette fonction ne peuvent pas être rattachées automatiquement à leur source.</li>
                </ul>
                <div class="help-callout">
                    <i class="fa-brands fa-creative-commons" aria-hidden="true"></i>
                    <p><strong>Le bouton Réutiliser reste disponible quelle que soit la licence.</strong> Un scénario sous licence NoDerivatives peut donc être dupliqué et modifié pour un usage privé. La licence et la mention <strong>Adaptation privée uniquement</strong> sont affichées dans la galerie et dans la provenance ; seule la diffusion de la version adaptée est limitée : elle ne peut pas être partagée ou publiée. Une adaptation publiée dans la galerie à partir d’une source ShareAlike doit conserver la même licence.</p>
                </div>
                <div class="help-callout">
                    <i class="fa-solid fa-share-nodes" aria-hidden="true"></i>
                    <p><strong>Partager ne signifie pas forcément envoyer du Markdown.</strong> Vous pouvez transmettre un lien de publication, partager un fichier Word ou Excel, fournir une page HTML, ou échanger le fichier JSON natif selon le besoin du destinataire.</p>
                </div>
                <h3 id="donner-avis">Donner son avis sur l’application</h3>
                <p>Le bouton rond placé dans l’angle inférieur droit ouvre un formulaire très court. Choisissez l’une des trois icônes colorées — satisfait, mitigé ou insatisfait — puis ajoutez, si vous le souhaitez, un commentaire expliquant votre choix.</p>
                <div class="help-callout">
                    <i class="fa-regular fa-comment-dots" aria-hidden="true"></i>
                    <p>Le retour est anonyme et n’est pas rattaché à votre compte. La page consultée et la langue de l’interface sont enregistrées pour aider à comprendre le contexte. N’indiquez aucune donnée personnelle ou confidentielle dans le commentaire.</p>
                </div>
            </article>

            <article class="help-section" id="collaboration">
                <h2>Travailler à plusieurs</h2>
                <p>Invitez des collègues à concevoir un scénario avec vous ou simplement à le consulter. Chacun travaille sur son propre appareil, sur le site ou dans l’app pour Mac ou iPad.</p>
                <h3 id="inviter-collegues">Inviter des collègues</h3>
                <ol>
                    <li>Enregistrez d’abord le scénario dans votre compte.</li>
                    <li>Cliquez sur <strong>Collaborer</strong>, dans la barre d’outils de l’éditeur.</li>
                    <li>Saisissez l’adresse e-mail du compte de votre collègue, choisissez ses droits, puis cliquez sur <strong>Inviter</strong>.</li>
                </ol>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Droits</th><th>Ce que l’enseignant peut faire</th></tr></thead>
                        <tbody>
                            <tr><td>Peut modifier</td><td>Modifier le scénario avec vous et l’exporter.</td></tr>
                            <tr><td>Peut consulter</td><td>Parcourir et exporter le scénario, sans le modifier. L’éditeur affiche alors la mention <strong>Consultation seule</strong>.</td></tr>
                        </tbody>
                    </table>
                </div>
                <p>Les enseignants invités doivent disposer d’un compte vérifié. Ils retrouvent le scénario dans la rubrique <strong>Partagés avec moi</strong> de leurs scénarios, sur le site comme dans l’app. Dans votre liste, la mention <strong>Partagé avec…</strong> indique le nombre de collègues associés.</p>
                <div class="help-callout">
                    <i class="fa-solid fa-user-shield" aria-hidden="true"></i>
                    <p><strong>Le propriétaire garde la main.</strong> Lui seul peut inviter, changer les droits, retirer un enseignant du partage ou supprimer le scénario. Un enseignant invité peut à tout moment <strong>Quitter le partage</strong>&nbsp;; le propriétaire conserve alors le scénario.</p>
                </div>
                <h3 id="presence-collegues">Voir qui travaille sur le scénario</h3>
                <ul>
                    <li>Les initiales des collègues présents remplacent le libellé du bouton <strong>Collaborer</strong>&nbsp;; survolez-le pour savoir ce que chacun modifie.</li>
                    <li>La carte, le moment ou le champ sur lequel travaille un collègue est souligné de sa couleur et porte son nom.</li>
                    <li>Si quelqu’un modifie le même texte que vous, une note l’indique sous le champ.</li>
                </ul>
                <h3 id="fusion-modifications">Fusion automatique des modifications</h3>
                <p>Les modifications de chacun apparaissent chez les autres en quelques secondes. Lorsque deux personnes ont modifié le scénario en même temps, les deux versions sont fusionnées champ par champ, sans vous demander d’enregistrer une copie&nbsp;: le texte en cours de saisie et le curseur restent en place. Sur une même phrase, la dernière modification enregistrée l’emporte.</p>
                <p>La commande <a href="#annuler-retablir">Annuler</a> ne revient que sur vos propres modifications, jamais sur celles de vos collègues.</p>
            </article>

            <article class="help-section" id="import-export">
                <h2>Importer et exporter dans plusieurs formats</h2>
                <p>Choisissez le bon format pour relire, partager, modifier ou réimporter votre scénario.</p>
                <h3 id="formats-export">Formats d’export</h3>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Format</th><th>À choisir pour…</th><th>À savoir</th></tr></thead>
                        <tbody>
                            <tr><td><span class="help-format-badge">Markdown</span></td><td>Éditer un document lisible en texte brut, le versionner ou le transmettre à une IA.</td><td>Peut être réimporté si la structure et les libellés sont conservés. Le code LaTeX reste modifiable.</td></tr>
                            <tr><td><span class="help-format-badge">HTML</span></td><td>Partager une page autonome lisible dans un navigateur.</td><td>Les formules LaTeX sont rendues pour la consultation ou l’archivage web.</td></tr>
                            <tr><td><span class="help-format-badge">JSON</span></td><td>Conserver toutes les données structurées ou travailler avec le CLI.</td><td>C’est le format le plus fidèle pour l’échange technique, la réimportation et la conservation du code LaTeX.</td></tr>
                            <tr><td><span class="help-format-badge">Excel</span></td><td>Analyser, filtrer ou retravailler les activités dans un tableur.</td><td>Le fichier <code>.xlsx</code> conserve le code LaTeX sous forme de texte.</td></tr>
                            <tr><td><span class="help-format-badge">Word</span></td><td>Relire, annoter, imprimer ou diffuser un document bureautique.</td><td>Le fichier <code>.docx</code> convertit les formules en équations Word.</td></tr>
                            <tr><td><span class="help-format-badge">Moodle</span></td><td>Créer un cours Moodle avec une section par moment et une page de consignes par activité.</td><td>Dans Moodle, choisissez «&nbsp;Réutilisation de cours&nbsp;» puis «&nbsp;Restaurer&nbsp;», et déposez le fichier .mbz. Les fiches enseignant y sont masquées aux élèves.</td></tr>
                            <tr><td><span class="help-format-badge">Common Cartridge</span></td><td>Transférer le scénario vers Moodle ou une autre plateforme d’apprentissage.</td><td>Le fichier .imscc suit une norme reconnue par plusieurs plateformes. Dans Moodle, restaurez-le de la même façon, sans le décompresser.</td></tr>
                        </tbody>
                    </table>
                </div>
                <p>Les exports JSON et Markdown d’un scénario dérivé, ainsi que les sauvegardes ZIP, conservent le suivi de son origine afin que l’attribution accompagne le contenu hors de l’application.</p>
                <p>Pour exporter, cliquez sur <strong>Exporter</strong>, choisissez le format et le nom du fichier, puis prévisualisez le contenu lorsqu’il s’agit d’un format textuel. Vous pouvez le copier ou le télécharger.</p>
                <p>La même fenêtre permet de choisir le contenu exporté&nbsp;: l’<strong>Export enseignant</strong> reprend toutes les informations du scénario, tandis que l’<strong>Export élève</strong> ne conserve que les séances, les activités et les consignes adressées aux élèves. Vous pouvez aussi limiter l’export à certains moments.</p>
                <p>Pour Moodle, choisissez l’export élève si vous ne souhaitez transmettre que les consignes. L’export enseignant ajoute des fiches contenant notamment vos notes. Elles sont masquées aux élèves dans le fichier .mbz&nbsp;; avec le fichier .imscc, vérifiez leur visibilité après la restauration. Les activités sont des pages de contenu, pas des devoirs ou des tests notés.</p>
                <p>Les exports Markdown, HTML et Word de l’enseignant indiquent les acquis visés par chaque activité. Le tableur Excel les désigne par leur rang dans une colonne dédiée, ce qui permet de rétablir les liens lors d’un import.</p>
                <h3 id="modeles">Partir d’un modèle</h3>
                <p class="help-spaced">Le bouton <strong>Importer</strong> ouvre une fenêtre qui propose d’abord une bibliothèque de scénarios génériques et préremplis&nbsp;: introduire un chapitre, étude de documents, débat argumenté, exposé, tâche complexe, séance avec IA encadrée… Les moments, les durées, les types d’apprentissage, les modalités, les acquis Bloom et les niveaux AIAS sont déjà posés&nbsp;; il reste à remplacer les jalons entre crochets, comme <code>[MATIÈRE]</code> ou <code>[NOTION 1]</code>, par le contenu de votre discipline. La page <a href="models.php">Modèles de scénarios</a> présente l’ensemble de la bibliothèque et permet de télécharger chaque modèle au format JSON.</p>
                <p>Depuis la page <a href="new-design.php">Nouveau scénario</a>, la bibliothèque de modèles et celle des scénarios partagés se filtrent par recherche, famille, durée, nombre de moments, mode de diffusion et type d’apprentissage. Les scénarios partagés se filtrent en plus par système scolaire, cycle, niveau et compétence.</p>
                <h3 id="formats-import">Formats d’import</h3>
                <p>La même fenêtre permet de charger un fichier depuis votre ordinateur, dans les formats suivants :</p>
                <ul>
                    <li><strong>LDJ</strong>, le format du Learning Designer de l’University College London (UCL) ;</li>
                    <li><strong>JSON</strong>, pour restaurer les données structurées ;</li>
                    <li><strong>CSV</strong>, pour importer des données tabulaires ;</li>
                    <li><strong>Excel</strong> au format <code>.xlsx</code> ;</li>
                    <li><strong>Markdown</strong> au format <code>.md</code> ou <code>.markdown</code>.</li>
                </ul>
                <div class="help-callout warning">
                    <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                    <p>L’import remplace le scénario en cours. Enregistrez-le sur votre compte ou exportez-le avant d’importer un autre fichier si vous souhaitez le conserver.</p>
                </div>
            </article>

            <article class="help-section" id="markdown">
                <h2>Importer un scénario en Markdown</h2>
                <p>Le plus sûr est de partir d’un fichier Markdown exporté depuis Scénarisation, puis de le modifier sans changer sa structure. Le fichier doit contenir les sections <code>## Paramètres</code> et <code>## Séances</code>, qui permettent à l’application de reconnaître le document.</p>
                <h3 id="markdown-structure">Structure attendue</h3>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier l’exemple Markdown" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code"># Comparer deux sources

## Paramètres

- Mode: Hybride
- Système scolaire: France
- Niveau: 4e
- Taille du groupe: 24
- Concepteur(s): Alex Martin
- Enseignant(s): Alex Martin
- Durée prévue: 0 j 0 h 30 min
- Durée conçue: 0 j 0 h 30 min
- 1 jour = 7 heures

### Description
Deux articles présentent le même événement.

### Commande institutionnelle
Éducation aux médias et à l’information.

### Matériel enseignant
Deux articles et un vidéoprojecteur.

### Objectifs
Apprendre à vérifier une information.

### Acquis d'apprentissage
- Comparer&nbsp;: relever deux différences entre les articles.

## Séances

## 1. Vérifier les sources
&gt; Objectifs:
&gt; Distinguer les faits des opinions.
&gt; Choix pédagogiques:
&gt; Confronter les lectures en binômes.
&gt; Notes:
&gt; Prévoir cinq minutes de mise en commun.

### 1.1 Investiguer
- Titre: Quel article est le plus fiable ?
- Durée: 30 min
- Groupe: Sous-groupes
- Enseignement: Enseignement guidé
- Rythme: Synchrone
- Modalité: En classe
- Évaluation: Formative
- AIAS: AIAS 1
- Description: Les binômes comparent les deux articles.
- Consignes pour les élèves: Relevez deux différences et justifiez votre choix.
- Compétences: Pensée critique</pre>
                </div>
                <h3 id="markdown-numerotation">Règles de numérotation</h3>
                <p>Chaque moment doit commencer par un titre de niveau 2 numéroté, et chaque activité par un titre de niveau 3 :</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la règle de numérotation" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">## 1. Titre du moment
### 1.1 Type d'activité</pre>
                </div>
                <h3 id="markdown-valeurs">Valeurs reconnues</h3>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Champ</th><th>Valeurs conseillées</th></tr></thead>
                        <tbody>
                            <tr><td>Type</td><td><code>Non défini</code>, <code>Lire / Regarder / Écouter</code>, <code>Investiguer</code>, <code>Pratiquer</code>, <code>Produire</code>, <code>Discuter</code>, <code>Collaborer</code></td></tr>
                            <tr><td>Groupe</td><td><code>Groupe entier</code>, <code>Sous-groupes</code>, <code>Individuel</code></td></tr>
                            <tr><td>Enseignement</td><td><code>À définir</code>, <code>Enseignement dirigé</code>, <code>Enseignement guidé</code>, <code>Enseignement accompagné</code>, <code>Enseignement en autonomie</code></td></tr>
                            <tr><td>Rythme</td><td><code>Synchrone</code>, <code>Asynchrone</code></td></tr>
                            <tr><td>Modalité</td><td><code>En classe</code>, <code>Sur site</code>, <code>En ligne</code>, <code>Hybride</code>, <code>Autre</code></td></tr>
                            <tr><td>Évaluation</td><td><code>Aucune évaluation</code>, <code>Diagnostique</code>, <code>Formative</code>, <code>Sommative</code>, <code>Certificative</code></td></tr>
                            <tr><td>AIAS</td><td><code>À définir</code>, <code>Non pertinent</code>, <code>AIAS 1</code> à <code>AIAS 5</code></td></tr>
                        </tbody>
                    </table>
                </div>
                <h3 id="markdown-modifications">Ce que vous pouvez modifier</h3>
                <p>Vous pouvez modifier le titre, les paramètres, la description, la commande institutionnelle, les objectifs, les acquis d’apprentissage, les titres et contenus des moments, ainsi que les activités et tous leurs champs.</p>
                <h3 id="markdown-libelles">Libellés à conserver</h3>
                <p>Évitez de changer les libellés fixes <code>## Paramètres</code>, <code>### Matériel enseignant</code>, <code>## Séances</code>, <code>- Système scolaire:</code>, <code>- Niveau:</code>, <code>- Titre:</code>, <code>- Durée:</code>, <code>- Groupe:</code>, <code>- Enseignement:</code>, <code>- Rythme:</code>, <code>- Modalité:</code>, <code>- Évaluation:</code>, <code>- AIAS:</code>, <code>- Description:</code> et <code>- Consignes pour les élèves:</code>. S’ils changent trop, certaines informations risquent de ne plus être reconnues.</p>
                <h3 id="markdown-import">Procédure d’import</h3>
                <ol>
                    <li>Ouvrez Scénarisation.</li>
                    <li>Cliquez sur <strong>Importer</strong>.</li>
                    <li>Choisissez <strong>Markdown</strong>, puis un fichier <code>.md</code> ou <code>.markdown</code>.</li>
                    <li>Vérifiez les paramètres, les moments, les activités et les durées dans l’interface.</li>
                </ol>
                <p>Si l’import échoue, exportez un scénario simple en Markdown depuis l’application et comparez sa structure avec votre fichier.</p>
            </article>

            <article class="help-section" id="cli">
                <h2>Créer avec l’IA</h2>
                <p>Le site ne contient pas d’assistant IA. Pour créer un scénario avec l’IA, utilisez l’app pour Mac ou iPad, ou bien un agent comme Claude Code ou Codex avec un prompt, la skill ou le CLI.</p>

                <h3 id="ia-app">Dans l’app pour Mac ou iPad</h3>
                <p>Les apps <a href="app.php">Scénarisation pour Mac et pour iPad</a> (bêta publique) intègrent un assistant IA. Il n’y a rien à installer ni à recopier : vous dialoguez avec le service d’IA de votre choix, et aucune modification n’est faite sans votre accord.</p>
                <ul>
                    <li><strong>Créer avec l’IA</strong>, depuis l’accueil de l’app&nbsp;: un court dialogue de cadrage (sujet, public, durée, objectifs, contraintes, référentiels), puis un scénario complet à examiner avant de l’ouvrir dans le concepteur. Pour une séquence de plusieurs séances, l’assistant établit d’abord un plan puis rédige les séances en parallèle.</li>
                    <li><strong>Assistant IA</strong>, dans le concepteur&nbsp;: demandez une adaptation, une évaluation formative ou l’explication d’un choix pédagogique. L’aperçu d’une proposition liste ce qui change (moments et activités ajoutés, supprimés ou modifiés, et champs concernés), le surligne et masque par défaut ce qui reste identique avant toute application, toujours annulable.</li>
                    <li><strong>Aide IA</strong>, dans l’éditeur agrandi d’un champ&nbsp;: générez, reformulez, raccourcissez ou précisez une consigne, une description ou un objectif.</li>
                </ul>
                <p>Dans les réglages de l’assistant, <strong>Mon contexte d’enseignement</strong> indique une fois pour toutes votre matière, vos niveaux et votre système scolaire.</p>

                <h4>Choisir le service d’IA</h4>
                <p>Le menu <strong>Service</strong> des réglages de l’assistant propose trois façons de se connecter. Les services disponibles diffèrent entre le Mac et l’iPad.</p>
                <div class="help-table-wrap">
                    <table class="help-table">
                        <thead><tr><th>Connexion</th><th>Sur Mac</th><th>Sur iPad</th></tr></thead>
                        <tbody>
                            <tr><td>Avec votre compte (abonnement, sans clé API)</td><td>ChatGPT, Claude, Gemini, Grok</td><td>ChatGPT</td></tr>
                            <tr><td>Sur l’appareil (modèle local)</td><td>Ollama, LM Studio</td><td>Non disponible</td></tr>
                            <tr><td>Avec une clé API (facturée à l’usage)</td><td>OpenAI, Mistral, Claude, Gemini, autre service compatible</td><td>OpenAI, Mistral, Claude, Gemini, autre service compatible</td></tr>
                        </tbody>
                    </table>
                </div>
                <ul>
                    <li><strong>Avec votre compte</strong> : pour ChatGPT, l’app vous connecte directement à votre abonnement. Sur Mac, Claude, Gemini et Grok passent par l’outil officiel de chaque service (Claude Code, Antigravity CLI ou Grok Build), à installer grâce au lien des réglages. Ces outils ne fonctionnent pas sur iPad.</li>
                    <li><strong>Sur l’appareil</strong> : avec Ollama ou LM Studio, le modèle tourne sur votre Mac et le scénario ne le quitte pas. Les réponses sont plus lentes qu’avec un service en ligne.</li>
                    <li><strong>Avec une clé API</strong> : créez une clé sur le site du fournisseur, collez-la dans les réglages, puis cliquez sur Connecter. C’est la façon d’utiliser Claude ou Gemini sur iPad.</li>
                </ul>
                <div class="help-callout">
                    <i class="fa-solid fa-circle-info" aria-hidden="true"></i>
                    <p><strong>Abonnement et clé API sont facturés séparément.</strong> Un abonnement ChatGPT Plus ou Claude Pro ne donne pas de crédits API, et une clé API est facturée à l’usage par le fournisseur. Google propose pour Gemini une offre gratuite aux quotas limités. Chaque demande transmet le scénario et la conversation au service choisi, dont les conditions s’appliquent, sauf avec un modèle local.</p>
                </div>
                <p><strong>Effort de réflexion</strong>&nbsp;: avec un service connecté par votre compte (ChatGPT, Claude, Gemini ou Grok), le menu du modèle en haut de l’assistant et les réglages proposent trois niveaux&nbsp;: <strong>Réduit</strong> (par défaut, le plus rapide), <strong>Moyen</strong> ou <strong>Élevé</strong>. Un effort plus élevé peut aider pour une demande complexe, mais allonge l’attente et consomme davantage votre quota.</p>
                <p>Changer de service ne déconnecte pas les autres&nbsp;: chaque service garde sa connexion, sa clé et son modèle, et le menu de l’assistant permet de revenir à un service déjà configuré.</p>

                <h3 id="ia-guide">Utiliser un prompt</h3>
                <h4>L’IA crée et publie</h4>
                <p>Pour un usage ponctuel, copiez le prompt ci-dessous, répondez aux questions et validez les propositions de l’IA. Celle-ci sélectionne un CLI compatible et utilise une copie locale si son environnement est isolé.</p>
                <p>Ne donnez aucun jeton pendant la création. Une fois le scénario validé, demandez explicitement sa publication : l’IA lance alors <code>scenarisation login</code> et vous demande le jeton créé dans votre profil. Donnez-le uniquement à ce moment-là.</p>

                <h4>Prompt à donner à Claude Code ou Codex</h4>
                <div class="help-prompt-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier le prompt" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <textarea class="help-prompt" data-help-prompt="ai" readonly><?= h($aiPrompt) ?></textarea>
                </div>

                <h3 id="skill-claude">Utiliser la skill</h3>
                <p>Pour un usage régulier dans Claude Code ou Codex, la skill charge automatiquement le parcours de conception et les catalogues du CLI, sans que vous ayez à recopier le prompt.</p>

                <h4>Installer ou actualiser</h4>
                <p>Cette commande installe ou actualise la skill pour Claude Code et Codex ainsi que le CLI, puis vérifie leur compatibilité. La skill est disponible dans tous vos projets.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">curl -fsSL https://raw.githubusercontent.com/YannHY/scenarisation/main/install-skill.sh | sh</pre>
                </div>
                <p>Pour réserver la skill à un seul projet, lancez plutôt cette commande depuis la racine du projet. Les mises à jour lancées ensuite depuis ce même dossier actualisent cette installation.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">curl -fsSL https://raw.githubusercontent.com/YannHY/scenarisation/main/install-skill.sh | sh -s -- --project</pre>
                </div>
                <p>Relancez l’outil si nécessaire. Dans Claude Code, utilisez <code>/scenarisation</code>. Dans Codex, utilisez <code>$scenarisation</code>.</p>

                <h3 id="cli-detaille">Utiliser le CLI</h3>
                <p>Le CLI permet de créer, valider et publier un scénario directement depuis votre terminal.</p>

                <figure class="help-terminal" aria-labelledby="help-terminal-caption">
                    <div class="help-terminal-bar" aria-hidden="true">
                        <span class="help-terminal-controls">
                            <span class="help-terminal-control help-terminal-control-close"></span>
                            <span class="help-terminal-control help-terminal-control-minimize"></span>
                            <span class="help-terminal-control help-terminal-control-expand"></span>
                        </span>
                        <span class="help-terminal-title"><i class="fa-solid fa-folder" aria-hidden="true"></i> scenarisation — zsh — 141×43</span>
                    </div>
                    <div class="help-terminal-screen" lang="fr">
                        <div class="help-terminal-command"><span class="help-terminal-prompt">%</span> ./bin/scenarisation --help</div>
                        <div class="help-terminal-pixel-logo" aria-label="Scénarisation">
                            <pre class="terminal-cyan" aria-hidden="true">████
█
████
   █
████</pre>
                            <pre class="terminal-pink" aria-hidden="true">████
█
█
█
████</pre>
                            <pre class="terminal-purple" aria-hidden="true">████
█
███
█
████</pre>
                            <pre class="terminal-green" aria-hidden="true">█  █
██ █
█ ██
█  █
█  █</pre>
                            <pre class="terminal-blue" aria-hidden="true"> ██
█  █
████
█  █
█  █</pre>
                            <pre class="terminal-yellow" aria-hidden="true">███
█  █
███
█ █
█  █</pre>
                            <pre class="terminal-cyan" aria-hidden="true">████
 ██
 ██
 ██
████</pre>
                            <pre class="terminal-pink" aria-hidden="true">████
█
████
   █
████</pre>
                            <pre class="terminal-purple" aria-hidden="true"> ██
█  █
████
█  █
█  █</pre>
                            <pre class="terminal-green" aria-hidden="true">████
 ██
 ██
 ██
 ██</pre>
                            <pre class="terminal-blue" aria-hidden="true">████
 ██
 ██
 ██
████</pre>
                            <pre class="terminal-yellow" aria-hidden="true"> ██
█  █
█  █
█  █
 ██ </pre>
                            <pre class="terminal-cyan" aria-hidden="true">█  █
██ █
█ ██
█  █
█  █</pre>
                        </div>
                        <div class="help-terminal-meta">
                            <span><i class="terminal-cyan" aria-hidden="true"></i>CLI : Scénarisation <?= h(APP_VERSION) ?></span>
                            <span><i class="terminal-pink" aria-hidden="true"></i>Développement : Yann Houry</span>
                            <span><i class="terminal-purple" aria-hidden="true"></i>Travail d’origine : François Jourde</span>
                            <span><i class="terminal-green" aria-hidden="true"></i>Inspiration : UCL Learning Designer</span>
                            <span><i class="terminal-blue" aria-hidden="true"></i>Licence : CC BY-SA 4.0</span>
                            <span><i class="terminal-yellow" aria-hidden="true"></i>Web : scenarisation.eu</span>
                        </div>
                        <pre class="help-terminal-output"><span class="terminal-purple">utilisation :</span> <span class="terminal-pink">scenarisation [--help] [--version] COMMANDE [OPTIONS]</span>

Créer, valider et publier des scénarios pédagogiques depuis le terminal.

<span class="terminal-purple">options:</span>
  <span class="terminal-cyan">-h, --help</span>                         Afficher cette aide et quitter
  <span class="terminal-cyan">--version</span>                          Afficher la version et quitter
  <span class="terminal-cyan">--lang <span class="terminal-yellow">{fr,en}</span></span>                     Langue de l’aide

<span class="terminal-purple">commandes:</span>
  <span class="terminal-green">COMMANDE</span>
    nouveau / init                   Créer un nouveau fichier de scénario
    ajouter-moment / add-moment      Ajouter un moment d’apprentissage
    ajouter-activité / add-activity  Ajouter une activité à un moment
    acquis / outcome                 Ajouter un acquis selon Bloom
    codex-prompt / prompt            Afficher un prompt destiné à Codex
    codex / handoff                  Confier le scénario à Codex
    vérifier / validate              Vérifier un fichier de scénario
    lister / list                    Lister les valeurs acceptées
    connexion / login                Enregistrer un jeton de publication
    publier / publish                Publier un scénario en ligne
    état / status                    Afficher la version et l’état de la publication
    mise-a-jour / upgrade            Installer la dernière version du CLI

Utilisez « scenarisation COMMANDE --help » pour afficher les options d’une commande.
<span class="help-terminal-shell">scenarisation ~ %</span> <span class="help-terminal-cursor" aria-hidden="true"></span></pre>
                    </div>
                    <figcaption id="help-terminal-caption">Aperçu de l’aide du CLI Scénarisation dans une fenêtre de terminal.</figcaption>
                </figure>

                <h4>Par où commencer</h4>
                <p>Le CLI nécessite Python 3. Vérifiez d’abord que Python est disponible dans votre terminal.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">python3 --version</pre>
                </div>

                <h4>Installer ou actualiser</h4>
                <p>Utilisez cet installateur si vous souhaitez travailler vous-même avec la commande <code>scenarisation</code>. Il installe la dernière version ou remplace la version existante.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">curl -fsSL https://raw.githubusercontent.com/YannHY/scenarisation/main/install.sh | sh</pre>
                </div>
                <p>Vérifiez ensuite l’installation et affichez la liste des systèmes scolaires disponibles.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">scenarisation --help
scenarisation status
scenarisation list school-systems</pre>
                </div>
                <p>Si le terminal ne reconnaît pas la commande après l’installation, fermez-le puis ouvrez-en un nouveau, ou rechargez la liste des commandes.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">rehash
scenarisation list school-systems</pre>
                </div>
                <p>Depuis un dépôt Scénarisation cloné, placez-vous d’abord dans son dossier en adaptant le chemin ci-dessous, puis utilisez directement le CLI inclus, sans installation globale.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">cd ~/chemin/vers/scenarisation
./bin/scenarisation list school-systems</pre>
                </div>

                <h4>Créer un scénario</h4>
                <div class="help-details-grid">
                    <div>
                        <strong>1. Initialiser le fichier</strong>
                        <p><code>init</code> crée le fichier JSON de départ avec le titre, la langue, la durée, la modalité, le système ou la classification, le niveau, les référentiels de compétences et le matériel enseignant. Consultez d’abord les catalogues du CLI&nbsp;: ils fournissent les identifiants et les libellés exacts.</p>
                        <div class="help-code-wrap">
                            <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                            <pre class="help-code">scenarisation list school-systems
scenarisation list school-levels --system france
scenarisation list competency-frameworks
scenarisation list competencies --framework pix-ia --search générative --details
scenarisation init design.json --title "Atelier IA" --lang fr --duration 120 --mode hybride --school-system france --school-level quatrieme --competency-framework pix-ia --group-size 24 --teacher-materials "Vidéoprojecteur et tablettes"</pre>
                        </div>
                    </div>
                    <div>
                        <strong>2. Ajouter des moments</strong>
                        <p>Un moment correspond à une grande phase de la séance ou de la séquence.</p>
                        <div class="help-code-wrap">
                            <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                            <pre class="help-code">scenarisation add-moment design.json --title "Explorer" --objectives "Identifier les usages possibles"</pre>
                        </div>
                    </div>
                    <div>
                        <strong>3. Ajouter des activités</strong>
                        <p>Une activité précise son titre, son type d’apprentissage, ses paramètres, sa description pédagogique et les consignes directement adressées aux élèves.</p>
                        <div class="help-code-wrap">
                            <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                            <pre class="help-code">scenarisation add-activity design.json --title "Comparer des usages de l’IA" --type investigate --duration 30 --group subgroups --teaching guided --pacing sync --mode onsite --evaluation formative --aias 3 --competencies 2.2,2.3 --description "Comparer trois exemples d'usages de l'IA." --instructions "Relevez deux points communs et une différence."</pre>
                        </div>
                    </div>
                    <div>
                        <strong>4. Ajouter des acquis Bloom</strong>
                        <p><code>outcome</code> ajoute un acquis d’apprentissage relié à la taxonomie de Bloom.</p>
                        <div class="help-code-wrap">
                            <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                            <pre class="help-code">scenarisation outcome design.json --bloom analyser --verb "Comparer" --text "Comparer des réponses générées par IA selon leur fiabilité."</pre>
                        </div>
                        <p>Ajoutez les acquis avant les activités qui les visent&nbsp;: l’option <code>--outcomes 1,3</code> relie alors une activité aux acquis par leur numéro d’ajout.</p>
                    </div>
                    <div>
                        <strong>5. Valider et préparer le relais</strong>
                        <p><code>validate</code> vérifie le fichier. <code>prompt</code> produit un prompt de relais utile pour demander à Claude Code ou Codex de continuer le travail.</p>
                        <div class="help-code-wrap">
                            <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                            <pre class="help-code">scenarisation validate design.json --strict-pedagogy
scenarisation prompt design.json</pre>
                        </div>
                    </div>
                </div>

                <h4 id="cli-latex">Utiliser LaTeX avec le CLI</h4>
                <p>Le CLI conserve le code LaTeX placé dans les descriptions, les consignes et les notes. Dans un terminal, entourez ces textes d’apostrophes afin que le shell n’interprète ni les signes <code>$</code> ni les barres obliques inverses. La commande <code>validate</code> vérifie la structure du scénario, mais pas la syntaxe de chaque formule.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">scenarisation add-activity design.json \
  --type practice --duration 20 --group individual \
  --teaching guided --pacing sync --mode onsite \
  --evaluation formative --aias 1 \
  --description 'Résoudre $x^2 + y^2 = 1$.' \
  --instructions 'Calculer $$\frac{a}{b}$$.'</pre>
                </div>

                <h4>Publier</h4>
                <p>Vous n’avez pas besoin de jeton pour créer, modifier ou valider un scénario. Le jeton est demandé uniquement lors de la connexion du CLI, avant la première publication.</p>
                <p>Une fois le scénario validé, créez un jeton dans votre profil, section <strong>Publication depuis le CLI</strong>. Lancez ensuite <code>scenarisation login</code> : lorsque le terminal affiche <code>CLI token:</code>, collez le jeton et appuyez sur Entrée. Lancez enfin la publication.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">scenarisation login
scenarisation publish design.json</pre>
                </div>
                <p>Pour mettre à jour une publication existante, gardez l’identifiant renvoyé lors de la première publication.</p>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">scenarisation publish design.json --design-id 123</pre>
                </div>
                <div class="help-callout warning">
                    <i class="fa-solid fa-key" aria-hidden="true"></i>
                    <p>Le jeton CLI est personnel. Après <code>scenarisation login</code>, il est enregistré sur votre ordinateur et n’est normalement pas redemandé pour les publications suivantes. Ne le transmettez à l’IA que si vous voulez explicitement qu’elle publie à votre place.</p>
                </div>

                <h4>Commandes utiles</h4>
                <div class="help-code-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier la commande" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <pre class="help-code">scenarisation --help
scenarisation list types
scenarisation list bloom
scenarisation list competency-frameworks
scenarisation list competencies --framework crcn --search sources --details
scenarisation list school-systems
scenarisation list school-levels --system france
scenarisation status
scenarisation upgrade</pre>
                </div>
            </article>
            <article class="help-section" id="enrichir-design-ia">
                <h2>Interroger et enrichir son scénario avec l’IA</h2>
                <p>Utilisez l’IA pour questionner un scénario, prioriser des améliorations et produire les ressources nécessaires.</p>
                <h3 id="analyser-design-ia">Analyser son scénario</h3>
                <p>Une IA peut vous aider à questionner votre séquence, repérer ses points forts et envisager des améliorations directement applicables en classe. Son analyse nourrit votre réflexion : vous restez maître des choix pédagogiques et de leur adaptation à vos élèves.</p>

                <div class="help-grid three">
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-file-export" aria-hidden="true"></i></span>1. Préparer le scénario</strong>
                        <span>Exportez votre scénario au format JSON depuis Scénarisation, ou préparez une description précise de votre séquence.</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-robot" aria-hidden="true"></i></span>2. Configurer l’IA</strong>
                        <span>Créez un Gem dans Gemini ou un projet dans ChatGPT ou Claude, puis copiez le prompt ci-dessous dans ses instructions.</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-comments" aria-hidden="true"></i></span>3. Engager le dialogue</strong>
                        <span>Joignez l’export ou collez votre description. Répondez aux questions réflexives, puis retenez et adaptez les pistes pertinentes.</span>
                    </div>
                </div>

                <h4>Prompt d’analyse du scénario</h4>
                <p>Copiez ce prompt dans les instructions de votre Gem ou de votre projet. Vous pourrez ensuite lui soumettre autant de scénarios que vous le souhaitez.</p>
                <div class="help-prompt-wrap">
                    <button class="help-copy-btn" type="button" aria-label="Copier le prompt d’analyse du scénario" title="Copier"><i class="fa-regular fa-copy" aria-hidden="true"></i></button>
                    <textarea class="help-prompt" data-help-prompt="review" readonly><?= h($designReviewPrompt) ?></textarea>
                </div>

                <div class="help-callout">
                    <i class="fa-solid fa-lightbulb" aria-hidden="true"></i>
                    <p><strong>Pour aller plus loin :</strong> demandez à l’IA de prioriser trois améliorations réalistes pour votre prochaine séance, puis de vous aider à reformuler concrètement les activités concernées.</p>
                </div>

                <h3 id="prompts-prets-emploi">Utiliser des prompts prêts à l’emploi</h3>
                <div class="help-callout">
                    <i class="fa-solid fa-wand-magic-sparkles" aria-hidden="true"></i>
                    <p><strong>La bibliothèque de prompts pédagogiques est disponible.</strong> Vous pouvez y choisir des prompts prêts à copier pour interroger, enrichir ou compléter votre scénario&nbsp;: conception universelle de l’apprentissage, différenciation pédagogique, modèle SAMR, charge de travail et planification, fiche élève d’activité et scénario multilingue.<br><br><a href="prompts.php">Découvrir la page des prompts</a>.</p>
                </div>

                <h3 id="creer-contenus-ia">Créer les contenus nécessaires au scénario</h3>
                <p>Le scénario décrit les activités à mener ; l’IA peut ensuite vous aider à fabriquer les ressources dont vous avez besoin pour les mettre en œuvre : consignes, fiches élèves, textes adaptés, études de cas, exercices, quiz, corrigés, grilles d’évaluation, supports de présentation ou variantes différenciées.</p>

                <div class="help-grid three">
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-crosshairs" aria-hidden="true"></i></span>1. Cibler une activité</strong>
                        <span>Partagez le scénario complet ou l’activité concernée afin que l’IA comprenne le public, les acquis visés, la durée et le contexte.</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-file-circle-plus" aria-hidden="true"></i></span>2. Définir le livrable</strong>
                        <span>Précisez le contenu attendu, son format, son niveau de détail et ses contraintes. L’IA peut aussi vous aider à choisir le support pertinent.</span>
                    </div>
                    <div class="help-card">
                        <strong><span class="help-card-icon"><i class="fa-solid fa-pen-to-square" aria-hidden="true"></i></span>3. Relire et adapter</strong>
                        <span>Vérifiez les informations, les sources, le niveau de difficulté et l’accessibilité, puis ajustez la proposition à votre classe.</span>
                    </div>
                </div>

                <div class="help-callout warning">
                    <i class="fa-solid fa-shield-halved" aria-hidden="true"></i>
                    <p><strong>Avant d’utiliser un contenu en classe :</strong> relisez-le, contrôlez les faits et les sources, vérifiez les droits d’usage et ne transmettez aucune donnée personnelle ou sensible concernant vos élèves.</p>
                </div>
            </article>
        </div>
    </div>
</main>
<?php render_site_footer(); ?>
<script>
window.helpPromptTranslations = <?= json_encode([
    'en' => [
        'ai' => $aiPromptEn,
        'review' => $designReviewPromptEn,
    ],
], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT) ?>;
</script>
<script src="js/help-i18n.js?v=<?= hash_file('sha256', __DIR__ . '/js/help-i18n.js') ?>"></script>
<script>
var initialHelpLanguage = 'fr';
try {
    initialHelpLanguage = localStorage.getItem('learningDesignerLang') || 'fr';
} catch (error) {
    initialHelpLanguage = 'fr';
}
if (window.HelpPageI18n) {
    window.HelpPageI18n.apply(initialHelpLanguage, window.helpPromptTranslations);
}

document.addEventListener('DOMContentLoaded', function () {
    var isEnglish = initialHelpLanguage === 'en';
    var sections = Array.from(document.querySelectorAll('.help-section[id]'));
    var toc = document.getElementById('help-toc');
    var sidebar = document.getElementById('help-sidebar');
    var toggle = document.getElementById('help-menu-toggle');
    var progressBar = document.getElementById('help-progress-bar');

    function closeMobileSidebar() {
        if (!window.matchMedia('(max-width: 1000px)').matches) return;
        sidebar.classList.remove('is-open');
        toggle.setAttribute('aria-expanded', 'false');
    }

    function navigateTo(target) {
        closeMobileSidebar();
        expandSectionForTarget(target);
        if (window.history && window.history.pushState) {
            window.history.pushState(null, '', '#' + target.id);
        }
        window.requestAnimationFrame(function () {
            target.scrollIntoView({ behavior: 'smooth', block: 'start' });
        });
    }

    function setSubmenuExpanded(group, expanded) {
        var button = group.querySelector('.help-toc-toggle');
        var submenu = group.querySelector('.help-toc-submenu');
        if (!button || !submenu) return;
        button.setAttribute('aria-expanded', expanded ? 'true' : 'false');
        submenu.hidden = !expanded;
    }

    sections.forEach(function (section, index) {
        var sectionNumber = String(index + 1).padStart(2, '0');
        var sectionHeading = section.querySelector(':scope > h2');
        var sectionTitle = sectionHeading ? sectionHeading.textContent.trim() : '';
        if (sectionHeading) {
            var headingIndex = document.createElement('span');
            headingIndex.className = 'help-heading-index';
            headingIndex.setAttribute('aria-hidden', 'true');
            headingIndex.textContent = sectionNumber + '.';
            sectionHeading.prepend(headingIndex);
        }

        var allSubsections = Array.from(section.querySelectorAll(':scope > h3'));
        allSubsections.forEach(function (subsection, subsectionIndex) {
            var subheadingIndex = document.createElement('span');
            subheadingIndex.className = 'help-subheading-index';
            subheadingIndex.setAttribute('aria-hidden', 'true');
            subheadingIndex.textContent = sectionNumber + '.' + (subsectionIndex + 1) + ' ';
            subsection.prepend(subheadingIndex);
        });

        var group = document.createElement('div');
        group.className = 'help-toc-group';
        group.dataset.sectionId = section.id;

        var link = document.createElement('a');
        link.className = 'help-toc-link';
        link.href = '#' + section.id;
        link.dataset.sectionId = section.id;
        link.innerHTML = '<span class="help-toc-index">' + sectionNumber + '</span><span>' + sectionTitle + '</span>';
        link.addEventListener('click', function (event) {
            event.preventDefault();
            navigateTo(section);
        });

        var subsections = allSubsections.filter(function (subsection) {
            return subsection.id;
        });
        if (subsections.length > 1) {
            var row = document.createElement('div');
            row.className = 'help-toc-row';
            row.appendChild(link);

            var submenuId = 'help-toc-submenu-' + section.id;
            var submenuToggle = document.createElement('button');
            submenuToggle.className = 'help-toc-toggle';
            submenuToggle.type = 'button';
            submenuToggle.setAttribute('aria-expanded', 'false');
            submenuToggle.setAttribute('aria-controls', submenuId);
            submenuToggle.setAttribute('aria-label', (isEnglish ? 'Show subsections for ' : 'Afficher les sous-sections de ') + sectionTitle);
            submenuToggle.innerHTML = '<i class="fa-solid fa-chevron-down" aria-hidden="true"></i>';
            submenuToggle.addEventListener('click', function () {
                setSubmenuExpanded(group, submenuToggle.getAttribute('aria-expanded') !== 'true');
            });
            row.appendChild(submenuToggle);
            group.appendChild(row);

            var submenu = document.createElement('div');
            submenu.className = 'help-toc-submenu';
            submenu.id = submenuId;
            submenu.hidden = true;
            subsections.forEach(function (subsection) {
                var sublink = document.createElement('a');
                sublink.className = 'help-toc-sublink';
                sublink.href = '#' + subsection.id;
                sublink.dataset.sectionId = section.id;
                sublink.dataset.subsectionId = subsection.id;
                sublink.textContent = subsection.textContent.trim();
                sublink.addEventListener('click', function (event) {
                    event.preventDefault();
                    navigateTo(subsection);
                });
                submenu.appendChild(sublink);
            });
            group.appendChild(submenu);
        } else {
            group.appendChild(link);
        }
        toc.appendChild(group);

        var sectionIntro = sectionHeading ? sectionHeading.nextElementSibling : null;
        var sectionBodyStart = sectionHeading;
        if (sectionIntro && sectionIntro.tagName === 'P') {
            sectionBodyStart = sectionIntro;
        }

        if (sectionBodyStart) {
            var sectionBody = document.createElement('div');
            sectionBody.className = 'help-section-body';
            sectionBody.id = section.id + '-content';

            var nextNode = sectionBodyStart.nextSibling;
            while (nextNode) {
                var followingNode = nextNode.nextSibling;
                sectionBody.appendChild(nextNode);
                nextNode = followingNode;
            }

            var chapterToggle = document.createElement('button');
            chapterToggle.className = 'help-section-toggle';
            chapterToggle.type = 'button';
            chapterToggle.setAttribute('aria-expanded', 'false');
            chapterToggle.setAttribute('aria-controls', sectionBody.id);
            chapterToggle.setAttribute(
                'aria-label',
                (isEnglish ? 'Open chapter: ' : 'Ouvrir le chapitre : ') + sectionTitle
            );
            chapterToggle.innerHTML =
                '<span class="sr-only">' + (isEnglish ? 'View chapter' : 'Voir le chapitre') + '</span>' +
                '<i class="fa-solid fa-chevron-down" aria-hidden="true"></i>';
            chapterToggle.addEventListener('click', function () {
                setSectionExpanded(section, chapterToggle.getAttribute('aria-expanded') !== 'true');
            });

            // Le titre du chapitre ouvre ou referme aussi le chapitre, comme le bouton.
            if (sectionHeading) {
                sectionHeading.addEventListener('click', function () {
                    chapterToggle.click();
                });
            }

            sectionBody.hidden = true;
            section.appendChild(chapterToggle);
            section.appendChild(sectionBody);
        }
    });

    function setSectionExpanded(section, expanded) {
        if (!section) return;
        var button = section.querySelector(':scope > .help-section-toggle');
        var body = section.querySelector(':scope > .help-section-body');
        if (!button || !body) return;

        button.setAttribute('aria-expanded', expanded ? 'true' : 'false');
        button.setAttribute(
            'aria-label',
            (expanded
                ? (isEnglish ? 'Close chapter: ' : 'Réduire le chapitre : ')
                : (isEnglish ? 'Open chapter: ' : 'Ouvrir le chapitre : ')) +
            (section.querySelector(':scope > h2')?.textContent.replace(/^\d+\.\s*/, '').trim() || '')
        );
        button.querySelector('span').textContent = expanded
            ? (isEnglish ? 'Hide chapter' : 'Masquer le chapitre')
            : (isEnglish ? 'View chapter' : 'Voir le chapitre');
        body.hidden = !expanded;
        section.classList.toggle('is-expanded', expanded);
    }

    function expandSectionForTarget(target) {
        if (!target) return;
        var section = target.classList.contains('help-section')
            ? target
            : target.closest('.help-section');
        setSectionExpanded(section, true);
    }

    var tocLinks = Array.from(toc.querySelectorAll('.help-toc-link'));
    var tocSublinks = Array.from(toc.querySelectorAll('.help-toc-sublink'));
    function setActiveSection(id, subsectionId) {
        tocLinks.forEach(function (link) {
            var active = link.dataset.sectionId === id;
            link.classList.toggle('is-active', active);
            if (active && !subsectionId) link.setAttribute('aria-current', 'location');
            else link.removeAttribute('aria-current');
        });
        tocSublinks.forEach(function (link) {
            var active = link.dataset.subsectionId === subsectionId;
            link.classList.toggle('is-active', active);
            if (active) link.setAttribute('aria-current', 'location');
            else link.removeAttribute('aria-current');
        });
        var index = sections.findIndex(function (section) { return section.id === id; });
        if (index >= 0) progressBar.style.width = (((index + 1) / sections.length) * 100) + '%';
    }

    var scrollUpdatePending = false;
    function updateActiveFromScroll() {
        var current = sections[0];
        sections.forEach(function (section) {
            if (section.getBoundingClientRect().top <= 145) current = section;
        });
        var currentSubsection = null;
        var currentBody = current.querySelector(':scope > .help-section-body');
        if (currentBody && !currentBody.hidden) {
            Array.from(currentBody.querySelectorAll('h3[id]')).forEach(function (subsection) {
                if (subsection.getBoundingClientRect().top <= 145) currentSubsection = subsection;
            });
        }
        setActiveSection(current.id, currentSubsection ? currentSubsection.id : '');
        scrollUpdatePending = false;
    }
    function requestScrollUpdate() {
        if (scrollUpdatePending) return;
        scrollUpdatePending = true;
        window.requestAnimationFrame(updateActiveFromScroll);
    }
    window.addEventListener('scroll', requestScrollUpdate, { passive: true });
    window.addEventListener('resize', requestScrollUpdate);

    function getHashTarget() {
        var targetId = window.location.hash.slice(1);
        if (!targetId) return null;
        try {
            targetId = decodeURIComponent(targetId);
        } catch (error) {
            return null;
        }
        if (targetId === 'bonnes-pratiques') {
            targetId = 'enrichir-design-ia';
            if (window.history && window.history.replaceState) {
                window.history.replaceState(null, '', '#enrichir-design-ia');
            }
        }
        return document.getElementById(targetId);
    }

    function expandSubmenuForHash() {
        var target = getHashTarget();
        if (!target || target.tagName !== 'H3') return;
        var section = target.closest('.help-section');
        var group = section ? toc.querySelector('.help-toc-group[data-section-id="' + section.id + '"]') : null;
        if (group) setSubmenuExpanded(group, true);
    }

    function alignAndActivateHashTarget() {
        var target = getHashTarget();
        if (!target) return;
        target.scrollIntoView({ behavior: 'instant', block: 'start' });

        var section = target.classList.contains('help-section') ? target : target.closest('.help-section');
        if (!section) return;
        setActiveSection(section.id, target.tagName === 'H3' ? target.id : '');
    }

    function syncHashNavigation() {
        expandSectionForTarget(getHashTarget());
        expandSubmenuForHash();
        window.requestAnimationFrame(alignAndActivateHashTarget);
    }

    window.addEventListener('popstate', syncHashNavigation);
    window.addEventListener('hashchange', syncHashNavigation);
    window.addEventListener('load', syncHashNavigation);
    expandSectionForTarget(getHashTarget());
    expandSubmenuForHash();
    updateActiveFromScroll();

    toggle.addEventListener('click', function () {
        var open = sidebar.classList.toggle('is-open');
        toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    });

    async function copyText(text, button) {
        try {
            await navigator.clipboard.writeText(text);
        } catch (error) {
            var temporary = document.createElement('textarea');
            temporary.value = text;
            temporary.setAttribute('readonly', '');
            temporary.style.position = 'fixed';
            temporary.style.top = '-1000px';
            document.body.appendChild(temporary);
            temporary.select();
            document.execCommand('copy');
            temporary.remove();
        }
        var original = button.innerHTML;
        button.innerHTML = '<i class="fa-solid fa-check" aria-hidden="true"></i>';
        button.setAttribute('title', isEnglish ? 'Copied' : 'Copié');
        window.setTimeout(function () {
            button.innerHTML = original;
            button.setAttribute('title', isEnglish ? 'Copy' : 'Copier');
        }, 1300);
    }

    document.querySelectorAll('.help-copy-btn').forEach(function (button) {
        button.addEventListener('click', function () {
            var container = button.parentElement;
            var source = container.querySelector('.help-code, .help-prompt');
            if (!source) return;
            copyText(('value' in source ? source.value : source.textContent).trim(), button);
        });
    });

    var helpLangSelect = document.getElementById('lang-select');
    if (helpLangSelect) {
        helpLangSelect.addEventListener('change', function () {
            window.setTimeout(function () { window.location.reload(); }, 0);
        });
    }

});
</script>
</body>
</html>
