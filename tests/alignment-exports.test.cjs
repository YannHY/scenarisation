const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function loadModules() {
  const context = vm.createContext({ window: {}, TextEncoder });
  const designer = fs.readFileSync(path.join(__dirname, '../designer.php'), 'utf8');
  const scripts = [...designer.matchAll(/<script src="(js\/(?:competency-[^"?]+|editor\/[^"?]+)\.js)\?/g)];
  for (const [, filename] of scripts) {
    vm.runInContext(fs.readFileSync(path.join(__dirname, '..', filename), 'utf8'), context, { filename });
  }
  return context.window.LearningDesignerModules;
}

// Les objets viennent d’un autre contexte d’exécution : comparer leur forme sérialisée.
const same = (actual, expected) => assert.equal(JSON.stringify(actual), JSON.stringify(expected));

function scenario() {
  return {
    meta: {
      name: 'Photosynthèse',
      sliders: [
        { id: 'o1', verb: 'Expliquer', text: 'le rôle de la lumière' },
        { id: 'o2', verb: '', text: 'Réaliser un protocole' },
        { id: 'o3', verb: 'Interpréter', text: 'un graphique' }
      ]
    },
    sessions: [{ id: 's1', title: 'Découvrir', activities: [
      { id: 'a1', title: 'Expérience', type: 'practice', duration: 20, outcomeIds: ['o3', 'o1', 'gone'] },
      { id: 'a2', title: 'Lecture', type: 'read', duration: 10 }
    ] }, { id: 's2', title: 'Vide', activities: [] }]
  };
}

// Même mise en forme que slidersToString() dans js/interface.js.
function slidersToString(sliders) {
  if (!Array.isArray(sliders)) return typeof sliders === 'string' ? sliders : '';
  return sliders.map((outcome) => {
    const label = outcome.verb || outcome.categoryLabel || '';
    return label ? `${label}: ${outcome.text || ''}` : (outcome.text || '');
  }).filter(Boolean).join('\n');
}

const outcomeLabel = (outcome) => [outcome.verb || outcome.categoryLabel, outcome.text].filter(Boolean).join(' · ');

function exporterFor(state, modules) {
  const label = (value) => String(value ?? '');
  return modules.createExports({
    getState: () => state,
    escapeHtml: (text) => String(text),
    totalSessionMinutes: (session) => session.activities.reduce((sum, activity) => sum + activity.duration, 0),
    splitMinutesToPedagogicalTime: (minutes) => ({ days: 0, hours: Math.floor(minutes / 60), minutes: minutes % 60 }),
    getDayHours: () => 7,
    labelForDeliveryMode: label, labelForSchoolSystem: label, labelForSchoolLevel: label, labelForType: label,
    labelForGroupMode: label, labelForTeachingMode: label, labelForSyncMode: label, labelForLocationMode: label,
    labelForEvaluationMode: label,
    aiasSummary: () => 'AIAS',
    SELECTABLE_TOOLS_DATA: [],
    formatCompetencyLabel: (tool) => tool.id,
    formatCompetencyShortCode: (tool) => tool.id,
    defaultSessionTitle: (number) => `Séance ${number}`,
    slidersToString,
    activityOutcomeLabels: (activity) => (activity.outcomeIds || [])
      .map((id) => state.meta.sliders.find((outcome) => outcome.id === id))
      .filter(Boolean)
      .map(outcomeLabel)
  });
}

function importerFor(exporter, modules) {
  let sequence = 0;
  return modules.createImports({
    normalizeToken: modules.config.normalizeToken,
    SPREADSHEET_COLUMNS: exporter.SPREADSHEET_COLUMNS,
    I18N: modules.config.I18N,
    SCHOOL_SYSTEM_OPTIONS: modules.config.SCHOOL_SYSTEM_OPTIONS,
    SCHOOL_LEVEL_OPTIONS: modules.config.SCHOOL_LEVEL_OPTIONS,
    DEFAULT_DAY_HOURS: modules.config.DEFAULT_DAY_HOURS,
    normalizePedagogicalTime: (days, hours, minutes) => ({ days, hours, minutes }),
    createNewDesignState: () => ({ meta: { uiLanguage: 'fr' }, sessions: [] }),
    toPlainTextareaValue: (value) => String(value ?? ''),
    nextId: () => `id_${++sequence}`,
    currentLang: () => 'fr',
    defaultSessionTitle: (number) => `Séance ${number}`,
    normalizeActivity: () => {},
    hydrateState: (parsed) => parsed,
    parseAiasValue: () => ({ version: '2.1', status: 'undecided', level: null }),
    defaultAiasState: () => ({ version: '2.1', status: 'undecided', level: null })
  });
}

const csv = (rows) => rows.map((row) => row.map((cell) => `"${String(cell ?? '').replace(/"/g, '""')}"`).join(',')).join('\n');
// Libellés des acquis visés par chaque activité, pour comparer un scénario et sa copie importée.
const links = (state) => state.sessions.flatMap((session) => session.activities).map((activity) =>
  (activity.outcomeIds || []).map((id) => state.meta.sliders.find((outcome) => outcome.id === id)).filter(Boolean).map(outcomeLabel));

test('teacher exports name the targeted outcomes right after the activity title', () => {
  const modules = loadModules();
  const exporter = exporterFor(scenario(), modules);
  const decode = (content) => (typeof content === 'string' ? content : new TextDecoder().decode(content));
  const expected = 'Interpréter · un graphique\u00a0; Expliquer · le rôle de la lumière';
  const markdown = exporter.buildMarkdownExport('full');
  for (const output of [markdown, exporter.buildHtmlExportDocument('full'), decode(exporter.buildWordExportDocument('full'))]) {
    assert.ok(output.includes('Acquis visés'));
    assert.ok(output.includes(expected));
  }
  // Une app qui ne connaît pas la ligne la rattache au champ précédent : elle ne doit jamais suivre les consignes.
  assert.match(markdown, /- Titre: Expérience\n- Acquis visés: [^\n]+\n- Durée: 20 min/);
  assert.doesNotMatch(exporter.buildMarkdownExport('students'), /Acquis visés/);
});

test('a Markdown export restores its outcome links on import', () => {
  const modules = loadModules();
  const state = scenario();
  state.meta.sliders.push({ id: 'o4', verb: 'Comparer', text: 'deux milieux ; conclure' });
  state.sessions[0].activities[1].outcomeIds = ['o4', 'o2'];
  const exporter = exporterFor(state, modules);
  const imported = importerFor(exporter, modules).buildStateFromMarkdown(exporter.buildMarkdownExport('full'));
  same(links(imported), [['Expliquer · le rôle de la lumière', 'Interpréter · un graphique'],
    ['Réaliser un protocole', 'Comparer · deux milieux ; conclure']]);
  assert.ok(imported.sessions.flatMap((session) => session.activities).every((activity) => !('_outcomeLabels' in activity)));
});

test('the spreadsheet keeps each activity linked to the same outcomes after a round trip', () => {
  const modules = loadModules();
  const state = scenario();
  // Les cas qui décalaient les rangs : acquis vide, saut de ligne et barre verticale dans le texte.
  state.meta.sliders = [
    { id: 'blank', verb: '', text: '' },
    { id: 'multi', verb: 'Décrire', text: 'ligne 1\nligne 2' },
    { id: 'pipe', verb: '', text: 'observer | noter' },
    { id: 'last', verb: 'Expliquer', categoryLabel: 'Comprendre', text: 'le résultat' }
  ];
  state.sessions[0].activities[0].outcomeIds = ['last', 'multi', 'blank', 'gone'];
  state.sessions[0].activities[1].outcomeIds = ['pipe'];
  const exporter = exporterFor(state, modules);
  const rows = exporter.buildSpreadsheetRows('full');
  assert.equal(rows[0].at(-1), 'Acquis visés (rangs)');
  assert.ok(rows.every((row) => row.length === rows[0].length));
  same(rows.slice(1).map((row) => row.at(-1)), ['1;3', '2', '']);

  const imported = importerFor(exporter, modules).buildStateFromCsv(csv(rows));
  same(imported.meta.sliders.map(outcomeLabel), ['Décrire · ligne 1 ligne 2', 'observer / noter', 'Expliquer · le résultat']);
  same(links(imported), [['Décrire · ligne 1 ligne 2', 'Expliquer · le résultat'], ['observer / noter']]);
});

test('the spreadsheet import reads app exports and leaves older files unchanged', () => {
  const modules = loadModules();
  const exporter = exporterFor(scenario(), modules);
  const importer = importerFor(exporter, modules);
  const header = 'session_index,session_title,activity_index,activity_title,learning_type,duration_minutes,design_sliders';

  // Les apps Mac et iPad séparent les acquis par une barre verticale.
  const fromApp = importer.buildStateFromCsv([
    `${header},Acquis visés (rangs)`,
    '1,Découvrir,1,Expérience,Pratiquer,20,le rôle de la lumière | un protocole,"2; 9;2"'
  ].join('\n'));
  assert.equal(fromApp.meta.sliders.length, 2);
  same(fromApp.sessions[0].activities[0].outcomeIds, [fromApp.meta.sliders[1].id]);

  // Un tableur sans la colonne garde l’ancien import des acquis, d’un seul bloc.
  const outcomes = 'Expliquer: le rôle de la lumière\nRéaliser un protocole';
  const legacy = importer.buildStateFromCsv([header, `1,Découvrir,1,Expérience,Pratiquer,20,"${outcomes}"`].join('\n'));
  assert.equal(legacy.meta.sliders, outcomes);
  assert.ok(!('outcomeIds' in legacy.sessions[0].activities[0]));
});
