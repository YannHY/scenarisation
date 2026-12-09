<?php
declare(strict_types=1);
require_once __DIR__ . '/bootstrap.php';
require_once __DIR__ . '/native-collaboration.php';

const DESIGN_FOLDER_COLORS = ['slate', 'teal', 'green', 'amber', 'orange', 'rose', 'purple'];
const DESIGN_MAX_TAGS = 12;
const DESIGN_MAX_TAG_LENGTH = 30;
const DESIGN_MAX_FOLDER_NAME_LENGTH = 80;

/** Replie une chaîne pour comparaison insensible à la casse et aux accents (comme JS et Swift). */
function design_org_fold(string $value): string
{
    $collapsed = trim(preg_replace('/\s+/u', ' ', $value) ?? '');
    if ($collapsed === '') return '';
    if (class_exists('Normalizer')) {
        $decomposed = Normalizer::normalize($collapsed, Normalizer::FORM_D);
        if (is_string($decomposed)) {
            $stripped = preg_replace('/\p{Mn}+/u', '', $decomposed);
            if (is_string($stripped)) {
                return mb_strtolower($stripped, 'UTF-8');
            }
        }
    }
    static $map = [
        'À'=>'A','Á'=>'A','Â'=>'A','Ã'=>'A','Ä'=>'A','Å'=>'A','à'=>'a','á'=>'a','â'=>'a','ã'=>'a','ä'=>'a','å'=>'a',
        'Ç'=>'C','ç'=>'c','È'=>'E','É'=>'E','Ê'=>'E','Ë'=>'E','è'=>'e','é'=>'e','ê'=>'e','ë'=>'e',
        'Ì'=>'I','Í'=>'I','Î'=>'I','Ï'=>'I','ì'=>'i','í'=>'i','î'=>'i','ï'=>'i','Ñ'=>'N','ñ'=>'n',
        'Ò'=>'O','Ó'=>'O','Ô'=>'O','Õ'=>'O','Ö'=>'O','ò'=>'o','ó'=>'o','ô'=>'o','õ'=>'o','ö'=>'o',
        'Ù'=>'U','Ú'=>'U','Û'=>'U','Ü'=>'U','ù'=>'u','ú'=>'u','û'=>'u','ü'=>'u','Ý'=>'Y','ý'=>'y','ÿ'=>'y',
        'Œ'=>'oe','œ'=>'oe','Æ'=>'ae','æ'=>'ae',
    ];
    return mb_strtolower(strtr($collapsed, $map), 'UTF-8');
}

function design_org_collapse(mixed $value): string
{
    if (!is_string($value) && !is_int($value) && !is_float($value)) return '';
    return trim(preg_replace('/\s+/u', ' ', (string)$value) ?? '');
}

function design_org_folder_name(mixed $value, bool $allowDefault = true): string
{
    $name = design_org_collapse($value);
    if ($name === '') {
        if ($allowDefault) return 'Nouveau dossier';
        return '';
    }
    return mb_substr($name, 0, DESIGN_MAX_FOLDER_NAME_LENGTH, 'UTF-8');
}

function design_org_color(mixed $value): string
{
    $key = strtolower(design_org_collapse($value));
    return in_array($key, DESIGN_FOLDER_COLORS, true) ? $key : 'slate';
}

/**
 * Normalise une liste d’étiquettes : sans « # » initial, espaces repliés,
 * dédoublonnage insensible à la casse et aux accents, 12 étiquettes de 30 caractères maximum.
 */
function design_org_tags(mixed $values): array
{
    if (is_string($values)) {
        $values = preg_split('/[,;\r\n]+/u', $values) ?: [];
    }
    if (!is_array($values)) return [];
    $seen = [];
    $result = [];
    foreach ($values as $raw) {
        $tag = ltrim(design_org_collapse($raw), '#');
        $tag = design_org_collapse($tag);
        if ($tag === '') continue;
        $tag = mb_substr($tag, 0, DESIGN_MAX_TAG_LENGTH, 'UTF-8');
        $key = design_org_fold($tag);
        if ($key === '' || isset($seen[$key])) continue;
        $seen[$key] = true;
        $result[] = $tag;
        if (count($result) >= DESIGN_MAX_TAGS) break;
    }
    return $result;
}

function design_org_decode_tags(?string $json): array
{
    if ($json === null || trim($json) === '') return [];
    $decoded = json_decode($json, true);
    return is_array($decoded) ? design_org_tags($decoded) : [];
}

/** Dossiers du compte, triés par nom. */
function design_org_folders(PDO $db, int $userId): array
{
    $stmt = $db->prepare('SELECT id, name, color FROM design_folders WHERE owner_user_id = ? ORDER BY LOWER(name) ASC, id ASC');
    $stmt->execute([$userId]);
    $folders = [];
    foreach ($stmt->fetchAll() as $row) {
        $folders[] = [
            'id' => (int)$row['id'],
            'name' => (string)$row['name'],
            'color' => design_org_color($row['color']),
        ];
    }
    usort($folders, static fn(array $a, array $b): int =>
        strcmp(design_org_fold($a['name']), design_org_fold($b['name'])) ?: ($a['id'] <=> $b['id'])
    );
    return $folders;
}

/** Classement personnel par design_id pour un compte donné. */
function design_org_map(PDO $db, int $userId): array
{
    $stmt = $db->prepare('SELECT design_id, folder_id, is_favorite, tags_json FROM design_organization WHERE user_id = ?');
    $stmt->execute([$userId]);
    $map = [];
    foreach ($stmt->fetchAll() as $row) {
        $folderId = $row['folder_id'] !== null ? (int)$row['folder_id'] : null;
        if ($folderId !== null && $folderId <= 0) $folderId = null;
        $map[(int)$row['design_id']] = [
            'folderId' => $folderId,
            'isFavorite' => (int)$row['is_favorite'] === 1,
            'tags' => design_org_decode_tags(is_string($row['tags_json']) ? $row['tags_json'] : null),
        ];
    }
    return $map;
}

function design_org_owned_folder(PDO $db, int $userId, mixed $rawId): ?array
{
    $id = is_int($rawId) ? $rawId : (is_numeric($rawId) ? (int)$rawId : 0);
    if ($id <= 0) return null;
    $stmt = $db->prepare('SELECT id, name, color FROM design_folders WHERE id = ? AND owner_user_id = ?');
    $stmt->execute([$id, $userId]);
    $row = $stmt->fetch();
    if (!$row) return null;
    return [
        'id' => (int)$row['id'],
        'name' => (string)$row['name'],
        'color' => design_org_color($row['color']),
    ];
}

function design_org_accessible_ids(PDO $db, int $userId, array $rawIds): array
{
    $ids = [];
    foreach ($rawIds as $raw) {
        $id = is_int($raw) ? $raw : (is_numeric($raw) ? (int)$raw : 0);
        if ($id > 0 && !in_array($id, $ids, true)) $ids[] = $id;
    }
    $valid = [];
    foreach ($ids as $id) {
        if (native_design_access($db, $userId, $id) !== null) {
            $valid[] = $id;
        }
    }
    return $valid;
}

function design_org_upsert(PDO $db, int $userId, int $designId, array $changes): array
{
    $stmt = $db->prepare('SELECT folder_id, is_favorite, tags_json FROM design_organization WHERE user_id = ? AND design_id = ?');
    $stmt->execute([$userId, $designId]);
    $row = $stmt->fetch();

    $folderId = $row && $row['folder_id'] !== null ? (int)$row['folder_id'] : null;
    $isFavorite = $row ? ((int)$row['is_favorite'] === 1) : false;
    $tags = $row ? design_org_decode_tags(is_string($row['tags_json']) ? $row['tags_json'] : null) : [];

    if (array_key_exists('folderId', $changes)) $folderId = $changes['folderId'];
    if (array_key_exists('isFavorite', $changes)) $isFavorite = (bool)$changes['isFavorite'];
    if (array_key_exists('tags', $changes)) $tags = design_org_tags($changes['tags']);

    $tagsJson = $tags !== [] ? json_encode($tags, JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR) : null;
    $now = time();

    if ($folderId === null && !$isFavorite && $tags === []) {
        $db->prepare('DELETE FROM design_organization WHERE user_id = ? AND design_id = ?')
            ->execute([$userId, $designId]);
    } elseif ($row) {
        $db->prepare('UPDATE design_organization SET folder_id = ?, is_favorite = ?, tags_json = ?, updated_at = ?
            WHERE user_id = ? AND design_id = ?')
            ->execute([$folderId, $isFavorite ? 1 : 0, $tagsJson, $now, $userId, $designId]);
    } else {
        $db->prepare('INSERT INTO design_organization (user_id, design_id, folder_id, is_favorite, tags_json, updated_at)
            VALUES (?, ?, ?, ?, ?, ?)')
            ->execute([$userId, $designId, $folderId, $isFavorite ? 1 : 0, $tagsJson, $now]);
    }

    return [
        'designId' => $designId,
        'folderId' => $folderId,
        'isFavorite' => $isFavorite,
        'tags' => $tags,
    ];
}

function design_org_unique_folder_name(PDO $db, int $userId, string $name, ?int $excludeId = null, bool $autoNumber = false): string
{
    $existing = design_org_folders($db, $userId);
    $used = [];
    foreach ($existing as $folder) {
        if ($excludeId !== null && $folder['id'] === $excludeId) continue;
        $used[design_org_fold($folder['name'])] = true;
    }
    $candidate = $name;
    if (!isset($used[design_org_fold($candidate)])) {
        return $candidate;
    }
    if (!$autoNumber) {
        throw new NativeRequestError('invalid_request', 'Un dossier porte déjà ce nom.', 422);
    }
    $n = 2;
    while (true) {
        $suffix = ' ' . $n;
        $base = mb_substr($name, 0, DESIGN_MAX_FOLDER_NAME_LENGTH - strlen($suffix), 'UTF-8');
        $candidate = $base . $suffix;
        if (!isset($used[design_org_fold($candidate)])) return $candidate;
        $n++;
    }
}

/**
 * Exécute une action d’organisation (web ou API native).
 * Actions : create_folder, update_folder, delete_folder, move, set_favorite, set_tags, set_organization, delete_tag.
 */
function design_org_execute(PDO $db, int $userId, array $input): array
{
    $action = trim((string)($input['action'] ?? ''));
    $now = time();

    if ($action === 'create_folder') {
        $rawName = $input['name'] ?? '';
        $autoNumber = ($input['autoNumber'] ?? false) === true;
        $name = design_org_folder_name($rawName, $autoNumber);
        if ($name === '') {
            throw new NativeRequestError('invalid_request', 'Saisissez un nom de dossier.', 422);
        }
        $name = design_org_unique_folder_name($db, $userId, $name, null, $autoNumber);
        $color = design_org_color($input['color'] ?? 'slate');
        $designIds = is_array($input['designIds'] ?? null)
            ? design_org_accessible_ids($db, $userId, $input['designIds'])
            : [];

        $db->beginTransaction();
        try {
            $db->prepare('INSERT INTO design_folders (owner_user_id, name, color, created_at, updated_at) VALUES (?, ?, ?, ?, ?)')
                ->execute([$userId, $name, $color, $now, $now]);
            $folderId = (int)$db->lastInsertId();
            foreach ($designIds as $designId) {
                design_org_upsert($db, $userId, $designId, ['folderId' => $folderId]);
            }
            $db->commit();
        } catch (Throwable $error) {
            if ($db->inTransaction()) $db->rollBack();
            throw $error;
        }
        return [
            'success' => true,
            'folder' => ['id' => $folderId, 'name' => $name, 'color' => $color],
            'movedIds' => $designIds,
        ];
    }

    if ($action === 'update_folder') {
        $folder = design_org_owned_folder($db, $userId, $input['id'] ?? 0);
        if (!$folder) {
            throw new NativeRequestError('not_found', 'Dossier introuvable.', 404);
        }
        if (array_key_exists('name', $input)) {
            $nextName = design_org_folder_name($input['name'], false);
            if ($nextName === '') {
                throw new NativeRequestError('invalid_request', 'Saisissez un nom de dossier.', 422);
            }
            $folder['name'] = design_org_unique_folder_name($db, $userId, $nextName, $folder['id'], false);
        }
        if (array_key_exists('color', $input)) {
            $folder['color'] = design_org_color($input['color']);
        }
        $db->prepare('UPDATE design_folders SET name = ?, color = ?, updated_at = ? WHERE id = ? AND owner_user_id = ?')
            ->execute([$folder['name'], $folder['color'], $now, $folder['id'], $userId]);
        return ['success' => true, 'folder' => $folder];
    }

    if ($action === 'delete_folder') {
        $folder = design_org_owned_folder($db, $userId, $input['id'] ?? 0);
        if (!$folder) {
            throw new NativeRequestError('not_found', 'Dossier introuvable.', 404);
        }
        $db->beginTransaction();
        try {
            $db->prepare('UPDATE design_organization SET folder_id = NULL, updated_at = ? WHERE user_id = ? AND folder_id = ?')
                ->execute([$now, $userId, $folder['id']]);
            $db->prepare("DELETE FROM design_organization WHERE user_id = ? AND folder_id IS NULL AND is_favorite = 0 AND (tags_json IS NULL OR tags_json = '')")
                ->execute([$userId]);
            $db->prepare('DELETE FROM design_folders WHERE id = ? AND owner_user_id = ?')
                ->execute([$folder['id'], $userId]);
            $db->commit();
        } catch (Throwable $error) {
            if ($db->inTransaction()) $db->rollBack();
            throw $error;
        }
        return ['success' => true, 'id' => $folder['id']];
    }

    if ($action === 'move') {
        $rawIds = is_array($input['designIds'] ?? null) ? $input['designIds'] : [$input['designId'] ?? 0];
        $designIds = design_org_accessible_ids($db, $userId, $rawIds);
        if ($designIds === []) {
            throw new NativeRequestError('not_found', 'Scénario introuvable.', 404);
        }
        $folderId = null;
        if (($input['folderId'] ?? null) !== null && $input['folderId'] !== '') {
            $folder = design_org_owned_folder($db, $userId, $input['folderId']);
            if (!$folder) {
                throw new NativeRequestError('not_found', 'Dossier introuvable.', 404);
            }
            $folderId = $folder['id'];
        }
        $db->beginTransaction();
        try {
            $updated = [];
            foreach ($designIds as $designId) {
                $updated[] = design_org_upsert($db, $userId, $designId, ['folderId' => $folderId]);
            }
            $db->commit();
        } catch (Throwable $error) {
            if ($db->inTransaction()) $db->rollBack();
            throw $error;
        }
        return [
            'success' => true,
            'designId' => $designIds[0],
            'folderId' => $folderId,
            'organization' => $updated[0],
            'items' => $updated,
        ];
    }

    if ($action === 'set_favorite') {
        $rawIds = is_array($input['designIds'] ?? null) ? $input['designIds'] : [$input['designId'] ?? 0];
        $designIds = design_org_accessible_ids($db, $userId, $rawIds);
        if ($designIds === []) {
            throw new NativeRequestError('not_found', 'Scénario introuvable.', 404);
        }
        $favorite = (bool)($input['favorite'] ?? false);
        $db->beginTransaction();
        try {
            $updated = [];
            foreach ($designIds as $designId) {
                $updated[] = design_org_upsert($db, $userId, $designId, ['isFavorite' => $favorite]);
            }
            $db->commit();
        } catch (Throwable $error) {
            if ($db->inTransaction()) $db->rollBack();
            throw $error;
        }
        return [
            'success' => true,
            'designId' => $designIds[0],
            'isFavorite' => $favorite,
            'organization' => $updated[0],
            'items' => $updated,
        ];
    }

    if ($action === 'set_tags') {
        $designIds = design_org_accessible_ids($db, $userId, [$input['designId'] ?? 0]);
        if ($designIds === []) {
            throw new NativeRequestError('not_found', 'Scénario introuvable.', 404);
        }
        $tags = design_org_tags($input['tags'] ?? []);
        $db->beginTransaction();
        try {
            $org = design_org_upsert($db, $userId, $designIds[0], ['tags' => $tags]);
            $db->commit();
        } catch (Throwable $error) {
            if ($db->inTransaction()) $db->rollBack();
            throw $error;
        }
        return [
            'success' => true,
            'designId' => $designIds[0],
            'tags' => $org['tags'],
            'organization' => $org,
        ];
    }

    if ($action === 'set_organization') {
        $designIds = design_org_accessible_ids($db, $userId, [$input['designId'] ?? 0]);
        if ($designIds === []) {
            throw new NativeRequestError('not_found', 'Scénario introuvable.', 404);
        }
        $changes = [];
        if (array_key_exists('folderId', $input)) {
            if ($input['folderId'] === null || $input['folderId'] === '') {
                $changes['folderId'] = null;
            } else {
                $folder = design_org_owned_folder($db, $userId, $input['folderId']);
                if (!$folder) {
                    throw new NativeRequestError('not_found', 'Dossier introuvable.', 404);
                }
                $changes['folderId'] = $folder['id'];
            }
        }
        if (array_key_exists('favorite', $input)) {
            $changes['isFavorite'] = (bool)$input['favorite'];
        } elseif (array_key_exists('isFavorite', $input)) {
            $changes['isFavorite'] = (bool)$input['isFavorite'];
        }
        if (array_key_exists('tags', $input)) {
            $changes['tags'] = design_org_tags($input['tags']);
        }
        $db->beginTransaction();
        try {
            $org = design_org_upsert($db, $userId, $designIds[0], $changes);
            $db->commit();
        } catch (Throwable $error) {
            if ($db->inTransaction()) $db->rollBack();
            throw $error;
        }
        return ['success' => true, 'organization' => $org];
    }

    if ($action === 'delete_tag') {
        $targetKey = design_org_fold(ltrim(design_org_collapse($input['tag'] ?? ''), '#'));
        if ($targetKey === '') {
            throw new NativeRequestError('invalid_request', 'Étiquette manquante.', 422);
        }
        $stmt = $db->prepare('SELECT design_id, tags_json FROM design_organization WHERE user_id = ? AND tags_json IS NOT NULL');
        $stmt->execute([$userId]);
        $rows = $stmt->fetchAll();
        $db->beginTransaction();
        try {
            foreach ($rows as $row) {
                $current = design_org_decode_tags((string)$row['tags_json']);
                $next = array_values(array_filter($current, static fn(string $t): bool => design_org_fold($t) !== $targetKey));
                if (count($next) !== count($current)) {
                    design_org_upsert($db, $userId, (int)$row['design_id'], ['tags' => $next]);
                }
            }
            $db->commit();
        } catch (Throwable $error) {
            if ($db->inTransaction()) $db->rollBack();
            throw $error;
        }
        return ['success' => true];
    }

    throw new NativeRequestError('invalid_request', 'Action inconnue.', 422);
}
