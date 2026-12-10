<?php
declare(strict_types=1);
require_once __DIR__ . '/bootstrap.php';

// Account pages are rendered in French and switched to English in the browser
// by the shared navigation, which reads the data-site-i18n-* attributes.
function account_i18n_attributes(string $french, ?string $english = null): string
{
    static $translations = [
        // Storage and form protection
        'Le stockage utilisateur n’a pas pu être initialisé. Vérifiez la configuration ou les droits d’écriture du dossier data/.' => 'User storage could not be initialised. Check the configuration or the write permissions of the data/ folder.',
        'Le stockage utilisateur n’est pas disponible pour le moment.' => 'User storage is not available at the moment.',
        'Le formulaire a expiré ou n’est pas valide. Rechargez la page puis réessayez.' => 'The form has expired or is invalid. Reload the page and try again.',
        'La vérification de sécurité est temporairement indisponible. Réessayez plus tard.' => 'The security check is temporarily unavailable. Try again later.',
        'Trop de tentatives. Patientez avant de réessayer (jusqu’à une heure pour une même adresse email).' => 'Too many attempts. Wait before trying again (up to one hour for the same email address).',
        'La vérification anti-robot a échoué ou a expiré. Effectuez une nouvelle vérification puis réessayez.' => 'The anti-bot check failed or expired. Complete the check again and retry.',
        // Sign-up
        'Vous devez accepter les conditions générales d’utilisation pour créer un compte.' => 'You must accept the terms of use to create an account.',
        'Nom d’utilisateur, email et mot de passe requis.' => 'Username, email and password are required.',
        'Adresse email invalide.' => 'Invalid email address.',
        'Le mot de passe doit contenir au moins 8 caractères.' => 'The password must be at least 8 characters long.',
        'Impossible de créer ce compte (email ou nom déjà utilisé ?).' => 'This account could not be created (email or username already in use?).',
        'Le compte a été créé, mais le lien de vérification n’a pas pu être préparé. Essayez de le renvoyer depuis la page de connexion.' => 'The account was created, but the verification link could not be prepared. Try resending it from the sign-in page.',
        // Sign-in
        'Merci de renseigner l’email et le mot de passe.' => 'Please enter your email and password.',
        'Identifiants invalides.' => 'Invalid credentials.',
        'Votre adresse email doit être vérifiée avant la première connexion.' => 'Your email address must be verified before you first sign in.',
        // Email verification
        'Ce lien de vérification est invalide.' => 'This verification link is invalid.',
        'Ce lien est invalide ou a déjà été utilisé. Si votre adresse a déjà été confirmée, essayez de vous connecter.' => 'This link is invalid or has already been used. If your address has already been confirmed, try signing in.',
        'Votre adresse email est déjà vérifiée. Vous pouvez vous connecter.' => 'Your email address is already verified. You can sign in.',
        'Ce lien a expiré. Vous pouvez en demander un nouveau ci-dessous.' => 'This link has expired. You can request a new one below.',
        'Votre adresse email est vérifiée. Vous pouvez maintenant vous connecter.' => 'Your email address is verified. You can now sign in.',
        'Saisissez une adresse email valide.' => 'Enter a valid email address.',
        'Si ce compte attend une vérification, un nouvel email va lui être envoyé.' => 'If this account is awaiting verification, a new email will be sent to it.',
        'Un email vient déjà d’être envoyé. Patientez une minute avant de réessayer.' => 'An email has just been sent. Wait a minute before trying again.',
        'Un nouveau lien de vérification vient de vous être envoyé.' => 'A new verification link has been sent to you.',
        'L’email n’a pas pu être envoyé. Vérifiez la configuration d’envoi du serveur puis réessayez.' => 'The email could not be sent. Check the server’s mail configuration and try again.',
        'Le nouveau lien de vérification n’a pas pu être créé. Réessayez plus tard.' => 'The new verification link could not be created. Try again later.',
        'Un lien de vérification valable 24 heures vient de vous être envoyé.' => 'A verification link valid for 24 hours has been sent to you.',
        'Le compte a été créé, mais l’email n’a pas pu être envoyé. Vous pouvez réessayer ci-dessous.' => 'The account was created, but the email could not be sent. You can try again below.',
        // Password reset
        'Si un compte actif correspond à cette adresse, un lien de réinitialisation vient de lui être envoyé. Pensez à vérifier les courriers indésirables.' => 'If an active account matches this address, a reset link has been sent to it. Remember to check your spam folder.',
        'Ce lien de réinitialisation est invalide.' => 'This reset link is invalid.',
        'Ce lien est invalide ou a déjà été utilisé.' => 'This link is invalid or has already been used.',
        'Ce lien a expiré. Demandez-en un nouveau.' => 'This link has expired. Request a new one.',
        'Renseignez et confirmez votre nouveau mot de passe.' => 'Enter and confirm your new password.',
        'Le nouveau mot de passe doit contenir au moins 8 caractères.' => 'The new password must be at least 8 characters long.',
        'La confirmation ne correspond pas au nouveau mot de passe.' => 'The confirmation does not match the new password.',
        'Votre mot de passe a été modifié. Vous pouvez maintenant vous connecter.' => 'Your password has been changed. You can now sign in.',
        'Ce lien est invalide, expiré ou a déjà été utilisé.' => 'This link is invalid, expired or has already been used.',
    ];
    return 'data-site-i18n-fr="' . h($french) . '" data-site-i18n-en="'
        . h($english ?? $translations[$french] ?? $french) . '"';
}

// Language chosen in the site navigation, sent with account forms so that
// emails are written in the same language as the page.
function account_request_language(): string
{
    return ($_POST['site_lang'] ?? null) === 'en' ? 'en' : 'fr';
}

function render_account_language_field(): void
{
    echo '<input type="hidden" name="site_lang" value="fr">';
    echo '<script>(function () { var field = document.currentScript.previousElementSibling;'
        . ' field.form.addEventListener("submit", function () {'
        . ' field.value = document.documentElement.lang === "en" ? "en" : "fr"; }); })();</script>';
}
