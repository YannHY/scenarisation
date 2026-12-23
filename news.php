<?php
declare(strict_types=1);
require_once __DIR__ . '/lib/bootstrap.php';

app_start_session();
?>
<!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="description" content="Découvrez les dernières améliorations et nouvelles fonctionnalités de Scénarisation.">
    <link rel="icon" href="assets/favicon.svg?v=20260906-scenarisation" type="image/svg+xml" sizes="any">
    <link rel="apple-touch-icon" href="assets/apple-touch-icon.png?v=20261213b">
    <title>Nouveautés | Scénarisation</title>
    <?php render_theme_boot_script(); ?>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.2/css/all.min.css" referrerpolicy="no-referrer">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link rel="stylesheet" href="css/interface.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-ui.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-pages.css?v=20261124-rem">
    <link rel="stylesheet" href="css/nouveautes.css?v=<?= hash_file('sha256', __DIR__ . '/css/nouveautes.css') ?>">
<?php render_refined_styles(); ?>
</head>
<body class="updates-page">
<?php render_site_nav('updates'); ?>
<main class="updates-shell">
    <header class="updates-hero">
        <span class="updates-mark" aria-hidden="true"><img src="assets/favicon.svg?v=20260906-scenarisation" alt="" width="96" height="96"></span>
        <p class="updates-kicker" data-site-i18n-en="Product updates" data-site-i18n-fr="Évolutions du site">Évolutions du site</p>
        <h1 data-site-i18n-en="What’s new" data-site-i18n-fr="Nouveautés">Nouveautés</h1>
        <p class="updates-intro"
           data-site-i18n-en="Follow the new features, improvements and fixes added to Scénarisation."
           data-site-i18n-fr="Suivez les nouvelles fonctionnalités, les améliorations et les corrections apportées à Scénarisation.">Suivez les nouvelles fonctionnalités, les améliorations et les corrections apportées à Scénarisation.</p>
    </header>

    <section class="updates-entry" aria-labelledby="updates-2026-12-17">
        <div class="updates-date">
            <time datetime="2026-12-17" data-site-i18n-en="17 December 2026" data-site-i18n-fr="17 décembre 2026">17 décembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-12-17"
                data-site-i18n-en="Check the alignment and the balance of your scenarios"
                data-site-i18n-fr="Vérifiez l’alignement et l’équilibre de vos scénarios">Vérifiez l’alignement et l’équilibre de vos scénarios</h2>
            <p class="updates-summary"
               data-site-i18n-en="Each activity can now target learning outcomes. The Analysis tab shows which outcomes are developed and assessed, and checks the scenario against thirteen rules."
               data-site-i18n-fr="Chaque activité peut désormais viser des acquis d’apprentissage. L’onglet Analyse montre quels acquis sont travaillés et évalués, et relit le scénario selon treize règles.">Chaque activité peut désormais viser des acquis d’apprentissage. L’onglet Analyse montre quels acquis sont travaillés et évalués, et relit le scénario selon treize règles.</p>
            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-bullseye"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Outcomes targeted by each activity" data-site-i18n-fr="Des acquis visés par chaque activité">Des acquis visés par chaque activité</h3>
                        <p data-site-i18n-en="The target-shaped “Targeted outcomes” button of an activity opens the list of the scenario’s learning outcomes. Those you tick appear below the activity title. Grid view offers the same dialog in an “Outcomes” column."
                           data-site-i18n-fr="Le bouton «&nbsp;Acquis visés&nbsp;» d’une activité, en forme de cible, ouvre la liste des acquis d’apprentissage du scénario. Ceux que vous cochez apparaissent sous le titre de l’activité. La vue Grille propose la même fenêtre dans une colonne «&nbsp;Acquis&nbsp;».">Le bouton «&nbsp;Acquis visés&nbsp;» d’une activité, en forme de cible, ouvre la liste des acquis d’apprentissage du scénario. Ceux que vous cochez apparaissent sous le titre de l’activité. La vue Grille propose la même fenêtre dans une colonne «&nbsp;Acquis&nbsp;».</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-table-list"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Constructive alignment in one table" data-site-i18n-fr="L’alignement pédagogique en un tableau">L’alignement pédagogique en un tableau</h3>
                        <p data-site-i18n-en="In the Analysis tab, a table shows for each outcome the activities that develop it and those that assess it. An outcome that is not developed, not assessed, or assessed without being developed stands out at once."
                           data-site-i18n-fr="Dans l’onglet Analyse, un tableau indique pour chaque acquis les activités qui le font travailler et celles qui l’évaluent. Un acquis non travaillé, non évalué ou évalué sans avoir été travaillé se repère aussitôt.">Dans l’onglet Analyse, un tableau indique pour chaque acquis les activités qui le font travailler et celles qui l’évaluent. Un acquis non travaillé, non évalué ou évalué sans avoir été travaillé se repère aussitôt.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-list-check"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A scenario check" data-site-i18n-fr="Une vérification du scénario">Une vérification du scénario</h3>
                        <p data-site-i18n-en="The check reports two points to fix (an empty moment, an outcome that no activity targets) and eleven pieces of advice, such as a dominant learning type, prolonged reception, or no production activity. Advice that does not apply can be ignored, and three thresholds adapt to your learners."
                           data-site-i18n-fr="La vérification signale deux points à corriger (moment vide, acquis qu’aucune activité ne vise) et onze conseils, par exemple un type d’apprentissage dominant, une réception prolongée ou l’absence d’activité de production. Un conseil sans objet s’ignore, et trois seuils s’adaptent à votre public.">La vérification signale deux points à corriger (moment vide, acquis qu’aucune activité ne vise) et onze conseils, par exemple un type d’apprentissage dominant, une réception prolongée ou l’absence d’activité de production. Un conseil sans objet s’ignore, et trois seuils s’adaptent à votre public.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-share-nodes"></i></span>
                    <div>
                        <h3 data-site-i18n-en="In exports, the public page and the CLI" data-site-i18n-fr="Dans les exports, la page publique et le CLI">Dans les exports, la page publique et le CLI</h3>
                        <p data-site-i18n-en="Markdown, HTML, Word, and Excel exports include the targeted outcomes, and the spreadsheet restores them on import. The public page of a scenario lists its outcomes and the activities that develop or assess them. The CLI links an activity to outcomes with the --outcomes option."
                           data-site-i18n-fr="Les exports Markdown, HTML, Word et Excel reprennent les acquis visés, et le tableur les rétablit à l’import. La page publique d’un scénario liste ses acquis et les activités qui les travaillent ou les évaluent. Le CLI relie une activité à des acquis avec l’option --outcomes.">Les exports Markdown, HTML, Word et Excel reprennent les acquis visés, et le tableur les rétablit à l’import. La page publique d’un scénario liste ses acquis et les activités qui les travaillent ou les évaluent. Le CLI relie une activité à des acquis avec l’option --outcomes.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-12-15">
        <div class="updates-date">
            <time datetime="2026-12-15" data-site-i18n-en="15 December 2026" data-site-i18n-fr="15 décembre 2026">15 décembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-12-15"
                data-site-i18n-en="Export to Moodle, checklists and HTML tags"
                data-site-i18n-fr="Export vers Moodle, listes à cocher et balises HTML">Export vers Moodle, listes à cocher et balises HTML</h2>
            <p class="updates-summary"
               data-site-i18n-en="On the site and in the Mac app (0.4.21), you can turn a scenario into a Moodle course in a few clicks and use checklists and HTML tags in descriptions, instructions and notes. All three features are coming in the next update to the iPad app."
               data-site-i18n-fr="Sur le site et dans l’app Mac (0.4.21), vous pouvez transformer un scénario en cours Moodle en quelques clics et utiliser des listes à cocher et des balises HTML dans les descriptions, les consignes et les notes. Ces trois nouveautés seront également disponibles dans la prochaine mise à jour de l’app iPad.">Sur le site et dans l’app Mac (0.4.21), vous pouvez transformer un scénario en cours Moodle en quelques clics et utiliser des listes à cocher et des balises HTML dans les descriptions, les consignes et les notes. Ces trois nouveautés seront également disponibles dans la prochaine mise à jour de l’app iPad.</p>
            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-graduation-cap"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Export to Moodle" data-site-i18n-fr="Export vers Moodle">Export vers Moodle</h3>
                        <p><span data-site-i18n-en="The Export window offers two new formats: a Moodle backup (.mbz) and a Common Cartridge package (.imscc), also accepted by other learning platforms. In Moodle, choose Course reuse, then Restore, and upload the file: each moment becomes a section and each activity a page of instructions. The teacher export adds teacher guides with your notes, hidden from students in the .mbz file; the student export only keeps the instructions. See"
                                 data-site-i18n-fr="La fenêtre Exporter propose deux nouveaux formats&nbsp;: une sauvegarde Moodle (.mbz) et un paquet Common Cartridge (.imscc), accepté aussi par d’autres plateformes d’apprentissage. Dans Moodle, choisissez «&nbsp;Réutilisation de cours&nbsp;», puis «&nbsp;Restaurer&nbsp;», et déposez le fichier&nbsp;: chaque moment devient une section et chaque activité une page de consignes. L’export enseignant ajoute des fiches enseignant avec vos notes, masquées aux élèves dans le fichier .mbz&nbsp;; l’export élève ne conserve que les consignes. Voir">La fenêtre Exporter propose deux nouveaux formats&nbsp;: une sauvegarde Moodle (.mbz) et un paquet Common Cartridge (.imscc), accepté aussi par d’autres plateformes d’apprentissage. Dans Moodle, choisissez «&nbsp;Réutilisation de cours&nbsp;», puis «&nbsp;Restaurer&nbsp;», et déposez le fichier&nbsp;: chaque moment devient une section et chaque activité une page de consignes. L’export enseignant ajoute des fiches enseignant avec vos notes, masquées aux élèves dans le fichier .mbz&nbsp;; l’export élève ne conserve que les consignes. Voir</span> <a href="help.php#formats-export" data-site-i18n-en="Export formats" data-site-i18n-fr="Formats d’export">Formats d’export</a>.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-list-check"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Checklists" data-site-i18n-fr="Des listes à cocher">Des listes à cocher</h3>
                        <p data-site-i18n-en="The new “Checklist” button in the formatting bar starts each line with - [ ], and - [x] marks an item as done. Leave the field to check or uncheck items directly in the preview; in the Mac app, click the boxes on the card or in the expanded editor. Checkboxes are read-only on the shared page and in a scenario you cannot edit."
                           data-site-i18n-fr="Le nouveau bouton «&nbsp;Liste à cocher&nbsp;» de la barre de mise en forme commence chaque ligne par - [ ], et - [x] marque un élément comme fait. Quittez le champ pour cocher ou décocher les cases directement dans l’aperçu&nbsp;; dans l’app Mac, cliquez sur les cases de la carte ou de l’éditeur agrandi. Les cases restent en lecture seule sur la page partagée et dans un scénario que vous ne pouvez pas modifier.">Le nouveau bouton «&nbsp;Liste à cocher&nbsp;» de la barre de mise en forme commence chaque ligne par - [ ], et - [x] marque un élément comme fait. Quittez le champ pour cocher ou décocher les cases directement dans l’aperçu&nbsp;; dans l’app Mac, cliquez sur les cases de la carte ou de l’éditeur agrandi. Les cases restent en lecture seule sur la page partagée et dans un scénario que vous ne pouvez pas modifier.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-code"></i></span>
                    <div>
                        <h3 data-site-i18n-en="HTML tags" data-site-i18n-fr="Balises HTML">Balises HTML</h3>
                        <p><span data-site-i18n-en="Type a few HTML tags directly in the text: &lt;sup&gt; and &lt;sub&gt; for superscript and subscript (6th, H₂O), &lt;u&gt; to underline, &lt;mark&gt; to highlight, &lt;s&gt; to strike through, as well as &lt;strong&gt;, &lt;em&gt;, &lt;small&gt;, &lt;code&gt; and &lt;br&gt; for a line break. They are rendered in the preview, on the shared page and in Moodle courses. See"
                                 data-site-i18n-fr="Saisissez quelques balises HTML directement dans le texte&nbsp;: &lt;sup&gt; et &lt;sub&gt; pour l’exposant et l’indice (6ᵉ, H₂O), &lt;u&gt; pour souligner, &lt;mark&gt; pour surligner, &lt;s&gt; pour barrer, ainsi que &lt;strong&gt;, &lt;em&gt;, &lt;small&gt;, &lt;code&gt; et &lt;br&gt; pour un saut de ligne. Elles sont rendues dans l’aperçu, sur la page partagée et dans les cours Moodle. Voir">Saisissez quelques balises HTML directement dans le texte&nbsp;: &lt;sup&gt; et &lt;sub&gt; pour l’exposant et l’indice (6ᵉ, H₂O), &lt;u&gt; pour souligner, &lt;mark&gt; pour surligner, &lt;s&gt; pour barrer, ainsi que &lt;strong&gt;, &lt;em&gt;, &lt;small&gt;, &lt;code&gt; et &lt;br&gt; pour un saut de ligne. Elles sont rendues dans l’aperçu, sur la page partagée et dans les cours Moodle. Voir</span> <a href="help.php#balises-html" data-site-i18n-en="HTML tags" data-site-i18n-fr="Balises HTML">Balises HTML</a>.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-12-09">
        <div class="updates-date">
            <time datetime="2026-12-09" data-site-i18n-en="9 December 2026" data-site-i18n-fr="9 décembre 2026">9 décembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-12-09"
                data-site-i18n-en="Organise your scenarios, give your activities a title"
                data-site-i18n-fr="Classez vos scénarios, donnez un titre à vos activités">Classez vos scénarios, donnez un titre à vos activités</h2>
            <p class="updates-summary"
               data-site-i18n-en="On the site, in the Mac app (0.4.15) and in the iPad app (0.4.6), scenarios can be sorted into folders, tagged and marked as favourites, and each activity can have a title. The apps are also available in English."
               data-site-i18n-fr="Sur le site, dans l’app Mac (0.4.15) et dans l’app iPad (0.4.6), les scénarios se rangent dans des dossiers, reçoivent des étiquettes et se marquent en favoris, et chaque activité peut recevoir un titre. Les apps existent aussi en anglais.">Sur le site, dans l’app Mac (0.4.15) et dans l’app iPad (0.4.6), les scénarios se rangent dans des dossiers, reçoivent des étiquettes et se marquent en favoris, et chaque activité peut recevoir un titre. Les apps existent aussi en anglais.</p>
            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-folder-open"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Folders, tags and favourites" data-site-i18n-fr="Dossiers, étiquettes et favoris">Dossiers, étiquettes et favoris</h3>
                        <p><span data-site-i18n-en="Create coloured folders, add tags to your scenarios and mark your favourites with a star. Search, filters by date, tag or favourite, and sorting help you find a scenario quickly. Your organisation belongs to your account: it is the same on the site, the Mac and the iPad, and does not change the scenarios shared with you for their other members. See"
                                 data-site-i18n-fr="Créez des dossiers en couleur, ajoutez des étiquettes à vos scénarios et marquez vos favoris d’une étoile. La recherche, les filtres par date, étiquette ou favori et le tri permettent de retrouver vite un scénario. Ce classement est propre à votre compte&nbsp;: il est le même sur le site, le Mac et l’iPad, et ne modifie pas les scénarios partagés pour leurs autres membres. Voir">Créez des dossiers en couleur, ajoutez des étiquettes à vos scénarios et marquez vos favoris d’une étoile. La recherche, les filtres par date, étiquette ou favori et le tri permettent de retrouver vite un scénario. Ce classement est propre à votre compte&nbsp;: il est le même sur le site, le Mac et l’iPad, et ne modifie pas les scénarios partagés pour leurs autres membres. Voir</span> <a href="my-designs.php" data-site-i18n-en="My scenarios" data-site-i18n-fr="Mes scénarios">Mes scénarios</a>.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-heading"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A title for each activity" data-site-i18n-fr="Un titre pour chaque activité">Un titre pour chaque activité</h3>
                        <p data-site-i18n-en="Each activity now has a title field, above its description. The title appears in the grid, on the public page of a published scenario and in exports (Markdown, HTML, Word, spreadsheet, student instructions), and is read back on import. Collaborators see it change in real time."
                           data-site-i18n-fr="Chaque activité dispose désormais d’un champ titre, au-dessus de sa description. Le titre apparaît dans la grille, sur la page publique d’un scénario publié et dans les exports (Markdown, HTML, Word, tableur, consignes pour les élèves), et il est relu à l’import. Les collaborateurs le voient changer en temps réel.">Chaque activité dispose désormais d’un champ titre, au-dessus de sa description. Le titre apparaît dans la grille, sur la page publique d’un scénario publié et dans les exports (Markdown, HTML, Word, tableur, consignes pour les élèves), et il est relu à l’import. Les collaborateurs le voient changer en temps réel.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-eye-slash"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A more compact view" data-site-i18n-fr="Une vue plus compacte">Une vue plus compacte</h3>
                        <p data-site-i18n-en="The “Intentions” button becomes “Details”: it hides the objectives and intentions of each moment, as well as the description, instructions and competencies of each activity. Only the titles and pedagogical choices remain, to see a whole unit at a glance."
                           data-site-i18n-fr="Le bouton «&nbsp;Intentions&nbsp;» devient «&nbsp;Détails&nbsp;»&nbsp;: il masque les objectifs et les intentions de chaque moment, ainsi que la description, les consignes et les compétences de chaque activité. Il ne reste que les titres et les choix pédagogiques, pour embrasser une séquence d’un coup d’œil.">Le bouton «&nbsp;Intentions&nbsp;» devient «&nbsp;Détails&nbsp;»&nbsp;: il masque les objectifs et les intentions de chaque moment, ainsi que la description, les consignes et les compétences de chaque activité. Il ne reste que les titres et les choix pédagogiques, pour embrasser une séquence d’un coup d’œil.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-language"></i></span>
                    <div>
                        <h3 data-site-i18n-en="The apps in English" data-site-i18n-fr="Les apps en anglais">Les apps en anglais</h3>
                        <p data-site-i18n-en="When your Mac or iPad is set to English, the apps display their interface and their help in English. Otherwise, they stay in French."
                           data-site-i18n-fr="Lorsque votre Mac ou votre iPad est réglé en anglais, les apps affichent leur interface et leur aide en anglais. Sinon, elles restent en français.">Lorsque votre Mac ou votre iPad est réglé en anglais, les apps affichent leur interface et leur aide en anglais. Sinon, elles restent en français.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-code-compare"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Clearer AI proposals" data-site-i18n-fr="Des propositions de l’IA plus lisibles">Des propositions de l’IA plus lisibles</h3>
                        <p data-site-i18n-en="In the Mac app, the preview of an AI assistant proposal lists what changes (moments and activities added, removed or modified, and the fields concerned), highlights it and hides by default what stays the same. A proposal that changes nothing is flagged."
                           data-site-i18n-fr="Dans l’app Mac, l’aperçu d’une proposition de l’assistant IA liste ce qui change (moments et activités ajoutés, supprimés ou modifiés, et champs concernés), le surligne et masque par défaut ce qui reste identique. Une proposition qui ne change rien est signalée.">Dans l’app Mac, l’aperçu d’une proposition de l’assistant IA liste ce qui change (moments et activités ajoutés, supprimés ou modifiés, et champs concernés), le surligne et masque par défaut ce qui reste identique. Une proposition qui ne change rien est signalée.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-12-05">
        <div class="updates-date">
            <time datetime="2026-12-05" data-site-i18n-en="5 December 2026" data-site-i18n-fr="5 décembre 2026">5 décembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-12-05"
                data-site-i18n-en="A faster AI assistant in the apps"
                data-site-i18n-fr="Un assistant IA plus rapide dans les apps">Un assistant IA plus rapide dans les apps</h2>
            <p class="updates-summary"
               data-site-i18n-en="The Mac app (0.4.11) and the iPad app (0.4.5) create scenarios about twice as fast, let you choose the model’s thinking effort, also accept an API key for Claude and Gemini, and the iPad home screen brings all your scenarios together."
               data-site-i18n-fr="L’app Mac (0.4.11) et l’app iPad (0.4.5) créent les scénarios environ deux fois plus vite, laissent choisir l’effort de réflexion du modèle, acceptent aussi une clé API pour Claude et Gemini, et l’accueil de l’iPad réunit tous vos scénarios.">L’app Mac (0.4.11) et l’app iPad (0.4.5) créent les scénarios environ deux fois plus vite, laissent choisir l’effort de réflexion du modèle, acceptent aussi une clé API pour Claude et Gemini, et l’accueil de l’iPad réunit tous vos scénarios.</p>
            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-gauge-high"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Scenarios created twice as fast" data-site-i18n-fr="Des scénarios créés deux fois plus vite">Des scénarios créés deux fois plus vite</h3>
                        <p data-site-i18n-en="For a unit of several lessons, the assistant first drafts a plan, then writes all the lessons at the same time. The chat shows the plan and ticks off each lesson as soon as it is ready. With ChatGPT, a four-lesson unit is ready in about 35 seconds instead of more than a minute. The assistant also needs fewer round trips with the model: shorter replies, catalogues sent with every request and corrections limited to the faulty element."
                           data-site-i18n-fr="Pour une séquence de plusieurs séances, l’assistant établit d’abord un plan, puis rédige toutes les séances en même temps. Le chat affiche le plan et coche chaque séance dès qu’elle est prête. Avec ChatGPT, une séquence de quatre séances est prête en 35&nbsp;secondes environ, contre plus d’une minute auparavant. L’assistant échange aussi moins souvent avec le modèle&nbsp;: réponses plus courtes, catalogues joints à chaque demande et corrections limitées à l’élément en cause.">Pour une séquence de plusieurs séances, l’assistant établit d’abord un plan, puis rédige toutes les séances en même temps. Le chat affiche le plan et coche chaque séance dès qu’elle est prête. Avec ChatGPT, une séquence de quatre séances est prête en 35&nbsp;secondes environ, contre plus d’une minute auparavant. L’assistant échange aussi moins souvent avec le modèle&nbsp;: réponses plus courtes, catalogues joints à chaque demande et corrections limitées à l’élément en cause.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-brain"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Thinking effort of your choice" data-site-i18n-fr="Un effort de réflexion à votre choix">Un effort de réflexion à votre choix</h3>
                        <p data-site-i18n-en="When you use your ChatGPT, Claude or Gemini account, without an API key, the model menu at the top of the assistant and the assistant settings offer a low, medium or high thinking effort. Low, the default, replies fastest. A higher effort lets the model think longer before writing: it can help with a complex request, but lengthens the wait and uses more of your quota. With Gemini, a four-lesson unit takes about 40 seconds at low effort, one minute at medium and a minute and a half at high."
                           data-site-i18n-fr="Avec votre compte ChatGPT, Claude ou Gemini, sans clé API, le menu du modèle, en haut de l’assistant, et les réglages de l’assistant proposent un effort de réflexion réduit, moyen ou élevé. Le niveau réduit, réglage par défaut, répond le plus vite. Un effort plus élevé laisse le modèle réfléchir plus longtemps avant d’écrire&nbsp;: il peut aider pour une demande complexe, mais allonge l’attente et consomme davantage votre quota. Avec Gemini, une séquence de quatre séances prend environ 40&nbsp;secondes en effort réduit, une minute en effort moyen et une minute et demie en effort élevé.">Avec votre compte ChatGPT, Claude ou Gemini, sans clé API, le menu du modèle, en haut de l’assistant, et les réglages de l’assistant proposent un effort de réflexion réduit, moyen ou élevé. Le niveau réduit, réglage par défaut, répond le plus vite. Un effort plus élevé laisse le modèle réfléchir plus longtemps avant d’écrire&nbsp;: il peut aider pour une demande complexe, mais allonge l’attente et consomme davantage votre quota. Avec Gemini, une séquence de quatre séances prend environ 40&nbsp;secondes en effort réduit, une minute en effort moyen et une minute et demie en effort élevé.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-key"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Claude and Gemini with an API key too" data-site-i18n-fr="Claude et Gemini, aussi avec une clé API">Claude et Gemini, aussi avec une clé API</h3>
                        <p><span data-site-i18n-en="On the Mac, Claude and Gemini already work with your account, without a key, through Claude Code and Antigravity. The assistant settings now also accept an Anthropic key for Claude and a Google AI Studio key for Gemini, like OpenAI and Mistral: this is the way to use them on iPad, where those tools do not run. An API key is billed by the provider, separately from a Claude Pro subscription; Google offers a free tier with limited quotas. See the"
                                 data-site-i18n-fr="Sur Mac, Claude et Gemini fonctionnent déjà avec votre compte, sans clé, grâce à Claude Code et à Antigravity. Les réglages de l’assistant acceptent désormais aussi une clé Anthropic pour Claude et une clé Google AI Studio pour Gemini, comme pour OpenAI et Mistral&nbsp;: c’est la façon de les utiliser sur iPad, où ces outils ne fonctionnent pas. Une clé API est facturée par le fournisseur, indépendamment d’un abonnement Claude Pro&nbsp;; Google propose une offre gratuite aux quotas limités. Voir l’">Sur Mac, Claude et Gemini fonctionnent déjà avec votre compte, sans clé, grâce à Claude Code et à Antigravity. Les réglages de l’assistant acceptent désormais aussi une clé Anthropic pour Claude et une clé Google AI Studio pour Gemini, comme pour OpenAI et Mistral&nbsp;: c’est la façon de les utiliser sur iPad, où ces outils ne fonctionnent pas. Une clé API est facturée par le fournisseur, indépendamment d’un abonnement Claude Pro&nbsp;; Google propose une offre gratuite aux quotas limités. Voir l’</span><a href="help.php#ia-app" data-site-i18n-en="help" data-site-i18n-fr="aide">aide</a>.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-tablet-screen-button"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A new home screen on iPad" data-site-i18n-fr="Un nouvel accueil sur iPad">Un nouvel accueil sur iPad</h3>
                        <p data-site-i18n-en="The iPad home screen offers the same four entries as the Mac, highlights the last scenario you edited with its outline, then lists all your scenarios: those saved on the iPad and those of your scenarisation.eu account, created on the site, on the Mac or on another device. A scenario from the account is downloaded to the iPad when you open it."
                           data-site-i18n-fr="L’accueil de l’iPad propose les quatre mêmes entrées que sur Mac, met en avant le dernier scénario modifié avec son déroulé, puis liste tous vos scénarios&nbsp;: ceux de l’iPad et ceux de votre compte scenarisation.eu, créés sur le site, sur le Mac ou sur un autre appareil. Un scénario du compte est téléchargé sur l’iPad à son ouverture.">L’accueil de l’iPad propose les quatre mêmes entrées que sur Mac, met en avant le dernier scénario modifié avec son déroulé, puis liste tous vos scénarios&nbsp;: ceux de l’iPad et ceux de votre compte scenarisation.eu, créés sur le site, sur le Mac ou sur un autre appareil. Un scénario du compte est téléchargé sur l’iPad à son ouverture.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-11-29">
        <div class="updates-date">
            <time datetime="2026-11-29" data-site-i18n-en="29 November 2026" data-site-i18n-fr="29 novembre 2026">29 novembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-11-29"
                data-site-i18n-en="Scénarisation on iPad and a new icon"
                data-site-i18n-fr="Scénarisation sur iPad et une nouvelle icône">Scénarisation sur iPad et une nouvelle icône</h2>
            <p class="updates-summary"
               data-site-i18n-en="The app arrives on iPad as a public beta on TestFlight. The Mac app gets a Liquid Glass icon, opens scenarios faster and produces fully formatted Word and HTML exports."
               data-site-i18n-fr="L’app arrive sur iPad, en bêta publique sur TestFlight. L’app Mac adopte une icône Liquid Glass, ouvre les scénarios plus vite et produit des exports Word et HTML entièrement mis en page.">L’app arrive sur iPad, en bêta publique sur TestFlight. L’app Mac adopte une icône Liquid Glass, ouvre les scénarios plus vite et produit des exports Word et HTML entièrement mis en page.</p>
            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-tablet-screen-button"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Scénarisation for iPad, in beta" data-site-i18n-fr="Scénarisation pour iPad, en bêta">Scénarisation pour iPad, en bêta</h3>
                        <p><span data-site-i18n-en="If your school has given you an iPad, you can now design your scenarios on it with the same editor as on the Mac, designed for touch: design, analysis, timeline and AI assistant. Keep the lesson plan in view in class, adjust it after the lesson and build your units with colleagues in team meetings; everything syncs with the Mac app and the site. Requires iPadOS 26; the TestFlight link is on the"
                                 data-site-i18n-fr="Si votre établissement vous a équipé d’un iPad, vous pouvez désormais y concevoir vos scénarios avec le même éditeur que sur Mac, pensé pour le toucher&nbsp;: conception, analyse, chronologie et assistant IA. Gardez le déroulé sous les yeux en classe, ajustez-le après le cours et construisez vos séquences avec vos collègues en réunion d’équipe&nbsp;; tout se synchronise avec l’app Mac et le site. Nécessite iPadOS 26&nbsp;; le lien TestFlight se trouve sur la">Si votre établissement vous a équipé d’un iPad, vous pouvez désormais y concevoir vos scénarios avec le même éditeur que sur Mac, pensé pour le toucher&nbsp;: conception, analyse, chronologie et assistant IA. Gardez le déroulé sous les yeux en classe, ajustez-le après le cours et construisez vos séquences avec vos collègues en réunion d’équipe&nbsp;; tout se synchronise avec l’app Mac et le site. Nécessite iPadOS 26&nbsp;; le lien TestFlight se trouve sur la</span>
                           <a href="app.php#ipad" data-site-i18n-en="App page" data-site-i18n-fr="page App">page App</a>.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-chart-pie"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A Liquid Glass icon" data-site-i18n-fr="Une icône Liquid Glass">Une icône Liquid Glass</h3>
                        <p data-site-i18n-en="The disc of the six learning types becomes six pieces of glass, which follow the light, dark, tinted and clear appearances of macOS and iPadOS 26."
                           data-site-i18n-fr="Le disque des six types d’apprentissage devient six pièces de verre, qui suivent les apparences claire, sombre, teintée et transparente de macOS et d’iPadOS 26.">Le disque des six types d’apprentissage devient six pièces de verre, qui suivent les apparences claire, sombre, teintée et transparente de macOS et d’iPadOS 26.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-gauge-high"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Faster scenarios in the Mac app" data-site-i18n-fr="Des scénarios plus rapides dans l’app Mac">Des scénarios plus rapides dans l’app Mac</h3>
                        <p data-site-i18n-en="Scenarios open much faster: card texts are now displayed directly by the app, and only fields containing formulas still go through the web engine. Dragging moments and activities stays precise while the board scrolls."
                           data-site-i18n-fr="Les scénarios s’ouvrent beaucoup plus vite&nbsp;: les textes des cartes sont désormais affichés directement par l’app, et seuls les champs qui contiennent des formules passent encore par le moteur web. Le glisser-déposer des moments et des activités reste précis pendant le défilement du tableau.">Les scénarios s’ouvrent beaucoup plus vite&nbsp;: les textes des cartes sont désormais affichés directement par l’app, et seuls les champs qui contiennent des formules passent encore par le moteur web. Le glisser-déposer des moments et des activités reste précis pendant le défilement du tableau.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-file-word"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Formatted Word and HTML exports" data-site-i18n-fr="Exports Word et HTML mis en page">Exports Word et HTML mis en page</h3>
                        <p data-site-i18n-en="In the app, Word and HTML exports interpret Markdown (bold, lists, links), give each activity its own sheet with instructions framed in the colour of its learning type, and open with a timeline of the sequence. An unedited export re-imports identically."
                           data-site-i18n-fr="Dans l’app, les exports Word et HTML interprètent le Markdown (gras, listes, liens), donnent à chaque activité sa fiche, avec des consignes encadrées aux couleurs de son type d’apprentissage, et s’ouvrent sur une frise du déroulé. Un export non retouché se réimporte à l’identique.">Dans l’app, les exports Word et HTML interprètent le Markdown (gras, listes, liens), donnent à chaque activité sa fiche, avec des consignes encadrées aux couleurs de son type d’apprentissage, et s’ouvrent sur une frise du déroulé. Un export non retouché se réimporte à l’identique.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-wand-magic-sparkles"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A livelier New scenario page" data-site-i18n-fr="Une page Nouveau scénario plus vivante">Une page Nouveau scénario plus vivante</h3>
                        <p data-site-i18n-en="Each way of starting a scenario is now illustrated by a small animated scene instead of an icon."
                           data-site-i18n-fr="Chaque façon de commencer un scénario est désormais illustrée par une petite scène animée plutôt que par une icône.">Chaque façon de commencer un scénario est désormais illustrée par une petite scène animée plutôt que par une icône.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-11-24">
        <div class="updates-date">
            <time datetime="2026-11-24" data-site-i18n-en="24 November 2026" data-site-i18n-fr="24 novembre 2026">24 novembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-11-24"
                data-site-i18n-en="The Mac app, collaboration and a new look"
                data-site-i18n-fr="L’app Mac, la collaboration et une nouvelle apparence">L’app Mac, la collaboration et une nouvelle apparence</h2>
            <p class="updates-summary"
               data-site-i18n-en="Scénarisation now has a Mac app, and several teachers can work on the same scenario at the same time. The site also gets undo, automatic merging of changes, adjustable display settings and a lighter design."
               data-site-i18n-fr="Scénarisation dispose désormais d’une app pour Mac, et plusieurs enseignants peuvent travailler en même temps sur un même scénario. Le site gagne aussi l’annulation, la fusion automatique des modifications, des réglages d’affichage et une apparence plus légère.">Scénarisation dispose désormais d’une app pour Mac, et plusieurs enseignants peuvent travailler en même temps sur un même scénario. Le site gagne aussi l’annulation, la fusion automatique des modifications, des réglages d’affichage et une apparence plus légère.</p>
            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-brands fa-apple"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Scénarisation for Mac" data-site-i18n-fr="Scénarisation pour Mac">Scénarisation pour Mac</h3>
                        <p data-site-i18n-en="A native Mac app is now available from the new Mac app page. It works offline, syncs with your account, supports collaboration and lets you use the AI assistant of your choice."
                           data-site-i18n-fr="Une app native pour Mac est désormais disponible depuis la nouvelle page App Mac. Elle fonctionne hors ligne, se synchronise avec votre compte, permet la collaboration et vous laisse choisir votre assistant IA.">Une app native pour Mac est désormais disponible depuis la nouvelle page App Mac. Elle fonctionne hors ligne, se synchronise avec votre compte, permet la collaboration et vous laisse choisir votre assistant IA.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-user-group"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Real-time collaboration" data-site-i18n-fr="Collaboration en temps réel">Collaboration en temps réel</h3>
                        <p data-site-i18n-en="The Collaborate button invites colleagues to edit or view a scenario. Present colleagues and the card each one is working on are shown, and everyone’s changes appear within seconds, on the site as in the Mac app. My scenarios now lists the scenarios shared with you."
                           data-site-i18n-fr="Le bouton Collaborer invite des collègues à modifier ou à consulter un scénario. Les collègues présents et la carte sur laquelle chacun travaille sont signalés, et les modifications de chacun apparaissent en quelques secondes, sur le site comme dans l’app Mac. Mes scénarios liste aussi les scénarios partagés avec vous.">Le bouton Collaborer invite des collègues à modifier ou à consulter un scénario. Les collègues présents et la carte sur laquelle chacun travaille sont signalés, et les modifications de chacun apparaissent en quelques secondes, sur le site comme dans l’app Mac. Mes scénarios liste aussi les scénarios partagés avec vous.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-code-merge"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Automatic merging of changes" data-site-i18n-fr="Fusion automatique des modifications">Fusion automatique des modifications</h3>
                        <p data-site-i18n-en="When a scenario has changed elsewhere in the meantime, both versions are merged field by field instead of asking you to save a copy. The text being typed and the cursor stay in place."
                           data-site-i18n-fr="Lorsqu’un scénario a changé ailleurs entre-temps, les deux versions sont fusionnées champ par champ au lieu de vous proposer d’enregistrer une copie. Le texte en cours de saisie et le curseur restent en place.">Lorsqu’un scénario a changé ailleurs entre-temps, les deux versions sont fusionnées champ par champ au lieu de vous proposer d’enregistrer une copie. Le texte en cours de saisie et le curseur restent en place.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-rotate-left"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Undo and redo" data-site-i18n-fr="Annuler et rétablir">Annuler et rétablir</h3>
                        <p data-site-i18n-en="Two buttons in the toolbar, and the usual keyboard shortcuts, undo or redo your changes. In a shared scenario, only your own changes are undone."
                           data-site-i18n-fr="Deux boutons de la barre d’outils, ainsi que les raccourcis clavier habituels, annulent ou rétablissent vos modifications. Dans un scénario partagé, seules vos propres modifications sont annulées.">Deux boutons de la barre d’outils, ainsi que les raccourcis clavier habituels, annulent ou rétablissent vos modifications. Dans un scénario partagé, seules vos propres modifications sont annulées.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-eye"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Display settings" data-site-i18n-fr="Réglages d’affichage">Réglages d’affichage</h3>
                        <p data-site-i18n-en="The new Display section of the account menu offers a light, warm or dark mode, five text sizes, three spacing levels and an option to reduce motion. These settings apply as soon as a page opens and are kept on your device."
                           data-site-i18n-fr="La nouvelle section Affichage du menu du compte propose un mode clair, chaud ou sombre, cinq tailles de texte, trois niveaux d’espacement et une option pour réduire les animations. Ces réglages s’appliquent dès l’ouverture des pages et sont conservés sur votre appareil.">La nouvelle section Affichage du menu du compte propose un mode clair, chaud ou sombre, cinq tailles de texte, trois niveaux d’espacement et une option pour réduire les animations. Ces réglages s’appliquent dès l’ouverture des pages et sont conservés sur votre appareil.</p>
                    </div>
                </article>
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-palette"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A lighter, more refined look" data-site-i18n-fr="Une apparence plus légère et plus soignée">Une apparence plus légère et plus soignée</h3>
                        <p data-site-i18n-en="Inspired by the Mac app: capsule buttons, borderless fields, softer cards, activity cards outlined in the colour of their learning type, a clearer breadcrumb and a wider competency window. The home page gains discreet animations, and the About page now shows the version, quick links to help and what’s new, and the credits."
                           data-site-i18n-fr="Inspirée de l’app Mac&nbsp;: boutons en capsule, champs sans cadre, cartes adoucies, activités entourées de la couleur de leur type d’apprentissage, fil d’Ariane plus lisible et fenêtre des compétences plus large. L’accueil s’anime discrètement, et la page À propos présente désormais la version, des accès directs à l’aide et aux nouveautés, ainsi que les crédits.">Inspirée de l’app Mac&nbsp;: boutons en capsule, champs sans cadre, cartes adoucies, activités entourées de la couleur de leur type d’apprentissage, fil d’Ariane plus lisible et fenêtre des compétences plus large. L’accueil s’anime discrètement, et la page À propos présente désormais la version, des accès directs à l’aide et aux nouveautés, ainsi que les crédits.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>
    <section class="updates-entry" aria-labelledby="updates-2026-11-01">
        <div class="updates-date">
            <time datetime="2026-11-01" data-site-i18n-en="1 November 2026" data-site-i18n-fr="1er novembre 2026">1er novembre 2026</time>
            <span data-site-i18n-en="Version 1.0.0" data-site-i18n-fr="Version 1.0.0">Version 1.0.0</span>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-11-01"
                data-site-i18n-en="Richer, traceable scenarios that are easier to use"
                data-site-i18n-fr="Des scénarios plus riches, traçables et faciles à exploiter">Des scénarios plus riches, traçables et faciles à exploiter</h2>
            <p class="updates-summary"
               data-site-i18n-en="This update enriches scenario design with source tracking, analysis exports, LaTeX formulas and teacher materials. It also makes scenarios easier to find and reuse with new import filters."
               data-site-i18n-fr="Cette mise à jour enrichit la conception des scénarios avec le suivi de leur origine, l’export des analyses, les formules LaTeX et le matériel enseignant. Elle facilite aussi leur recherche et leur réutilisation grâce à de nouveaux filtres d’import.">Cette mise à jour enrichit la conception des scénarios avec le suivi de leur origine, l’export des analyses, les formules LaTeX et le matériel enseignant. Elle facilite aussi leur recherche et leur réutilisation grâce à de nouveaux filtres d’import.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-code-branch"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Source and author tracking" data-site-i18n-fr="Suivi de l’origine et de l’auteur">Suivi de l’origine et de l’auteur</h3>
                        <p data-site-i18n-en="Scénarisation now preserves the source, author, licence and date of every adaptation. This information remains visible in the application and its exports. All scenarios can be adapted privately; a NoDerivatives adaptation cannot be published, while a ShareAlike adaptation retains the source licence."
                           data-site-i18n-fr="Scénarisation conserve désormais la source, l’auteur, la licence et la date de chaque adaptation. Ces informations restent visibles dans l’application et les exports. Tous les scénarios peuvent être adaptés en privé&nbsp;; une adaptation NoDerivatives ne peut pas être publiée, tandis qu’une adaptation ShareAlike conserve la licence d’origine.">Scénarisation conserve désormais la source, l’auteur, la licence et la date de chaque adaptation. Ces informations restent visibles dans l’application et les exports. Tous les scénarios peuvent être adaptés en privé&nbsp;; une adaptation NoDerivatives ne peut pas être publiée, tandis qu’une adaptation ShareAlike conserve la licence d’origine.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-chart-pie"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Analysis exports" data-site-i18n-fr="Exports des analyses">Exports des analyses</h3>
                        <p data-site-i18n-en="The visual analysis of a scenario can now be exported as text, structured data, a document or an image, including TXT, Markdown, HTML, CSV, Excel, Word, PDF, PNG, JPEG and SVG formats."
                           data-site-i18n-fr="L’analyse visuelle d’un scénario peut désormais être exportée sous forme de texte, de données structurées, de document ou d’image, notamment aux formats TXT, Markdown, HTML, CSV, Excel, Word, PDF, PNG, JPEG et SVG.">L’analyse visuelle d’un scénario peut désormais être exportée sous forme de texte, de données structurées, de document ou d’image, notamment aux formats TXT, Markdown, HTML, CSV, Excel, Word, PDF, PNG, JPEG et SVG.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-toolbox"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Teacher materials" data-site-i18n-fr="Matériel enseignant">Matériel enseignant</h3>
                        <p data-site-i18n-en="A new field records the physical tools, equipment, software and online services teachers need. This information is preserved when scenarios are imported and exported."
                           data-site-i18n-fr="Un nouveau champ permet d’indiquer les outils physiques, les équipements, les logiciels et les services numériques nécessaires à l’enseignant. Cette information est conservée lors des imports et des exports.">Un nouveau champ permet d’indiquer les outils physiques, les équipements, les logiciels et les services numériques nécessaires à l’enseignant. Cette information est conservée lors des imports et des exports.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-filter"></i></span>
                    <div>
                        <h3 data-site-i18n-en="New import filters" data-site-i18n-fr="Nouveaux filtres d’import">Nouveaux filtres d’import</h3>
                        <p data-site-i18n-en="The template and shared-library import windows can now be filtered by duration, number of stages, delivery mode, learning type, school system, level and competency framework."
                           data-site-i18n-fr="Les fenêtres d’import des modèles et de la bibliothèque partagée peuvent désormais être filtrées par durée, nombre de moments, modalité, type d’apprentissage, système scolaire, niveau et référentiel de compétences.">Les fenêtres d’import des modèles et de la bibliothèque partagée peuvent désormais être filtrées par durée, nombre de moments, modalité, type d’apprentissage, système scolaire, niveau et référentiel de compétences.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-square-root-variable"></i></span>
                    <div>
                        <h3 data-site-i18n-en="LaTeX formula editor" data-site-i18n-fr="Éditeur de formules LaTeX">Éditeur de formules LaTeX</h3>
                        <p data-site-i18n-en="A guided assistant now makes it easy to insert inline or centred mathematical formulas into Markdown fields. Formulas are rendered in the editor, shared pages, HTML exports and Word equations; their LaTeX source remains editable in Markdown, JSON and Excel and can also be supplied through the CLI."
                           data-site-i18n-fr="Un assistant guidé permet désormais d’insérer facilement des formules mathématiques dans le texte ou centrées dans les champs Markdown. Les formules sont rendues dans l’éditeur, les pages partagées, les exports HTML et les équations Word&nbsp;; leur source LaTeX reste modifiable dans les formats Markdown, JSON et Excel et peut aussi être fournie par le CLI.">Un assistant guidé permet désormais d’insérer facilement des formules mathématiques dans le texte ou centrées dans les champs Markdown. Les formules sont rendues dans l’éditeur, les pages partagées, les exports HTML et les équations Word&nbsp;; leur source LaTeX reste modifiable dans les formats Markdown, JSON et Excel et peut aussi être fournie par le CLI.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-09-27">
        <div class="updates-date">
            <time datetime="2026-09-27" data-site-i18n-en="27 September 2026" data-site-i18n-fr="27 septembre 2026">27 septembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-09-27"
                data-site-i18n-en="A clearer introduction to the command-line tool"
                data-site-i18n-fr="Une présentation plus concrète de l’outil en ligne de commande">Une présentation plus concrète de l’outil en ligne de commande</h2>
            <p class="updates-summary"
               data-site-i18n-en="The help page now shows the Scénarisation CLI as it actually appears in a terminal, making its purpose and main commands easier to understand."
               data-site-i18n-fr="La page d’aide montre désormais le CLI Scénarisation tel qu’il apparaît réellement dans un terminal, afin de rendre son rôle et ses principales commandes plus faciles à comprendre.">La page d’aide montre désormais le CLI Scénarisation tel qu’il apparaît réellement dans un terminal, afin de rendre son rôle et ses principales commandes plus faciles à comprendre.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-terminal"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Terminal preview in the help page" data-site-i18n-fr="Aperçu du terminal dans l’aide">Aperçu du terminal dans l’aide</h3>
                        <p data-site-i18n-en="A complete, bilingual terminal illustration presents the CLI banner, its options and the commands used to create, validate and publish a teaching scenario."
                           data-site-i18n-fr="Une illustration complète et bilingue du terminal présente la bannière du CLI, ses options et les commandes permettant de créer, valider et publier un scénario pédagogique.">Une illustration complète et bilingue du terminal présente la bannière du CLI, ses options et les commandes permettant de créer, valider et publier un scénario pédagogique.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-09-26">
        <div class="updates-date">
            <time datetime="2026-09-26" data-site-i18n-en="26 September 2026" data-site-i18n-fr="26 septembre 2026">26 septembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-09-26"
                data-site-i18n-en="A more capable CLI and more flexible account management"
                data-site-i18n-fr="Un CLI plus complet et une gestion des comptes plus souple">Un CLI plus complet et une gestion des comptes plus souple</h2>
            <p class="updates-summary"
               data-site-i18n-en="This release strengthens scenario creation from the terminal, opens access to more users and gives administrators finer control over account permissions."
               data-site-i18n-fr="Cette version renforce la création de scénarios depuis le terminal, ouvre l’accès à davantage d’utilisateurs et donne aux administrateurs un contrôle plus précis sur les comptes.">Cette version renforce la création de scénarios depuis le terminal, ouvre l’accès à davantage d’utilisateurs et donne aux administrateurs un contrôle plus précis sur les comptes.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-list-check"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Competency frameworks in the CLI" data-site-i18n-fr="Référentiels de compétences dans le CLI">Référentiels de compétences dans le CLI</h3>
                        <p data-site-i18n-en="The CLI can list and search competency frameworks, attach them to a scenario and validate the competencies assigned to each activity. Stable identifiers and French or English labels are supported."
                           data-site-i18n-fr="Le CLI peut lister et rechercher les référentiels de compétences, les associer à un scénario et valider les compétences affectées à chaque activité. Les identifiants stables et les libellés français ou anglais sont pris en charge.">Le CLI peut lister et rechercher les référentiels de compétences, les associer à un scénario et valider les compétences affectées à chaque activité. Les identifiants stables et les libellés français ou anglais sont pris en charge.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-wand-magic-sparkles"></i></span>
                    <div>
                        <h3 data-site-i18n-en="A more reliable and better documented CLI" data-site-i18n-fr="Un CLI plus fiable et mieux documenté">Un CLI plus fiable et mieux documenté</h3>
                        <p data-site-i18n-en="Installation, updates and the bilingual help were improved. The redesigned banner makes the tool easier to identify, while the documentation clarifies when the publication token is actually required."
                           data-site-i18n-fr="L’installation, les mises à jour et l’aide bilingue ont été améliorées. La nouvelle bannière rend l’outil plus identifiable, tandis que la documentation précise à quel moment le jeton de publication est réellement nécessaire.">L’installation, les mises à jour et l’aide bilingue ont été améliorées. La nouvelle bannière rend l’outil plus identifiable, tandis que la documentation précise à quel moment le jeton de publication est réellement nécessaire.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-user-shield"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Configurable manager permissions" data-site-i18n-fr="Autorisations configurables pour les gestionnaires">Autorisations configurables pour les gestionnaires</h3>
                        <p data-site-i18n-en="Administrators can assign the manager role and separately allow account management, feedback deletion or access to the security log, without granting full administration rights."
                           data-site-i18n-fr="Les administrateurs peuvent attribuer le rôle de gestionnaire et autoriser séparément la gestion des comptes, la suppression des avis ou la consultation du journal de sécurité, sans accorder tous les droits d’administration.">Les administrateurs peuvent attribuer le rôle de gestionnaire et autoriser séparément la gestion des comptes, la suppression des avis ou la consultation du journal de sécurité, sans accorder tous les droits d’administration.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-user-plus"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Open registration and consolidated legal information" data-site-i18n-fr="Inscription ouverte et informations juridiques regroupées">Inscription ouverte et informations juridiques regroupées</h3>
                        <p data-site-i18n-en="Registration is no longer limited to one email domain. The sign-in experience was refined, and the terms of use and reuse licences were consolidated into a clearer legal page."
                           data-site-i18n-fr="L’inscription n’est plus limitée à un domaine de messagerie. L’expérience de connexion a été affinée, et les conditions d’utilisation ainsi que les licences de réutilisation ont été regroupées dans une page juridique plus claire.">L’inscription n’est plus limitée à un domaine de messagerie. L’expérience de connexion a été affinée, et les conditions d’utilisation ainsi que les licences de réutilisation ont été regroupées dans une page juridique plus claire.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-09-15">
        <div class="updates-date">
            <time datetime="2026-09-15" data-site-i18n-en="15 September 2026" data-site-i18n-fr="15 septembre 2026">15 septembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-09-15"
                data-site-i18n-en="Richer competency frameworks that are easier to use"
                data-site-i18n-fr="Des référentiels de compétences enrichis et plus simples à utiliser">Des référentiels de compétences enrichis et plus simples à utiliser</h2>
            <p class="updates-summary"
               data-site-i18n-en="The PER Digital Education and CRCN frameworks now provide more detailed, source-linked competencies, while a streamlined picker makes them easier to add to a scenario."
               data-site-i18n-fr="Les référentiels PER Éducation numérique et CRCN proposent désormais des compétences plus détaillées et reliées à leurs sources, tandis qu’un sélecteur simplifié facilite leur ajout à un scénario.">Les référentiels PER Éducation numérique et CRCN proposent désormais des compétences plus détaillées et reliées à leurs sources, tandis qu’un sélecteur simplifié facilite leur ajout à un scénario.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-book-open"></i></span>
                    <div>
                        <h3 data-site-i18n-en="More detailed official frameworks" data-site-i18n-fr="Des référentiels officiels plus détaillés">Des référentiels officiels plus détaillés</h3>
                        <p data-site-i18n-en="The PER Digital Education catalogue now includes learning progressions and fundamental expectations. The CRCN descriptions have also been expanded, with direct links to the reference sources."
                           data-site-i18n-fr="Le catalogue PER Éducation numérique intègre désormais les progressions des apprentissages et les attentes fondamentales. Les descriptions du CRCN ont également été enrichies, avec des liens directs vers les sources de référence.">Le catalogue PER Éducation numérique intègre désormais les progressions des apprentissages et les attentes fondamentales. Les descriptions du CRCN ont également été enrichies, avec des liens directs vers les sources de référence.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-check-double"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Simpler competency selection" data-site-i18n-fr="Sélection des compétences simplifiée">Sélection des compétences simplifiée</h3>
                        <p data-site-i18n-en="Frameworks can now be enabled from a clearer list before selecting the competencies needed for each learning activity."
                           data-site-i18n-fr="Les référentiels peuvent maintenant être activés depuis une liste plus claire avant de sélectionner les compétences nécessaires à chaque activité d’apprentissage.">Les référentiels peuvent maintenant être activés depuis une liste plus claire avant de sélectionner les compétences nécessaires à chaque activité d’apprentissage.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-09-11">
        <div class="updates-date">
            <time datetime="2026-09-11" data-site-i18n-en="11 September 2026" data-site-i18n-fr="11 septembre 2026">11 septembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-09-11"
                data-site-i18n-en="A clearer starting point for every new scenario"
                data-site-i18n-fr="Un point de départ plus clair pour chaque nouveau scénario">Un point de départ plus clair pour chaque nouveau scénario</h2>
            <p class="updates-summary"
               data-site-i18n-en="A new entry page brings together the different ways to begin: start from scratch, adapt a template or import a shared scenario."
               data-site-i18n-fr="Une nouvelle page de démarrage rassemble les différentes façons de commencer&nbsp;: partir d’une page blanche, adapter un modèle ou importer un scénario partagé.">Une nouvelle page de démarrage rassemble les différentes façons de commencer&nbsp;: partir d’une page blanche, adapter un modèle ou importer un scénario partagé.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-signs-post"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Three clearly identified paths" data-site-i18n-fr="Trois parcours clairement identifiés">Trois parcours clairement identifiés</h3>
                        <p data-site-i18n-en="The new scenario page now guides users directly to a blank scenario, the template library or the shared scenario library."
                           data-site-i18n-fr="La page Nouveau scénario oriente désormais directement vers un scénario vierge, la bibliothèque de modèles ou la bibliothèque des scénarios partagés.">La page Nouveau scénario oriente désormais directement vers un scénario vierge, la bibliothèque de modèles ou la bibliothèque des scénarios partagés.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-file-arrow-down"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Imports without leaving the page" data-site-i18n-fr="Imports sans quitter la page">Imports sans quitter la page</h3>
                        <p data-site-i18n-en="Dedicated dialogs let users search and preview templates, browse shared scenarios or drop a local LDJ, JSON, CSV, Excel or Markdown file before opening the editor."
                           data-site-i18n-fr="Des fenêtres dédiées permettent de rechercher et prévisualiser les modèles, de parcourir les scénarios partagés ou de déposer un fichier local LDJ, JSON, CSV, Excel ou Markdown avant d’ouvrir l’éditeur.">Des fenêtres dédiées permettent de rechercher et prévisualiser les modèles, de parcourir les scénarios partagés ou de déposer un fichier local LDJ, JSON, CSV, Excel ou Markdown avant d’ouvrir l’éditeur.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-09-06">
        <div class="updates-date">
            <time datetime="2026-09-06" data-site-i18n-en="6 September 2026" data-site-i18n-fr="6 septembre 2026">6 septembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-09-06"
                data-site-i18n-en="Search, saved scenarios and more school systems"
                data-site-i18n-fr="Recherche, scénarios sauvegardés et systèmes scolaires élargis">Recherche, scénarios sauvegardés et systèmes scolaires élargis</h2>
            <p class="updates-summary"
               data-site-i18n-en="Scénarisation becomes easier to explore and adapts to a wider range of educational contexts, while giving users more control over their saved work."
               data-site-i18n-fr="Scénarisation devient plus facile à explorer et s’adapte à davantage de contextes éducatifs, tout en donnant plus de contrôle sur les travaux sauvegardés.">Scénarisation devient plus facile à explorer et s’adapte à davantage de contextes éducatifs, tout en donnant plus de contrôle sur les travaux sauvegardés.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-magnifying-glass"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Bilingual site search" data-site-i18n-fr="Recherche bilingue dans le site">Recherche bilingue dans le site</h3>
                        <p data-site-i18n-en="A French and English search engine now helps users find features, documentation and reference pages, with search terms highlighted on arrival."
                           data-site-i18n-fr="Un moteur de recherche en français et en anglais permet désormais de retrouver les fonctionnalités, la documentation et les pages de référence, avec mise en évidence des termes recherchés à l’arrivée.">Un moteur de recherche en français et en anglais permet désormais de retrouver les fonctionnalités, la documentation et les pages de référence, avec mise en évidence des termes recherchés à l’arrivée.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-school"></i></span>
                    <div>
                        <h3 data-site-i18n-en="International programmes and portable backups" data-site-i18n-fr="Programmes internationaux et sauvegardes transportables">Programmes internationaux et sauvegardes transportables</h3>
                        <p data-site-i18n-en="International Baccalaureate programmes join the supported school systems. Users can also export their saved scenarios from their profile for safekeeping or reuse."
                           data-site-i18n-fr="Les programmes du Baccalauréat International rejoignent les systèmes scolaires pris en charge. Les utilisateurs peuvent aussi exporter leurs scénarios sauvegardés depuis leur profil afin de les conserver ou de les réutiliser.">Les programmes du Baccalauréat International rejoignent les systèmes scolaires pris en charge. Les utilisateurs peuvent aussi exporter leurs scénarios sauvegardés depuis leur profil afin de les conserver ou de les réutiliser.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-09-05">
        <div class="updates-date">
            <time datetime="2026-09-05" data-site-i18n-en="5 September 2026" data-site-i18n-fr="5 septembre 2026">5 septembre 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-09-05"
                data-site-i18n-en="A more reliable and supportive editor"
                data-site-i18n-fr="Un éditeur plus fiable et plus accompagnant">Un éditeur plus fiable et plus accompagnant</h2>
            <p class="updates-summary"
               data-site-i18n-en="The scenario editor better explains its pedagogical choices and protects work more effectively when several changes or saves happen close together."
               data-site-i18n-fr="L’éditeur de scénarios explicite mieux les choix pédagogiques et protège davantage le travail lorsque plusieurs modifications ou sauvegardes se succèdent.">L’éditeur de scénarios explicite mieux les choix pédagogiques et protège davantage le travail lorsque plusieurs modifications ou sauvegardes se succèdent.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-circle-question"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Help where it is needed" data-site-i18n-fr="De l’aide au bon endroit">De l’aide au bon endroit</h3>
                        <p data-site-i18n-en="Contextual explanations now accompany the main fields, while activity forms guide users through the essential learning, teaching and assessment choices."
                           data-site-i18n-fr="Des explications contextuelles accompagnent désormais les principaux champs, tandis que les formulaires d’activité guident les choix essentiels liés à l’apprentissage, à l’enseignement et à l’évaluation.">Des explications contextuelles accompagnent désormais les principaux champs, tandis que les formulaires d’activité guident les choix essentiels liés à l’apprentissage, à l’enseignement et à l’évaluation.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-shield-halved"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Safer automatic saving" data-site-i18n-fr="Sauvegarde automatique sécurisée">Sauvegarde automatique sécurisée</h3>
                        <p data-site-i18n-en="The editor detects conflicting versions and preserves unsaved drafts, reducing the risk of losing recent changes when a scenario is opened or edited in several places."
                           data-site-i18n-fr="L’éditeur détecte les versions en conflit et préserve les brouillons non synchronisés, ce qui réduit le risque de perdre des changements récents lorsqu’un scénario est ouvert ou modifié à plusieurs endroits.">L’éditeur détecte les versions en conflit et préserve les brouillons non synchronisés, ce qui réduit le risque de perdre des changements récents lorsqu’un scénario est ouvert ou modifié à plusieurs endroits.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-08-30">
        <div class="updates-date">
            <time datetime="2026-08-30" data-site-i18n-en="30 August 2026" data-site-i18n-fr="30 août 2026">30 août 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-08-30"
                data-site-i18n-en="Richer and more precise competency frameworks"
                data-site-i18n-fr="Des référentiels enrichis et plus précis">Des référentiels enrichis et plus précis</h2>
            <p class="updates-summary"
               data-site-i18n-en="More detailed educational references make it easier to identify and assign the right competencies to each activity."
               data-site-i18n-fr="Des références pédagogiques plus détaillées facilitent l’identification et l’attribution des compétences adaptées à chaque activité.">Des références pédagogiques plus détaillées facilitent l’identification et l’attribution des compétences adaptées à chaque activité.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-sitemap"></i></span>
                    <div>
                        <h3 data-site-i18n-en="More precise competency selection" data-site-i18n-fr="Sélection plus précise des compétences">Sélection plus précise des compétences</h3>
                        <p data-site-i18n-en="Competencies can now be selected at a finer level. The DigComp and GreenComp catalogues provide expanded descriptions that make the frameworks easier to understand and apply."
                           data-site-i18n-fr="Les compétences peuvent désormais être sélectionnées à un niveau plus fin. Les catalogues DigComp et GreenComp proposent des descriptions enrichies qui facilitent la compréhension et l’utilisation des référentiels.">Les compétences peuvent désormais être sélectionnées à un niveau plus fin. Les catalogues DigComp et GreenComp proposent des descriptions enrichies qui facilitent la compréhension et l’utilisation des référentiels.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-08-23">
        <div class="updates-date">
            <time datetime="2026-08-23" data-site-i18n-en="23 August 2026" data-site-i18n-fr="23 août 2026">23 août 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-08-23"
                data-site-i18n-en="Models and more complete teaching plans"
                data-site-i18n-fr="Des modèles et une planification plus complète">Des modèles et une planification plus complète</h2>
            <p class="updates-summary"
               data-site-i18n-en="New starting points and richer planning options help turn an idea into a complete, reusable teaching scenario."
               data-site-i18n-fr="De nouveaux points de départ et des options de planification enrichies aident à transformer une idée en scénario complet et réutilisable.">De nouveaux points de départ et des options de planification enrichies aident à transformer une idée en scénario complet et réutilisable.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-layer-group"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Reusable models and fuller planning" data-site-i18n-fr="Modèles réutilisables et planification plus complète">Modèles réutilisables et planification plus complète</h3>
                        <p data-site-i18n-en="A model library offers ready-made structures to adapt. Activities also gain richer planning options, teaching modes, export choices and student-facing materials."
                           data-site-i18n-fr="Une bibliothèque propose des structures prêtes à adapter. Les activités gagnent également des options de planification, des modes d’enseignement, des exports et des supports destinés aux élèves.">Une bibliothèque propose des structures prêtes à adapter. Les activités gagnent également des options de planification, des modes d’enseignement, des exports et des supports destinés aux élèves.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-07-28">
        <div class="updates-date">
            <time datetime="2026-07-28" data-site-i18n-en="28 July 2026" data-site-i18n-fr="28 juillet 2026">28 juillet 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-07-28"
                data-site-i18n-en="Bilingual resources for teaching design"
                data-site-i18n-fr="Des ressources bilingues pour la conception pédagogique">Des ressources bilingues pour la conception pédagogique</h2>
            <p class="updates-summary"
               data-site-i18n-en="New French and English resources support teachers throughout the scenario design process."
               data-site-i18n-fr="De nouvelles ressources en français et en anglais accompagnent les enseignants tout au long de la conception d’un scénario.">De nouvelles ressources en français et en anglais accompagnent les enseignants tout au long de la conception d’un scénario.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-comments"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Bilingual prompts and complete help" data-site-i18n-fr="Prompts bilingues et aide complète">Prompts bilingues et aide complète</h3>
                        <p data-site-i18n-en="A French and English prompt library provides practical starting points for working with an AI assistant, alongside a redesigned help page covering the whole application."
                           data-site-i18n-fr="Une bibliothèque de prompts en français et en anglais offre des points de départ concrets pour travailler avec un assistant IA, aux côtés d’une page d’aide repensée couvrant toute l’application.">Une bibliothèque de prompts en français et en anglais offre des points de départ concrets pour travailler avec un assistant IA, aux côtés d’une page d’aide repensée couvrant toute l’application.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-07-21">
        <div class="updates-date">
            <time datetime="2026-07-21" data-site-i18n-en="21 July 2026" data-site-i18n-fr="21 juillet 2026">21 juillet 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-07-21"
                data-site-i18n-en="More flexible imports and exports"
                data-site-i18n-fr="Des imports et exports plus souples">Des imports et exports plus souples</h2>
            <p class="updates-summary"
               data-site-i18n-en="Scenarios become easier to move between tools and to export in the format needed for each use."
               data-site-i18n-fr="Les scénarios circulent plus facilement entre les outils et s’exportent dans le format adapté à chaque usage.">Les scénarios circulent plus facilement entre les outils et s’exportent dans le format adapté à chaque usage.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-file-import"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Markdown import and improved exports" data-site-i18n-fr="Import Markdown et exports améliorés">Import Markdown et exports améliorés</h3>
                        <p data-site-i18n-en="Scénarisation can import a structured Markdown scenario. Document exports are clearer, offer custom filenames and guide users through the available formats."
                           data-site-i18n-fr="Scénarisation peut importer un scénario structuré en Markdown. Les exports de documents sont plus clairs, proposent un nom de fichier personnalisé et guident le choix du format.">Scénarisation peut importer un scénario structuré en Markdown. Les exports de documents sont plus clairs, proposent un nom de fichier personnalisé et guident le choix du format.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-06-13">
        <div class="updates-date">
            <time datetime="2026-06-13" data-site-i18n-en="13 June 2026" data-site-i18n-fr="13 juin 2026">13 juin 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-06-13"
                data-site-i18n-en="Smoother sharing and adaptation"
                data-site-i18n-fr="Un partage et une adaptation plus fluides">Un partage et une adaptation plus fluides</h2>
            <p class="updates-summary"
               data-site-i18n-en="Publishing, importing and adapting shared scenarios become more consistent across the site and the command-line workflow."
               data-site-i18n-fr="La publication, l’import et l’adaptation des scénarios partagés deviennent plus cohérents dans le site comme dans le parcours en ligne de commande.">La publication, l’import et l’adaptation des scénarios partagés deviennent plus cohérents dans le site comme dans le parcours en ligne de commande.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-share-nodes"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Shared scenarios easier to reuse" data-site-i18n-fr="Des scénarios partagés plus faciles à réutiliser">Des scénarios partagés plus faciles à réutiliser</h3>
                        <p data-site-i18n-en="Shared scenarios are easier to publish, browse and import, providing a clearer path from discovering an existing design to adapting it for a new context."
                           data-site-i18n-fr="Les scénarios partagés sont plus simples à publier, parcourir et importer, avec un chemin plus clair entre la découverte d’une conception existante et son adaptation à un nouveau contexte.">Les scénarios partagés sont plus simples à publier, parcourir et importer, avec un chemin plus clair entre la découverte d’une conception existante et son adaptation à un nouveau contexte.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-05-20">
        <div class="updates-date">
            <time datetime="2026-05-20" data-site-i18n-en="20 May 2026" data-site-i18n-fr="20 mai 2026">20 mai 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-05-20"
                data-site-i18n-en="The CLI and AI assistance take shape"
                data-site-i18n-fr="Le CLI et l’assistance IA prennent forme">Le CLI et l’assistance IA prennent forme</h2>
            <p class="updates-summary"
               data-site-i18n-en="Scénarisation expands beyond the graphical editor with a command-line workflow and reusable instructions for AI assistants."
               data-site-i18n-fr="Scénarisation dépasse l’éditeur graphique avec un parcours en ligne de commande et des instructions réutilisables pour les assistants IA.">Scénarisation dépasse l’éditeur graphique avec un parcours en ligne de commande et des instructions réutilisables pour les assistants IA.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-terminal"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Create and publish from the terminal" data-site-i18n-fr="Créer et publier depuis le terminal">Créer et publier depuis le terminal</h3>
                        <p data-site-i18n-en="An installable command-line tool can create, validate and publish teaching scenarios. Dedicated documentation explains the workflow and its publication token."
                           data-site-i18n-fr="Un outil installable en ligne de commande permet de créer, valider et publier des scénarios pédagogiques. Une documentation dédiée explique le parcours et son jeton de publication.">Un outil installable en ligne de commande permet de créer, valider et publier des scénarios pédagogiques. Une documentation dédiée explique le parcours et son jeton de publication.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-robot"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Reusable AI guidance" data-site-i18n-fr="Accompagnement IA réutilisable">Accompagnement IA réutilisable</h3>
                        <p data-site-i18n-en="A reusable skill guides AI assistants through learning-design tasks and helps produce scenarios that can be continued in the application."
                           data-site-i18n-fr="Une skill réutilisable guide les assistants IA dans les tâches de scénarisation pédagogique et aide à produire des scénarios qui peuvent être poursuivis dans l’application.">Une skill réutilisable guide les assistants IA dans les tâches de scénarisation pédagogique et aide à produire des scénarios qui peuvent être poursuivis dans l’application.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>

    <section class="updates-entry" aria-labelledby="updates-2026-05-02">
        <div class="updates-date">
            <time datetime="2026-05-02" data-site-i18n-en="2 May 2026" data-site-i18n-fr="2 mai 2026">2 mai 2026</time>
        </div>
        <div class="updates-content">
            <h2 id="updates-2026-05-02"
                data-site-i18n-en="The foundations of Scénarisation"
                data-site-i18n-fr="Les fondations de Scénarisation">Les fondations de Scénarisation</h2>
            <p class="updates-summary"
               data-site-i18n-en="The project takes shape around a visual teaching-scenario editor and the first personal workspaces."
               data-site-i18n-fr="Le projet prend forme autour d’un éditeur visuel de scénarios pédagogiques et des premiers espaces de travail personnels.">Le projet prend forme autour d’un éditeur visuel de scénarios pédagogiques et des premiers espaces de travail personnels.</p>

            <div class="updates-list">
                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-pen-ruler"></i></span>
                    <div>
                        <h3 data-site-i18n-en="The first scenario editor" data-site-i18n-fr="Le premier éditeur de scénarios">Le premier éditeur de scénarios</h3>
                        <p data-site-i18n-en="An initial graphical interface provides the essential structure for designing learning activities and organising a teaching scenario."
                           data-site-i18n-fr="Une première interface graphique fournit la structure essentielle pour concevoir des activités d’apprentissage et organiser un scénario pédagogique.">Une première interface graphique fournit la structure essentielle pour concevoir des activités d’apprentissage et organiser un scénario pédagogique.</p>
                    </div>
                </article>

                <article class="updates-item">
                    <span class="updates-icon" aria-hidden="true"><i class="fa-solid fa-user-lock"></i></span>
                    <div>
                        <h3 data-site-i18n-en="Accounts and saved work" data-site-i18n-fr="Comptes et travaux sauvegardés">Comptes et travaux sauvegardés</h3>
                        <p data-site-i18n-en="Users can create an account, sign in and keep their scenarios in a personal space, with the ability to reopen or delete saved work."
                           data-site-i18n-fr="Les utilisateurs peuvent créer un compte, se connecter et conserver leurs scénarios dans un espace personnel, avec la possibilité de rouvrir ou de supprimer les travaux sauvegardés.">Les utilisateurs peuvent créer un compte, se connecter et conserver leurs scénarios dans un espace personnel, avec la possibilité de rouvrir ou de supprimer les travaux sauvegardés.</p>
                    </div>
                </article>
            </div>
        </div>
    </section>
</main>
<?php render_site_footer(); ?>
</body>
</html>
