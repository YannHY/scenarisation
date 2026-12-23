const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function loadVerification() {
  const context = vm.createContext({ window: { LearningDesignerModules: {} } });
  const filename = 'js/editor/verification.js';
  vm.runInContext(fs.readFileSync(path.join(__dirname, '..', filename), 'utf8'), context, { filename });
  return context.window.LearningDesignerModules;
}

const { verification } = loadVerification();
const { verifyScenario, buildAlignment, normalizeVerificationSettings, DEFAULT_THRESHOLDS } = verification;

let counter = 0;
function activity(overrides = {}) {
  counter += 1;
  return {
    id: `a${counter}`, title: `Activité ${counter}`, type: 'practice', duration: 10, groupMode: 'subgroups',
    teachingMode: 'guided', syncMode: 'sync', locationMode: 'onsite', evaluationMode: 'none',
    aias: { version: '2.1', status: 'not_applicable', level: null }, outcomeIds: [], ...overrides
  };
}
function scenario(sessions, outcomes = [], verification) {
  return {
    meta: { sliders: outcomes, ...(verification ? { verification } : {}) },
    sessions: sessions.map((activities, index) => ({ id: `s${index + 1}`, title: `Moment ${index + 1}`, activities }))
  };
}
const outcome = (id, text = `Acquis ${id}`) => ({ id, category: 'apply', verb: 'Appliquer', text });
const ids = (findings) => Array.from(findings, (finding) => finding.id);

// Scénario équilibré : quatre types, des sous-groupes, un acquis travaillé puis évalué.
function balanced() {
  return scenario([[
    activity({ type: 'read', outcomeIds: ['o1'] }),
    activity({ type: 'discuss', outcomeIds: ['o1'] }),
    activity({ type: 'practice', evaluationMode: 'formative', outcomeIds: ['o1'] }),
    activity({ type: 'produce', outcomeIds: ['o1'] })
  ]], [outcome('o1')]);
}

test('a balanced and aligned scenario raises no finding', () => {
  assert.deepEqual(ids(verifyScenario(balanced())), []);
});

test('an empty scenario raises no finding', () => {
  assert.deepEqual(ids(verifyScenario(scenario([[]]))), []);
  assert.deepEqual(ids(verifyScenario({})), []);
});

test('alignment separates outcomes that are untargeted, unassessed, assessed only, or aligned', () => {
  const doc = scenario([[
    activity({ outcomeIds: ['worked', 'aligned'] }),
    activity({ evaluationMode: 'summative', outcomeIds: ['assessedOnly', 'aligned'] }),
    activity({ evaluationMode: 'diagnostic', outcomeIds: ['diagnosed', 'ghost'] }),
    activity()
  ]], [outcome('untargeted'), outcome('worked'), outcome('assessedOnly'), outcome('aligned'), outcome('diagnosed')]);
  const alignment = buildAlignment(doc);
  const statuses = Object.fromEntries(Array.from(alignment.rows, (row) => [row.outcome.id, row.status]));
  assert.deepEqual(statuses, {
    untargeted: 'untargeted', worked: 'notAssessed', assessedOnly: 'notDeveloped',
    aligned: 'aligned', diagnosed: 'notAssessed'
  });
  assert.equal(alignment.unlinked.length, 1);
  assert.equal(alignment.rows.find((row) => row.outcome.id === 'aligned').minutes, 20);
  const findings = verifyScenario(doc);
  assert.deepEqual(ids(findings).filter((id) => ['VE-02', 'VE-03', 'VE-04'].includes(id)), ['VE-02', 'VE-03', 'VE-04']);
  assert.equal(findings.find((finding) => finding.id === 'VE-03').params.outcomes.length, 2);
});

test('a formative activity both develops and assesses its outcome', () => {
  const doc = scenario([[activity({ evaluationMode: 'formative', outcomeIds: ['o1'] })]], [outcome('o1')]);
  assert.equal(buildAlignment(doc).rows[0].status, 'aligned');
});

test('links to deleted outcomes are ignored', () => {
  const doc = scenario([[activity({ outcomeIds: ['gone'] })]], [outcome('o1')]);
  const alignment = buildAlignment(doc);
  assert.equal(alignment.rows[0].status, 'untargeted');
  assert.equal(alignment.unlinked.length, 1);
});

test('an assessed activity without outcome and a scenario without outcome are reported', () => {
  const linked = scenario([[
    activity({ outcomeIds: ['o1'] }), activity({ evaluationMode: 'formative', outcomeIds: ['o1'] }),
    activity({ evaluationMode: 'formative' })
  ]], [outcome('o1')]);
  assert.ok(ids(verifyScenario(linked)).includes('VE-05'));
  const none = scenario([[activity()]]);
  assert.deepEqual(ids(verifyScenario(none)), ['VE-06']);
});

test('an empty moment is a point to fix and comes first', () => {
  const doc = balanced();
  doc.sessions.push({ id: 's2', title: 'Vide', activities: [] });
  const findings = verifyScenario(doc);
  assert.equal(findings[0].id, 'VE-01');
  assert.equal(findings[0].level, 'warning');
  assert.equal(findings[0].params.sessions[0].sessionIndex, 1);
});

test('balance rules wait for three activities', () => {
  const doc = scenario([[activity({ groupMode: 'whole' }), activity({ groupMode: 'whole' })]]);
  assert.deepEqual(ids(verifyScenario(doc)), ['VE-06']);
});

test('missing assessment, missing production and whole-class only are reported', () => {
  const doc = scenario([[
    activity({ type: 'read', groupMode: 'whole' }), activity({ type: 'discuss', groupMode: 'whole' }),
    activity({ type: 'practice', groupMode: 'whole' })
  ]]);
  const found = ids(verifyScenario(doc));
  for (const id of ['VE-07', 'VE-10', 'VE-12']) assert.ok(found.includes(id), id);
  assert.ok(!found.includes('VE-09'));
});

test('a dominant learning type is reported against the threshold in use', () => {
  const doc = balanced();
  doc.sessions[0].activities[0].duration = 60;
  doc.sessions[0].activities[0].type = 'discuss';
  const finding = verifyScenario(doc).find((item) => item.id === 'VE-08');
  assert.equal(finding.params.type, 'discuss');
  assert.equal(finding.params.share, 78);
  assert.equal(finding.params.threshold, 60);
  doc.meta.verification = { thresholds: { dominantTypeShare: 80 } };
  assert.ok(!ids(verifyScenario(doc)).includes('VE-08'));
});

test('a single learning type is reported as a lack of variety, not as dominance', () => {
  const doc = scenario([[
    activity({ type: 'produce' }), activity({ type: 'produce' }), activity({ type: 'produce' }),
    activity({ type: 'produce', evaluationMode: 'formative' })
  ]]);
  const found = ids(verifyScenario(doc));
  assert.ok(found.includes('VE-09'));
  assert.ok(!found.includes('VE-08'));
});

test('consecutive reception activities are added up within a moment only', () => {
  const doc = balanced();
  doc.sessions.push({ id: 's2', title: 'Exposé', activities: [
    activity({ type: 'read', duration: 20, outcomeIds: ['o1'] }),
    activity({ type: 'read', duration: 15, outcomeIds: ['o1'] }),
    activity({ type: 'produce', duration: 30, outcomeIds: ['o1'] }),
    activity({ type: 'read', duration: 25, outcomeIds: ['o1'] })
  ] });
  doc.sessions.push({ id: 's3', title: 'Suite', activities: [
    activity({ type: 'read', duration: 25, outcomeIds: ['o1'] })
  ] });
  const finding = verifyScenario(doc).find((item) => item.id === 'VE-11');
  assert.equal(finding.params.runs.length, 1);
  assert.equal(finding.params.runs[0].minutes, 35);
  assert.equal(finding.params.runs[0].sessionIndex, 1);
});

test('a high-stakes assessment must state the role of AI', () => {
  const doc = balanced();
  const target = doc.sessions[0].activities[3];
  target.evaluationMode = 'summative';
  target.aias = { version: '2.1', status: 'undecided', level: null };
  assert.ok(ids(verifyScenario(doc)).includes('VE-13'));
  target.aias = { version: '2.1', status: 'specified', level: 2 };
  assert.ok(!ids(verifyScenario(doc)).includes('VE-13'));
  target.aias = 3;
  assert.ok(!ids(verifyScenario(doc)).includes('VE-13'));
});

test('advice can be ignored, points to fix cannot', () => {
  const doc = scenario([[activity({ outcomeIds: ['o2'] }), activity(), activity()], []], [outcome('o1'), outcome('o2')],
    { ignored: ['VE-07', 'VE-02', 'VE-99'] });
  const findings = verifyScenario(doc);
  assert.equal(findings.find((finding) => finding.id === 'VE-07').ignored, true);
  assert.equal(findings.find((finding) => finding.id === 'VE-02').ignored, false);
  assert.equal(findings.find((finding) => finding.id === 'VE-01').ignored, false);
  assert.deepEqual(Array.from(normalizeVerificationSettings(doc.meta.verification).ignored), ['VE-07']);
});

test('outcomes that no activity targets yet raise one piece of advice, not a point to fix each', () => {
  const doc = scenario([[activity(), activity({ evaluationMode: 'formative' })]], [outcome('o1'), outcome('o2')]);
  const findings = verifyScenario(doc);
  assert.deepEqual(ids(findings), ['VE-06']);
  assert.equal(findings[0].params.unlinked, true);
  assert.equal(findings[0].level, 'advice');
  doc.sessions[0].activities[0].outcomeIds = ['o1'];
  assert.deepEqual(ids(verifyScenario(doc)), ['VE-02', 'VE-03', 'VE-05']);
});

test('two outcomes sharing an id link to the first one', () => {
  const doc = scenario([[activity({ outcomeIds: ['dup'] })]], [outcome('dup', 'premier'), outcome('dup', 'second')]);
  const [first, second] = buildAlignment(doc).rows;
  assert.equal(first.linked.length, 1);
  assert.equal(second.linked.length, 0);
});

test('the share compared with the threshold is the rounded one shown in the message', () => {
  const doc = scenario([[
    activity({ type: 'read', duration: 61, outcomeIds: ['o1'] }),
    activity({ type: 'discuss', duration: 20, evaluationMode: 'formative', outcomeIds: ['o1'] }),
    activity({ type: 'produce', duration: 20, outcomeIds: ['o1'] })
  ]], [outcome('o1')]);
  assert.ok(!ids(verifyScenario(doc)).includes('VE-08'));
  doc.sessions[0].activities[0].duration = 63;
  assert.equal(verifyScenario(doc).find((item) => item.id === 'VE-08').params.share, 61);
});

test('a tie between dominant types is settled by the reference order of types', () => {
  const doc = scenario([[
    activity({ type: 'produce', duration: 30, outcomeIds: ['o1'] }),
    activity({ type: 'read', duration: 30, evaluationMode: 'formative', outcomeIds: ['o1'] }),
    activity({ type: 'discuss', duration: 10, outcomeIds: ['o1'] })
  ]], [outcome('o1')], { thresholds: { dominantTypeShare: 40 } });
  assert.equal(verifyScenario(doc).find((item) => item.id === 'VE-08').params.type, 'read');
});

test('a moment with several long reception runs is reported once, with its longest run', () => {
  const doc = balanced();
  doc.sessions.push({ id: 's2', title: 'Double exposé', activities: [
    activity({ type: 'read', duration: 40, outcomeIds: ['o1'] }),
    activity({ type: 'discuss', duration: 5, outcomeIds: ['o1'] }),
    activity({ type: 'read', duration: 45, outcomeIds: ['o1'] })
  ] });
  const finding = verifyScenario(doc).find((item) => item.id === 'VE-11');
  assert.equal(finding.params.runs.length, 1);
  assert.equal(finding.params.runs[0].minutes, 45);
});

test('settings are stored sparsely and the key stays once created', () => {
  const modules = loadVerification();
  const state = { meta: {}, sessions: [] };
  let saves = 0;
  const editor = modules.createVerification({ getState: () => state, t: (key) => key, saveState: () => { saves += 1; } });
  const settings = () => modules.verification.normalizeVerificationSettings(state.meta.verification);

  editor.storeSettings(settings());
  assert.ok(!('verification' in state.meta), 'default settings do not create the key');

  const changed = settings();
  changed.thresholds.dominantTypeShare = 80;
  editor.storeSettings(changed);
  assert.equal(JSON.stringify(state.meta.verification), JSON.stringify({ thresholds: { dominantTypeShare: 80 } }));

  const ignoring = settings();
  ignoring.ignored.push('VE-07');
  editor.storeSettings(ignoring);
  const reset = settings();
  reset.thresholds.dominantTypeShare = 60;
  reset.ignored = [];
  editor.storeSettings(reset);
  // Revenir aux valeurs par défaut vide les réglages sans retirer la clé : une fusion compare alors chaque réglage.
  assert.equal(JSON.stringify(state.meta.verification), JSON.stringify({ thresholds: {}, ignored: [] }));
  assert.equal(modules.verification.isDefaultSettings(settings()), true);
  assert.equal(saves, 4);
});

test('an emptied threshold field returns to its default, not to the minimum', () => {
  const { clampThreshold } = verification;
  assert.equal(clampThreshold('dominantTypeShare', ''), 60);
  assert.equal(clampThreshold('dominantTypeShare', null), 60);
  assert.equal(clampThreshold('dominantTypeShare', '200'), 95);
  assert.equal(clampThreshold('receptionRunMinutes', ' 12 '), 12);
  const settings = normalizeVerificationSettings({ thresholds: { minLearningTypes: null, receptionRunMinutes: '' } });
  assert.equal(settings.thresholds.minLearningTypes, 3);
  assert.equal(settings.thresholds.receptionRunMinutes, 30);
});

test('settings are clamped and fall back to defaults', () => {
  const settings = normalizeVerificationSettings({ thresholds: { dominantTypeShare: 500, receptionRunMinutes: 'x', minLearningTypes: 1 } });
  assert.deepEqual({ ...settings.thresholds }, { dominantTypeShare: 95, receptionRunMinutes: 30, minLearningTypes: 2 });
  assert.deepEqual({ ...normalizeVerificationSettings(null).thresholds }, { ...DEFAULT_THRESHOLDS });
  assert.equal(verification.isDefaultSettings(normalizeVerificationSettings([])), true);
});

// --- CLI : relier une activité à des acquis ---

const os = require('node:os');
const { spawnSync } = require('node:child_process');
const cli = path.join(__dirname, '..', 'bin', 'scenarisation');

function runCli(args) {
  return spawnSync('python3', [cli, ...args], {
    cwd: path.join(__dirname, '..'),
    encoding: 'utf8',
    env: { ...process.env, SCENARISATION_NO_BANNER: '1' }
  });
}

const ACTIVITY_CHOICES = [
  '--type', 'practice', '--duration', '10', '--group', 'whole', '--teaching', 'directed',
  '--pacing', 'sync', '--mode', 'onsite', '--evaluation', 'formative', '--aias', 'not-applicable'
];

test('the CLI links an activity to outcomes by number and reports them in its summary', () => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'scenarisation-alignment-'));
  const design = path.join(directory, 'design.json');
  const ok = (result) => assert.equal(result.status, 0, result.stderr || result.stdout);
  try {
    ok(runCli(['init', design, '--title', 'Test', '--duration', '30']));
    ok(runCli(['outcome', design, '--bloom', 'comprendre', '--verb', 'Expliquer', '--text', 'A']));
    ok(runCli(['outcome', design, '--bloom', 'appliquer', '--verb', 'Utiliser', '--text', 'B']));
    ok(runCli(['add-moment', design, '--title', 'Moment']));
    ok(runCli(['add-activity', design, ...ACTIVITY_CHOICES, '--outcomes', '2,1,2']));
    ok(runCli(['add-activity', design, ...ACTIVITY_CHOICES]));

    const unknown = runCli(['add-activity', design, ...ACTIVITY_CHOICES, '--outcomes', '3']);
    assert.notEqual(unknown.status, 0);
    assert.match(unknown.stderr, /invalid outcome number: 3/);

    const document = JSON.parse(fs.readFileSync(design, 'utf8'));
    const [first, second] = document.meta.sliders.map((item) => item.id);
    assert.deepEqual(document.sessions[0].activities[0].outcomeIds, [second, first]);
    assert.ok(!('outcomeIds' in document.sessions[0].activities[1]));
    assert.equal(document.sessions[0].activities.length, 2);
    assert.equal(buildAlignment(document).rows.every((row) => row.status === 'aligned'), true);
    ok(runCli(['validate', design]));

    const summary = runCli(['prompt', design]);
    ok(summary);
    assert.match(summary.stdout, /1\. Comprendre \/ Expliquer: A\n2\. Appliquer \/ Utiliser: B/);
    assert.match(summary.stdout, /Targeted outcomes: 1, 2/);

    // Un lien vers un acquis disparu est toléré, comme dans les éditeurs ; seule la forme du champ est vérifiée.
    document.sessions[0].activities[1].outcomeIds = ['missing'];
    fs.writeFileSync(design, `${JSON.stringify(document)}\n`);
    ok(runCli(['validate', design]));
    document.sessions[0].activities[1].outcomeIds = 'missing';
    fs.writeFileSync(design, `${JSON.stringify(document)}\n`);
    const invalid = runCli(['validate', design]);
    assert.notEqual(invalid.status, 0);
    assert.match(invalid.stdout, /outcomeIds must be a list/);
  } finally {
    fs.rmSync(directory, { recursive: true, force: true });
  }
});

// --- Fusion de modifications simultanées ---

test('simultaneous edits of outcome links and check settings merge without loss', () => {
  const Merge = require('../js/scenario-merge.js');
  const clone = (value) => JSON.parse(JSON.stringify(value));
  const base = {
    meta: { name: 'Scénario', verification: { thresholds: { dominantTypeShare: 80 }, ignored: [] } },
    sessions: [{ id: 'm1', title: 'Moment', activities: [
      { id: 'a1', type: 'read', duration: 10, outcomeIds: ['o1'] },
      { id: 'a2', type: 'read', duration: 10 }
    ] }]
  };
  // Le site vide une liste de liens sans retirer la clé, et remet un seuil à sa valeur par défaut.
  const local = clone(base);
  local.sessions[0].activities[0].outcomeIds = [];
  local.meta.verification.thresholds = {};
  // Un collègue ajoute un lien, relie une autre activité, change un autre seuil et ignore un conseil.
  const remote = clone(base);
  remote.sessions[0].activities[0].outcomeIds = ['o1', 'o2'];
  remote.sessions[0].activities[1].outcomeIds = ['o3'];
  remote.meta.verification.thresholds.receptionRunMinutes = 45;
  remote.meta.verification.ignored = ['VE-07'];

  const outcome = Merge.merge(base, local, remote);
  assert.deepEqual(outcome.conflicts, []);
  const [first, second] = outcome.scenario.sessions[0].activities;
  assert.deepEqual(first.outcomeIds, ['o2']);
  assert.deepEqual(second.outcomeIds, ['o3']);
  assert.deepEqual(outcome.scenario.meta.verification, { thresholds: { receptionRunMinutes: 45 }, ignored: ['VE-07'] });
});
