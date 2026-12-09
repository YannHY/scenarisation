<?php
declare(strict_types=1);

$fixture = sys_get_temp_dir() . '/scenarisation-org-' . bin2hex(random_bytes(8));
mkdir($fixture, 0700, true);
putenv('APP_DB_DSN=sqlite:' . $fixture . '/test.sqlite');
putenv('APP_BASE_URL=https://scenarisation.eu');
require_once __DIR__ . '/../lib/native-api.php';

$checks = 0;
function check(bool $ok, string $message): void {
    global $checks;
    if (!$ok) throw new RuntimeException($message);
    $checks++;
}
function expect_error(callable $fn, string $code, int $status): void {
    try { $fn(); } catch (NativeRequestError $e) {
        check($e->oauthError === $code && $e->status === $status, "Unexpected error: {$e->oauthError} ({$e->status})");
        return;
    }
    throw new RuntimeException("Expected error $code ($status)");
}

try {
    $db = app_db();
    $db->exec("INSERT INTO users (id, username, email, password_hash, role, status, email_verified_at) VALUES
        (1, 'Alice', 'alice@example.test', 'hash', 'designer', 'active', CURRENT_TIMESTAMP),
        (2, 'Bob', 'bob@example.test', 'hash', 'designer', 'active', CURRENT_TIMESTAMP),
        (3, 'Eve', 'eve@example.test', 'hash', 'designer', 'active', CURRENT_TIMESTAMP)");

    check((int)$db->query('SELECT schema_version FROM app_schema_meta')->fetchColumn() === 12, 'Schema reaches version 12');

    // Normalization: accent & case insensitive folding, tags cleanup
    check(design_org_fold('  Évaluation  Formative ') === 'evaluation formative', 'Fold removes accents, case, and extra spaces');
    check(design_org_tags(['#Histoire', 'histoire', 'Histoires', '  Évaluation  ', 'evaluation', '3e'])
        === ['Histoire', 'Histoires', 'Évaluation', '3e'], 'Tags deduplicate case/accent-insensitively and strip leading #');
    check(design_org_tags('maths, Géométrie; géométrie') === ['maths', 'Géométrie'], 'String tags split on commas and semicolons');
    check(count(design_org_tags(array_map(fn($i) => "tag-$i", range(1, 20)))) === DESIGN_MAX_TAGS, 'Tags are capped at 12');
    check(design_org_color('TEAL') === 'teal' && design_org_color('unknown') === 'slate', 'Folder colors validate with neutral fallback');

    // Create scenarios for Alice
    $d1 = app_save_design_document($db, 1, 0, null, 'Histoire 3e', '{"meta":{"name":"Histoire 3e"},"sessions":[]}')['design'];
    $d2 = app_save_design_document($db, 1, 0, null, 'Sciences', '{"meta":{"name":"Sciences"},"sessions":[]}')['design'];
    $initialRev = $d1['revision'];
    $initialUpdated = $d1['updatedAt'];

    // Folder creation, duplicate prevention (case/accent-insensitive), autoNumber
    $f1 = design_org_execute($db, 1, ['action' => 'create_folder', 'name' => '  Histoire  ', 'color' => 'teal', 'designIds' => [$d1['id']]]);
    check($f1['folder']['name'] === 'Histoire' && $f1['folder']['color'] === 'teal', 'Folder created with normalized name and color');
    check($f1['movedIds'] === [$d1['id']], 'Initial design moved into folder');

    expect_error(fn() => design_org_execute($db, 1, ['action' => 'create_folder', 'name' => 'histoiré']), 'invalid_request', 422);
    expect_error(fn() => design_org_execute($db, 1, ['action' => 'create_folder', 'name' => '   ']), 'invalid_request', 422);

    $f2 = design_org_execute($db, 1, ['action' => 'create_folder', 'name' => 'Histoire', 'autoNumber' => true]);
    check($f2['folder']['name'] === 'Histoire 2', 'Auto-numbered folder avoids duplicate collision');

    // Rename and change color
    $updatedFolder = design_org_execute($db, 1, ['action' => 'update_folder', 'id' => $f2['folder']['id'], 'name' => 'Géographie', 'color' => 'amber']);
    check($updatedFolder['folder']['name'] === 'Géographie' && $updatedFolder['folder']['color'] === 'amber', 'Folder renamed and recolored');
    expect_error(fn() => design_org_execute($db, 1, ['action' => 'update_folder', 'id' => $f2['folder']['id'], 'name' => 'histoire']), 'invalid_request', 422);

    // Favorites, tags, and atomic set_organization
    $fav = design_org_execute($db, 1, ['action' => 'set_favorite', 'designId' => $d1['id'], 'favorite' => true]);
    check($fav['isFavorite'] === true, 'Scenario marked as favorite');

    $tagged = design_org_execute($db, 1, ['action' => 'set_tags', 'designId' => $d1['id'], 'tags' => ['#Évaluation', 'evaluation', '3e']]);
    check($tagged['tags'] === ['Évaluation', '3e'], 'Tags normalized and saved');

    $atomic = design_org_execute($db, 1, [
        'action' => 'set_organization',
        'designId' => $d2['id'],
        'folderId' => $f2['folder']['id'],
        'favorite' => true,
        'tags' => ['Sciences', 'TP'],
    ]);
    check($atomic['organization']['folderId'] === $f2['folder']['id']
        && $atomic['organization']['isFavorite'] === true
        && $atomic['organization']['tags'] === ['Sciences', 'TP'], 'Atomic set_organization updates all fields');

    // Organizing MUST NOT alter scenario revision or updated_at
    $after = $db->prepare('SELECT revision, updated_at FROM learning_designs WHERE id = ?');
    $after->execute([$d1['id']]);
    $afterRow = $after->fetch();
    check((int)$afterRow['revision'] === $initialRev && (string)$afterRow['updated_at'] === $initialUpdated,
        'Organization actions never change scenario revision or updated_at');

    // Native list_designs includes folders and organization metadata
    $list = native_api_list($db, 1);
    check(count($list['folders']) === 2, 'native_api_list exposes user folders');
    $byId = [];
    foreach ($list['items'] as $item) $byId[$item['id']] = $item;
    check($byId[$d1['id']]['folderId'] === $f1['folder']['id']
        && $byId[$d1['id']]['isFavorite'] === true
        && $byId[$d1['id']]['tags'] === ['Évaluation', '3e'], 'native_api_list includes per-item organization');

    // Access control: Eve cannot organize Alice's private scenario or use Alice's folder
    expect_error(fn() => design_org_execute($db, 3, ['action' => 'set_favorite', 'designId' => $d1['id'], 'favorite' => true]), 'not_found', 404);
    expect_error(fn() => design_org_execute($db, 2, ['action' => 'update_folder', 'id' => $f1['folder']['id'], 'name' => 'Vol']), 'not_found', 404);

    // Collaboration: Bob (invited editor) can organize Alice's shared scenario independently
    native_api_share($db, 1, ['design_id' => $d1['id'], 'email' => 'bob@example.test', 'role' => 'editor']);
    $bobFolder = design_org_execute($db, 2, ['action' => 'create_folder', 'name' => 'Partages collègues', 'color' => 'purple'])['folder'];
    design_org_execute($db, 2, [
        'action' => 'set_organization',
        'designId' => $d1['id'],
        'folderId' => $bobFolder['id'],
        'favorite' => true,
        'tags' => ['Collègue'],
    ]);
    $bobList = native_api_list($db, 2);
    check(count($bobList['items']) === 1
        && $bobList['items'][0]['folderId'] === $bobFolder['id']
        && $bobList['items'][0]['tags'] === ['Collègue'], 'Collaborator has independent personal organization');

    // Alice's organization is untouched by Bob
    $aliceAfterBob = design_org_map($db, 1)[$d1['id']];
    check($aliceAfterBob['folderId'] === $f1['folder']['id'] && $aliceAfterBob['tags'] === ['Évaluation', '3e'],
        'Owner organization stays isolated from collaborator');

    // Leaving shared scenario cleans up Bob's organization for that scenario
    native_api_unshare($db, 2, ['design_id' => $d1['id'], 'user_id' => 2]);
    check(!isset(design_org_map($db, 2)[$d1['id']]), 'Leaving shared scenario removes collaborator organization');

    // Deleting folder preserves scenarios and clears their folderId
    design_org_execute($db, 1, ['action' => 'delete_folder', 'id' => $f1['folder']['id']]);
    $d1AfterDeleteFolder = design_org_map($db, 1)[$d1['id']];
    check($d1AfterDeleteFolder['folderId'] === null
        && $d1AfterDeleteFolder['isFavorite'] === true
        && $d1AfterDeleteFolder['tags'] === ['Évaluation', '3e'], 'Deleting folder keeps scenario, favorite, and tags');

    // Deleting tag removes it case/accent-insensitively
    design_org_execute($db, 1, ['action' => 'delete_tag', 'tag' => 'evaluation']);
    check(design_org_map($db, 1)[$d1['id']]['tags'] === ['3e'], 'delete_tag removes matching tag accent-insensitively');

    // Deleting design cleans up design_organization
    check(app_delete_design_document($db, 1, $d1['id']), 'Delete design succeeds');
    check(!isset(design_org_map($db, 1)[$d1['id']]), 'Deleting design removes its organization row');

    check(!$db->inTransaction(), 'No open transaction left');
    echo "$checks design organization checks passed\n";
} finally {
    $db = null;
    foreach (glob($fixture . '/*') as $path) unlink($path);
    rmdir($fixture);
}
