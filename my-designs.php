<?php
declare(strict_types=1);
require_once __DIR__ . '/lib/bootstrap.php';
require_once __DIR__ . '/lib/native-collaboration.php';
require_once __DIR__ . '/lib/design-organization.php';

$user = require_login_page();
$db = app_db();
$userId = (int)$user['id'];
$flashMessage = '';
$flashMessageEn = '';
$flashKind = 'info';

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST') {
    require_same_origin_post(false);
    $designId = (int)($_POST['design_id'] ?? 0);
    $action = trim((string)($_POST['action'] ?? ''));

    if ($action === 'delete' && $designId > 0) {
        $deleted = app_delete_design_document($db, $userId, $designId);
        $flashMessage = $deleted
            ? 'Production supprimée.'
            : 'Production introuvable.';
        $flashMessageEn = $deleted
            ? 'Scenario deleted.'
            : 'Scenario not found.';
        $flashKind = $deleted ? 'success' : 'warning';
    } elseif ($action === 'leave' && $designId > 0) {
        try {
            native_api_unshare($db, $userId, ['design_id' => $designId, 'user_id' => $userId]);
            $flashMessage = 'Vous avez quitté ce scénario partagé. Son propriétaire le conserve.';
            $flashMessageEn = 'You left this shared scenario. Its owner keeps it.';
            $flashKind = 'success';
        } catch (NativeRequestError) {
            $flashMessage = 'Ce scénario partagé est introuvable.';
            $flashMessageEn = 'This shared scenario could not be found.';
            $flashKind = 'warning';
        }
    } elseif ($action === 'unlist' && $designId > 0) {
        $stmt = $db->prepare('UPDATE learning_designs
            SET is_listed = 0, listed_at = NULL
            WHERE id = ? AND owner_user_id = ? AND is_published = 1 AND is_listed = 1');
        $stmt->execute([$designId, $userId]);
        $flashMessage = $stmt->rowCount() > 0
            ? 'Scénario retiré de la page des partages. Son lien reste actif.'
            : 'Publication introuvable ou déjà retirée des partages.';
        $flashMessageEn = $stmt->rowCount() > 0
            ? 'Scenario removed from the shared catalog. Its link remains active.'
            : 'Publication not found or already removed from the shared catalog.';
        $flashKind = $stmt->rowCount() > 0 ? 'success' : 'warning';
    } elseif ($action === 'revoke_share' && $designId > 0) {
        $stmt = $db->prepare('UPDATE learning_designs
            SET share_token = NULL, is_published = 0, is_listed = 0, listed_at = NULL
            WHERE id = ? AND owner_user_id = ? AND is_published = 1');
        $stmt->execute([$designId, $userId]);
        $flashMessage = $stmt->rowCount() > 0
            ? 'Lien de partage révoqué.'
            : 'Publication introuvable ou lien déjà révoqué.';
        $flashMessageEn = $stmt->rowCount() > 0
            ? 'Share link revoked.'
            : 'Publication not found or link already revoked.';
        $flashKind = $stmt->rowCount() > 0 ? 'success' : 'warning';
    }
}

$stmt = $db->prepare('SELECT id, title, share_token, is_published, is_listed, updated_at, created_at,
    source_design_id, root_design_id, source_title, source_author_name, source_license_code, derived_at
    FROM learning_designs WHERE owner_user_id = ? ORDER BY updated_at DESC');
$stmt->execute([$userId]);
$items = $stmt->fetchAll();

// Enseignants invités sur chaque scénario du compte (comptes actifs et vérifiés seulement).
$collaboratorCounts = [];
$members = $db->prepare('SELECT c.design_id, u.status, u.email_verified_at FROM design_collaborators c
    JOIN users u ON u.id = c.user_id JOIN learning_designs d ON d.id = c.design_id WHERE d.owner_user_id = ?');
$members->execute([$userId]);
foreach ($members->fetchAll() as $member) {
    if (!native_collaboration_verified($member)) continue;
    $collaboratorCounts[(int)$member['design_id']] = ($collaboratorCounts[(int)$member['design_id']] ?? 0) + 1;
}

// Scénarios partagés avec ce compte, accessibles tant que son adresse reste vérifiée.
$sharedItems = [];
$self = $db->prepare('SELECT status, email_verified_at FROM users WHERE id = ?');
$self->execute([$userId]);
$selfRow = $self->fetch();
if ($selfRow && native_collaboration_verified($selfRow)) {
    $shared = $db->prepare('SELECT d.id, d.title, d.updated_at, d.created_at, c.role, u.username AS owner_name
        FROM design_collaborators c JOIN learning_designs d ON d.id = c.design_id
        JOIN users u ON u.id = d.owner_user_id
        WHERE c.user_id = ? AND d.owner_user_id <> ? ORDER BY d.updated_at DESC, d.id DESC');
    $shared->execute([$userId, $userId]);
    $sharedItems = $shared->fetchAll();
}

$folders = design_org_folders($db, $userId);
$orgMap = design_org_map($db, $userId);

$payloadItems = [];
foreach ($items as $item) {
    $id = (int)$item['id'];
    $org = $orgMap[$id] ?? ['folderId' => null, 'isFavorite' => false, 'tags' => []];
    $payloadItems[] = [
        'id' => $id,
        'title' => (string)$item['title'],
        'updatedAt' => (string)$item['updated_at'],
        'createdAt' => (string)$item['created_at'],
        'isPublished' => (bool)$item['is_published'],
        'isListed' => (bool)$item['is_listed'],
        'shareToken' => (string)($item['share_token'] ?? ''),
        'provenance' => app_design_provenance_payload($item),
        'collaboratorCount' => $collaboratorCounts[$id] ?? 0,
        'sharedWithMe' => false,
        'role' => 'owner',
        'ownerName' => '',
        'folderId' => $org['folderId'],
        'isFavorite' => $org['isFavorite'],
        'tags' => $org['tags'],
    ];
}

$payloadShared = [];
foreach ($sharedItems as $item) {
    $id = (int)$item['id'];
    $org = $orgMap[$id] ?? ['folderId' => null, 'isFavorite' => false, 'tags' => []];
    $payloadShared[] = [
        'id' => $id,
        'title' => (string)$item['title'],
        'updatedAt' => (string)$item['updated_at'],
        'createdAt' => (string)($item['created_at'] ?? ''),
        'isPublished' => false,
        'isListed' => false,
        'shareToken' => '',
        'provenance' => null,
        'collaboratorCount' => 0,
        'sharedWithMe' => true,
        'role' => native_collaborator_role($item['role']),
        'ownerName' => (string)$item['owner_name'],
        'folderId' => $org['folderId'],
        'isFavorite' => $org['isFavorite'],
        'tags' => $org['tags'],
    ];
}

$initialPayload = json_encode([
    'items' => $payloadItems,
    'sharedItems' => $payloadShared,
    'folders' => $folders,
    'colors' => DESIGN_FOLDER_COLORS,
], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT);

function e(string $value): string
{
    return htmlspecialchars($value, ENT_QUOTES, 'UTF-8');
}
?>
<!doctype html>
<html lang="fr">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <link rel="icon" href="assets/favicon.svg?v=20260906-scenarisation" type="image/svg+xml" sizes="any" />
    <link rel="apple-touch-icon" href="assets/apple-touch-icon.png?v=20261213b" />
    <title data-site-i18n-en="My scenarios | Scénarisation" data-site-i18n-fr="Mes scénarios | Scénarisation">Mes scénarios | Scénarisation</title>
    <?php render_theme_boot_script(); ?>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.2/css/all.min.css" referrerpolicy="no-referrer" />
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link rel="stylesheet" href="css/interface.css?v=20261124-rem" />
    <link rel="stylesheet" href="css/account-ui.css?v=20261124-rem" />
    <link rel="stylesheet" href="css/account-pages.css?v=20261124-rem" />
    <link rel="stylesheet" href="css/my-designs.css?v=<?= hash_file('sha256', __DIR__ . '/css/my-designs.css') ?>" />
    <link rel="stylesheet" href="css/provenance.css?v=<?= hash_file('sha256', __DIR__ . '/css/provenance.css') ?>" />
    <?php render_refined_styles(); ?>
  </head>
  <body class="designs-page">
    <?php render_site_nav('saves'); ?>
    <main class="saved-shell">
      <div class="saved-header">
        <div class="saved-heading">
          <h1 class="saved-title" data-site-i18n-en="My scenarios" data-site-i18n-fr="Mes scénarios">Mes scénarios</h1>
          <p id="designs-stats" class="saved-subtitle" aria-live="polite"
            data-site-i18n-en="Organize, filter, and open your saved scenarios."
            data-site-i18n-fr="Classez, filtrez et ouvrez vos scénarios enregistrés.">Classez, filtrez et ouvrez vos scénarios enregistrés.</p>
        </div>
        <div class="saved-header-actions">
          <button type="button" id="designs-new-folder-btn" class="btn btn-light saved-header-btn"
            aria-label="Nouveau dossier" title="Nouveau dossier"
            data-site-i18n-attr="aria-label,title" data-site-i18n-en="New folder" data-site-i18n-fr="Nouveau dossier">
            <i class="fa-solid fa-folder-plus" aria-hidden="true"></i>
            <span aria-hidden="true" data-site-i18n-en="Folder" data-site-i18n-fr="Dossier">Dossier</span>
          </button>
          <a class="btn btn-primary saved-header-btn" href="new-design.php"
            aria-label="Nouveau scénario" title="Nouveau scénario"
            data-site-i18n-attr="aria-label,title" data-site-i18n-en="New scenario" data-site-i18n-fr="Nouveau scénario">
            <i class="fa-solid fa-plus" aria-hidden="true"></i>
            <span aria-hidden="true" data-site-i18n-en="Scenario" data-site-i18n-fr="Scénario">Scénario</span>
          </a>
        </div>
      </div>

      <?php if ($flashMessage !== ''): ?>
        <p class="saved-flash saved-flash-<?= e($flashKind) ?>" data-site-i18n-en="<?= e($flashMessageEn) ?>" data-site-i18n-fr="<?= e($flashMessage) ?>"><?= e($flashMessage) ?></p>
      <?php endif; ?>

      <div id="designs-controls" class="designs-controls" hidden>
        <div class="designs-filter-bar" role="search">
          <label class="designs-search-field">
            <i class="fa-solid fa-magnifying-glass" aria-hidden="true"></i>
            <input type="search" id="designs-search-input" autocomplete="off"
              placeholder="Rechercher un scénario, un dossier ou une étiquette"
              aria-label="Rechercher un scénario"
              data-site-i18n-attr="placeholder,aria-label"
              data-site-i18n-en="Search by title, folder, or tag"
              data-site-i18n-fr="Rechercher un scénario, un dossier ou une étiquette" />
          </label>
          <button type="button" id="designs-favorites-btn" class="designs-filter-toggle" aria-pressed="false">
            <i class="fa-regular fa-star" aria-hidden="true"></i>
            <span data-site-i18n-en="Favorites" data-site-i18n-fr="Favoris">Favoris</span>
            <span id="designs-favorites-count" class="designs-filter-count">0</span>
          </button>
          <label class="designs-select-wrap">
            <i class="fa-regular fa-calendar" aria-hidden="true"></i>
            <select id="designs-date-filter" aria-label="Filtrer par date"
              data-site-i18n-attr="aria-label" data-site-i18n-en="Filter by date" data-site-i18n-fr="Filtrer par date">
              <option value="all" data-site-i18n-en="All dates" data-site-i18n-fr="Toutes les dates">Toutes les dates</option>
              <option value="today" data-site-i18n-en="Updated today" data-site-i18n-fr="Modifiés aujourd’hui">Modifiés aujourd’hui</option>
              <option value="week" data-site-i18n-en="Last 7 days" data-site-i18n-fr="7 derniers jours">7 derniers jours</option>
              <option value="month" data-site-i18n-en="Last 30 days" data-site-i18n-fr="30 derniers jours">30 derniers jours</option>
              <option value="year" data-site-i18n-en="This year" data-site-i18n-fr="Cette année">Cette année</option>
              <option value="older" data-site-i18n-en="Older than 30 days" data-site-i18n-fr="Plus de 30 jours">Plus de 30 jours</option>
            </select>
            <i class="fa-solid fa-chevron-down designs-select-chevron" aria-hidden="true"></i>
          </label>
          <label class="designs-select-wrap">
            <i class="fa-solid fa-arrow-down-wide-short" aria-hidden="true"></i>
            <select id="designs-sort-select" aria-label="Trier les scénarios"
              data-site-i18n-attr="aria-label" data-site-i18n-en="Sort scenarios" data-site-i18n-fr="Trier les scénarios">
              <option value="recent" data-site-i18n-en="Most recent" data-site-i18n-fr="Plus récents">Plus récents</option>
              <option value="oldest" data-site-i18n-en="Oldest first" data-site-i18n-fr="Plus anciens">Plus anciens</option>
              <option value="title" data-site-i18n-en="Title A → Z" data-site-i18n-fr="Titre A → Z">Titre A → Z</option>
            </select>
            <i class="fa-solid fa-chevron-down designs-select-chevron" aria-hidden="true"></i>
          </label>
        </div>
        <div id="designs-tag-filters" class="designs-tag-filters" hidden aria-label="Filtrer par étiquette"
          data-site-i18n-attr="aria-label" data-site-i18n-en="Filter by tag" data-site-i18n-fr="Filtrer par étiquette"></div>
      </div>

      <div id="designs-library" class="designs-library"></div>

      <noscript>
        <?php if (!$items && !$sharedItems): ?>
          <p class="saved-empty">Aucune sauvegarde pour le moment. Revenez dans l’éditeur puis utilisez le bouton Enregistrer.</p>
        <?php else: ?>
          <ul class="designs-noscript-list">
            <?php foreach ($items as $item): ?>
              <li><a href="designer.php?remote_design_id=<?= (int)$item['id'] ?>"><?= e((string)$item['title']) ?></a></li>
            <?php endforeach; ?>
          </ul>
        <?php endif; ?>
      </noscript>
    </main>

    <?php render_site_footer(); ?>

    <div id="designs-notice" class="designs-notice" role="status" aria-live="polite" hidden></div>

    <form id="designs-post-form" method="post" action="my-designs.php" hidden>
      <input type="hidden" name="action" value="" />
      <input type="hidden" name="design_id" value="" />
    </form>

    <dialog id="saved-action-dialog" class="modal account-confirm-dialog"
      aria-labelledby="saved-action-title" aria-describedby="saved-action-message">
      <h2 id="saved-action-title" class="modal-title"></h2>
      <p id="saved-action-message" class="account-confirm-message"></p>
      <div class="modal-actions">
        <button class="btn btn-light" type="button" data-saved-cancel autofocus></button>
        <button class="btn btn-primary" type="button" data-saved-confirm></button>
      </div>
    </dialog>

    <dialog id="folder-editor-dialog" class="modal designs-modal"
      aria-labelledby="folder-editor-title">
      <form id="folder-editor-form" class="designs-modal-form designs-folder-form" method="dialog">
        <h2 id="folder-editor-title" class="modal-title"></h2>
        <div class="designs-modal-field">
          <label for="folder-editor-name" id="folder-editor-name-label"></label>
          <div class="designs-modal-group">
            <input type="text" id="folder-editor-name" maxlength="80" autocomplete="off" required />
          </div>
        </div>
        <div class="designs-modal-field">
          <span class="designs-modal-label" id="folder-editor-color-label"></span>
          <div class="designs-modal-group">
            <div id="folder-editor-colors" class="designs-color-swatches designs-color-picker" role="radiogroup"
              aria-labelledby="folder-editor-color-label"></div>
          </div>
        </div>
        <p id="folder-editor-error" class="designs-modal-error" role="alert" hidden></p>
        <div class="modal-actions">
          <button type="button" class="btn btn-light" id="folder-editor-cancel"></button>
          <button type="submit" class="btn btn-primary" id="folder-editor-save"></button>
        </div>
      </form>
    </dialog>

    <dialog id="organize-dialog" class="modal designs-modal"
      aria-labelledby="organize-dialog-title">
      <div class="designs-modal-form designs-organize-form">
        <h2 id="organize-dialog-title" class="modal-title"></h2>

        <div class="designs-modal-group designs-organize-title-row">
          <p id="organize-dialog-subtitle" class="designs-organize-scenario"></p>
          <button type="button" class="designs-star-btn" id="organize-favorite-btn" aria-pressed="false">
            <i class="fa-regular fa-star" aria-hidden="true"></i>
          </button>
        </div>

        <div class="designs-modal-field">
          <label for="organize-folder-select" class="designs-modal-label"><i class="fa-solid fa-folder" aria-hidden="true"></i><span id="organize-folder-label"></span></label>
          <div class="designs-modal-group designs-organize-folder-row">
            <div class="designs-select-wrap designs-select-full">
              <select id="organize-folder-select"></select>
              <i class="fa-solid fa-chevron-down designs-select-chevron" aria-hidden="true"></i>
            </div>
            <button type="button" class="btn btn-light designs-icon-btn" id="organize-new-folder-btn">
              <i class="fa-solid fa-folder-plus" aria-hidden="true"></i>
            </button>
          </div>
        </div>

        <div class="designs-modal-field">
          <label for="organize-tag-input" class="designs-modal-label"><i class="fa-solid fa-tag" aria-hidden="true"></i><span id="organize-tags-label"></span></label>
          <div class="designs-modal-group designs-organize-tags-group">
            <div id="organize-tags-list" class="designs-modal-tags"></div>
            <form id="organize-tag-form" class="designs-tag-add-row" autocomplete="off">
              <input type="text" id="organize-tag-input" maxlength="60" list="organize-tag-suggestions" />
              <button type="submit" class="btn btn-light designs-icon-btn" id="organize-tag-add-btn">
                <i class="fa-solid fa-plus" aria-hidden="true"></i>
              </button>
              <datalist id="organize-tag-suggestions"></datalist>
            </form>
            <div id="organize-tag-quick" class="designs-tag-quick" hidden></div>
          </div>
        </div>

        <p id="organize-dialog-error" class="designs-modal-error" role="alert" hidden></p>

        <div class="modal-actions">
          <button type="button" class="btn btn-light" id="organize-dialog-cancel"></button>
          <button type="button" class="btn btn-primary" id="organize-dialog-save"></button>
        </div>
      </div>
    </dialog>

    <script type="application/json" id="designs-initial-data"><?= $initialPayload ?></script>
    <script src="js/my-designs.js?v=<?= hash_file('sha256', __DIR__ . '/js/my-designs.js') ?>"></script>
  </body>
</html>
