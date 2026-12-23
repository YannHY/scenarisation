const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function loadModules() {
  const context = vm.createContext({ window: {}, TextEncoder });
  // Use the order shipped to the browser, including the real competency sources.
  const designer = fs.readFileSync(path.join(__dirname, '../designer.php'), 'utf8');
  const scripts = [...designer.matchAll(/<script src="(js\/(?:competency-[^"?]+|editor\/[^"?]+)\.js)\?/g)];
  for (const [, filename] of scripts) {
    vm.runInContext(fs.readFileSync(path.join(__dirname, '..', filename), 'utf8'), context, { filename });
  }
  return context;
}

test('the deployed modules load without DOM access or editor initialization', () => {
  const context = loadModules();
  const modules = context.window.LearningDesignerModules;
  for (const factory of ['createCompetencies', 'createExports', 'createImports', 'createVerification', 'createAnalysis', 'createFields']) {
    assert.equal(typeof modules[factory], 'function', factory);
  }
  assert.equal(modules.config.I18N.fr.save, 'Enregistrer');
  assert.equal(modules.config.I18N.en.save, 'Save');
});

test('competency labels follow language changes without rebuilding the catalogs', () => {
  const context = loadModules();
  vm.runInContext(`
    let language = 'fr';
    globalThis.competencies = window.LearningDesignerModules.createCompetencies({
      COMPETENCY_CATALOG_SOURCE, COMPETENCY_CATALOG_EN_SOURCE,
      COMPETENCY_FRAMEWORK_CATALOG_SOURCE, COMPETENCY_GREENCOMP_DETAIL_SOURCE,
      COMPETENCY_DIGCOMP_DETAIL_SOURCE,
      normalizeToken: window.LearningDesignerModules.config.normalizeToken,
      currentLang: () => language
    });
  `, context);
  const catalog = context.competencies;
  const entry = catalog.SELECTABLE_TOOLS_DATA.find(tool => tool.labelFr !== tool.labelEn);
  assert.ok(entry);
  const french = catalog.formatCompetencyLabel(entry);
  vm.runInContext("language = 'en'", context);
  assert.notEqual(catalog.formatCompetencyLabel(entry), french);
  assert.ok(catalog.COMPETENCY_REFERENCE_MAP[context.window.LearningDesignerModules.config.normalizeToken(entry.id)]);
});

test('CLI competency catalog stays aligned with the editor catalog', () => {
  const context = loadModules();
  vm.runInContext(`globalThis.sharedCatalog = window.LearningDesignerModules.createCompetencies({
    COMPETENCY_CATALOG_SOURCE, COMPETENCY_CATALOG_EN_SOURCE,
    COMPETENCY_FRAMEWORK_CATALOG_SOURCE, COMPETENCY_GREENCOMP_DETAIL_SOURCE,
    COMPETENCY_DIGCOMP_DETAIL_SOURCE,
    normalizeToken: window.LearningDesignerModules.config.normalizeToken,
    currentLang: () => 'fr'
  });`, context);
  const cliCatalog = JSON.parse(fs.readFileSync(path.join(__dirname, '../data/cli-competencies.json'), 'utf8'));
  const editorFrameworks = Array.from(context.sharedCatalog.COMPETENCY_FRAMEWORKS, item => item.id);
  const editorItems = Array.from(context.sharedCatalog.SELECTABLE_TOOLS_DATA).filter(item => !item.pickerHidden);
  assert.deepEqual(
    cliCatalog.frameworks.map(item => item.id),
    editorFrameworks
  );
  assert.deepEqual(
    cliCatalog.competencies.map(item => [item.id, item.labelFr, item.labelEn]),
    editorItems.map(item => [item.id, item.labelFr, item.labelEn])
  );
});

function documentWith(name, id, instructions) {
  return { meta: { name }, sessions: [{ id, title: name, activities: [{ instructions }] }] };
}

for (const format of ['Markdown', 'Html', 'Word', 'Excel']) {
  test(`${format} student export reads the replacement document and applies session selection`, () => {
    const modules = loadModules().window.LearningDesignerModules;
    let current = documentWith('Original title', 'old', 'Original instructions');
    const exporter = modules.createExports({ getState: () => current, escapeHtml: text => String(text) });
    const build = exporter[`build${format}Export${format === 'Markdown' ? '' : 'Document'}`];
    const decode = content => typeof content === 'string' ? content : new TextDecoder().decode(content);
    assert.match(decode(build('students')), /Original instructions/);
    current = documentWith('Replacement title', 'new', 'Replacement instructions');
    current.sessions.push({ id: 'excluded', title: 'Excluded title', activities: [{ instructions: 'Private instructions' }] });
    const selected = decode(build('students', ['new']));
    assert.match(selected, /Replacement instructions/);
    assert.doesNotMatch(selected, /Original instructions|Private instructions/);
    assert.doesNotMatch(decode(build('students', [])), /Replacement instructions|Private instructions/);
  });
}

function markdownRenderer() {
  const escapeHtml = text => String(text).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
  return loadModules().window.LearningDesignerModules.createFields({ escapeHtml }).renderInlineMarkdown;
}

test('checklists preserve source lines, regular bullets, links and math blocks', () => {
  const render = markdownRenderer();
  const text = '## Travail\n\n-[ ]Lire **ceci**\n- [x] 6<sup>e</sup>\n  *[X] Fini\n- [x](https://example.org)\n- Suite\n\n$$\n- [ ] formule\n$$';
  const preview = render(text, { interactive: true });
  assert.equal(preview.match(/type="checkbox"/g).length, 3);
  assert.match(preview, /data-task-line="2"> Lire <strong>ceci<\/strong>/);
  assert.match(preview, /data-task-line="3" checked> 6<sup>e<\/sup>/);
  assert.match(preview, /data-task-line="4" checked> Fini/);
  assert.match(preview, /<li><a href="https:\/\/example.org".*>x<\/a><\/li><li>Suite<\/li><\/ul>/);
  assert.match(preview, /\$\$\n- \[ \] formule\n\$\$/);
  const exported = render(text);
  assert.doesNotMatch(exported, /<input/);
  assert.match(exported, /&#9744; Lire/);
  assert.equal(exported.match(/&#9745;/g).length, 2);
});

test('inline formatting only restores attribute-free allowed HTML tags', () => {
  const render = markdownRenderer();
  const formatted = 'H<sub>2</sub>O et <mark><u>6<sup>e</sup></u></mark>';
  assert.equal(render(formatted + '<br>**suite**'), `<p>${formatted}<br /><strong>suite</strong></p>`);
  const unsafe = render('<sup onclick="alert(1)">e</sup> <img src=x> <script>alert(1)</script> <br onload=x> &lt;sup&gt;');
  assert.doesNotMatch(unsafe, /<(?:sup|img|script|br)\b/i);
  assert.match(unsafe, /&lt;sup onclick=/);
  assert.match(unsafe, /e&lt;\/sup&gt;/);
  assert.match(unsafe, /&amp;lt;sup&amp;gt;/);
  assert.equal(render('6<sup>e\nSuite'), '<p>6&lt;sup&gt;e<br />Suite</p>');
});

test('Common Cartridge packages only selected moments and never falls back to private content for students', () => {
  const modules = loadModules().window.LearningDesignerModules;
  const state = documentWith('Sciences & société <2026>', 'excluded', 'Excluded instructions');
  state.meta.teacherMaterials = 'Private materials';
  state.sessions.push({
    id: '../unsafe', title: 'Énergie & climat', notes: 'Private notes',
    activities: [
      { title: 'Lecture <1>', instructions: '**Lisez** [ici](https://example.org/) <script>bad()</script>' },
      { description: 'Private description', instructions: '' }
    ]
  }, { id: 'empty', title: 'Bilan', activities: [] });
  const escapeHtml = text => String(text).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
  const exporter = modules.createExports({
    getState: () => state, escapeHtml, currentLang: () => 'en', t: key => modules.config.I18N.en[key],
    renderMarkdown: modules.createFields({ escapeHtml }).renderInlineMarkdown
  });
  const content = exporter.buildCommonCartridgeExportDocument('students', ['empty', '../unsafe']);
  const archive = new TextDecoder().decode(content);
  assert.equal(archive.slice(0, 2), 'PK');
  assert.equal(archive.slice(30, 45), 'imsmanifest.xml');
  assert.match(archive, /xmlns="http:\/\/www.imsglobal.org\/xsd\/imsccv1p1\/imscp_v1p1"/);
  assert.match(archive, /Sciences &amp; société &lt;2026&gt;/);
  assert.match(archive, /2\. Énergie &amp; climat[\s\S]+2\.1 Lecture &lt;1&gt;[\s\S]+2\.2 Activity[\s\S]+3\. Bilan/);
  assert.equal(archive.match(/type="webcontent"/g).length, 3);
  assert.match(archive, /<strong>Lisez<\/strong> <a href="https:\/\/example.org\/"/);
  assert.match(archive, /&lt;script&gt;/);
  assert.doesNotMatch(archive, /Excluded instructions|Private|Instructor|\.\.\/unsafe|<script>/);
  assert.throws(() => exporter.buildCommonCartridgeExportDocument('students', []), /Select at least one moment/);
});

// Les archives produites par l’éditeur ne sont pas compressées : les en-têtes locaux suffisent à les lire.
function readStoredZip(bytes) {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const decoder = new TextDecoder();
  const files = new Map();
  let offset = 0;
  while (view.getUint32(offset, true) === 0x04034b50) {
    const size = view.getUint32(offset + 18, true);
    const nameLength = view.getUint16(offset + 26, true);
    const start = offset + 30 + nameLength;
    files.set(decoder.decode(bytes.subarray(offset + 30, start)), decoder.decode(bytes.subarray(start, start + size)));
    offset = start + size;
  }
  return files;
}

const MOODLE_ACTIVITY_FILES = ['module.xml', 'page.xml', 'inforef.xml', 'roles.xml', 'grades.xml',
  'grade_history.xml', 'filters.xml', 'calendar.xml', 'competencies.xml'];

test('Moodle backup restores selected moments as sections and pages without private content', () => {
  const modules = loadModules().window.LearningDesignerModules;
  const state = documentWith('Sciences & société <2026>', 'excluded', 'Excluded instructions');
  state.meta.teacherMaterials = 'Private materials';
  state.sessions.push({
    id: '../unsafe', title: 'Énergie & climat', notes: 'Private notes',
    activities: [
      { title: 'Lecture <1>', instructions: '**Lisez** [ici](https://example.org/) <script>bad()</script>' },
      { description: 'Private description', instructions: '' }
    ]
  }, { id: 'empty', title: 'Bilan', activities: [] });
  const escapeHtml = text => String(text).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
  const exporter = modules.createExports({
    getState: () => state, escapeHtml, currentLang: () => 'en', t: key => modules.config.I18N.en[key],
    renderMarkdown: modules.createFields({ escapeHtml }).renderInlineMarkdown
  });
  const files = readStoredZip(exporter.buildMoodleBackupExportDocument('students', ['empty', '../unsafe'], Date.UTC(2026, 11, 14, 20)));
  const names = [...files.keys()];
  const backup = files.get('moodle_backup.xml');

  // Moodle reconnaît une sauvegarde à ces trois marqueurs, cherchés dans les 200 premiers caractères.
  assert.equal(names[0], 'moodle_backup.xml');
  for (const marker of ['<?xml version="1.0" encoding="UTF-8"?>', '<moodle_backup>', '<information>']) {
    assert.ok(backup.slice(0, 200).includes(marker), marker);
  }
  assert.match(backup, /<original_course_fullname>Sciences &amp; société &lt;2026&gt;<\/original_course_fullname>/);
  assert.match(backup, /<backup_date>1797278400<\/backup_date>/);
  for (const name of ['files.xml', 'groups.xml', 'roles.xml', 'scales.xml', 'outcomes.xml', 'questions.xml',
    'completion.xml', 'badges.xml', 'course/course.xml', 'course/inforef.xml', 'course/roles.xml',
    'course/enrolments.xml', 'course/filters.xml', 'course/calendar.xml', 'course/competencies.xml',
    'course/completiondefaults.xml', 'course/contentbank.xml']) {
    assert.ok(files.has(name), name);
  }
  for (const [name, content] of files) {
    assert.ok(content.startsWith('<?xml version="1.0" encoding="UTF-8"?>\n<'), name);
    assert.match(name, /^[a-z_]+(\/[a-z]+_\d+)?\/?[a-z_]+\.xml$/, name);
  }

  // La section 0 reste vide ; chaque moment sélectionné devient une section, dans l’ordre du scénario.
  const sections = [1, 2, 3].map(id => files.get(`sections/section_${id}/section.xml`));
  assert.match(sections[0], /<number>0<\/number>\n  <name>\$@NULL@\$<\/name>[\s\S]*<sequence><\/sequence>/);
  assert.match(sections[1], /<number>1<\/number>\n  <name>2\. Énergie &amp; climat<\/name>[\s\S]*<sequence>1,2<\/sequence>/);
  assert.match(sections[2], /<number>2<\/number>\n  <name>3\. Bilan<\/name>[\s\S]*<sequence><\/sequence>/);
  assert.ok(!files.has('sections/section_4/section.xml'));
  assert.match(backup, /<sectionid>2<\/sectionid>\n          <modulename>page<\/modulename>\n          <title>2\.1 Lecture &lt;1&gt;<\/title>/);
  assert.match(backup, /<title>2\.2 Activity<\/title>/);
  for (const key of ['section_1', 'section_2', 'section_3', 'page_1', 'page_2']) {
    assert.match(backup, new RegExp(`<name>${key}_included</name>\\n        <value>1</value>`), key);
  }

  for (const id of [1, 2]) {
    for (const name of MOODLE_ACTIVITY_FILES) assert.ok(files.has(`activities/page_${id}/${name}`), `page_${id}/${name}`);
    assert.match(files.get(`activities/page_${id}/module.xml`), /<visible>1<\/visible>/);
  }
  assert.ok(!files.has('activities/page_3/module.xml'));
  const page = files.get('activities/page_1/page.xml');
  assert.match(page, /<content>&lt;p&gt;&lt;strong&gt;Lisez&lt;\/strong&gt; &lt;a href=&quot;https:\/\/example.org\/&quot;/);
  assert.match(page, /&amp;lt;script&amp;gt;/);

  const archive = [...files.values()].join('\n');
  assert.doesNotMatch(archive, /Excluded instructions|Private|Teacher guide|<visible>0<\/visible>|\.\.\/unsafe|<script>/);
  assert.throws(() => exporter.buildMoodleBackupExportDocument('students', []), /Select at least one moment/);
});

test('HTML and Word exports render LaTeX while source-oriented formats preserve it', () => {
  const context = loadModules();
  vm.runInContext(`window.katex = {
    renderToString: (latex, options) => '<math data-display="' + String(Boolean(options.displayMode)) + '"><mi>' + latex + '</mi></math>'
  };`, context);
  const state = documentWith(
    'Mathématiques',
    'math',
    'Calculer $x^2$ puis $$\\frac{a}{b}$$.'
  );
  const exporter = context.window.LearningDesignerModules.createExports({
    getState: () => state,
    escapeHtml: text => String(text)
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
  });

  const html = exporter.buildHtmlExportDocument('students');
  assert.match(html, /<math data-display="false"><mi>x\^2<\/mi><\/math>/);
  assert.match(html, /<math data-display="true"><mi>\\frac\{a\}\{b\}<\/mi><\/math>/);
  assert.doesNotMatch(html, /\$x\^2\$|\$\$\\frac/);

  const word = new TextDecoder().decode(exporter.buildWordExportDocument('students'));
  assert.match(word, /xmlns:m="http:\/\/schemas\.openxmlformats\.org\/officeDocument\/2006\/math"/);
  assert.match(word, /<m:sSup>/);
  assert.match(word, /<m:f>/);
  assert.doesNotMatch(word, /\$x\^2\$|\$\$\\frac/);

  const markdown = exporter.buildMarkdownExport('students');
  assert.match(markdown, /\$x\^2\$/);
  assert.match(markdown, /\$\$\\frac\{a\}\{b\}\$\$/);

  state.sessions[0].activities[0].instructions = '$$\\begin{pmatrix}a&b\\\\c&d\\end{pmatrix}$$';
  const matrixWord = new TextDecoder().decode(exporter.buildWordExportDocument('students'));
  assert.match(matrixWord, /<m:d>/);
  assert.match(matrixWord, /<m:m>/);
  assert.match(matrixWord, /<m:mr>/);
  assert.doesNotMatch(matrixWord, /\\begin\{pmatrix\}/);
});

test('PER preserves official objectives, components and merged-table learning entries', () => {
  const context = loadModules();
  vm.runInContext(`globalThis.perCatalog = window.LearningDesignerModules.createCompetencies({
    COMPETENCY_CATALOG_SOURCE, COMPETENCY_CATALOG_EN_SOURCE,
    COMPETENCY_FRAMEWORK_CATALOG_SOURCE, COMPETENCY_GREENCOMP_DETAIL_SOURCE,
    COMPETENCY_DIGCOMP_DETAIL_SOURCE,
    normalizeToken: window.LearningDesignerModules.config.normalizeToken,
    currentLang: () => 'fr'
  });`, context);
  const catalog = context.perCatalog;
  const source = JSON.parse(fs.readFileSync(path.join(__dirname, '../data/references/per-numerique.json'), 'utf8'));
  const entries = catalog.SELECTABLE_TOOLS_DATA.filter(item => item.frameworkId === 'per-romand');
  const byCode = new Map(entries.map(item => [item.number, item]));
  assert.equal(entries.length, 227);
  assert.equal(byCode.size, entries.length);
  const framework = catalog.COMPETENCY_FRAMEWORKS.find(item => item.id === 'per-romand');
  for (const page of source.pages) {
    const code = page.title.split(' - ')[0];
    const group = framework.groups.find(item => item.id === code.toLowerCase().replace(' ', ''));
    assert.equal(group.labelFr, page.title);
    assert.equal(group.sourceUrl, `https://portail.ciip.ch/per/learning-objectives/${page.id}`);
    for (const component of page.components) {
      const [, n, label] = component.match(/^(\d+)(.*)$/);
      const item = byCode.get(`${code}.${n}`);
      assert.equal(item.labelFr, label);
      assert.equal(catalog.COMPETENCY_REFERENCE_MAP[context.window.LearningDesignerModules.config.normalizeToken(item.id)], item.id);
    }
    for (const item of entries.filter(item => item.groupId === group.id && /\.[PA]\d+$/.test(item.number))) {
      const anchor = item.number.match(/\.[PA](\d+)$/)[1];
      const cell = page.rows.flat().find(cell => cell.id === anchor);
      assert.equal(item.labelFr, cell.text);
      assert.equal(item.sourceUrl, `${group.sourceUrl}#${anchor}`);
    }
  }
  // A cell can contain an empty paragraph before its real content.
  assert.equal(byCode.get('EN 11.P18414').labelFr, 'Réalisation de créations médiatiques variées');
  // The fundamental expectation spans two programming rows on the CIIP page.
  assert.match(byCode.get('EN 32.P18973').descFr, /programmes optimisés/);
  assert.match(byCode.get('EN 32.P18979').descFr, /10e année \/ 11e année/);
  assert.doesNotMatch(byCode.get('EN 32.P18979').descFr, /9e année/);
  assert.equal(byCode.has('EN 31.P18332'), false, 'Cross-disciplinary links are not competencies');
});

test('CRCN includes official level indicators and retains existing competency IDs', () => {
  const context = loadModules();
  vm.runInContext(`globalThis.crcnCatalog = window.LearningDesignerModules.createCompetencies({
    COMPETENCY_CATALOG_SOURCE, COMPETENCY_CATALOG_EN_SOURCE,
    COMPETENCY_FRAMEWORK_CATALOG_SOURCE, COMPETENCY_GREENCOMP_DETAIL_SOURCE,
    COMPETENCY_DIGCOMP_DETAIL_SOURCE,
    normalizeToken: window.LearningDesignerModules.config.normalizeToken,
    currentLang: () => 'fr'
  });`, context);
  const catalog = context.crcnCatalog;
  const items = catalog.SELECTABLE_TOOLS_DATA.filter(item => item.frameworkId === 'crcn');
  const byCode = new Map(items.map(item => [item.number, item]));
  assert.equal(items.length, 178);
  assert.equal(byCode.size, 178);
  assert.equal(items.filter(item => /^\d\.\d$/.test(item.number)).length, 16);
  for (const item of items) {
    assert.equal(catalog.COMPETENCY_REFERENCE_MAP[context.window.LearningDesignerModules.config.normalizeToken(item.id)], item.id);
    assert.match(item.sourceUrl, /eduscol\.education\.gouv\.fr\/media\/80451\/download\?attachment#page=\d+$/);
  }
  assert.equal(byCode.get('1.1.N1.1').labelFr, 'Lire et repérer des informations sur un support numérique');
  assert.equal(byCode.get('1.1.N5.2').labelFr, 'Utiliser un ou plusieurs logiciels spécialisés pour mettre en place une veille');
  assert.equal(byCode.get('1.2.N2.1').labelFr, "Sauvegarder des fichiers dans l'ordinateur utilisé, et dans un espace de stockage partagé et sécurisé, afin de pouvoir les réutiliser");
  assert.equal(byCode.has('4.1.N1.1'), false);
  assert.equal(byCode.get('4.1.N2.1').labelFr, 'Identifier les risques principaux qui menacent son environnement informatique');
  assert.equal(byCode.get('5.2.N5.3').labelFr, 'Connaître les grandes lignes des modèles économiques du numérique');
  for (const item of items) {
    assert.doesNotMatch(item.descFr, /Références au socle commun/);
    assert.doesNotMatch(item.descEn, /Références au socle commun/);
  }
  for (const item of items) {
    assert.doesNotMatch(item.descFr, /Thématiques et mots-clés associés/);
    assert.doesNotMatch(item.descEn, /Thématiques et mots-clés associés/);
  }
  assert.equal(byCode.get('5.2.N5.3').sourceUrl.endsWith('#page=18'), true);
});

test('activity title exports across formats and round-trips through Markdown and CSV imports', () => {
  const context = loadModules();
  const modules = context.window.LearningDesignerModules;
  const config = modules.config;
  assert.equal(config.I18N.fr.details, 'Détails');
  assert.equal(config.I18N.en.details, 'Details');
  assert.equal(config.I18N.fr.activityTitlePlaceholder, 'Titre de l’activité');
  assert.equal(config.I18N.en.activityTitlePlaceholder, 'Activity title');

  const state = {
    meta: {
      name: 'Scénario synoptique',
      modeDelivery: 'onsite',
      schoolSystem: '',
      schoolLevel: '',
      sizeClass: '24',
      designers: '',
      trainers: '',
      learningDays: 0,
      learningHours: 1,
      learningMinutes: 0,
      dayHours: 7,
      description: '',
      command: '',
      teacherMaterials: '',
      personas: '',
      sliders: []
    },
    sessions: [
      {
        id: 's1',
        title: 'Découverte',
        objectives: 'Identifier les étapes.',
        intentions: 'Mise en activité rapide.',
        notes: '',
        activities: [
          {
            id: 'a1',
            title: 'Observation guidée',
            type: 'investigate',
            duration: 15,
            groupMode: 'subgroups',
            teachingMode: 'guided',
            syncMode: 'sync',
            locationMode: 'onsite',
            evaluationMode: 'formative',
            aias: { version: '2.1', status: 'specified', level: 2 },
            description: 'Analyser le corpus.',
            instructions: 'Notez trois indices.',
            notes: '',
            tools: []
          }
        ]
      }
    ]
  };

  const escapeHtml = (text) => String(text ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');
  const exporter = modules.createExports({
    escapeHtml,
    currentLang: () => 'fr', t: key => config.I18N.fr[key],
    renderMarkdown: modules.createFields({ escapeHtml }).renderInlineMarkdown,
    getState: () => state,
    totalSessionMinutes: (session) => session.activities.reduce((sum, a) => sum + a.duration, 0),
    splitMinutesToPedagogicalTime: (m) => ({ days: 0, hours: Math.floor(m / 60), minutes: m % 60 }),
    getDayHours: () => 7,
    labelForDeliveryMode: (v) => v,
    labelForSchoolSystem: (v) => v,
    labelForSchoolLevel: (v) => v,
    labelForType: (v) => config.I18N.fr[`lt_${v}`] || v,
    labelForGroupMode: (v) => config.I18N.fr[`group_${v}`] || v,
    labelForTeachingMode: (v) => config.I18N.fr[`teaching_${v}`] || v,
    labelForSyncMode: (v) => config.I18N.fr[`sync_${v}`] || v,
    labelForLocationMode: (v) => v,
    labelForEvaluationMode: (v) => config.I18N.fr[`eval_${v}`] || v,
    aiasSummary: () => 'AIAS 2',
    SELECTABLE_TOOLS_DATA: [],
    formatCompetencyLabel: (t) => t.id,
    defaultSessionTitle: (n) => `Séance ${n}`,
    slidersToString: () => '',
    formatCompetencyShortCode: (t) => t.id
  });

  const mdFull = exporter.buildMarkdownExport('full');
  const mdStudents = exporter.buildMarkdownExport('students');
  const htmlFull = exporter.buildHtmlExportDocument('full');
  const htmlStudents = exporter.buildHtmlExportDocument('students');
  const wordFull = new TextDecoder().decode(exporter.buildWordExportDocument('full'));
  const wordStudents = new TextDecoder().decode(exporter.buildWordExportDocument('students'));
  const excelFull = new TextDecoder().decode(exporter.buildExcelExportDocument('full'));
  const excelStudents = new TextDecoder().decode(exporter.buildExcelExportDocument('students'));
  const moodleFull = new TextDecoder().decode(exporter.buildCommonCartridgeExportDocument('full'));
  const moodleStudents = new TextDecoder().decode(exporter.buildCommonCartridgeExportDocument('students'));
  assert.match(moodleFull, /<lomr:value>Instructor<\/lomr:value>/);
  assert.match(moodleFull, /Mise en activité rapide\./);
  assert.match(moodleFull, /Analyser le corpus\./);
  assert.match(moodleStudents, /Notez trois indices\./);
  assert.doesNotMatch(moodleStudents, /Instructor|Mise en activité rapide|Analyser le corpus/);
  const backupFull = readStoredZip(exporter.buildMoodleBackupExportDocument('full'));
  const backupStudents = readStoredZip(exporter.buildMoodleBackupExportDocument('students'));
  const hiddenGuides = [...backupFull].filter(([name, content]) => name.endsWith('/module.xml') && content.includes('<visible>0</visible>'));
  assert.equal(hiddenGuides.length, 2);
  assert.match(backupFull.get('activities/page_1/page.xml'), /<name>Fiche enseignant — /);
  assert.match(backupFull.get('sections/section_1/section.xml'), /<sequence>1<\/sequence>/);
  const backupFullText = [...backupFull.values()].join('\n');
  const backupStudentsText = [...backupStudents.values()].join('\n');
  assert.match(backupFullText, /Mise en activité rapide\./);
  assert.match(backupFullText, /Analyser le corpus\./);
  assert.match(backupStudentsText, /Notez trois indices\./);
  assert.doesNotMatch(backupStudentsText, /Fiche enseignant|<visible>0<\/visible>|Mise en activité rapide|Analyser le corpus/);

  for (const output of [mdFull, mdStudents, htmlFull, htmlStudents, wordFull, wordStudents, excelFull, excelStudents,
    moodleFull, moodleStudents, backupFullText, backupStudentsText]) {
    assert.match(output, /Observation guidée/);
  }
  assert.match(mdFull, /- Titre: Observation guidée/);
  assert.match(mdStudents, /### Activité 1\.1 — Observation guidée/);

  let idSeq = 1;
  const importer = modules.createImports({
    normalizeToken: config.normalizeToken,
    SPREADSHEET_COLUMNS: exporter.SPREADSHEET_COLUMNS,
    I18N: config.I18N,
    SCHOOL_SYSTEM_OPTIONS: config.SCHOOL_SYSTEM_OPTIONS,
    SCHOOL_LEVEL_OPTIONS: config.SCHOOL_LEVEL_OPTIONS,
    DEFAULT_DAY_HOURS: config.DEFAULT_DAY_HOURS,
    normalizePedagogicalTime: (d, h, m) => ({ days: d, hours: h, minutes: m }),
    createNewDesignState: () => ({ meta: { uiLanguage: 'fr' }, sessions: [] }),
    toPlainTextareaValue: (v) => String(v ?? ''),
    nextId: () => `id_${idSeq++}`,
    currentLang: () => 'fr',
    defaultSessionTitle: (n) => `Séance ${n}`,
    normalizeActivity: () => {},
    hydrateState: (parsed) => parsed,
    parseAiasValue: () => ({ version: '2.1', status: 'undecided', level: null }),
    defaultAiasState: () => ({ version: '2.1', status: 'undecided', level: null })
  });

  const importedMd = importer.buildStateFromMarkdown(mdFull);
  assert.equal(importedMd.sessions[0].activities[0].title, 'Observation guidée');
  assert.equal(importedMd.sessions[0].activities[0].description, 'Analyser le corpus.');

  const csv = [
    'session_index,session_title,activity_index,activity_title,learning_type,duration_minutes,activity_description,activity_instructions',
    '1,Découverte,1,Observation guidée,Investiguer,15,Analyser le corpus.,Notez trois indices.'
  ].join('\n');
  const importedCsv = importer.buildStateFromCsv(csv);
  assert.equal(importedCsv.sessions[0].activities[0].title, 'Observation guidée');
  assert.equal(importedCsv.sessions[0].activities[0].instructions, 'Notez trois indices.');
});
