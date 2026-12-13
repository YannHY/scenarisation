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
    <meta name="description" content="Politique de confidentialité de Scénarisation." data-site-i18n-attr="content" data-site-i18n-en="Scénarisation privacy policy." data-site-i18n-fr="Politique de confidentialité de Scénarisation.">
    <link rel="icon" href="assets/favicon.svg?v=20260906-scenarisation" type="image/svg+xml" sizes="any">
    <link rel="apple-touch-icon" href="assets/apple-touch-icon.png?v=20261213b">
    <title data-site-i18n-en="Privacy policy | Scénarisation" data-site-i18n-fr="Politique de confidentialité | Scénarisation">Politique de confidentialité | Scénarisation</title>
    <?php render_theme_boot_script(); ?>
    <?php render_legal_language_boot(); ?>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.2/css/all.min.css" referrerpolicy="no-referrer">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link rel="stylesheet" href="css/interface.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-ui.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-pages.css?v=20261124-rem">
<?php render_refined_styles(); ?>
</head>
<body class="legal-page">
<?php render_site_nav('privacy'); ?>
<main class="legal-shell">
    <article class="legal-card" lang="fr">
        <h1>Politique de confidentialité</h1>
        <p class="legal-updated"><strong>Dernière mise à jour&nbsp;: <time datetime="2026-09-10">10 septembre 2026</time></strong></p>

        <p class="legal-lead">Cette politique explique quelles données sont traitées lors de l’utilisation de Scénarisation, pour quelles finalités, pendant combien de temps et quels sont vos droits.</p>

        <h2>Responsable du traitement</h2>
        <p>Le responsable du traitement est <strong>Yann Houry</strong>, éditeur de Scénarisation. Pour toute question relative à vos données personnelles ou pour exercer vos droits, utilisez la <a href="https://www.ralentirtravaux.com/contact/contact.php" rel="noopener noreferrer">page de contact de Ralentir Travaux</a>.</p>

        <h2>Données traitées et finalités</h2>

        <h3>Navigation, fonctionnement et sécurité</h3>
        <p>À chaque requête, l’infrastructure d’hébergement reçoit les informations techniques nécessaires à la transmission de la page, notamment l’adresse IP, la date et l’heure ainsi que la ressource demandée. OVHcloud peut enregistrer certaines de ces informations dans les journaux techniques de l’hébergement, avec notamment le type de navigateur transmis par le navigateur.</p>
        <p>Scénarisation ne constitue pas de journal de navigation propre et n’utilise pas l’adresse IP pour suivre ses visiteurs. Pour limiter les inscriptions automatisées et les demandes répétées d’emails de vérification, le service conserve des compteurs temporaires associés à des empreintes cryptographiques de l’adresse IP et de l’adresse email. Ces empreintes sont calculées avec une clé secrète ; les adresses brutes ne sont pas enregistrées dans ces compteurs. Les fenêtres de limitation durent 15 minutes pour l’adresse IP et une heure pour l’adresse email. Les compteurs expirés sont supprimés lors de la prochaine tentative soumise à cette protection. Lors de certaines opérations sensibles, l’application vérifie uniquement l’en-tête <code>Origin</code> ou <code>Referer</code>, lorsqu’il est disponible, afin de s’assurer que la requête provient du site. Certaines erreurs techniques peuvent également être consignées dans le journal du serveur.</p>
        <p>Ces traitements reposent sur l’intérêt légitime de l’éditeur à assurer le fonctionnement, la sécurité et le diagnostic technique du service.</p>

        <h3>Création et gestion d’un compte</h3>
        <p>La création d’un compte entraîne l’enregistrement du nom d’utilisateur choisi, de l’adresse électronique, du mot de passe sous forme hachée, du rôle et de l’état du compte, ainsi que des dates de création, de vérification de l’adresse et de dernière connexion. La date d’acceptation et la version acceptée sont également conservées avec le compte afin de documenter cet accord.</p>
        <p>Des jetons temporaires, enregistrés sous forme hachée, sont utilisés pour vérifier l’adresse électronique et réinitialiser le mot de passe. Ces données servent à créer et sécuriser le compte, permettre la connexion, envoyer les messages indispensables au service et administrer les accès. Leur traitement est nécessaire à l’exécution du service demandé par l’utilisateur.</p>
        <p>Le nom d’utilisateur, l’adresse électronique et le mot de passe sont obligatoires pour créer un compte. L’application reste consultable sans compte, mais la sauvegarde sur le serveur, la publication et certaines fonctions de gestion ne sont alors pas disponibles.</p>

        <h3>Vérification anti-robot</h3>
        <p>Les formulaires d’inscription et de renvoi d’un email de vérification utilisent Cloudflare Turnstile pour limiter les abus automatisés. Cloudflare reçoit les informations techniques nécessaires à cette vérification, notamment l’adresse IP et des informations relatives au navigateur et à l’appareil. Le serveur vérifie ensuite un jeton temporaire auprès de Cloudflare avant d’autoriser la demande. L’application ne transmet ni le mot de passe, ni l’adresse email, ni le contenu des scénarios à cette API de vérification et ne conserve pas les jetons Turnstile dans sa base de données.</p>
        <p>Ce traitement répond à l’intérêt légitime de l’éditeur de sécuriser les comptes et de prévenir les envois abusifs. Pour les modalités du traitement effectué par Cloudflare, consultez sa <a href="https://www.cloudflare.com/fr-fr/privacypolicy/" rel="noopener noreferrer">politique de confidentialité</a>.</p>

        <h3>Scénarios pédagogiques enregistrés</h3>
        <p>Lorsque vous sauvegardez un scénario dans votre compte, le serveur conserve son titre, son contenu structuré, ses métadonnées pédagogiques, ses dates de création et de mise à jour, ainsi que son rattachement à votre compte. Ces données servent à enregistrer, retrouver, modifier, importer et exporter vos travaux.</p>
        <p>Le contenu d’un scénario est librement saisi par son auteur. Il ne doit pas contenir de données personnelles ou sensibles concernant des élèves, collègues ou tiers, sauf si l’auteur dispose d’une base légale et des autorisations nécessaires. Scénarisation n’est pas conçu comme un dossier scolaire ni comme un outil de suivi individuel des élèves.</p>

        <h3>Partage et publication</h3>
        <p>Lorsque vous publiez un scénario, le serveur enregistre un identifiant de partage, son état de publication, la licence Creative Commons choisie et la date d’inscription au catalogue.</p>
        <ul>
            <li>Un scénario publié <strong>par lien</strong> devient accessible à toute personne qui possède ce lien.</li>
            <li>Un scénario ajouté au <strong>catalogue public</strong> rend également visibles son contenu, son titre, sa description, le nom d’utilisateur de son auteur, sa date de mise à jour et la licence choisie.</li>
        </ul>
        <p>La publication est facultative et résulte de l’action de l’utilisateur. Un scénario peut être retiré du catalogue ou dépublié depuis le compte. Des copies déjà téléchargées ou réutilisées par des tiers peuvent toutefois subsister.</p>

        <h3>Jetons de ligne de commande</h3>
        <p>Si vous créez un jeton pour le CLI <code>scenarisation</code>, le serveur conserve son nom, son empreinte cryptographique, un préfixe permettant de l’identifier, sa date de création, sa dernière date d’utilisation et, le cas échéant, sa date de révocation. Le jeton complet n’est affiché qu’au moment de sa création.</p>

        <h3>Retours sur l’application</h3>
        <p>Le bouton d’avis permet d’enregistrer une appréciation, un commentaire facultatif, la page consultée, la langue de l’interface et la date de l’envoi. Le retour n’est pas rattaché au compte de l’utilisateur. Il sert exclusivement à comprendre la satisfaction générale et à améliorer Scénarisation.</p>
        <p>Pour limiter les envois automatisés, l’application produit une empreinte technique pseudonyme à partir de l’adresse IP et du type de navigateur. L’adresse IP et le type de navigateur ne sont pas conservés dans la base de retours. L’empreinte change chaque jour et est effacée des retours après 24 heures.</p>

        <h3>Préférences et brouillon dans le navigateur</h3>
        <p>Scénarisation utilise le stockage local du navigateur pour mémoriser la langue, le mode d’affichage (clair, chaud ou sombre), la taille et l’espacement du texte, la réduction des animations et le scénario en cours d’édition. Le brouillon est séparé entre l’espace invité et le compte connecté. Ces informations restent normalement sur l’appareil jusqu’à leur remplacement ou leur suppression depuis les réglages du navigateur.</p>

        <h2>Cookies et traceurs</h2>
        <p>Un cookie de session est utilisé pour maintenir la connexion, protéger l’accès au compte, sécuriser les requêtes et délivrer le jeton temporaire du formulaire d’avis. Il est configuré pour ne pas être accessible au JavaScript, n’est envoyé que sur une connexion sécurisée lorsque HTTPS est actif, et expire à la fermeture du navigateur. Il est strictement nécessaire au service.</p>
        <p>Les éléments enregistrés dans le stockage local servent aux préférences d’interface, à la sauvegarde locale demandée par l’utilisateur et au fonctionnement de l’éditeur. Ils ne sont pas utilisés pour établir un profil publicitaire.</p>
        <p><strong>Scénarisation n’intègre aucun outil de mesure d’audience, réseau publicitaire ou traceur de profilage.</strong></p>

        <h2>Services externes et transferts</h2>
        <p>Le site charge certaines ressources techniques depuis des services externes&nbsp;:</p>
        <ul>
            <li><a href="https://fonts.google.com/" rel="noopener noreferrer">Google Fonts</a> pour les polices d’interface&nbsp;;</li>
            <li><a href="https://cdnjs.com/" rel="noopener noreferrer">cdnjs, opéré par Cloudflare</a>, pour les icônes Font Awesome et, lors de certaines opérations d’import Excel, la bibliothèque SheetJS&nbsp;;</li>
            <li>Cloudflare Turnstile pour la vérification anti-robot des formulaires de compte concernés&nbsp;;</li>
            <li><a href="https://www.ovhcloud.com/" rel="noopener noreferrer">OVHcloud</a> pour l’hébergement du site et de sa base de données.</li>
        </ul>
        <p>Ces prestataires peuvent recevoir l’adresse IP, l’adresse de la ressource demandée et des informations techniques nécessaires à sa transmission. Selon leur organisation, certaines données techniques peuvent être traitées hors de l’Espace économique européen avec les garanties prévues par leurs politiques. Consultez les politiques de confidentialité de <a href="https://policies.google.com/privacy?hl=fr" rel="noopener noreferrer">Google</a>, de <a href="https://www.cloudflare.com/fr-fr/privacypolicy/" rel="noopener noreferrer">Cloudflare</a> et d’<a href="https://www.ovhcloud.com/fr/personal-data-protection/" rel="noopener noreferrer">OVHcloud</a>.</p>
        <p>Lorsque vous ouvrez un lien ajouté à un scénario ou suivez un lien vers un autre site, la politique de confidentialité de ce service externe s’applique.</p>

        <h2>Destinataires</h2>
        <p>Les données des comptes et des scénarios sont accessibles à Yann Houry et, lorsque cela est nécessaire à l’administration technique, aux administrateurs autorisés de Scénarisation. Les appréciations et commentaires transmis par le formulaire d’avis sont également consultables par ces administrateurs. OVHcloud peut traiter ces données pour assurer l’hébergement. Les prestataires externes cités ci-dessus ne reçoivent que les informations techniques nécessaires lorsque leurs ressources sont appelées.</p>
        <p>Les données des comptes et des scénarios privés ne sont ni vendues, ni louées, ni utilisées à des fins publicitaires.</p>

        <h2>Durées de conservation</h2>
        <ul>
            <li><strong>Compte et scénarios enregistrés&nbsp;:</strong> jusqu’à la suppression du scénario ou du compte par son titulaire, ou par un administrateur habilité lorsque la gestion du service l’exige. La suppression du compte entraîne celle des scénarios et des jetons CLI associés.</li>
            <li><strong>Lien de vérification de l’adresse électronique&nbsp;:</strong> validité de 24 heures. Son empreinte peut rester associée au compte jusqu’à sa validation, son remplacement ou la suppression du compte.</li>
            <li><strong>Lien de réinitialisation du mot de passe&nbsp;:</strong> validité d’une heure. Son empreinte est supprimée lors de son utilisation et peut sinon rester associée au compte jusqu’à son remplacement ou la suppression du compte.</li>
            <li><strong>Jeton CLI&nbsp;:</strong> jusqu’à sa révocation ou la suppression du compte. Les informations relatives à un jeton révoqué peuvent rester associées au compte à des fins de sécurité jusqu’à la suppression de celui-ci.</li>
            <li><strong>Scénario public&nbsp;:</strong> jusqu’à sa dépublication, son retrait du catalogue ou la suppression du scénario ou du compte.</li>
            <li><strong>Compteurs anti-abus des comptes&nbsp;:</strong> validité de 15 minutes à une heure ; suppression à la prochaine tentative protégée suivant leur expiration.</li>
            <li><strong>Retours sur l’application&nbsp;:</strong> 24 mois au maximum. L’empreinte technique utilisée contre les envois abusifs est effacée après 24 heures.</li>
            <li><strong>Stockage local&nbsp;:</strong> jusqu’à son remplacement ou sa suppression dans le navigateur.</li>
            <li><strong>Journaux techniques&nbsp;:</strong> selon les durées nécessaires à la sécurité et au diagnostic, ainsi que les durées appliquées par l’hébergeur.</li>
        </ul>

        <h2>Sécurité</h2>
        <p>Les mots de passe sont enregistrés sous forme hachée. Les liens de vérification, de réinitialisation et les jetons CLI sont conservés sous forme d’empreintes cryptographiques. Les sessions utilisent des paramètres de protection adaptés et les opérations sensibles font l’objet de contrôles d’origine et d’autorisation.</p>
        <p>Aucun système ne pouvant garantir une sécurité absolue, chaque utilisateur doit choisir un mot de passe robuste, conserver ses jetons CLI secrets et révoquer sans délai tout jeton suspect.</p>

        <h2>Vos droits</h2>
        <p>Selon le traitement concerné et la réglementation applicable, vous pouvez demander l’accès à vos données, leur rectification ou leur effacement, la limitation de leur traitement, leur portabilité, ou vous opposer à certains traitements. Vous pouvez modifier les informations du compte, supprimer vos scénarios, révoquer vos jetons et supprimer votre compte depuis l’espace personnel.</p>
        <p>Un retour anonyme n’étant pas rattaché à un compte, son identification pour répondre à une demande d’accès ou d’effacement peut être impossible sans indications précises sur sa date, sa page et son contenu. Pour toute demande, utilisez la <a href="https://www.ralentirtravaux.com/contact/contact.php" rel="noopener noreferrer">page de contact</a>. Une vérification raisonnable de l’identité du demandeur peut être nécessaire. Vous pouvez également adresser une réclamation à la <a href="https://www.cnil.fr/" rel="noopener noreferrer">Commission nationale de l’informatique et des libertés (CNIL)</a>.</p>

        <h2>Mise à jour</h2>
        <p>Cette politique peut évoluer avec les fonctionnalités de Scénarisation, les services utilisés ou la réglementation. La date de sa dernière mise à jour est indiquée en haut de la page.</p>
    </article>

    <article class="legal-card" lang="en">
        <h1>Privacy policy</h1>
        <p class="legal-updated"><strong>Last updated: <time datetime="2026-09-10">10 September 2026</time></strong></p>
        <p class="legal-updated">This English translation is provided for convenience. In case of discrepancy, the French version prevails.</p>

        <p class="legal-lead">This policy explains what data is processed when you use Scénarisation, for what purposes, for how long, and what your rights are.</p>

        <h2>Data controller</h2>
        <p>The data controller is <strong>Yann Houry</strong>, publisher of Scénarisation. For any question about your personal data or to exercise your rights, use the <a href="https://www.ralentirtravaux.com/contact/contact.php" rel="noopener noreferrer">Ralentir Travaux contact page</a>.</p>

        <h2>Data processed and purposes</h2>

        <h3>Browsing, operation and security</h3>
        <p>With each request, the hosting infrastructure receives the technical information needed to deliver the page, including the IP address, the date and time, and the requested resource. OVHcloud may record some of this information in the hosting’s technical logs, together with the browser type sent by the browser.</p>
        <p>Scénarisation keeps no browsing log of its own and does not use IP addresses to track its visitors. To limit automated sign-ups and repeated requests for verification emails, the service keeps temporary counters linked to cryptographic fingerprints of the IP address and the email address. These fingerprints are computed with a secret key; the raw addresses are not stored in these counters. The limitation windows last 15 minutes for the IP address and one hour for the email address. Expired counters are deleted at the next attempt subject to this protection. For some sensitive operations, the application only checks the <code>Origin</code> or <code>Referer</code> header, when available, to make sure the request comes from the site. Some technical errors may also be recorded in the server log.</p>
        <p>This processing is based on the publisher’s legitimate interest in ensuring the operation, security and technical troubleshooting of the service.</p>

        <h3>Creating and managing an account</h3>
        <p>Creating an account records the chosen username, the email address, the password in hashed form, the role and status of the account, and the dates of creation, address verification and last sign-in. The date of acceptance and the accepted version of the terms are also kept with the account to document this agreement.</p>
        <p>Temporary tokens, stored in hashed form, are used to verify the email address and reset the password. This data is used to create and secure the account, allow sign-in, send the messages the service requires and manage access. Its processing is necessary to provide the service requested by the user.</p>
        <p>The username, email address and password are required to create an account. The application can still be used without an account, but saving to the server, publishing and some management features are then unavailable.</p>

        <h3>Anti-bot check</h3>
        <p>The sign-up form and the form for resending a verification email use Cloudflare Turnstile to limit automated abuse. Cloudflare receives the technical information needed for this check, including the IP address and information about the browser and device. The server then verifies a temporary token with Cloudflare before allowing the request. The application sends neither the password, nor the email address, nor the content of scenarios to this verification API, and does not keep Turnstile tokens in its database.</p>
        <p>This processing is based on the publisher’s legitimate interest in securing accounts and preventing abusive submissions. For details of the processing carried out by Cloudflare, see its <a href="https://www.cloudflare.com/privacypolicy/" rel="noopener noreferrer">privacy policy</a>.</p>

        <h3>Saved learning scenarios</h3>
        <p>When you save a scenario to your account, the server keeps its title, its structured content, its pedagogical metadata, its creation and update dates, and its link to your account. This data is used to save, find, edit, import and export your work.</p>
        <p>The content of a scenario is freely entered by its author. It must not contain personal or sensitive data about learners, colleagues or third parties, unless the author has a legal basis and the necessary authorisations. Scénarisation is not designed as a school record or as a tool for monitoring individual learners.</p>

        <h3>Sharing and publishing</h3>
        <p>When you publish a scenario, the server records a sharing identifier, its publication status, the chosen Creative Commons licence and the date it was added to the catalogue.</p>
        <ul>
            <li>A scenario published <strong>by link</strong> becomes accessible to anyone who has the link.</li>
            <li>A scenario added to the <strong>public catalogue</strong> also makes visible its content, title, description, its author’s username, its update date and the chosen licence.</li>
        </ul>
        <p>Publishing is optional and results from the user’s own action. A scenario can be removed from the catalogue or unpublished from the account. Copies already downloaded or reused by third parties may nevertheless remain.</p>

        <h3>Command-line tokens</h3>
        <p>If you create a token for the <code>scenarisation</code> CLI, the server keeps its name, its cryptographic fingerprint, a prefix used to identify it, its creation date, its last use date and, where applicable, its revocation date. The full token is shown only when it is created.</p>

        <h3>Feedback on the application</h3>
        <p>The feedback button records a rating, an optional comment, the page viewed, the interface language and the date it was sent. Feedback is not linked to the user’s account. It is used solely to understand overall satisfaction and improve Scénarisation.</p>
        <p>To limit automated submissions, the application generates a pseudonymous technical fingerprint from the IP address and the browser type. The IP address and browser type are not kept in the feedback database. The fingerprint changes every day and is erased from feedback after 24 hours.</p>

        <h3>Preferences and draft in the browser</h3>
        <p>Scénarisation uses the browser’s local storage to remember the language, the display mode (light, warm or dark), text size and spacing, reduced motion and the scenario being edited. The draft is kept separately for the guest space and the signed-in account. This information normally stays on the device until it is replaced or deleted from the browser settings.</p>

        <h2>Cookies and trackers</h2>
        <p>A session cookie is used to keep you signed in, protect access to the account, secure requests and issue the temporary token for the feedback form. It is configured to be inaccessible to JavaScript, is sent only over a secure connection when HTTPS is active, and expires when the browser is closed. It is strictly necessary for the service.</p>
        <p>Items saved in local storage are used for interface preferences, the local saving requested by the user and the operation of the editor. They are not used to build an advertising profile.</p>
        <p><strong>Scénarisation includes no audience measurement tool, advertising network or profiling tracker.</strong></p>

        <h2>External services and transfers</h2>
        <p>The site loads some technical resources from external services:</p>
        <ul>
            <li><a href="https://fonts.google.com/" rel="noopener noreferrer">Google Fonts</a> for the interface fonts;</li>
            <li><a href="https://cdnjs.com/" rel="noopener noreferrer">cdnjs, operated by Cloudflare</a>, for the Font Awesome icons and, for some Excel import operations, the SheetJS library;</li>
            <li>Cloudflare Turnstile for the anti-bot check on the relevant account forms;</li>
            <li><a href="https://www.ovhcloud.com/" rel="noopener noreferrer">OVHcloud</a> for hosting the site and its database.</li>
        </ul>
        <p>These providers may receive the IP address, the address of the requested resource and the technical information needed to deliver it. Depending on their organisation, some technical data may be processed outside the European Economic Area with the safeguards set out in their policies. See the privacy policies of <a href="https://policies.google.com/privacy?hl=en" rel="noopener noreferrer">Google</a>, <a href="https://www.cloudflare.com/privacypolicy/" rel="noopener noreferrer">Cloudflare</a> and <a href="https://www.ovhcloud.com/en/personal-data-protection/" rel="noopener noreferrer">OVHcloud</a>.</p>
        <p>When you open a link added to a scenario or follow a link to another site, that external service’s privacy policy applies.</p>

        <h2>Recipients</h2>
        <p>Account and scenario data is accessible to Yann Houry and, where necessary for technical administration, to authorised Scénarisation administrators. Ratings and comments sent through the feedback form can also be viewed by these administrators. OVHcloud may process this data to provide hosting. The external providers listed above only receive the technical information they need when their resources are requested.</p>
        <p>Account data and private scenarios are not sold, rented or used for advertising.</p>

        <h2>Retention periods</h2>
        <ul>
            <li><strong>Account and saved scenarios:</strong> until the scenario or account is deleted by its holder, or by an authorised administrator when managing the service requires it. Deleting the account deletes the associated scenarios and CLI tokens.</li>
            <li><strong>Email verification link:</strong> valid for 24 hours. Its fingerprint may remain linked to the account until it is validated, replaced or the account is deleted.</li>
            <li><strong>Password reset link:</strong> valid for one hour. Its fingerprint is deleted when it is used and may otherwise remain linked to the account until it is replaced or the account is deleted.</li>
            <li><strong>CLI token:</strong> until it is revoked or the account is deleted. Information about a revoked token may remain linked to the account for security purposes until the account is deleted.</li>
            <li><strong>Public scenario:</strong> until it is unpublished, removed from the catalogue, or the scenario or account is deleted.</li>
            <li><strong>Account anti-abuse counters:</strong> valid for 15 minutes to one hour; deleted at the next protected attempt after they expire.</li>
            <li><strong>Feedback on the application:</strong> 24 months at most. The technical fingerprint used against abusive submissions is erased after 24 hours.</li>
            <li><strong>Local storage:</strong> until it is replaced or deleted in the browser.</li>
            <li><strong>Technical logs:</strong> for the periods required for security and troubleshooting, and the periods applied by the host.</li>
        </ul>

        <h2>Security</h2>
        <p>Passwords are stored in hashed form. Verification links, reset links and CLI tokens are stored as cryptographic fingerprints. Sessions use appropriate protection settings, and sensitive operations are subject to origin and authorisation checks.</p>
        <p>As no system can guarantee absolute security, every user should choose a strong password, keep their CLI tokens secret and immediately revoke any suspicious token.</p>

        <h2>Your rights</h2>
        <p>Depending on the processing concerned and the applicable regulations, you may request access to your data, its rectification or erasure, the restriction of its processing or its portability, or object to certain processing. You can change your account information, delete your scenarios, revoke your tokens and delete your account from your personal space.</p>
        <p>Since anonymous feedback is not linked to an account, it may be impossible to identify it in response to an access or erasure request without precise details of its date, page and content. For any request, use the <a href="https://www.ralentirtravaux.com/contact/contact.php" rel="noopener noreferrer">contact page</a>. Reasonable verification of the requester’s identity may be necessary. You may also lodge a complaint with the French data protection authority, the <a href="https://www.cnil.fr/en" rel="noopener noreferrer">Commission nationale de l’informatique et des libertés (CNIL)</a>.</p>

        <h2>Updates</h2>
        <p>This policy may change with Scénarisation’s features, the services used or the regulations. The date of its last update is shown at the top of the page.</p>
    </article>
</main>
<?php render_site_footer(); ?>
</body>
</html>
