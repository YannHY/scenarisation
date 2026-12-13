<?php
declare(strict_types=1);
require_once __DIR__ . '/lib/account-protection.php';

app_start_session();

$error = '';
try {
    $db = app_db();
    if (is_admin_seed_needed($db)) {
        header('Location: setup_admin.php');
        exit;
    }

    if (current_user()) {
        header('Location: designer.php');
        exit;
    }
} catch (Throwable $e) {
    $db = null;
    $error = 'Le stockage utilisateur n’a pas pu être initialisé. Vérifiez la configuration ou les droits d’écriture du dossier data/.';
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    require_same_origin_post();
    $username = sanitize_username(account_post_string('username'));
    $email = trim(account_post_string('email'));
    $password = account_post_string('password');

    if ($db === null) {
        $error = 'Le stockage utilisateur n’est pas disponible pour le moment.';
    } elseif (($protectionError = account_protection_error($db, 'signup', $email)) !== '') {
        $error = $protectionError;
    } elseif (($_POST['accept_terms'] ?? null) !== '1') {
        $error = 'Vous devez accepter les conditions générales d’utilisation pour créer un compte.';
    } elseif ($username === '' || $email === '' || $password === '') {
        $error = 'Nom d’utilisateur, email et mot de passe requis.';
    } elseif (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $error = 'Adresse email invalide.';
    } elseif (strlen($password) < 8) {
        $error = 'Le mot de passe doit contenir au moins 8 caractères.';
    } else {
        try {
            $token = bin2hex(random_bytes(32));
            $stmt = $db->prepare("INSERT INTO users (
                username,
                email,
                password_hash,
                role,
                status,
                email_verification_token_hash,
                email_verification_expires_at,
                terms_accepted_at,
                terms_version
            ) VALUES (?, ?, ?, 'designer', 'active', ?, ?, CURRENT_TIMESTAMP, ?)");
            $stmt->execute([
                $username,
                $email,
                password_hash($password, PASSWORD_DEFAULT),
                hash('sha256', $token),
                time() + EMAIL_VERIFICATION_TTL_SECONDS,
                TERMS_VERSION,
            ]);

            $userId = (int)$db->lastInsertId();
            $sent = send_email_verification_message($email, $username, $token, account_request_language());
            if ($sent) {
                mark_email_verification_sent($db, $userId);
            }
            app_start_session();
            $_SESSION['pending_verification_email'] = $email;
            header('Location: verify-email.php?sent=' . ($sent ? '1' : '0'));
            exit;
        } catch (PDOException) {
            $error = 'Impossible de créer ce compte (email ou nom déjà utilisé ?).';
        } catch (Throwable) {
            $error = 'Le compte a été créé, mais le lien de vérification n’a pas pu être préparé. Essayez de le renvoyer depuis la page de connexion.';
        }
    }
}
?>
<!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <link rel="icon" href="assets/favicon.svg?v=20260906-scenarisation" type="image/svg+xml" sizes="any">
    <link rel="apple-touch-icon" href="assets/apple-touch-icon.png?v=20261213b">
    <title data-site-i18n-en="Create an account | Scénarisation" data-site-i18n-fr="Créer un compte | Scénarisation">Créer un compte | Scénarisation</title>
    <?php render_theme_boot_script(); ?>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.2/css/all.min.css" referrerpolicy="no-referrer">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link rel="stylesheet" href="css/interface.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-ui.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-pages.css?v=20261124-rem">
<?php render_refined_styles(); ?>
</head>
<body class="signup-page">
<?php render_site_nav('signup'); ?>
<main class="account-shell with-nav">
    <section class="account-card">
        <h1 data-site-i18n-en="Create an account" data-site-i18n-fr="Créer un compte">Créer un compte</h1>
        <p class="account-copy" data-site-i18n-en="Sign up with a valid email address. A verification link will be sent to you before you first sign in." data-site-i18n-fr="Inscrivez-vous avec une adresse email valide. Un lien de vérification vous sera envoyé avant votre première connexion.">Inscrivez-vous avec une adresse email valide. Un lien de vérification vous sera envoyé avant votre première connexion.</p>
        <form method="post" class="account-form">
            <label for="username" data-site-i18n-en="Username" data-site-i18n-fr="Nom d’utilisateur">Nom d’utilisateur</label>
            <input id="username" name="username" type="text" required autocomplete="nickname">
            <label for="email">Email</label>
            <input id="email" name="email" type="email" required autocomplete="username" placeholder="nom@exemple.com" data-site-i18n-attr="placeholder" data-site-i18n-en="name@example.com" data-site-i18n-fr="nom@exemple.com">
            <label for="password" data-site-i18n-en="Password" data-site-i18n-fr="Mot de passe">Mot de passe</label>
            <input id="password" name="password" type="password" minlength="8" required autocomplete="new-password">
            <label class="account-terms" for="accept_terms">
                <input id="accept_terms" name="accept_terms" type="checkbox" value="1" required<?= ($_POST['accept_terms'] ?? null) === '1' ? ' checked' : '' ?>>
                <span><span data-site-i18n-en="I accept the" data-site-i18n-fr="J’accepte les">J’accepte les</span> <a href="conditions-utilisation.php" target="_blank" rel="noopener" data-site-i18n-en="terms of use" data-site-i18n-fr="conditions générales d’utilisation">conditions générales d’utilisation</a>.</span>
            </label>
            <?php render_account_protection('signup'); ?>
            <?php render_account_language_field(); ?>
            <button type="submit"<?= !account_turnstile_ready() ? ' disabled' : '' ?> data-site-i18n-en="Create my account" data-site-i18n-fr="Créer mon compte">Créer mon compte</button>
        </form>
        <p class="account-privacy-notice"><span data-site-i18n-en="The information entered is required to create and secure the account. See the" data-site-i18n-fr="Les informations saisies sont nécessaires à la création et à la sécurisation du compte. Consultez la">Les informations saisies sont nécessaires à la création et à la sécurisation du compte. Consultez la</span> <a href="politique-confidentialite.php" data-site-i18n-en="privacy policy" data-site-i18n-fr="politique de confidentialité">politique de confidentialité</a> <span data-site-i18n-en="to learn how it is used and what your rights are." data-site-i18n-fr="pour connaître leur utilisation et vos droits.">pour connaître leur utilisation et vos droits.</span></p>
        <?php if ($error !== ''): ?>
            <p class="account-message error" <?= account_i18n_attributes($error) ?>><?= h($error) ?></p>
        <?php endif; ?>
        <div class="signup-login-action">
            <a class="signup-login-link" href="login.php">
                <i class="fa-solid fa-right-to-bracket" aria-hidden="true"></i>
                <span data-site-i18n-en="I already have an account" data-site-i18n-fr="J’ai déjà un compte">J’ai déjà un compte</span>
            </a>
        </div>
    </section>
</main>
<?php render_site_footer(); ?>
</body>
</html>
