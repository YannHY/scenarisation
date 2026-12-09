<?php
declare(strict_types=1);
require_once __DIR__ . '/lib/design-organization.php';

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
    app_json_response(['success' => false, 'error' => 'Méthode non autorisée.'], 405);
}

require_same_origin_post(true);
$user = require_login_json();

$raw = file_get_contents('php://input');
$input = is_string($raw) ? json_decode($raw, true) : null;
if (!is_array($input)) {
    app_json_response(['success' => false, 'error' => 'Paramètres invalides.'], 400);
}

try {
    $result = design_org_execute(app_db(), (int)$user['id'], $input);
    app_json_response($result, 200);
} catch (NativeRequestError $error) {
    app_json_response([
        'success' => false,
        'error' => $error->getMessage(),
        'code' => $error->oauthError,
    ], $error->status);
} catch (Throwable) {
    app_json_response([
        'success' => false,
        'error' => 'Impossible d’enregistrer le classement pour le moment.',
    ], 500);
}
