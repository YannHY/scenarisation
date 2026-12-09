<?php
declare(strict_types=1);
require_once __DIR__ . '/lib/design-organization.php';

$user = require_login_json();
$db = app_db();
$userId = (int)$user['id'];

$folders = design_org_folders($db, $userId);
$orgMap = design_org_map($db, $userId);

$stmt = $db->prepare("SELECT id, title, updated_at, created_at FROM learning_designs WHERE owner_user_id = ? ORDER BY updated_at DESC");
$stmt->execute([$userId]);
$items = [];
foreach ($stmt->fetchAll() as $row) {
    $designId = (int)$row['id'];
    $org = $orgMap[$designId] ?? ['folderId' => null, 'isFavorite' => false, 'tags' => []];
    $items[] = [
        'id' => $designId,
        'title' => (string)$row['title'],
        'updatedAt' => (string)$row['updated_at'],
        'createdAt' => (string)$row['created_at'],
        'folderId' => $org['folderId'],
        'isFavorite' => $org['isFavorite'],
        'tags' => $org['tags'],
    ];
}

app_json_response(['success' => true, 'items' => $items, 'folders' => $folders]);
