<?php
declare(strict_types=1);
require_once __DIR__ . '/lib/account-i18n.php';

$message = '';
$error = '';
$email = '';

try {
    $db = app_db();
} catch (Throwable) {
    $db = null;
    $error = 'Le stockage utilisateur n’est pas disponible pour le moment.';
}

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST') {
    require_same_origin_post();
    $email = trim((string)($_POST['email'] ?? ''));

    if ($db === null) {
        $error = 'Le stockage utilisateur n’est pas disponible pour le moment.';
    } elseif (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $error = 'Saisissez une adresse email valide.';
    } else {
        $stmt = $db->prepare("SELECT id, username, email, status, password_reset_sent_at
            FROM users
            WHERE email = ?
            LIMIT 1");
        $stmt->execute([$email]);
        $account = $stmt->fetch();

        if ($account
            && (string)$account['status'] === 'active'
            && (int)($account['password_reset_sent_at'] ?? 0) <= time() - PASSWORD_RESET_RESEND_DELAY_SECONDS
        ) {
            try {
                $token = create_password_reset_token($db, (int)$account['id']);
                if (!send_password_reset_message((string)$account['email'], (string)$account['username'], $token, account_request_language())) {
                    error_log('Scénarisation : échec d’envoi d’un email de réinitialisation pour le compte ' . (int)$account['id'] . '.');
                }
            } catch (Throwable $exception) {
                error_log('Scénarisation : échec de préparation d’une réinitialisation de mot de passe : ' . $exception->getMessage());
            }
        }

        // La réponse reste identique, que l'adresse existe ou non, afin de ne
        // pas permettre l'énumération des comptes.
        $message = 'Si un compte actif correspond à cette adresse, un lien de réinitialisation vient de lui être envoyé. Pensez à vérifier les courriers indésirables.';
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
    <title data-site-i18n-en="Forgot password | Scénarisation" data-site-i18n-fr="Mot de passe oublié | Scénarisation">Mot de passe oublié | Scénarisation</title>
    <?php render_theme_boot_script(); ?>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.2/css/all.min.css" referrerpolicy="no-referrer">
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link rel="stylesheet" href="css/interface.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-ui.css?v=20261124-rem">
    <link rel="stylesheet" href="css/account-pages.css?v=20261124-rem">
<?php render_refined_styles(); ?>
</head>
<body class="login-page forgot-password-page">
<?php render_site_nav('forgot_password'); ?>
<main class="account-shell with-nav">
    <section class="account-card">
        <h1 data-site-i18n-en="Forgot password" data-site-i18n-fr="Mot de passe oublié">Mot de passe oublié</h1>
        <p class="account-copy" data-site-i18n-en="Enter the email address of your account. You will receive a link, valid for one hour, to choose a new password." data-site-i18n-fr="Indiquez l’adresse email de votre compte. Vous recevrez un lien valable pendant une heure pour choisir un nouveau mot de passe.">Indiquez l’adresse email de votre compte. Vous recevrez un lien valable pendant une heure pour choisir un nouveau mot de passe.</p>

        <?php if ($message !== ''): ?>
            <p class="account-message success" role="status" <?= account_i18n_attributes($message) ?>><?= h($message) ?></p>
        <?php endif; ?>
        <?php if ($error !== ''): ?>
            <p class="account-message error" role="alert" <?= account_i18n_attributes($error) ?>><?= h($error) ?></p>
        <?php endif; ?>

        <?php if ($message === ''): ?>
            <form method="post" class="account-form">
                <label for="email">Email</label>
                <input id="email" name="email" type="email" required autocomplete="email" value="<?= h($email) ?>">
                <?php render_account_language_field(); ?>
                <button type="submit" data-site-i18n-en="Send the link" data-site-i18n-fr="Envoyer le lien">Envoyer le lien</button>
            </form>
            <p class="account-footer"><a href="login.php" data-site-i18n-en="Back to sign in" data-site-i18n-fr="Revenir à la connexion">Revenir à la connexion</a></p>
        <?php endif; ?>
    </section>
</main>
<?php render_site_footer(); ?>
</body>
</html>
