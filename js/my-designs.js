(function () {
  'use strict';

  const initialEl = document.getElementById('designs-initial-data');
  if (!initialEl) return;

  let initial = { items: [], sharedItems: [], folders: [], colors: [] };
  try {
    initial = JSON.parse(initialEl.textContent || '{}');
  } catch (_) {}

  const COLORS = [
    { key: 'slate', fr: 'Ardoise', en: 'Slate' },
    { key: 'teal', fr: 'Sarcelle', en: 'Teal' },
    { key: 'green', fr: 'Vert', en: 'Green' },
    { key: 'amber', fr: 'Ambre', en: 'Amber' },
    { key: 'orange', fr: 'Orange', en: 'Orange' },
    { key: 'rose', fr: 'Rose', en: 'Rose' },
    { key: 'purple', fr: 'Violet', en: 'Purple' }
  ];
  const COLOR_KEYS = new Set(COLORS.map(c => c.key));
  const DRAG_TYPE = 'text/x-scenarisation-design';

  const state = {
    items: normalizeItems(initial.items || []),
    sharedItems: normalizeItems(initial.sharedItems || []),
    folders: normalizeFolders(initial.folders || []),
    openFolderId: null,
    filters: {
      query: '',
      favoritesOnly: false,
      date: 'all',
      tag: '',
      sort: 'recent'
    }
  };

  const els = {
    stats: document.getElementById('designs-stats'),
    controls: document.getElementById('designs-controls'),
    searchInput: document.getElementById('designs-search-input'),
    favoritesBtn: document.getElementById('designs-favorites-btn'),
    favoritesCount: document.getElementById('designs-favorites-count'),
    dateFilter: document.getElementById('designs-date-filter'),
    sortSelect: document.getElementById('designs-sort-select'),
    tagFilters: document.getElementById('designs-tag-filters'),
    library: document.getElementById('designs-library'),
    breadcrumb: document.querySelector('.site-breadcrumb ol'),
    newFolderBtn: document.getElementById('designs-new-folder-btn'),
    notice: document.getElementById('designs-notice'),
    postForm: document.getElementById('designs-post-form'),
    confirmDialog: document.getElementById('saved-action-dialog'),
    folderDialog: document.getElementById('folder-editor-dialog'),
    folderForm: document.getElementById('folder-editor-form'),
    folderTitle: document.getElementById('folder-editor-title'),
    folderNameLabel: document.getElementById('folder-editor-name-label'),
    folderNameInput: document.getElementById('folder-editor-name'),
    folderColorLabel: document.getElementById('folder-editor-color-label'),
    folderColors: document.getElementById('folder-editor-colors'),
    folderError: document.getElementById('folder-editor-error'),
    folderCancel: document.getElementById('folder-editor-cancel'),
    folderSave: document.getElementById('folder-editor-save'),
    organizeDialog: document.getElementById('organize-dialog'),
    organizeTitle: document.getElementById('organize-dialog-title'),
    organizeSubtitle: document.getElementById('organize-dialog-subtitle'),
    organizeFavoriteBtn: document.getElementById('organize-favorite-btn'),
    organizeFolderLabel: document.getElementById('organize-folder-label'),
    organizeFolderSelect: document.getElementById('organize-folder-select'),
    organizeNewFolderBtn: document.getElementById('organize-new-folder-btn'),
    organizeTagsLabel: document.getElementById('organize-tags-label'),
    organizeTagsList: document.getElementById('organize-tags-list'),
    organizeTagForm: document.getElementById('organize-tag-form'),
    organizeTagInput: document.getElementById('organize-tag-input'),
    organizeTagAddBtn: document.getElementById('organize-tag-add-btn'),
    organizeTagSuggestions: document.getElementById('organize-tag-suggestions'),
    organizeTagQuick: document.getElementById('organize-tag-quick'),
    organizeError: document.getElementById('organize-dialog-error'),
    organizeCancel: document.getElementById('organize-dialog-cancel'),
    organizeSave: document.getElementById('organize-dialog-save')
  };

  let noticeTimer = null;
  let folderModalState = { mode: 'create', folderId: null, color: 'slate', pendingDesignIds: [], onCreated: null };
  let organizeModalState = { designId: null, tags: [] };
  let confirmCallback = null;
  let confirmPreviousFocus = null;

  function isEnglish() {
    return document.documentElement.lang === 'en';
  }

  function t(fr, en) {
    return isEnglish() ? en : fr;
  }

  function escapeHtml(value) {
    return String(value ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function foldText(value) {
    return String(value ?? '')
      .trim()
      .replace(/\s+/g, ' ')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .toLocaleLowerCase('fr');
  }

  function normalizeColor(value) {
    const key = String(value || '').trim().toLowerCase();
    return COLOR_KEYS.has(key) ? key : 'slate';
  }

  function normalizeTags(values) {
    const rawList = Array.isArray(values)
      ? values
      : String(values || '').split(/[,;\r\n]+/);
    const seen = new Set();
    const out = [];
    for (const entry of rawList) {
      const cleaned = String(entry || '').trim().replace(/^#+/, '').trim().replace(/\s+/g, ' ').slice(0, 30);
      const key = foldText(cleaned);
      if (!key || seen.has(key)) continue;
      seen.add(key);
      out.push(cleaned);
      if (out.length >= 12) break;
    }
    return out;
  }

  function normalizeItems(list) {
    return (Array.isArray(list) ? list : []).map(item => ({
      ...item,
      id: Number(item.id),
      title: String(item.title || '').trim(),
      updatedAt: String(item.updatedAt || ''),
      createdAt: String(item.createdAt || ''),
      folderId: item.folderId === null || item.folderId === undefined || item.folderId === '' ? null : Number(item.folderId),
      isFavorite: Boolean(item.isFavorite),
      tags: normalizeTags(item.tags || []),
      sharedWithMe: Boolean(item.sharedWithMe)
    }));
  }

  function normalizeFolders(list) {
    return (Array.isArray(list) ? list : [])
      .map(f => ({
        id: Number(f.id),
        name: String(f.name || '').trim() || t('Nouveau dossier', 'New folder'),
        color: normalizeColor(f.color)
      }))
      .filter(f => Number.isFinite(f.id) && f.id > 0)
      .sort((a, b) => foldText(a.name).localeCompare(foldText(b.name), 'fr') || a.id - b.id);
  }

  function allScenarios() {
    return state.items.concat(state.sharedItems);
  }

  function findScenario(id) {
    const num = Number(id);
    return state.items.find(i => i.id === num) || state.sharedItems.find(i => i.id === num) || null;
  }

  function findFolder(id) {
    if (id === null || id === undefined || id === '') return null;
    const num = Number(id);
    return state.folders.find(f => f.id === num) || null;
  }

  function parseTimestamp(raw) {
    const str = String(raw || '').trim();
    if (!str) return NaN;
    // Handle SQLite/MySQL "YYYY-MM-DD HH:MM:SS" (stored in UTC) as well as ISO strings.
    if (/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/.test(str)) {
      return Date.parse(str.replace(' ', 'T') + 'Z');
    }
    return Date.parse(str);
  }

  function formatRelativeDate(raw) {
    const ms = parseTimestamp(raw);
    if (!Number.isFinite(ms)) return String(raw || '');
    const locale = isEnglish() ? 'en-US' : 'fr-FR';
    const diffSec = Math.round((ms - Date.now()) / 1000);
    const absSec = Math.abs(diffSec);
    if (absSec < 60) return t('à l’instant', 'just now');
    const rtf = new Intl.RelativeTimeFormat(isEnglish() ? 'en' : 'fr', { numeric: 'auto' });
    if (absSec < 3600) return rtf.format(Math.round(diffSec / 60), 'minute');
    if (absSec < 86400) return rtf.format(Math.round(diffSec / 3600), 'hour');
    if (absSec < 86400 * 7) return rtf.format(Math.round(diffSec / 86400), 'day');
    const date = new Date(ms);
    const sameYear = date.getFullYear() === new Date().getFullYear();
    const formatted = date.toLocaleDateString(
      locale,
      sameYear ? { day: 'numeric', month: 'short' } : { day: 'numeric', month: 'short', year: 'numeric' }
    );
    return isEnglish() ? formatted : 'le ' + formatted;
  }

  function formatFullDate(raw) {
    const ms = parseTimestamp(raw);
    if (!Number.isFinite(ms)) return String(raw || '');
    return new Date(ms).toLocaleString(isEnglish() ? 'en-US' : 'fr-FR');
  }

  function plural(count, frSing, frPlur, enSing, enPlur) {
    if (isEnglish()) return count + ' ' + (count === 1 ? enSing : enPlur);
    return count + ' ' + (count > 1 ? frPlur : frSing);
  }

  function showNotice(message, kind = 'info') {
    if (!els.notice) return;
    els.notice.textContent = String(message || '').trim();
    els.notice.className = 'designs-notice designs-notice-' + kind;
    els.notice.hidden = false;
    if (noticeTimer) clearTimeout(noticeTimer);
    noticeTimer = window.setTimeout(() => {
      els.notice.hidden = true;
      noticeTimer = null;
    }, 3400);
  }

  async function apiOrganize(payload) {
    const response = await fetch('organize_designs.php', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      credentials: 'same-origin',
      body: JSON.stringify(payload)
    });
    let data = {};
    try {
      data = await response.json();
    } catch (_) {}
    if (!response.ok || !data.success) {
      throw new Error(data.error || t('Impossible d’enregistrer le classement.', 'Could not save organization.'));
    }
    return data;
  }

  function getAllTags(itemsList) {
    const byKey = new Map();
    for (const item of itemsList) {
      for (const tag of item.tags || []) {
        const key = foldText(tag);
        if (!key) continue;
        const entry = byKey.get(key) || { key, label: tag, count: 0 };
        entry.count += 1;
        byKey.set(key, entry);
      }
    }
    return Array.from(byKey.values()).sort(
      (a, b) => b.count - a.count || a.label.localeCompare(b.label, isEnglish() ? 'en' : 'fr', { sensitivity: 'base' })
    );
  }

  function hasActiveFilters() {
    const f = state.filters;
    return f.query.trim() !== '' || f.favoritesOnly || f.date !== 'all' || f.tag !== '';
  }

  function matchesDate(item, mode) {
    if (mode === 'all') return true;
    const ms = parseTimestamp(item.updatedAt);
    if (!Number.isFinite(ms)) return false;
    const now = Date.now();
    const day = 86400000;
    if (mode === 'today') return new Date(ms).toDateString() === new Date(now).toDateString();
    if (mode === 'week') return ms >= now - 7 * day;
    if (mode === 'month') return ms >= now - 30 * day;
    if (mode === 'year') return new Date(ms).getFullYear() === new Date(now).getFullYear();
    if (mode === 'older') return ms < now - 30 * day;
    return true;
  }

  function matchesFilters(item) {
    const f = state.filters;
    if (f.favoritesOnly && !item.isFavorite) return false;
    if (f.tag && !(item.tags || []).some(tag => foldText(tag) === f.tag)) return false;
    if (!matchesDate(item, f.date)) return false;
    const q = foldText(f.query);
    if (q) {
      const folder = findFolder(item.folderId);
      const haystack = foldText([
        item.title,
        folder ? folder.name : '',
        item.ownerName || '',
        ...(item.tags || [])
      ].join(' '));
      const words = q.split(/\s+/).filter(Boolean);
      if (!words.every(word => haystack.includes(word))) return false;
    }
    return true;
  }

  function sortItems(list) {
    const sorted = list.slice();
    const mode = state.filters.sort;
    const time = item => {
      const ms = parseTimestamp(item.updatedAt);
      return Number.isFinite(ms) ? ms : 0;
    };
    if (mode === 'title') {
      sorted.sort((a, b) => a.title.localeCompare(b.title, isEnglish() ? 'en' : 'fr', { sensitivity: 'base' }));
    } else if (mode === 'oldest') {
      sorted.sort((a, b) => time(a) - time(b));
    } else {
      sorted.sort((a, b) => time(b) - time(a));
    }
    return sorted;
  }

  function colorLabel(key) {
    const found = COLORS.find(c => c.key === key) || COLORS[0];
    return isEnglish() ? found.en : found.fr;
  }

  function renderHeaderStats() {
    const all = allScenarios();
    if (all.length === 0 && state.folders.length === 0) {
      els.stats.textContent = t(
        'Créez votre premier scénario ou enregistrez-en un depuis l’éditeur.',
        'Create your first scenario or save one from the editor.'
      );
      return;
    }
    const parts = [plural(all.length, 'scénario', 'scénarios', 'scenario', 'scenarios')];
    if (state.folders.length > 0) {
      parts.push(plural(state.folders.length, 'dossier', 'dossiers', 'folder', 'folders'));
    }
    const favCount = all.filter(i => i.isFavorite).length;
    if (favCount > 0) {
      parts.push(plural(favCount, 'favori', 'favoris', 'favorite', 'favorites'));
    }
    els.stats.textContent = parts.join(' · ');
  }

  function renderControls() {
    const all = allScenarios();
    const hasContent = all.length > 0 || state.folders.length > 0;
    els.controls.hidden = !hasContent;
    if (!hasContent) return;

    const favCount = all.filter(i => i.isFavorite).length;
    els.favoritesCount.textContent = String(favCount);
    els.favoritesBtn.classList.toggle('is-active', state.filters.favoritesOnly);
    els.favoritesBtn.setAttribute('aria-pressed', state.filters.favoritesOnly ? 'true' : 'false');
    const starIcon = els.favoritesBtn.querySelector('i');
    if (starIcon) {
      starIcon.className = (state.filters.favoritesOnly ? 'fa-solid' : 'fa-regular') + ' fa-star';
    }

    const tags = getAllTags(all);
    if (state.filters.tag && !tags.some(entry => entry.key === state.filters.tag)) {
      state.filters.tag = '';
    }
    if (tags.length === 0) {
      els.tagFilters.hidden = true;
      els.tagFilters.innerHTML = '';
      return;
    }
    const active = state.filters.tag;
    els.tagFilters.innerHTML = `
      <span class="designs-tag-filters-label"><i class="fa-solid fa-tag" aria-hidden="true"></i>${escapeHtml(t('Étiquettes', 'Tags'))}</span>
      <button type="button" class="designs-tag-pill${active ? '' : ' is-active'}" data-filter-tag="" aria-pressed="${active ? 'false' : 'true'}">${escapeHtml(t('Toutes', 'All'))}</button>
      ${tags.map(entry => `
        <button type="button" class="designs-tag-pill${entry.key === active ? ' is-active' : ''}" data-filter-tag="${escapeHtml(entry.key)}" aria-pressed="${entry.key === active ? 'true' : 'false'}" title="${escapeHtml(entry.key === active ? t('Cliquer de nouveau pour retirer ce filtre', 'Click again to clear this filter') : t('Filtrer par «\u00A0' + entry.label + '\u00A0»', 'Filter by “' + entry.label + '”'))}">
          <span>${escapeHtml(entry.label)}</span>
          <span class="designs-tag-pill-count">${entry.count}</span>
        </button>
      `).join('')}
    `;
    els.tagFilters.hidden = false;
  }

  function buildScenarioCard(item, options = {}) {
    const title = item.title || t('Sans titre', 'Untitled');
    const folder = options.showFolder ? findFolder(item.folderId) : null;
    const isFav = item.isFavorite;
    const favLabel = isFav ? t('Retirer des favoris', 'Remove from favorites') : t('Ajouter aux favoris', 'Add to favorites');
    const updatedRelative = formatRelativeDate(item.updatedAt);
    const updatedFull = formatFullDate(item.updatedAt);

    let statusIcon = 'fa-solid fa-lock';
    let statusText = t('Privé', 'Private');
    if (item.sharedWithMe) {
      const canEdit = item.role === 'editor';
      statusIcon = canEdit ? 'fa-solid fa-pen' : 'fa-regular fa-eye';
      statusText = canEdit ? t('Peut modifier', 'Can edit') : t('Peut consulter', 'Can view');
    } else if (item.isListed) {
      statusIcon = 'fa-solid fa-share-nodes';
      statusText = t('Visible dans les partages', 'Listed in shared catalog');
    } else if (item.isPublished) {
      statusIcon = 'fa-regular fa-eye';
      statusText = t('Publié par lien', 'Shared by link');
    }

    let metaExtra = '';
    if (item.sharedWithMe && item.ownerName) {
      metaExtra += `<p class="saved-card-team"><i class="fa-solid fa-user-group" aria-hidden="true"></i>${escapeHtml(t('Partagé par', 'Shared by'))}&nbsp;${escapeHtml(item.ownerName)}</p>`;
    } else if (item.collaboratorCount > 0) {
      const teamText = item.collaboratorCount === 1
        ? t('Partagé avec 1 enseignant', 'Shared with 1 teacher')
        : t('Partagé avec ' + item.collaboratorCount + ' enseignants', 'Shared with ' + item.collaboratorCount + ' teachers');
      metaExtra += `<p class="saved-card-team"><i class="fa-solid fa-user-group" aria-hidden="true"></i>${escapeHtml(teamText)}</p>`;
    }
    if (item.provenance) {
      const prov = item.provenance;
      metaExtra += `<p class="saved-card-provenance"><i class="fa-solid fa-code-branch" aria-hidden="true"></i>${escapeHtml(t('Dérivé de', 'Derived from'))} «&nbsp;${escapeHtml(prov.sourceTitle || '')}&nbsp;» ${escapeHtml(t('par', 'by'))} ${escapeHtml(prov.sourceAuthor || '')}${prov.sourceLicenseLabel ? ' · ' + escapeHtml(prov.sourceLicenseLabel) : ''}</p>`;
    }

    const activeTag = state.filters.tag;
    const tags = item.tags || [];
    const visibleTags = tags.slice(0, 4);
    const tagsHtml = visibleTags.length > 0
      ? `<div class="designs-card-tags">
          ${visibleTags.map(tag => {
            const key = foldText(tag);
            const active = key === activeTag;
            return `<button type="button" class="designs-card-tag${active ? ' is-active' : ''}" data-action="filter-tag" data-tag="${escapeHtml(key)}" aria-pressed="${active ? 'true' : 'false'}" title="${escapeHtml(active ? t('Retirer ce filtre', 'Clear this filter') : t('Filtrer par «\u00A0' + tag + '\u00A0»', 'Filter by “' + tag + '”'))}">${escapeHtml(tag)}</button>`;
          }).join('')}
          ${tags.length > visibleTags.length ? `<span class="designs-card-tag-more" title="${escapeHtml(tags.slice(4).join(', '))}">+${tags.length - visibleTags.length}</span>` : ''}
        </div>`
      : '';

    const folderBadge = folder
      ? `<button type="button" class="designs-card-folder-chip" data-action="open-folder" data-folder-id="${folder.id}">
           <span class="designs-color-dot" data-color="${escapeHtml(folder.color)}" aria-hidden="true"></span>
           <span>${escapeHtml(folder.name)}</span>
         </button>`
      : '';

    const secondaryActions = [];
    if (!item.sharedWithMe && item.isPublished && item.shareToken) {
      secondaryActions.push(`
        <a class="btn btn-light saved-action-btn" href="view.php?token=${encodeURIComponent(item.shareToken)}" target="_blank" rel="noopener noreferrer"
          aria-label="${escapeHtml(t('Voir le scénario partagé', 'View shared scenario'))}" title="${escapeHtml(t('Voir le scénario partagé', 'View shared scenario'))}">
          <i class="fa-regular fa-eye" aria-hidden="true"></i>
        </a>`);
    }
    if (!item.sharedWithMe && item.isListed) {
      secondaryActions.push(`
        <button type="button" class="btn btn-light saved-action-btn saved-action-unlist" data-action="post-action" data-post="unlist" data-id="${item.id}"
          aria-label="${escapeHtml(t('Retirer des partages', 'Remove from shared catalog'))}" title="${escapeHtml(t('Retirer des partages', 'Remove from shared catalog'))}">
          <i class="fa-regular fa-eye-slash" aria-hidden="true"></i>
        </button>`);
    }
    if (!item.sharedWithMe && item.isPublished) {
      secondaryActions.push(`
        <button type="button" class="btn btn-light saved-action-btn saved-action-revoke" data-action="post-action" data-post="revoke_share" data-id="${item.id}"
          aria-label="${escapeHtml(t('Révoquer le lien de partage', 'Revoke share link'))}" title="${escapeHtml(t('Révoquer le lien de partage', 'Revoke share link'))}">
          <i class="fa-solid fa-link-slash" aria-hidden="true"></i>
        </button>`);
    }
    if (item.sharedWithMe) {
      secondaryActions.push(`
        <button type="button" class="btn btn-light saved-action-btn saved-action-delete" data-action="post-action" data-post="leave" data-id="${item.id}"
          aria-label="${escapeHtml(t('Quitter le partage', 'Leave shared scenario'))}" title="${escapeHtml(t('Quitter le partage', 'Leave shared scenario'))}">
          <i class="fa-solid fa-arrow-right-from-bracket" aria-hidden="true"></i>
        </button>`);
    } else {
      secondaryActions.push(`
        <button type="button" class="btn btn-light saved-action-btn saved-action-delete" data-action="post-action" data-post="delete" data-id="${item.id}"
          aria-label="${escapeHtml(t('Supprimer le scénario', 'Delete scenario'))}" title="${escapeHtml(t('Supprimer le scénario', 'Delete scenario'))}">
          <i class="fa-regular fa-trash-can" aria-hidden="true"></i>
        </button>`);
    }

    return `
      <article class="designs-card${isFav ? ' is-favorite' : ''}" data-design-id="${item.id}" draggable="true">
        <div class="designs-card-head">
          <h3 class="designs-card-title">
            <a href="designer.php?remote_design_id=${item.id}">${escapeHtml(title)}</a>
          </h3>
          <button type="button" class="designs-star-btn${isFav ? ' is-favorite' : ''}" data-action="toggle-favorite" data-id="${item.id}"
            aria-label="${escapeHtml(favLabel + (isEnglish() ? ': ' : '\u00A0: ') + title)}" aria-pressed="${isFav ? 'true' : 'false'}" title="${escapeHtml(favLabel)}">
            <i class="${isFav ? 'fa-solid' : 'fa-regular'} fa-star" aria-hidden="true"></i>
          </button>
        </div>

        <div class="designs-card-body">
          <div class="designs-card-meta-row">
            <span class="designs-card-date" title="${escapeHtml(t('Modifié le ', 'Updated ') + updatedFull)}">
              <i class="fa-regular fa-clock" aria-hidden="true"></i>${escapeHtml(t('Modifié ', 'Updated ') + updatedRelative)}
            </span>
            <span class="designs-card-status">
              <i class="${statusIcon}" aria-hidden="true"></i>${escapeHtml(statusText)}
            </span>
          </div>
          ${folderBadge}
          ${tagsHtml}
          ${metaExtra}
        </div>

        <div class="designs-card-footer">
          <a class="btn btn-primary designs-card-open" href="designer.php?remote_design_id=${item.id}">
            <i class="fa-regular fa-folder-open" aria-hidden="true"></i>
            <span>${escapeHtml(t('Ouvrir', 'Open'))}</span>
          </a>
          <div class="designs-card-tools">
            <button type="button" class="btn btn-light saved-action-btn" data-action="organize" data-id="${item.id}"
              aria-label="${escapeHtml(t('Classer', 'Organize'))}" title="${escapeHtml(t('Classer (dossier, étiquettes, favori)', 'Organize (folder, tags, favorite)'))}">
              <i class="fa-solid fa-sliders" aria-hidden="true"></i>
            </button>
            ${secondaryActions.join('')}
          </div>
        </div>
      </article>
    `;
  }

  function buildFolderCard(folder) {
    const folderItems = allScenarios().filter(item => item.folderId === folder.id);
    const preview = sortItems(folderItems)
      .slice(0, 3)
      .map(item => `<li>${escapeHtml(item.title || t('Sans titre', 'Untitled'))}</li>`)
      .join('');
    return `
      <div class="designs-folder-card" data-folder-id="${folder.id}" data-drop-folder="${folder.id}">
        <button type="button" class="designs-folder-open" data-action="open-folder" data-folder-id="${folder.id}" aria-label="${escapeHtml(t('Ouvrir le dossier ', 'Open folder ') + folder.name)}">
          <span class="designs-folder-head">
            <span class="designs-folder-icon" data-color="${escapeHtml(folder.color)}" aria-hidden="true">
              <i class="fa-solid fa-folder"></i>
            </span>
            <span class="designs-folder-text">
              <strong>${escapeHtml(folder.name)}</strong>
              <small>${escapeHtml(plural(folderItems.length, 'scénario', 'scénarios', 'scenario', 'scenarios'))}</small>
            </span>
          </span>
          ${preview
            ? `<ul class="designs-folder-preview">${preview}</ul>`
            : `<span class="designs-folder-empty">${escapeHtml(t('Dossier vide', 'Empty folder'))}</span>`}
        </button>
        <div class="designs-folder-actions">
          <button type="button" class="btn btn-light saved-action-btn" data-action="edit-folder" data-folder-id="${folder.id}"
            aria-label="${escapeHtml(t('Modifier le dossier', 'Edit folder'))}" title="${escapeHtml(t('Renommer ou changer la couleur', 'Rename or change color'))}">
            <i class="fa-solid fa-pen" aria-hidden="true"></i>
          </button>
          <button type="button" class="btn btn-light saved-action-btn saved-action-delete" data-action="delete-folder" data-folder-id="${folder.id}"
            aria-label="${escapeHtml(t('Supprimer le dossier', 'Delete folder'))}" title="${escapeHtml(t('Supprimer le dossier', 'Delete folder'))}">
            <i class="fa-regular fa-trash-can" aria-hidden="true"></i>
          </button>
        </div>
      </div>
    `;
  }

  function buildSection(title, icon, count, bodyHtml, extraClass = '') {
    return `
      <section class="designs-section${extraClass ? ' ' + extraClass : ''}">
        <div class="designs-section-head">
          <h2 class="saved-section-title"><i class="fa-solid ${icon}" aria-hidden="true"></i><span>${escapeHtml(title)}</span><span class="designs-section-count">${count}</span></h2>
        </div>
        ${bodyHtml}
      </section>
    `;
  }

  function renderFiltered(sourceList, scopeName) {
    const results = sortItems(sourceList.filter(matchesFilters));
    const countLabel = plural(results.length, 'résultat', 'résultats', 'result', 'results')
      + (scopeName ? (isEnglish() ? ' in “' + scopeName + '”' : ' dans «\u00A0' + scopeName + '\u00A0»') : '');
    return `
      <div class="designs-results">
        <div class="designs-results-bar">
          <p class="designs-results-count" aria-live="polite">${escapeHtml(countLabel)}</p>
          <button type="button" class="btn btn-light designs-clear-filters-btn" data-action="clear-filters">
            <i class="fa-solid fa-xmark" aria-hidden="true"></i>
            <span>${escapeHtml(t('Effacer les filtres', 'Clear filters'))}</span>
          </button>
        </div>
        ${results.length > 0
          ? `<div class="designs-cards-grid">${results.map(item => buildScenarioCard(item, { showFolder: !scopeName })).join('')}</div>`
          : `<p class="saved-empty">${escapeHtml(t('Aucun scénario ne correspond à ces critères.', 'No scenarios match these filters.'))}</p>`}
      </div>
    `;
  }

  function renderFolderView(folder) {
    const folderItems = allScenarios().filter(item => item.folderId === folder.id);
    const filtering = hasActiveFilters();
    const sorted = sortItems(folderItems);
    const swatches = COLORS.map(c => `
      <button type="button" class="designs-color-swatch${c.key === folder.color ? ' is-selected' : ''}"
        data-action="folder-color" data-folder-id="${folder.id}" data-color="${c.key}"
        aria-label="${escapeHtml(t('Couleur ', 'Color ') + colorLabel(c.key))}"
        aria-pressed="${c.key === folder.color ? 'true' : 'false'}"
        title="${escapeHtml(colorLabel(c.key))}"></button>
    `).join('');

    return `
      <div class="designs-folder-view">
        <div class="designs-folder-bar">
          <span class="designs-folder-bar-icon" data-color="${escapeHtml(folder.color)}" aria-hidden="true">
            <i class="fa-solid fa-folder-open"></i>
          </span>
          <input type="text" class="designs-folder-name-inline" data-folder-rename="${folder.id}" value="${escapeHtml(folder.name)}"
            maxlength="80" aria-label="${escapeHtml(t('Nom du dossier', 'Folder name'))}" />
          <div class="designs-folder-bar-tools">
            <div class="designs-color-swatches" role="group" aria-label="${escapeHtml(t('Couleur du dossier', 'Folder color'))}">${swatches}</div>
            <button type="button" class="btn btn-light saved-action-btn saved-action-delete" data-action="delete-folder" data-folder-id="${folder.id}"
              aria-label="${escapeHtml(t('Supprimer le dossier', 'Delete folder'))}" title="${escapeHtml(t('Supprimer le dossier (les scénarios sont conservés)', 'Delete folder (scenarios are kept)'))}">
              <i class="fa-regular fa-trash-can" aria-hidden="true"></i>
            </button>
          </div>
        </div>
        ${filtering
          ? renderFiltered(folderItems, folder.name)
          : (sorted.length > 0
              ? `<div class="designs-cards-grid">${sorted.map(item => buildScenarioCard(item, { showFolder: false })).join('')}</div>`
              : `<p class="saved-empty">${escapeHtml(t('Ce dossier est vide. Glissez-y un scénario depuis l’accueil ou utilisez le bouton Classer d’une carte.', 'This folder is empty. Drag a scenario into it or use the Organize button on any card.'))}</p>`)}
      </div>
    `;
  }

  function renderRootView() {
    const all = allScenarios();
    if (all.length === 0 && state.folders.length === 0) {
      return `<p class="saved-empty">${escapeHtml(t(
        'Aucune sauvegarde pour le moment. Revenez dans l’éditeur puis utilisez le bouton Enregistrer.',
        'No saved scenarios yet. Return to the editor and use the Save button.'
      ))}</p>`;
    }

    if (hasActiveFilters()) {
      return renderFiltered(all, '');
    }

    const sections = [];
    const favorites = sortItems(all.filter(item => item.isFavorite));
    if (favorites.length > 0) {
      sections.push(buildSection(
        t('Favoris', 'Favorites'),
        'fa-star',
        favorites.length,
        `<div class="designs-cards-grid">${favorites.map(item => buildScenarioCard(item, { showFolder: true })).join('')}</div>`,
        'is-favorites'
      ));
    }

    const folderCards = state.folders.map(buildFolderCard).join('');
    sections.push(buildSection(
      t('Dossiers', 'Folders'),
      'fa-folder',
      state.folders.length,
      `<div class="designs-folders-grid">
        ${folderCards}
        <button type="button" class="designs-new-folder-card" data-action="new-folder" data-drop-folder="new"
          title="${escapeHtml(t('Créer un dossier (vous pouvez aussi y déposer un scénario)', 'Create a folder (you can also drop a scenario here)'))}">
          <i class="fa-solid fa-folder-plus" aria-hidden="true"></i>
          <span>${escapeHtml(t('Nouveau dossier', 'New folder'))}</span>
        </button>
      </div>`,
      'is-folders'
    ));

    const looseOwned = sortItems(state.items.filter(item => !item.isFavorite && item.folderId === null));
    if (looseOwned.length > 0 || state.items.length === 0) {
      sections.push(buildSection(
        state.folders.length > 0 ? t('Scénarios hors dossier', 'Unfiled scenarios') : t('Mes scénarios', 'My scenarios'),
        'fa-layer-group',
        looseOwned.length,
        looseOwned.length > 0
          ? `<div class="designs-cards-grid">${looseOwned.map(item => buildScenarioCard(item, { showFolder: false })).join('')}</div>`
          : `<p class="saved-empty">${escapeHtml(t('Tous vos scénarios sont classés dans des dossiers ou en favoris.', 'All your scenarios are filed in folders or marked as favorites.'))}</p>`
      ));
    }

    const looseShared = sortItems(state.sharedItems.filter(item => !item.isFavorite && item.folderId === null));
    if (looseShared.length > 0) {
      sections.push(buildSection(
        t('Partagés avec moi', 'Shared with me'),
        'fa-user-group',
        looseShared.length,
        `<p class="saved-section-intro">${escapeHtml(t(
          'Scénarios auxquels des collègues vous ont invité. Seul leur propriétaire peut les supprimer.',
          'Scenarios that colleagues invited you to. Their owner alone can delete them.'
        ))}</p>
        <div class="designs-cards-grid">${looseShared.map(item => buildScenarioCard(item, { showFolder: false })).join('')}</div>`,
        'is-shared'
      ));
    }

    return `<div class="designs-sections">${sections.join('')}</div>`;
  }

  /* Le fil d’Ariane du site se prolonge du dossier ouvert ; « Mes scénarios » y redevient un lien,
     qui ramène à l’accueil de la page et sur lequel on peut déposer un scénario pour le sortir du dossier. */
  const breadcrumbPage = els.breadcrumb?.querySelector('li:last-child') || null;
  const breadcrumbPageHtml = breadcrumbPage ? breadcrumbPage.innerHTML : '';

  function renderBreadcrumb(openFolder) {
    if (!els.breadcrumb || !breadcrumbPage) return;
    els.breadcrumb.querySelectorAll('[data-folder-crumb]').forEach(el => el.remove());
    if (!openFolder) {
      breadcrumbPage.innerHTML = breadcrumbPageHtml;
      const label = breadcrumbPage.querySelector('[data-site-i18n-fr]');
      if (label) label.textContent = t(label.dataset.siteI18nFr, label.dataset.siteI18nEn);
      return;
    }
    breadcrumbPage.innerHTML = `<a href="my-designs.php" data-action="close-folder" data-drop-folder="root"
      title="${escapeHtml(t('Revenir à tous les scénarios (déposez un scénario ici pour le sortir du dossier)', 'Back to all scenarios (drop a scenario here to remove it from this folder)'))}">${escapeHtml(t('Mes scénarios', 'My scenarios'))}</a>`;
    els.breadcrumb.insertAdjacentHTML('beforeend', `
      <li class="site-breadcrumb-separator" aria-hidden="true" data-folder-crumb>/</li>
      <li data-folder-crumb><span aria-current="page">${escapeHtml(openFolder.name)}</span></li>`);
  }

  function render() {
    renderHeaderStats();
    renderControls();
    const openFolder = state.openFolderId !== null ? findFolder(state.openFolderId) : null;
    if (!openFolder) state.openFolderId = null;
    renderBreadcrumb(openFolder);
    els.library.innerHTML = openFolder ? renderFolderView(openFolder) : renderRootView();
  }

  // MARK: Actions

  async function toggleFavorite(id) {
    const item = findScenario(id);
    if (!item) return;
    const prev = item.isFavorite;
    item.isFavorite = !prev;
    render();
    try {
      const data = await apiOrganize({ action: 'set_favorite', designId: item.id, favorite: item.isFavorite });
      item.isFavorite = Boolean(data.isFavorite);
      render();
    } catch (error) {
      item.isFavorite = prev;
      render();
      showNotice(error.message, 'error');
    }
  }

  async function moveScenario(designId, folderId) {
    const item = findScenario(designId);
    if (!item) return;
    const targetId = folderId === null || folderId === '' ? null : Number(folderId);
    if (item.folderId === targetId) return;
    const prev = item.folderId;
    item.folderId = targetId;
    render();
    try {
      await apiOrganize({ action: 'move', designId: item.id, folderId: targetId });
      const folder = findFolder(targetId);
      showNotice(
        folder
          ? t('Rangé dans «\u00A0' + folder.name + '\u00A0».', 'Moved to “' + folder.name + '”.')
          : t('Retiré du dossier.', 'Removed from folder.'),
        'success'
      );
    } catch (error) {
      item.folderId = prev;
      render();
      showNotice(error.message, 'error');
    }
  }

  async function updateFolderRemote(folderId, patch) {
    const folder = findFolder(folderId);
    if (!folder) return;
    const prev = { name: folder.name, color: folder.color };
    if (patch.name !== undefined) folder.name = patch.name;
    if (patch.color !== undefined) folder.color = normalizeColor(patch.color);
    try {
      const data = await apiOrganize({ action: 'update_folder', id: folder.id, ...patch });
      folder.name = String(data.folder.name || folder.name);
      folder.color = normalizeColor(data.folder.color);
      state.folders = normalizeFolders(state.folders);
      render();
    } catch (error) {
      folder.name = prev.name;
      folder.color = prev.color;
      render();
      showNotice(error.message, 'error');
    }
  }

  async function deleteFolderRemote(folderId) {
    const folder = findFolder(folderId);
    if (!folder) return;
    try {
      await apiOrganize({ action: 'delete_folder', id: folder.id });
      state.folders = state.folders.filter(f => f.id !== folder.id);
      for (const item of allScenarios()) {
        if (item.folderId === folder.id) item.folderId = null;
      }
      if (state.openFolderId === folder.id) state.openFolderId = null;
      render();
      showNotice(t('Dossier supprimé. Les scénarios ont été conservés.', 'Folder deleted. Scenarios were kept.'), 'success');
    } catch (error) {
      showNotice(error.message, 'error');
    }
  }

  // MARK: Folder Modal

  function openFolderDialog({ mode = 'create', folder = null, designIds = [], onCreated = null } = {}) {
    folderModalState = {
      mode,
      folderId: folder ? folder.id : null,
      color: folder ? folder.color : 'slate',
      pendingDesignIds: Array.isArray(designIds) ? designIds : [],
      onCreated
    };
    els.folderTitle.textContent = mode === 'edit'
      ? t('Modifier le dossier', 'Edit folder')
      : t('Nouveau dossier', 'New folder');
    els.folderNameLabel.textContent = t('Nom', 'Name');
    els.folderColorLabel.textContent = t('Couleur de l’icône', 'Icon color');
    els.folderCancel.textContent = t('Annuler', 'Cancel');
    els.folderSave.textContent = mode === 'edit' ? t('Enregistrer', 'Save') : t('Créer', 'Create');
    els.folderNameInput.value = folder ? folder.name : '';
    els.folderNameInput.placeholder = t('Ex.\u00A0Histoire-géographie, Semestre 1…', 'e.g. History, Semester 1…');
    els.folderError.hidden = true;
    els.folderError.textContent = '';
    renderFolderModalSwatches();
    updateFolderSaveState();
    els.folderDialog.showModal();
    els.folderNameInput.focus();
    els.folderNameInput.select();
  }

  function renderFolderModalSwatches() {
    els.folderColors.innerHTML = COLORS.map(c => `
      <button type="button" role="radio" aria-checked="${c.key === folderModalState.color ? 'true' : 'false'}"
        class="designs-color-swatch${c.key === folderModalState.color ? ' is-selected' : ''}"
        data-modal-color="${c.key}" aria-label="${escapeHtml(colorLabel(c.key))}" title="${escapeHtml(colorLabel(c.key))}">${
          c.key === folderModalState.color ? '<i class="fa-solid fa-check" aria-hidden="true"></i>' : ''}</button>
    `).join('');
  }

  /* Comme dans l’app : « Créer » ou « Enregistrer » reste grisé tant que le nom est vide. */
  function updateFolderSaveState() {
    els.folderSave.disabled = !els.folderNameInput.value.trim();
  }

  els.folderNameInput.addEventListener('input', updateFolderSaveState);

  els.folderColors.addEventListener('click', event => {
    const btn = event.target.closest('[data-modal-color]');
    if (!btn) return;
    folderModalState.color = normalizeColor(btn.dataset.modalColor);
    renderFolderModalSwatches();
  });

  els.folderCancel.addEventListener('click', () => els.folderDialog.close());

  els.folderForm.addEventListener('submit', async event => {
    event.preventDefault();
    const name = els.folderNameInput.value.trim().replace(/\s+/g, ' ');
    if (!name) {
      els.folderError.textContent = t('Saisissez un nom de dossier.', 'Enter a folder name.');
      els.folderError.hidden = false;
      els.folderNameInput.focus();
      return;
    }
    els.folderError.hidden = true;
    els.folderSave.disabled = true;
    try {
      if (folderModalState.mode === 'edit' && folderModalState.folderId) {
        const data = await apiOrganize({
          action: 'update_folder',
          id: folderModalState.folderId,
          name,
          color: folderModalState.color
        });
        const folder = findFolder(folderModalState.folderId);
        if (folder) {
          folder.name = String(data.folder.name);
          folder.color = normalizeColor(data.folder.color);
        }
        state.folders = normalizeFolders(state.folders);
        els.folderDialog.close();
        render();
      } else {
        const data = await apiOrganize({
          action: 'create_folder',
          name,
          color: folderModalState.color,
          designIds: folderModalState.pendingDesignIds
        });
        const created = {
          id: Number(data.folder.id),
          name: String(data.folder.name),
          color: normalizeColor(data.folder.color)
        };
        state.folders = normalizeFolders(state.folders.concat(created));
        for (const movedId of data.movedIds || []) {
          const item = findScenario(movedId);
          if (item) item.folderId = created.id;
        }
        const callback = folderModalState.onCreated;
        els.folderDialog.close();
        render();
        if (typeof callback === 'function') {
          callback(created);
        } else {
          showNotice(t('Dossier «\u00A0' + created.name + '\u00A0» créé.', 'Folder “' + created.name + '” created.'), 'success');
        }
      }
    } catch (error) {
      els.folderError.textContent = error.message;
      els.folderError.hidden = false;
    } finally {
      updateFolderSaveState();
    }
  });

  // MARK: Organize Scenario Modal

  function openOrganizeDialog(designId) {
    const item = findScenario(designId);
    if (!item) return;
    organizeModalState = {
      designId: item.id,
      favorite: Boolean(item.isFavorite),
      tags: (item.tags || []).slice()
    };
    els.organizeTitle.textContent = t('Classer', 'Organize');
    els.organizeSubtitle.textContent = item.title || t('Sans titre', 'Untitled');
    renderOrganizeFavorite();
    els.organizeFolderLabel.textContent = t('Dossier', 'Folder');
    setIconLabel(els.organizeNewFolderBtn, t('Nouveau dossier', 'New folder'));
    els.organizeTagsLabel.textContent = t('Étiquettes', 'Tags');
    els.organizeTagInput.value = '';
    els.organizeTagInput.placeholder = t('Ajouter une étiquette…', 'Add a tag…');
    els.organizeTagInput.title = t(
      'Séparez plusieurs étiquettes par des virgules (12 maximum).',
      'Separate multiple tags with commas (up to 12).'
    );
    setIconLabel(els.organizeTagAddBtn, t('Ajouter l’étiquette', 'Add tag'));
    els.organizeCancel.textContent = t('Annuler', 'Cancel');
    els.organizeSave.textContent = t('Enregistrer', 'Save');
    els.organizeError.hidden = true;
    els.organizeError.textContent = '';

    populateOrganizeFolderSelect(item.folderId);
    renderOrganizeModalTags();
    els.organizeDialog.showModal();
  }

  function setIconLabel(button, label) {
    button.setAttribute('aria-label', label);
    button.title = label;
  }

  function renderOrganizeFavorite() {
    const favorite = organizeModalState.favorite;
    els.organizeFavoriteBtn.classList.toggle('is-favorite', favorite);
    els.organizeFavoriteBtn.setAttribute('aria-pressed', favorite ? 'true' : 'false');
    setIconLabel(els.organizeFavoriteBtn, favorite
      ? t('Retirer des favoris', 'Remove from favorites')
      : t('Ajouter aux favoris', 'Add to favorites'));
    const icon = els.organizeFavoriteBtn.querySelector('i');
    if (icon) icon.className = (favorite ? 'fa-solid' : 'fa-regular') + ' fa-star';
  }

  els.organizeFavoriteBtn.addEventListener('click', () => {
    organizeModalState.favorite = !organizeModalState.favorite;
    renderOrganizeFavorite();
  });

  function populateOrganizeFolderSelect(selectedId) {
    const noneLabel = t('Aucun dossier (accueil)', 'No folder (home)');
    els.organizeFolderSelect.innerHTML = `<option value="">${escapeHtml(noneLabel)}</option>`
      + state.folders.map(f => `<option value="${f.id}">${escapeHtml(f.name)}</option>`).join('');
    els.organizeFolderSelect.value = selectedId ? String(selectedId) : '';
  }

  function renderOrganizeModalTags() {
    const tags = organizeModalState.tags;
    els.organizeTagsList.innerHTML = tags.length > 0
      ? tags.map((tag, idx) => `
          <span class="designs-modal-tag">
            <span>${escapeHtml(tag)}</span>
            <button type="button" data-remove-modal-tag="${idx}" aria-label="${escapeHtml(t('Retirer ', 'Remove ') + tag)}">
              <i class="fa-solid fa-xmark" aria-hidden="true"></i>
            </button>
          </span>
        `).join('')
      : '';

    const allTags = getAllTags(allScenarios());
    els.organizeTagSuggestions.innerHTML = allTags
      .map(entry => `<option value="${escapeHtml(entry.label)}"></option>`)
      .join('');

    const presentKeys = new Set(tags.map(foldText));
    const available = allTags.filter(entry => !presentKeys.has(entry.key)).slice(0, 12);
    if (available.length > 0) {
      els.organizeTagQuick.innerHTML = `
        <span class="designs-tag-quick-label">${escapeHtml(t('Étiquettes existantes', 'Existing tags'))}</span>
        ${available.map(entry => `
          <button type="button" class="designs-tag-quick-btn" data-quick-tag="${escapeHtml(entry.label)}">
            <i class="fa-solid fa-plus" aria-hidden="true"></i>${escapeHtml(entry.label)}
          </button>
        `).join('')}
      `;
      els.organizeTagQuick.hidden = false;
    } else {
      els.organizeTagQuick.innerHTML = '';
      els.organizeTagQuick.hidden = true;
    }
  }

  function addOrganizeTagsFromInput(raw) {
    const incoming = normalizeTags(raw);
    if (incoming.length === 0) return;
    const merged = normalizeTags(organizeModalState.tags.concat(incoming));
    organizeModalState.tags = merged;
    renderOrganizeModalTags();
  }

  els.organizeTagForm.addEventListener('submit', event => {
    event.preventDefault();
    const raw = els.organizeTagInput.value;
    if (!raw.trim()) return;
    addOrganizeTagsFromInput(raw);
    els.organizeTagInput.value = '';
    els.organizeTagInput.focus();
  });

  els.organizeTagsList.addEventListener('click', event => {
    const btn = event.target.closest('[data-remove-modal-tag]');
    if (!btn) return;
    const index = Number(btn.dataset.removeModalTag);
    organizeModalState.tags = organizeModalState.tags.filter((_, i) => i !== index);
    renderOrganizeModalTags();
  });

  els.organizeTagQuick.addEventListener('click', event => {
    const btn = event.target.closest('[data-quick-tag]');
    if (!btn) return;
    addOrganizeTagsFromInput([btn.dataset.quickTag]);
  });

  els.organizeNewFolderBtn.addEventListener('click', () => {
    openFolderDialog({
      mode: 'create',
      onCreated: created => {
        populateOrganizeFolderSelect(created.id);
      }
    });
  });

  els.organizeCancel.addEventListener('click', () => els.organizeDialog.close());

  els.organizeSave.addEventListener('click', async () => {
    const item = findScenario(organizeModalState.designId);
    if (!item) return;
    if (els.organizeTagInput.value.trim()) {
      addOrganizeTagsFromInput(els.organizeTagInput.value);
      els.organizeTagInput.value = '';
    }
    const folderId = els.organizeFolderSelect.value === '' ? null : Number(els.organizeFolderSelect.value);
    const favorite = organizeModalState.favorite;
    const tags = normalizeTags(organizeModalState.tags);
    els.organizeSave.disabled = true;
    els.organizeError.hidden = true;
    try {
      const data = await apiOrganize({
        action: 'set_organization',
        designId: item.id,
        folderId,
        favorite,
        tags
      });
      item.folderId = data.organization.folderId;
      item.isFavorite = Boolean(data.organization.isFavorite);
      item.tags = normalizeTags(data.organization.tags || []);
      els.organizeDialog.close();
      render();
      showNotice(t('Classement enregistré.', 'Organization saved.'), 'success');
    } catch (error) {
      els.organizeError.textContent = error.message;
      els.organizeError.hidden = false;
    } finally {
      els.organizeSave.disabled = false;
    }
  });

  // MARK: Confirmation Dialog

  function openConfirmDialog({ title, message, confirmLabel, onConfirm }) {
    const cancelBtn = els.confirmDialog.querySelector('[data-saved-cancel]');
    const confirmBtn = els.confirmDialog.querySelector('[data-saved-confirm]');
    els.confirmDialog.querySelector('h2').textContent = title;
    els.confirmDialog.querySelector('p').textContent = message;
    cancelBtn.textContent = t('Annuler', 'Cancel');
    confirmBtn.textContent = confirmLabel;
    confirmCallback = onConfirm;
    confirmPreviousFocus = document.activeElement;
    els.confirmDialog.returnValue = '';
    els.confirmDialog.showModal();
    cancelBtn.focus();
  }

  els.confirmDialog.querySelector('[data-saved-cancel]').addEventListener('click', () => els.confirmDialog.close('cancel'));
  els.confirmDialog.querySelector('[data-saved-confirm]').addEventListener('click', () => els.confirmDialog.close('confirm'));
  els.confirmDialog.addEventListener('cancel', event => {
    event.preventDefault();
    els.confirmDialog.close('cancel');
  });
  els.confirmDialog.addEventListener('close', () => {
    const cb = confirmCallback;
    confirmCallback = null;
    if (confirmPreviousFocus && confirmPreviousFocus.isConnected) confirmPreviousFocus.focus();
    if (els.confirmDialog.returnValue === 'confirm' && typeof cb === 'function') {
      cb();
    }
  });

  function submitPostAction(action, designId) {
    const labels = {
      delete: [
        t('Supprimer le scénario', 'Delete scenario'),
        t('Supprimer définitivement ce scénario ? Cette action est irréversible.', 'Permanently delete this scenario? This action cannot be undone.'),
        t('Supprimer', 'Delete')
      ],
      leave: [
        t('Quitter le partage', 'Leave shared scenario'),
        t('Quitter ce scénario partagé ? Il disparaîtra de votre liste\u00A0; son propriétaire le conserve et pourra vous inviter de nouveau.', 'Leave this shared scenario? It will disappear from your list; its owner keeps it and can invite you again.'),
        t('Quitter', 'Leave')
      ],
      unlist: [
        t('Retirer des partages', 'Remove from shared catalog'),
        t('Retirer ce scénario de la page des partages ? Son lien de consultation restera actif.', 'Remove this scenario from the shared catalog? Its view link will remain active.'),
        t('Retirer', 'Remove')
      ],
      revoke_share: [
        t('Révoquer le lien de partage', 'Revoke share link'),
        t('Révoquer ce lien de partage ? Il cessera immédiatement de fonctionner et le scénario sera retiré des partages.', 'Revoke this share link? It will stop working immediately and the scenario will be removed from the shared catalog.'),
        t('Révoquer le lien', 'Revoke link')
      ]
    }[action];
    if (!labels) return;
    openConfirmDialog({
      title: labels[0],
      message: labels[1],
      confirmLabel: labels[2],
      onConfirm: () => {
        els.postForm.elements.action.value = action;
        els.postForm.elements.design_id.value = String(designId);
        els.postForm.submit();
      }
    });
  }

  // MARK: Filters & Events

  els.searchInput.addEventListener('input', () => {
    state.filters.query = els.searchInput.value;
    render();
  });

  els.favoritesBtn.addEventListener('click', () => {
    state.filters.favoritesOnly = !state.filters.favoritesOnly;
    render();
  });

  els.dateFilter.addEventListener('change', () => {
    state.filters.date = els.dateFilter.value || 'all';
    render();
  });

  els.sortSelect.addEventListener('change', () => {
    state.filters.sort = els.sortSelect.value || 'recent';
    render();
  });

  els.tagFilters.addEventListener('click', event => {
    const btn = event.target.closest('[data-filter-tag]');
    if (!btn) return;
    const key = btn.dataset.filterTag || '';
    // Second click on active tag lifts the filter (Audience behavior).
    state.filters.tag = state.filters.tag === key ? '' : key;
    render();
  });

  els.newFolderBtn.addEventListener('click', () => openFolderDialog({ mode: 'create' }));

  els.library.addEventListener('click', event => {
    const target = event.target.closest('[data-action]');
    if (!target) return;
    const action = target.dataset.action;

    if (action === 'toggle-favorite') {
      toggleFavorite(Number(target.dataset.id));
    } else if (action === 'organize') {
      openOrganizeDialog(Number(target.dataset.id));
    } else if (action === 'filter-tag') {
      const key = target.dataset.tag || '';
      state.filters.tag = state.filters.tag === key ? '' : key;
      render();
    } else if (action === 'clear-filters') {
      state.filters.query = '';
      state.filters.favoritesOnly = false;
      state.filters.date = 'all';
      state.filters.tag = '';
      els.searchInput.value = '';
      els.dateFilter.value = 'all';
      render();
    } else if (action === 'open-folder') {
      state.openFolderId = Number(target.dataset.folderId);
      render();
    } else if (action === 'new-folder') {
      openFolderDialog({ mode: 'create' });
    } else if (action === 'edit-folder') {
      const folder = findFolder(target.dataset.folderId);
      if (folder) openFolderDialog({ mode: 'edit', folder });
    } else if (action === 'folder-color') {
      updateFolderRemote(Number(target.dataset.folderId), { color: target.dataset.color });
    } else if (action === 'delete-folder') {
      const folder = findFolder(target.dataset.folderId);
      if (!folder) return;
      openConfirmDialog({
        title: t('Supprimer le dossier', 'Delete folder'),
        message: t(
          'Supprimer le dossier «\u00A0' + folder.name + '\u00A0» ? Les scénarios qu’il contient seront conservés.',
          'Delete folder “' + folder.name + '”? Scenarios inside will be kept.'
        ),
        confirmLabel: t('Supprimer', 'Delete'),
        onConfirm: () => deleteFolderRemote(folder.id)
      });
    } else if (action === 'post-action') {
      submitPostAction(target.dataset.post, Number(target.dataset.id));
    }
  });

  // Inline folder rename inside open folder view
  els.library.addEventListener('keydown', event => {
    const input = event.target.closest('[data-folder-rename]');
    if (!input) return;
    if (event.key === 'Enter') {
      event.preventDefault();
      input.blur();
    } else if (event.key === 'Escape') {
      const folder = findFolder(input.dataset.folderRename);
      if (folder) input.value = folder.name;
      input.blur();
    }
  });

  els.library.addEventListener('focusout', event => {
    const input = event.target.closest('[data-folder-rename]');
    if (!input) return;
    const folderId = Number(input.dataset.folderRename);
    const folder = findFolder(folderId);
    if (!folder) return;
    const next = input.value.trim().replace(/\s+/g, ' ');
    if (!next) {
      input.value = folder.name;
      return;
    }
    if (next !== folder.name) {
      updateFolderRemote(folderId, { name: next });
    }
  });

  // MARK: Drag-and-drop scenarios onto folders

  let draggedDesignId = null;

  els.library.addEventListener('dragstart', event => {
    const card = event.target.closest('.designs-card[data-design-id]');
    if (!card) return;
    draggedDesignId = Number(card.dataset.designId);
    card.classList.add('is-dragging');
    if (event.dataTransfer) {
      event.dataTransfer.effectAllowed = 'move';
      event.dataTransfer.setData(DRAG_TYPE, String(draggedDesignId));
      event.dataTransfer.setData('text/plain', String(draggedDesignId));
    }
  });

  els.library.addEventListener('dragend', event => {
    const card = event.target.closest('.designs-card');
    if (card) card.classList.remove('is-dragging');
    draggedDesignId = null;
    document.querySelectorAll('.is-drop-target').forEach(el => el.classList.remove('is-drop-target'));
  });

  // Les zones de dépôt sont dans la bibliothèque et dans le fil d’Ariane (« Mes scénarios »).
  const dropAreas = [els.library, els.breadcrumb].filter(Boolean);
  const onDropAreas = (type, handler) => dropAreas.forEach(area => area.addEventListener(type, handler));

  if (els.breadcrumb) {
    els.breadcrumb.addEventListener('click', event => {
      if (!event.target.closest('[data-action="close-folder"]')) return;
      event.preventDefault();
      state.openFolderId = null;
      render();
    });
  }

  onDropAreas('dragover', event => {
    const zone = event.target.closest('[data-drop-folder]');
    if (!zone || !draggedDesignId) return;
    event.preventDefault();
    if (event.dataTransfer) event.dataTransfer.dropEffect = 'move';
    zone.classList.add('is-drop-target');
  });

  onDropAreas('dragleave', event => {
    const zone = event.target.closest('[data-drop-folder]');
    if (!zone) return;
    if (!zone.contains(event.relatedTarget)) {
      zone.classList.remove('is-drop-target');
    }
  });

  onDropAreas('drop', event => {
    const zone = event.target.closest('[data-drop-folder]');
    if (!zone) return;
    event.preventDefault();
    zone.classList.remove('is-drop-target');
    const rawId = draggedDesignId || Number(event.dataTransfer?.getData(DRAG_TYPE) || 0);
    if (!rawId) return;
    const target = zone.dataset.dropFolder;
    if (target === 'root') {
      moveScenario(rawId, null);
    } else if (target === 'new') {
      openFolderDialog({ mode: 'create', designIds: [rawId] });
    } else {
      moveScenario(rawId, Number(target));
    }
  });

  // React to site language switcher
  const langObserver = new MutationObserver(() => render());
  langObserver.observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });

  render();
}());
