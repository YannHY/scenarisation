// Alignement pédagogique (acquis × activités) et vérification du scénario.
// Chargé par designer.php ; dépendances injectées par interface.js.
//
// Les règles sont des fonctions pures du document : elles ne lisent ni le DOM ni la langue,
// et renvoient des constats (identifiant, niveau, paramètres) que l’affichage met en mots.
(() => {
"use strict";

const DEFAULT_THRESHOLDS = Object.freeze({
  // Part maximale du temps conçu occupée par un seul type d’apprentissage (en %).
  dominantTypeShare: 60,
  // Durée maximale d’activités « Lire / Regarder / Écouter » qui se suivent dans un moment (en minutes).
  receptionRunMinutes: 30,
  // Nombre minimal de types d’apprentissage différents attendus dans un scénario.
  minLearningTypes: 3
});

const THRESHOLD_LIMITS = Object.freeze({
  dominantTypeShare: [40, 95],
  receptionRunMinutes: [10, 180],
  minLearningTypes: [2, 6]
});

// En dessous, un scénario est trop court pour juger de son équilibre.
const MIN_ACTIVITIES_FOR_BALANCE = 3;

// Ordre de référence des types d’apprentissage, pour départager deux types à égalité.
const LEARNING_TYPE_ORDER = ["read", "investigate", "practice", "produce", "discuss", "collaborate"];

// Une évaluation diagnostique mesure le point de départ : elle ne vérifie pas un acquis.
const ASSESSING_MODES = new Set(["formative", "summative", "certificative"]);
// Une évaluation sommative ou certificative vérifie l’acquis sans le faire travailler ;
// une évaluation formative fait les deux.
const HIGH_STAKES_MODES = new Set(["summative", "certificative"]);

const RULES = Object.freeze([
  { id: "VE-01", level: "warning" }, // moment sans activité
  { id: "VE-02", level: "warning" }, // acquis visé par aucune activité
  { id: "VE-03", level: "advice" },  // acquis travaillé, jamais évalué
  { id: "VE-04", level: "advice" },  // acquis évalué sans être travaillé
  { id: "VE-05", level: "advice" },  // activité évaluée sans acquis relié
  { id: "VE-06", level: "advice" },  // aucun acquis défini
  { id: "VE-07", level: "advice" },  // aucune évaluation
  { id: "VE-08", level: "advice" },  // un type d’apprentissage domine
  { id: "VE-09", level: "advice" },  // trop peu de types différents
  { id: "VE-10", level: "advice" },  // aucune activité « Produire »
  { id: "VE-11", level: "advice" },  // réception prolongée
  { id: "VE-12", level: "advice" },  // tout en classe entière
  { id: "VE-13", level: "advice" }   // évaluation à enjeu sans place de l’IA précisée
]);
const RULE_LEVELS = new Map(RULES.map((rule) => [rule.id, rule.level]));

function clampThreshold(key, value) {
  const [min, max] = THRESHOLD_LIMITS[key];
  // Number("") et Number(null) valent 0 : un champ vidé revient à la valeur par défaut, pas au minimum.
  if (value === null || value === undefined || String(value).trim() === "") return DEFAULT_THRESHOLDS[key];
  const number = Math.round(Number(value));
  if (!Number.isFinite(number)) return DEFAULT_THRESHOLDS[key];
  return Math.min(max, Math.max(min, number));
}

function normalizeVerificationSettings(value) {
  const source = value && typeof value === "object" && !Array.isArray(value) ? value : {};
  const rawThresholds = source.thresholds && typeof source.thresholds === "object" ? source.thresholds : {};
  const thresholds = {};
  Object.keys(DEFAULT_THRESHOLDS).forEach((key) => {
    thresholds[key] = key in rawThresholds ? clampThreshold(key, rawThresholds[key]) : DEFAULT_THRESHOLDS[key];
  });
  // Seuls les conseils s’ignorent : un point à corriger reste affiché tant qu’il n’est pas corrigé.
  const ignored = (Array.isArray(source.ignored) ? source.ignored : [])
    .map(String)
    .filter((id, index, list) => RULE_LEVELS.get(id) === "advice" && list.indexOf(id) === index);
  return { thresholds, ignored };
}

function isDefaultSettings(settings) {
  return settings.ignored.length === 0
    && Object.keys(DEFAULT_THRESHOLDS).every((key) => settings.thresholds[key] === DEFAULT_THRESHOLDS[key]);
}

function sessionsOf(doc) {
  return Array.isArray(doc?.sessions) ? doc.sessions.filter((session) => session && typeof session === "object") : [];
}

function outcomesOf(doc) {
  const outcomes = Array.isArray(doc?.meta?.sliders) ? doc.meta.sliders : [];
  return outcomes.filter((outcome) => outcome && typeof outcome === "object" && String(outcome.id ?? "") !== "");
}

function listActivities(doc) {
  const list = [];
  sessionsOf(doc).forEach((session, sessionIndex) => {
    const activities = Array.isArray(session.activities) ? session.activities : [];
    activities.forEach((activity, activityIndex) => {
      if (!activity || typeof activity !== "object") return;
      list.push({
        activity,
        session,
        sessionIndex,
        activityIndex,
        duration: Math.max(0, Number(activity.duration) || 0),
        evaluationMode: typeof activity.evaluationMode === "string" ? activity.evaluationMode : "none"
      });
    });
  });
  return list;
}

// Identifiants d’acquis reliés à une activité, limités aux acquis qui existent encore.
function linkedOutcomeIds(activity, knownIds) {
  const ids = Array.isArray(activity?.outcomeIds) ? activity.outcomeIds.map(String) : [];
  return ids.filter((id, index) => ids.indexOf(id) === index && (!knownIds || knownIds.has(id)));
}

function buildAlignment(doc) {
  const outcomes = outcomesOf(doc);
  const knownIds = new Set(outcomes.map((outcome) => String(outcome.id)));
  const rows = outcomes.map((outcome) => ({
    outcome, linked: [], developing: [], assessing: [], minutes: 0, status: "untargeted"
  }));
  const rowById = new Map();
  rows.forEach((row) => {
    const id = String(row.outcome.id);
    if (!rowById.has(id)) rowById.set(id, row);
  });
  const activities = listActivities(doc);
  const unlinked = [];

  activities.forEach((entry) => {
    const ids = linkedOutcomeIds(entry.activity, knownIds);
    if (!ids.length) {
      unlinked.push(entry);
      return;
    }
    ids.forEach((id) => {
      const row = rowById.get(id);
      row.linked.push(entry);
      row.minutes += entry.duration;
      if (!HIGH_STAKES_MODES.has(entry.evaluationMode)) row.developing.push(entry);
      if (ASSESSING_MODES.has(entry.evaluationMode)) row.assessing.push(entry);
    });
  });

  rows.forEach((row) => {
    if (!row.linked.length) row.status = "untargeted";
    else if (!row.assessing.length) row.status = "notAssessed";
    else if (!row.developing.length) row.status = "notDeveloped";
    else row.status = "aligned";
  });

  return { rows, unlinked, activityCount: activities.length, linkedCount: activities.length - unlinked.length };
}

function aiasIsUndecided(activity) {
  const value = activity.aias ?? activity.aiasLevel;
  const level = Number(value && typeof value === "object" ? value.level : value);
  if (Number.isInteger(level) && level >= 1 && level <= 5) return false;
  return !(value && typeof value === "object" && value.status === "not_applicable");
}

// Moments où des activités de réception qui se suivent dépassent le seuil, avec leur plus longue suite.
function longReceptionRuns(doc, thresholdMinutes) {
  const runs = [];
  sessionsOf(doc).forEach((session, sessionIndex) => {
    let minutes = 0;
    let longest = 0;
    (Array.isArray(session.activities) ? session.activities : []).forEach((activity) => {
      minutes = activity?.type === "read" ? minutes + Math.max(0, Number(activity.duration) || 0) : 0;
      longest = Math.max(longest, minutes);
    });
    if (longest > thresholdMinutes) runs.push({ session, sessionIndex, minutes: longest });
  });
  return runs;
}

function verifyScenario(doc, settingsValue) {
  const settings = normalizeVerificationSettings(settingsValue ?? doc?.meta?.verification);
  const { thresholds } = settings;
  const sessions = sessionsOf(doc);
  const activities = listActivities(doc);
  const alignment = buildAlignment(doc);
  const findings = [];
  const add = (id, params = {}) => {
    const level = RULE_LEVELS.get(id);
    findings.push({ id, level, params, ignored: level === "advice" && settings.ignored.includes(id) });
  };

  // Un scénario encore vide n’appelle aucun constat.
  if (!activities.length) return findings;
  const balanced = activities.length >= MIN_ACTIVITIES_FOR_BALANCE;

  const emptySessions = sessions
    .map((session, sessionIndex) => ({ session, sessionIndex }))
    .filter(({ session }) => !Array.isArray(session.activities) || session.activities.length === 0);
  if (emptySessions.length) add("VE-01", { sessions: emptySessions });

  if (alignment.rows.length && alignment.linkedCount === 0) {
    // Des acquis existent, mais aucune activité n’en vise : l’alignement n’est pas encore renseigné.
    // Un seul conseil le rappelle, plutôt qu’un point à corriger par acquis.
    add("VE-06", { unlinked: true });
  } else if (alignment.rows.length) {
    const byStatus = (status) => alignment.rows.filter((row) => row.status === status);
    const untargeted = byStatus("untargeted");
    const notAssessed = byStatus("notAssessed");
    const notDeveloped = byStatus("notDeveloped");
    if (untargeted.length) add("VE-02", { outcomes: untargeted.map((row) => row.outcome) });
    if (notAssessed.length) add("VE-03", { outcomes: notAssessed.map((row) => row.outcome) });
    if (notDeveloped.length) add("VE-04", { outcomes: notDeveloped.map((row) => row.outcome) });
    const assessedUnlinked = alignment.unlinked.filter((entry) => ASSESSING_MODES.has(entry.evaluationMode));
    if (assessedUnlinked.length) add("VE-05", { activities: assessedUnlinked });
  } else {
    add("VE-06");
  }

  if (balanced && !activities.some((entry) => ASSESSING_MODES.has(entry.evaluationMode))) add("VE-07");

  const minutesByType = new Map();
  activities.forEach((entry) => {
    const type = entry.activity.type;
    if (!type || type === "undefined" || entry.duration <= 0) return;
    minutesByType.set(type, (minutesByType.get(type) || 0) + entry.duration);
  });
  const typedMinutes = Array.from(minutesByType.values()).reduce((sum, value) => sum + value, 0);
  const typedActivities = activities.filter((entry) => entry.activity.type && entry.activity.type !== "undefined");

  if (balanced && typedMinutes > 0) {
    const rank = (type) => {
      const index = LEARNING_TYPE_ORDER.indexOf(type);
      return index === -1 ? LEARNING_TYPE_ORDER.length : index;
    };
    const [topType, topMinutes] = Array.from(minutesByType.entries())
      .sort((a, b) => b[1] - a[1] || rank(a[0]) - rank(b[0]) || String(a[0]).localeCompare(String(b[0])))[0];
    // La part affichée est arrondie : c’est elle qui est comparée au seuil, pour ne jamais lire « 60 % (seuil : 60 %) ».
    const share = Math.round((topMinutes / typedMinutes) * 100);
    // Avec un seul type, c’est le manque de variété (VE-09) qui porte le message.
    if (minutesByType.size > 1 && share > thresholds.dominantTypeShare) {
      add("VE-08", { type: topType, share, threshold: thresholds.dominantTypeShare });
    }
    if (typedActivities.length > thresholds.minLearningTypes && minutesByType.size < thresholds.minLearningTypes) {
      add("VE-09", { count: minutesByType.size, threshold: thresholds.minLearningTypes });
    }
    if (!minutesByType.has("produce")) add("VE-10");
  }

  const receptionRuns = longReceptionRuns(doc, thresholds.receptionRunMinutes);
  if (receptionRuns.length) add("VE-11", { runs: receptionRuns, threshold: thresholds.receptionRunMinutes });

  if (balanced && activities.every((entry) => !entry.activity.groupMode || entry.activity.groupMode === "whole")) {
    add("VE-12");
  }

  const highStakesUndecided = activities.filter(
    (entry) => HIGH_STAKES_MODES.has(entry.evaluationMode) && aiasIsUndecided(entry.activity)
  );
  if (highStakesUndecided.length) add("VE-13", { activities: highStakesUndecided });

  const order = new Map(RULES.map((rule, index) => [rule.id, index]));
  const rank = (finding) => (finding.level === "warning" ? 0 : 1000) + order.get(finding.id);
  return findings.sort((a, b) => rank(a) - rank(b));
}

window.LearningDesignerModules.verification = {
  DEFAULT_THRESHOLDS, THRESHOLD_LIMITS, RULES, LEARNING_TYPE_ORDER, clampThreshold,
  normalizeVerificationSettings, isDefaultSettings, linkedOutcomeIds, buildAlignment, verifyScenario
};

window.LearningDesignerModules.createVerification = ({
  getState, t, saveState, announce, labelForType, defaultSessionTitle, isReadOnly
}) => {
// Un scénario partagé en lecture montre les constats, sans bouton ni seuil.
const readOnly = () => typeof isReadOnly === "function" && isReadOnly();

function outcomeLabel(outcome) {
  const verb = String(outcome?.verb || outcome?.categoryLabel || "").trim();
  const text = String(outcome?.text || "").trim();
  return [verb, text].filter(Boolean).join(" · ") || t("outcomeUntitled");
}

function sessionLabel(session, sessionIndex) {
  return String(session?.title || "").trim() || defaultSessionTitle(sessionIndex + 1);
}

function activityLabel(entry) {
  const title = String(entry.activity.title || "").trim() || labelForType(entry.activity.type);
  return `${entry.sessionIndex + 1}.${entry.activityIndex + 1} ${title}`;
}

function currentSettings() {
  return normalizeVerificationSettings(getState().meta?.verification);
}

// Seuls les seuils modifiés sont écrits. Une fois créée, la clé reste dans le document, même vide :
// la fusion des modifications simultanées compare alors chaque réglage, au lieu d’opposer
// « réglages absents » et « réglages présents ».
function storeSettings(settings) {
  const meta = getState().meta;
  const stored = meta.verification && typeof meta.verification === "object" && !Array.isArray(meta.verification)
    ? meta.verification
    : null;
  const thresholds = {};
  Object.keys(DEFAULT_THRESHOLDS).forEach((key) => {
    if (settings.thresholds[key] !== DEFAULT_THRESHOLDS[key]) thresholds[key] = settings.thresholds[key];
  });
  const next = {};
  if (Object.keys(thresholds).length || (stored && "thresholds" in stored)) next.thresholds = thresholds;
  if (settings.ignored.length || (stored && "ignored" in stored)) next.ignored = settings.ignored;
  if (stored || Object.keys(next).length) meta.verification = next;
  saveState();
}

function describeFinding(finding) {
  const key = `ve${finding.id.slice(3)}`;
  const template = t(key);
  const params = finding.params || {};
  let message = template;
  let details = [];
  if (params.sessions) {
    message = template(params.sessions.length);
    details = params.sessions.map(({ session, sessionIndex }) => sessionLabel(session, sessionIndex));
  } else if (params.outcomes) {
    message = template(params.outcomes.length);
    details = params.outcomes.map(outcomeLabel);
  } else if (params.activities) {
    message = template(params.activities.length);
    details = params.activities.map(activityLabel);
  } else if (params.runs) {
    message = template({ count: params.runs.length, threshold: params.threshold });
    details = params.runs.map(
      ({ session, sessionIndex, minutes }) => `${sessionLabel(session, sessionIndex)} (${minutes} min)`
    );
  } else if (finding.id === "VE-08") {
    message = template({ label: labelForType(params.type), share: params.share, threshold: params.threshold });
  } else if (finding.id === "VE-06" && params.unlinked) {
    message = t("ve06Unlinked");
  } else if (typeof template === "function") {
    message = template(params);
  }
  return { ...finding, message, details };
}

function getReport() {
  const state = getState();
  return {
    settings: currentSettings(),
    alignment: buildAlignment(state),
    findings: verifyScenario(state).map(describeFinding)
  };
}

// Lignes de texte pour les exports de l’analyse : constats affichés, sans les conseils ignorés.
function reportLines() {
  return getReport().findings
    .filter((finding) => !finding.ignored)
    .map((finding) => {
      const label = t(finding.level === "warning" ? "verificationWarningLabel" : "verificationAdviceLabel");
      const details = finding.details.length ? ` (${finding.details.join(t("listSeparator"))})` : "";
      return `${label}${t("labelSeparator")}${finding.message}${details}`;
    });
}

function element(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function icon(classes) {
  const node = element("i", classes);
  node.setAttribute("aria-hidden", "true");
  return node;
}

const STATUS_ICONS = {
  aligned: "fa-solid fa-circle-check",
  notAssessed: "fa-solid fa-circle-half-stroke",
  notDeveloped: "fa-solid fa-circle-half-stroke",
  untargeted: "fa-regular fa-circle"
};
const STATUS_LABEL_KEYS = {
  aligned: "alignmentAligned",
  notAssessed: "alignmentNotAssessed",
  notDeveloped: "alignmentNotDeveloped",
  untargeted: "alignmentUntargeted"
};

function activityListCell(entries) {
  const cell = element("td");
  if (!entries.length) {
    cell.append(element("span", "alignment-none", t("alignmentNone")));
    return cell;
  }
  const list = element("ul", "alignment-activities");
  entries.forEach((entry) => list.append(element("li", "", activityLabel(entry))));
  cell.append(list);
  return cell;
}

function renderAlignment(container, alignment) {
  container.replaceChildren();
  if (!alignment.rows.length) {
    container.append(element("p", "analysis-empty-note", t("alignmentEmpty")));
    return;
  }
  const wrap = element("div", "alignment-table-wrap");
  const table = element("table", "alignment-table");
  const head = element("tr");
  ["alignmentColOutcome", "alignmentColDeveloped", "alignmentColAssessed", "alignmentColStatus"].forEach((key) => {
    const cell = element("th", "", t(key));
    cell.scope = "col";
    head.append(cell);
  });
  const thead = element("thead");
  thead.append(head);
  const tbody = element("tbody");
  alignment.rows.forEach((row) => {
    const line = element("tr");
    line.dataset.status = row.status;
    const name = element("th", "alignment-outcome", outcomeLabel(row.outcome));
    name.scope = "row";
    const status = element("td", "alignment-status");
    status.append(icon(STATUS_ICONS[row.status]), element("span", "", t(STATUS_LABEL_KEYS[row.status])));
    line.append(name, activityListCell(row.developing), activityListCell(row.assessing), status);
    tbody.append(line);
  });
  table.append(thead, tbody);
  wrap.append(table);
  container.append(wrap);
  if (alignment.unlinked.length) {
    container.append(element("p", "analysis-empty-note", t("alignmentUnlinked")(alignment.unlinked.length)));
  }
}

// Après « Ignorer » ou « Réafficher », la liste est reconstruite : rendre le focus au bouton voisin.
function restoreFocus(container, index) {
  const buttons = Array.from(container.querySelectorAll(".verification-ignore-btn"));
  const target = buttons[Math.min(index, buttons.length - 1)] || container.querySelector(".verification-restore-btn");
  target?.focus();
}

function renderFindings(container, findings, rerender) {
  container.replaceChildren();
  const visible = findings.filter((finding) => !finding.ignored);
  const ignored = findings.filter((finding) => finding.ignored);
  if (!visible.length) {
    const clear = element("p", "verification-clear");
    clear.append(icon("fa-solid fa-circle-check"), element("span", "", t("verificationClear")));
    container.append(clear);
  } else {
    const list = element("ul", "verification-list");
    visible.forEach((finding) => {
      const item = element("li", `verification-item verification-${finding.level}`);
      item.dataset.findingId = finding.id;
      const body = element("div", "verification-item-body");
      const label = element(
        "span", "verification-item-label",
        t(finding.level === "warning" ? "verificationWarningLabel" : "verificationAdviceLabel")
      );
      const message = element("p", "verification-item-message");
      message.append(label, document.createTextNode(` ${finding.message}`));
      body.append(message);
      if (finding.details.length) {
        const details = element("ul", "verification-item-details");
        finding.details.forEach((detail) => details.append(element("li", "", detail)));
        body.append(details);
      }
      item.append(
        icon(finding.level === "warning" ? "fa-solid fa-triangle-exclamation" : "fa-regular fa-lightbulb"),
        body
      );
      if (finding.level === "advice" && !readOnly()) {
        const ignore = element("button", "verification-ignore-btn", t("verificationIgnore"));
        ignore.type = "button";
        ignore.setAttribute("aria-label", `${t("verificationIgnore")}${t("labelSeparator")}${finding.message}`);
        ignore.addEventListener("click", () => {
          const position = Array.from(container.querySelectorAll(".verification-ignore-btn")).indexOf(ignore);
          const settings = currentSettings();
          settings.ignored.push(finding.id);
          storeSettings(normalizeVerificationSettings(settings));
          announce?.(t("verificationIgnoredAnnounce"));
          rerender();
          restoreFocus(container, position);
        });
        item.append(ignore);
      }
      list.append(item);
    });
    container.append(list);
  }
  if (ignored.length) {
    const note = element("p", "verification-ignored-note");
    note.append(element("span", "", t("verificationIgnoredCount")(ignored.length)));
    if (!readOnly()) {
      const restore = element("button", "verification-restore-btn", t("verificationRestore"));
      restore.type = "button";
      restore.addEventListener("click", () => {
        const settings = currentSettings();
        settings.ignored = [];
        storeSettings(settings);
        announce?.(t("verificationRestoredAnnounce"));
        rerender();
        restoreFocus(container, 0);
      });
      note.append(restore);
    }
    container.append(note);
  }
}

const THRESHOLD_FIELDS = [
  { key: "dominantTypeShare", labelKey: "verificationThresholdDominant", unitKey: "verificationUnitPercent" },
  { key: "receptionRunMinutes", labelKey: "verificationThresholdReception", unitKey: "verificationUnitMinutes" },
  { key: "minLearningTypes", labelKey: "verificationThresholdTypes", unitKey: "verificationUnitTypes" }
];

function renderSettings(container, settings, rerender) {
  // Ne pas reconstruire le formulaire pendant la saisie : seules les valeurs sont resynchronisées.
  if (!container.dataset.ready) {
    container.dataset.ready = "true";
    THRESHOLD_FIELDS.forEach(({ key }) => {
      const field = element("label", "verification-threshold");
      const input = element("input", "verification-threshold-input");
      input.type = "number";
      input.inputMode = "numeric";
      input.id = `verification-threshold-${key}`;
      [input.min, input.max] = THRESHOLD_LIMITS[key].map(String);
      input.addEventListener("change", () => {
        const next = currentSettings();
        next.thresholds[key] = clampThreshold(key, input.value);
        // Le champ montre la valeur réellement retenue, bornée ou revenue à la valeur par défaut.
        input.value = next.thresholds[key];
        storeSettings(next);
        rerender();
      });
      field.append(element("span", "verification-threshold-label"), input, element("span", "verification-threshold-unit"));
      container.append(field);
    });
    const reset = element("button", "verification-reset-btn");
    reset.type = "button";
    reset.addEventListener("click", () => {
      const next = currentSettings();
      next.thresholds = { ...DEFAULT_THRESHOLDS };
      storeSettings(next);
      rerender();
    });
    container.append(reset);
  }
  THRESHOLD_FIELDS.forEach(({ key, labelKey, unitKey }) => {
    const input = container.querySelector(`#verification-threshold-${key}`);
    const field = input.closest(".verification-threshold");
    field.querySelector(".verification-threshold-label").textContent = t(labelKey);
    field.querySelector(".verification-threshold-unit").textContent = t(unitKey);
    if (document.activeElement !== input) input.value = settings.thresholds[key];
  });
  container.querySelector(".verification-reset-btn").textContent = t("verificationReset");
}

function renderVerificationPanel() {
  const alignmentContainer = document.getElementById("analysis-alignment");
  const findingsContainer = document.getElementById("analysis-verification");
  const settingsContainer = document.getElementById("analysis-verification-thresholds");
  if (!alignmentContainer || !findingsContainer) return;
  const report = getReport();
  renderAlignment(alignmentContainer, report.alignment);
  renderFindings(findingsContainer, report.findings, renderVerificationPanel);
  if (settingsContainer) {
    renderSettings(settingsContainer, report.settings, renderVerificationPanel);
    const disclosure = settingsContainer.closest("details");
    if (disclosure) disclosure.hidden = readOnly();
  }
}

return { getReport, reportLines, outcomeLabel, renderVerificationPanel, storeSettings };
};
})();
