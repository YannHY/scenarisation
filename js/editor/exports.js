// Génération des exports Markdown, HTML, Word et Excel.
// Chargé par designer.php ; dépendances injectées par interface.js.
(() => {
"use strict";
window.LearningDesignerModules.createExports = ({
  escapeHtml, getState, totalSessionMinutes, splitMinutesToPedagogicalTime, getDayHours,
  labelForDeliveryMode, labelForSchoolSystem, labelForSchoolLevel, labelForType,
  labelForGroupMode, labelForTeachingMode, labelForSyncMode, labelForLocationMode,
  labelForEvaluationMode, aiasSummary, SELECTABLE_TOOLS_DATA, formatCompetencyLabel,
  defaultSessionTitle, slidersToString, formatCompetencyShortCode, currentLang, t, renderMarkdown,
  activityOutcomeLabels
}) => {
// Lire le document courant à chaque appel : il peut être remplacé par un import.
// Acquis d’apprentissage visés par une activité, séparés par des points-virgules.
// La ligne suit le titre de l’activité : une version des apps qui ne la connaît pas la rattache alors
// à la description, que la ligne « Description » remplace ensuite, au lieu de l’ajouter aux consignes.
function outcomesLine(activity) {
  const labels = typeof activityOutcomeLabels === "function" ? activityOutcomeLabels(activity) : [];
  return labels.join("\u00a0; ");
}

// Acquis du scénario tels que le tableur les écrit : un par ligne, sans saut de ligne ni barre
// verticale dans le texte, puisque l’import s’en sert pour les séparer. Un acquis vide est omis.
function spreadsheetOutcomes() {
  const outcomes = getState().meta?.sliders;
  if (!Array.isArray(outcomes)) return [];
  return outcomes
    .map((outcome) => ({
      id: String(outcome?.id ?? ""),
      line: String(slidersToString([outcome]) || "").replace(/\s*\r?\n\s*/g, " ").replace(/\s*\|\s*/g, " / ").trim()
    }))
    .filter((outcome) => outcome.line);
}

function spreadsheetOutcomesCell() {
  const outcomes = getState().meta?.sliders;
  // Un ancien document garde ses acquis en texte libre.
  if (!Array.isArray(outcomes)) return slidersToString(outcomes);
  return spreadsheetOutcomes().map((outcome) => outcome.line).join("\n");
}

// Dans le tableur, un acquis visé est désigné par son rang parmi les acquis écrits dans la colonne
// des acquis du scénario : l’import rétablit ainsi le lien sans dépendre des identifiants.
function outcomeNumbers(activity) {
  const ids = spreadsheetOutcomes().map((outcome) => outcome.id);
  return (Array.isArray(activity.outcomeIds) ? activity.outcomeIds : [])
    .map((id) => ids.indexOf(String(id)) + 1)
    .filter((number, index, list) => number > 0 && list.indexOf(number) === index)
    .sort((a, b) => a - b)
    .join(";");
}

function escapeHtmlWithBreaks(value) {
  return escapeHtml(value).replaceAll("\n", "<br />");
}

function escapeXml(value) {
  return String(value ?? "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&apos;");
}

const MATH_SEGMENT_PATTERN = /\$\$([\s\S]+?)\$\$|\$([^$\n]+?)\$/g;

function mapMathSegments(value, textRenderer, mathRenderer) {
  const source = String(value ?? "");
  const output = [];
  let cursor = 0;
  let match;
  MATH_SEGMENT_PATTERN.lastIndex = 0;
  while ((match = MATH_SEGMENT_PATTERN.exec(source))) {
    if (match.index > cursor) output.push(textRenderer(source.slice(cursor, match.index)));
    const displayMode = match[1] !== undefined;
    output.push(mathRenderer(match[1] ?? match[2] ?? "", displayMode, match[0]));
    cursor = MATH_SEGMENT_PATTERN.lastIndex;
  }
  if (!output.length) return textRenderer(source);
  if (cursor < source.length) output.push(textRenderer(source.slice(cursor)));
  return output.join("");
}

function renderLatexForHtml(latex, displayMode, fallback) {
  if (typeof window.katex?.renderToString !== "function") return escapeHtml(fallback);
  try {
    const mathml = window.katex.renderToString(String(latex).trim(), {
      displayMode,
      output: "mathml",
      throwOnError: false,
      strict: "ignore",
      trust: false
    });
    return mathml;
  } catch (_) {
    return escapeHtml(fallback);
  }
}

function htmlContent(value) {
  return mapMathSegments(
    value,
    (text) => escapeHtml(text).replaceAll("\n", "<br />"),
    renderLatexForHtml
  );
}

function wordMathRun(value) {
  return `<m:r><m:t xml:space="preserve">${escapeXml(value)}</m:t></m:r>`;
}

const WORD_MATH_SYMBOLS = {
  alpha: "α", beta: "β", gamma: "γ", delta: "δ", epsilon: "ε", theta: "θ",
  lambda: "λ", mu: "μ", pi: "π", rho: "ρ", sigma: "σ", tau: "τ", phi: "φ",
  chi: "χ", psi: "ψ", omega: "ω", Gamma: "Γ", Delta: "Δ", Theta: "Θ",
  Lambda: "Λ", Pi: "Π", Sigma: "Σ", Phi: "Φ", Psi: "Ψ", Omega: "Ω",
  sum: "∑", prod: "∏", int: "∫", partial: "∂", infty: "∞", cdot: "·",
  times: "×", div: "÷", pm: "±", mp: "∓", le: "≤", leq: "≤", ge: "≥",
  geq: "≥", neq: "≠", approx: "≈", equiv: "≡", to: "→", Rightarrow: "⇒",
  Leftrightarrow: "⇔", in: "∈", notin: "∉", subset: "⊂", subseteq: "⊆",
  supset: "⊃", supseteq: "⊇", cup: "∪", cap: "∩", emptyset: "∅",
  forall: "∀", exists: "∃", nabla: "∇", ell: "ℓ", lim: "lim", sin: "sin",
  cos: "cos", tan: "tan", log: "log", ln: "ln", exp: "exp", lvert: "|", rvert: "|"
};

function latexToWordMath(latex) {
  const source = String(latex ?? "").trim();
  let index = 0;

  const parseCommandName = () => {
    if (source[index] !== "\\") return "";
    index += 1;
    if (source[index] === "\\") {
      index += 1;
      return "linebreak";
    }
    const match = source.slice(index).match(/^[A-Za-z]+/);
    if (match) {
      index += match[0].length;
      return match[0];
    }
    const single = source[index] || "";
    index += single ? 1 : 0;
    return single;
  };

  const skipSpaces = () => {
    while (/\s/.test(source[index] || "")) index += 1;
  };

  const parseGroup = () => {
    skipSpaces();
    if (source[index] !== "{") return parseAtom();
    index += 1;
    const content = parseExpression("}");
    if (source[index] === "}") index += 1;
    return content;
  };

  const parseRawGroup = () => {
    skipSpaces();
    if (source[index] !== "{") {
      const start = index;
      parseAtom();
      return source.slice(start, index);
    }
    index += 1;
    const start = index;
    let depth = 1;
    while (index < source.length && depth > 0) {
      if (source[index] === "{") depth += 1;
      else if (source[index] === "}") depth -= 1;
      index += 1;
    }
    return source.slice(start, Math.max(start, index - 1));
  };

  const applyScript = (base, marker, script) => marker === "^"
    ? `<m:sSup><m:e>${base}</m:e><m:sup>${script}</m:sup></m:sSup>`
    : `<m:sSub><m:e>${base}</m:e><m:sub>${script}</m:sub></m:sSub>`;

  function parseAtom() {
    skipSpaces();
    if (index >= source.length) return "";
    if (source[index] === "{") return parseGroup();
    if (source[index] !== "\\") {
      const char = source[index];
      index += 1;
      if (char === "~") return wordMathRun(" ");
      if (char === "&") return wordMathRun("  ");
      return wordMathRun(char);
    }

    const command = parseCommandName();
    if ([",", ";", ":", "!", "quad", "qquad"].includes(command)) return wordMathRun(" ");
    if (["left", "right", "limits"].includes(command)) return "";
    if (["{", "}", "(", ")", "[", "]", "|", "%", "$", "#", "_"].includes(command)) {
      return wordMathRun(command);
    }
    if (command === "linebreak") return wordMathRun("; ");
    if (command === "frac" || command === "dfrac" || command === "tfrac") {
      const numerator = parseGroup();
      const denominator = parseGroup();
      return `<m:f><m:num>${numerator}</m:num><m:den>${denominator}</m:den></m:f>`;
    }
    if (command === "sqrt") {
      skipSpaces();
      let degree = "";
      if (source[index] === "[") {
        index += 1;
        const start = index;
        while (index < source.length && source[index] !== "]") index += 1;
        degree = wordMathRun(source.slice(start, index));
        if (source[index] === "]") index += 1;
      }
      const radicand = parseGroup();
      return `<m:rad><m:radPr>${degree ? "" : '<m:degHide m:val="1"/>'}</m:radPr><m:deg>${degree}</m:deg><m:e>${radicand}</m:e></m:rad>`;
    }
    if (command === "binom") {
      const numerator = parseGroup();
      const denominator = parseGroup();
      return `${wordMathRun("(")}<m:f><m:fPr><m:type m:val="noBar"/></m:fPr><m:num>${numerator}</m:num><m:den>${denominator}</m:den></m:f>${wordMathRun(")")}`;
    }
    if (command === "vec" || command === "hat" || command === "bar" || command === "overline") {
      const content = parseGroup();
      if (command === "bar" || command === "overline") {
        return `<m:bar><m:barPr><m:pos m:val="top"/></m:barPr><m:e>${content}</m:e></m:bar>`;
      }
      const accent = command === "vec" ? "→" : "^";
      return `<m:acc><m:accPr><m:chr m:val="${accent}"/></m:accPr><m:e>${content}</m:e></m:acc>`;
    }
    if (command === "mathbb") {
      const raw = parseRawGroup();
      const blackboard = { N: "ℕ", Z: "ℤ", Q: "ℚ", R: "ℝ", C: "ℂ" };
      return wordMathRun(Array.from(raw, (char) => blackboard[char] || char).join(""));
    }
    if (["text", "mathrm", "mathbf", "operatorname"].includes(command)) {
      return wordMathRun(parseRawGroup());
    }
    if (command === "begin") {
      const environment = parseRawGroup();
      const endToken = `\\end{${environment}}`;
      const endIndex = source.indexOf(endToken, index);
      const body = source.slice(index, endIndex >= 0 ? endIndex : source.length);
      index = endIndex >= 0 ? endIndex + endToken.length : source.length;
      const rows = body.split(/\\\\/).map((row) => row.split("&"));
      const matrix = `<m:m>${rows.map((row) => `<m:mr>${row.map((cell) => `<m:e>${latexToWordMath(cell.trim())}</m:e>`).join("")}</m:mr>`).join("")}</m:m>`;
      if (environment === "cases") {
        return `<m:d><m:dPr><m:begChr m:val="{"/><m:endChr m:val=""/></m:dPr><m:e>${matrix}</m:e></m:d>`;
      }
      if (["pmatrix", "bmatrix", "vmatrix"].includes(environment)) {
        const delimiters = environment === "bmatrix" ? ["[", "]"] : environment === "vmatrix" ? ["|", "|"] : ["(", ")"];
        return `<m:d><m:dPr><m:begChr m:val="${delimiters[0]}"/><m:endChr m:val="${delimiters[1]}"/></m:dPr><m:e>${matrix}</m:e></m:d>`;
      }
      return matrix;
    }
    if (WORD_MATH_SYMBOLS[command]) return wordMathRun(WORD_MATH_SYMBOLS[command]);
    return wordMathRun(`\\${command}`);
  }

  function parseExpression(stopCharacter = "") {
    const atoms = [];
    while (index < source.length && (!stopCharacter || source[index] !== stopCharacter)) {
      let atom = parseAtom();
      skipSpaces();
      while (source[index] === "^" || source[index] === "_") {
        const marker = source[index];
        index += 1;
        atom = applyScript(atom, marker, parseGroup());
        skipSpaces();
      }
      if (atom) atoms.push(atom);
    }
    return atoms.join("");
  }

  return parseExpression();
}

function wordMath(latex) {
  return `<m:oMath>${latexToWordMath(latex)}</m:oMath>`;
}

function wordMathParagraph(latex) {
  return `<m:oMathPara><m:oMathParaPr><m:jc m:val="centerGroup"/></m:oMathParaPr>${wordMath(latex)}</m:oMathPara>`;
}

function formatPedagogicalTime(days, hours, minutes, dayUnit = "j") {
  return `${Math.max(0, Number(days) || 0)} ${dayUnit} ${Math.max(0, Number(hours) || 0)} h ${Math.max(
    0,
    Number(minutes) || 0
  )} min`;
}

function markdownQuoteBlock(text) {
  return String(text)
    .split("\n")
    .map((line) => `> ${line}`)
    .join("\n");
}

function normalizeExportScope(scope = "full") {
  return String(scope).toLowerCase() === "students" ? "students" : "full";
}

function exportSessionKey(session) {
  return String(session?.id || "");
}

function getExportSessionEntries(sessionIds = null) {
  const selectedIds = sessionIds === null
    ? null
    : sessionIds instanceof Set
      ? sessionIds
      : new Set(Array.from(sessionIds || [], String));
  return getState().sessions
    .map((session, sessionIndex) => ({ session, sessionIndex }))
    .filter(({ session }) => selectedIds === null || selectedIds.has(exportSessionKey(session)));
}

function totalExportDesignedMinutes(sessionIds = null) {
  return getExportSessionEntries(sessionIds).reduce(
    (sessionAcc, { session }) => sessionAcc + totalSessionMinutes(session),
    0
  );
}


function buildStudentInstructionsData(sessionIds = null) {
  return {
    exportType: "student_instructions",
    title: getState().meta.name || "Scénario pédagogique",
    sessions: getExportSessionEntries(sessionIds).map(({ session, sessionIndex }) => ({
      number: sessionIndex + 1,
      title: session.title || `Séance ${sessionIndex + 1}`,
      activities: session.activities.map((activity, activityIndex) => ({
        number: `${sessionIndex + 1}.${activityIndex + 1}`,
        title: String(activity.title || "").trim(),
        instructions: activity.instructions || ""
      }))
    }))
  };
}

function buildStudentMarkdownExport(sessionIds = null) {
  const studentExport = buildStudentInstructionsData(sessionIds);
  const lines = [`# ${studentExport.title}`, "", "## Consignes pour les élèves", ""];
  studentExport.sessions.forEach((session) => {
    lines.push(`## ${session.number}. ${session.title}`);
    lines.push("");
    session.activities.forEach((activity) => {
      lines.push(activity.title ? `### Activité ${activity.number} — ${activity.title}` : `### Activité ${activity.number}`);
      lines.push(activity.instructions || "-");
      lines.push("");
    });
  });
  return lines.join("\n");
}

function buildMarkdownExport(scope = "full", sessionIds = null) {
  if (normalizeExportScope(scope) === "students") return buildStudentMarkdownExport(sessionIds);
  const designed = splitMinutesToPedagogicalTime(totalExportDesignedMinutes(sessionIds), getDayHours());
  const lines = [`# ${getState().meta.name || "Scénario pédagogique"}`, "", "## Paramètres", ""];
  lines.push(`- Mode: ${labelForDeliveryMode(getState().meta.modeDelivery)}`);
  lines.push(`- Système scolaire: ${labelForSchoolSystem(getState().meta.schoolSystem)}`);
  lines.push(`- Niveau: ${labelForSchoolLevel(getState().meta.schoolLevel)}`);
  lines.push(`- Taille du groupe: ${getState().meta.sizeClass || "-"}`);
  lines.push(`- Concepteur(s): ${getState().meta.designers || "-"}`);
  lines.push(`- Enseignant(s): ${getState().meta.trainers || "-"}`);
  const provenance = getState().meta.provenance;
  if (provenance?.verified) {
    lines.push(`- Provenance: dérivé de « ${provenance.sourceTitle || "Scénario sans titre"} » par ${provenance.sourceAuthor || "auteur inconnu"}`);
    if (provenance.sourceLicenseLabel) lines.push(`- Licence de la source: ${provenance.sourceLicenseLabel}`);
  }
  lines.push(
    `- Durée prévue: ${formatPedagogicalTime(
      getState().meta.learningDays,
      getState().meta.learningHours,
      getState().meta.learningMinutes
    )}`
  );
  lines.push(
    `- Durée conçue: ${formatPedagogicalTime(designed.days, designed.hours, designed.minutes)}`
  );
  lines.push(`- 1 jour = ${getDayHours()} heures`);
  lines.push("");
  if (getState().meta.description) {
    lines.push("### Description");
    lines.push(getState().meta.description);
    lines.push("");
  }
  if (getState().meta.command) {
    lines.push("### Commande institutionnelle");
    lines.push(getState().meta.command);
    lines.push("");
  }
  if (getState().meta.teacherMaterials) {
    lines.push("### Matériel enseignant");
    lines.push(getState().meta.teacherMaterials);
    lines.push("");
  }
  if (getState().meta.personas) {
    lines.push("### Objectifs");
    lines.push(getState().meta.personas);
    lines.push("");
  }
  if (Array.isArray(getState().meta.sliders) && getState().meta.sliders.length) {
    lines.push("### Acquis d'apprentissage");
    getState().meta.sliders.forEach((o) => {
      const label = o.verb || o.categoryLabel || "";
      lines.push(`- ${label}${label && o.text ? " : " : ""}${o.text || ""}`);
    });
    lines.push("");
  }
  lines.push("## Séances");
  lines.push("");

  getExportSessionEntries(sessionIds).forEach(({ session, sessionIndex }) => {
    lines.push(`## ${sessionIndex + 1}. ${session.title}`);
    if (session.objectives) {
      lines.push("> Objectifs:");
      lines.push(markdownQuoteBlock(session.objectives));
    }
    if (session.intentions) {
      lines.push("> Choix pédagogiques:");
      lines.push(markdownQuoteBlock(session.intentions));
    }
    if (session.notes) {
      lines.push("> Notes:");
      lines.push(markdownQuoteBlock(session.notes));
    }
    lines.push("");
    session.activities.forEach((activity, activityIndex) => {
      lines.push(`### ${sessionIndex + 1}.${activityIndex + 1} ${labelForType(activity.type)}`);
      if (activity.title) lines.push(`- Titre: ${activity.title}`);
      if (outcomesLine(activity)) lines.push(`- Acquis visés: ${outcomesLine(activity)}`);
      lines.push(`- Durée: ${activity.duration} min`);
      lines.push(`- Groupe: ${labelForGroupMode(activity.groupMode)}`);
      lines.push(`- Enseignement: ${labelForTeachingMode(activity.teachingMode)}`);
      lines.push(`- Rythme: ${labelForSyncMode(activity.syncMode)}`);
      lines.push(`- Modalité: ${labelForLocationMode(activity.locationMode)}`);
      lines.push(`- Évaluation: ${labelForEvaluationMode(activity.evaluationMode)}`);
      lines.push(`- AIAS: ${aiasSummary(activity.aias)}`);
      lines.push(`- Description: ${activity.description || "-"}`);
      lines.push(`- Consignes pour les élèves: ${activity.instructions || "-"}`);
      if (activity.tools && activity.tools.length) {
        const toolLabels = activity.tools
          .map(id => SELECTABLE_TOOLS_DATA.find(t => t.id === id))
          .filter(Boolean)
          .map(t => formatCompetencyLabel(t, "fr"))
          .join(", ");
        lines.push(`- Compétences: ${toolLabels}`);
      }
      lines.push("");
    });
  });
  return lines.join("\n");
}

function buildStudentHtmlExportDocument(sessionIds = null) {
  const studentExport = buildStudentInstructionsData(sessionIds);
  const sections = studentExport.sessions
    .map((session) => {
      const activities = session.activities
        .map((activity) => `
          <li>
            <h3>Activité ${escapeHtml(activity.number)}${activity.title ? ` — ${escapeHtml(activity.title)}` : ""}</h3>
            <div class="instructions">${htmlContent(activity.instructions || "-")}</div>
          </li>`)
        .join("");
      return `
      <section>
        <h2>${session.number}. ${escapeHtml(session.title)}</h2>
        <ol>${activities}</ol>
      </section>`;
    })
    .join("");

  return `<!doctype html>
<html lang="fr">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Consignes élèves — ${escapeHtml(studentExport.title)}</title>
  <style>
    body { font-family: Arial, sans-serif; margin: 24px; line-height: 1.5; color: #1f2937; }
    h1, h2, h3 { margin-bottom: 8px; }
    section { margin-bottom: 24px; }
    ol { padding-left: 24px; }
    li { margin-bottom: 18px; }
    .instructions { white-space: normal; }
  </style>
</head>
<body>
  <h1>${escapeHtml(studentExport.title)}</h1>
  <h2>Consignes pour les élèves</h2>
  ${sections}
</body>
</html>`;
}

function buildHtmlExportDocument(scope = "full", sessionIds = null) {
  if (normalizeExportScope(scope) === "students") return buildStudentHtmlExportDocument(sessionIds);
  const designed = splitMinutesToPedagogicalTime(totalExportDesignedMinutes(sessionIds), getDayHours());
  const sections = getExportSessionEntries(sessionIds)
    .map(({ session, sessionIndex }) => {
      const activities = session.activities
        .map(
          (activity, activityIndex) => `
          <li>
            <h4>${sessionIndex + 1}.${activityIndex + 1} ${escapeHtml(labelForType(activity.type))}</h4>
            ${activity.title ? `<p><strong>Titre:</strong> ${escapeHtml(activity.title)}</p>` : ""}
            ${outcomesLine(activity) ? `<p><strong>Acquis visés:</strong> ${escapeHtml(outcomesLine(activity))}</p>` : ""}
            <p><strong>Durée:</strong> ${escapeHtml(activity.duration)} min</p>
            <p><strong>Groupe:</strong> ${escapeHtml(labelForGroupMode(activity.groupMode))}</p>
            <p><strong>Enseignement:</strong> ${escapeHtml(labelForTeachingMode(activity.teachingMode))}</p>
            <p><strong>Rythme:</strong> ${escapeHtml(labelForSyncMode(activity.syncMode))}</p>
            <p><strong>Modalité:</strong> ${escapeHtml(labelForLocationMode(activity.locationMode))}</p>
            <p><strong>Évaluation:</strong> ${escapeHtml(labelForEvaluationMode(activity.evaluationMode))}</p>
            <p><strong>AIAS:</strong> ${escapeHtml(aiasSummary(activity.aias))}</p>
            <p><strong>Description:</strong> ${htmlContent(activity.description || "")}</p>
            <p><strong>Consignes pour les élèves:</strong> ${htmlContent(activity.instructions || "")}</p>
            ${activity.tools && activity.tools.length ? `<p><strong>Compétences:</strong> ${escapeHtml(activity.tools.map(id => { const t = SELECTABLE_TOOLS_DATA.find(x => x.id === id); return t ? formatCompetencyLabel(t, "fr") : id; }).join(", "))}</p>` : ""}
          </li>
        `
        )
        .join("");
      return `
      <section>
        <h2>${sessionIndex + 1}. ${escapeHtml(session.title)}</h2>
        ${session.objectives ? `<p><strong>Objectifs:</strong><br />${htmlContent(session.objectives)}</p>` : ""}
        ${session.intentions ? `<p><strong>Choix pédagogiques:</strong><br />${htmlContent(session.intentions)}</p>` : ""}
        ${session.notes ? `<p><strong>Notes:</strong> ${htmlContent(session.notes)}</p>` : ""}
        <ol>${activities}</ol>
      </section>
    `;
    })
    .join("");

  const metadata = `
  <section>
    <h2>Paramètres</h2>
    <p><strong>Mode:</strong> ${escapeHtml(labelForDeliveryMode(getState().meta.modeDelivery))}</p>
    <p><strong>Système scolaire:</strong> ${escapeHtml(labelForSchoolSystem(getState().meta.schoolSystem))}</p>
    <p><strong>Niveau:</strong> ${escapeHtml(labelForSchoolLevel(getState().meta.schoolLevel))}</p>
    <p><strong>Taille du groupe:</strong> ${escapeHtml(getState().meta.sizeClass || "-")}</p>
    <p><strong>Concepteur(s):</strong> ${escapeHtml(getState().meta.designers || "-")}</p>
    <p><strong>Enseignant(s):</strong> ${escapeHtml(getState().meta.trainers || "-")}</p>
    <p><strong>Durée prévue:</strong> ${escapeHtml(
      formatPedagogicalTime(
        getState().meta.learningDays,
        getState().meta.learningHours,
        getState().meta.learningMinutes
      )
    )}</p>
    <p><strong>Durée conçue:</strong> ${escapeHtml(
      formatPedagogicalTime(designed.days, designed.hours, designed.minutes)
    )}</p>
    <p><strong>1 jour =</strong> ${escapeHtml(getDayHours())} heures</p>
    ${
      getState().meta.description
        ? `<p><strong>Description:</strong><br />${htmlContent(getState().meta.description)}</p>`
        : ""
    }
    ${
      getState().meta.command
        ? `<p><strong>Commande institutionnelle:</strong><br />${htmlContent(
            getState().meta.command
          )}</p>`
        : ""
    }
    ${
      getState().meta.teacherMaterials
        ? `<p><strong>Matériel enseignant:</strong><br />${htmlContent(
            getState().meta.teacherMaterials
          )}</p>`
        : ""
    }
    ${
      getState().meta.personas
        ? `<p><strong>Objectifs:</strong><br />${htmlContent(
            getState().meta.personas
          )}</p>`
        : ""
    }
    ${
      Array.isArray(getState().meta.sliders) && getState().meta.sliders.length
        ? `<p><strong>Acquis d'apprentissage :</strong></p><ul>${getState().meta.sliders.map((o) => {
            const label = o.verb || o.categoryLabel || "";
            return `<li>${label ? `<strong>${escapeHtml(label)}</strong> : ` : ""}${htmlContent(o.text || "")}</li>`;
          }).join("")}</ul>`
        : ""
    }
  </section>`;

  return `<!doctype html>
<html lang="fr">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Export Scénarisation</title>
  <style>
    body { font-family: Arial, sans-serif; margin: 24px; line-height: 1.4; }
    h1, h2, h4 { margin-bottom: 8px; }
    section { margin-bottom: 24px; }
    p { margin: 3px 0; }
    ol { padding-left: 20px; }
    li { margin-bottom: 10px; }
  </style>
</head>
<body>
  <h1>${escapeHtml(getState().meta.name || "Scénario pédagogique")}</h1>
  ${metadata}
  ${sections}
</body>
</html>`;
}

function createCrc32Table() {
  const table = new Uint32Array(256);
  for (let i = 0; i < 256; i += 1) {
    let c = i;
    for (let k = 0; k < 8; k += 1) {
      c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
    }
    table[i] = c >>> 0;
  }
  return table;
}

const CRC32_TABLE = createCrc32Table();

function crc32(bytes) {
  let crc = 0xffffffff;
  bytes.forEach((byte) => {
    crc = CRC32_TABLE[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  });
  return (crc ^ 0xffffffff) >>> 0;
}

function writeUint16(target, offset, value) {
  target[offset] = value & 0xff;
  target[offset + 1] = (value >>> 8) & 0xff;
}

function writeUint32(target, offset, value) {
  target[offset] = value & 0xff;
  target[offset + 1] = (value >>> 8) & 0xff;
  target[offset + 2] = (value >>> 16) & 0xff;
  target[offset + 3] = (value >>> 24) & 0xff;
}

function concatUint8Arrays(parts) {
  const totalLength = parts.reduce((sum, part) => sum + part.length, 0);
  const output = new Uint8Array(totalLength);
  let offset = 0;
  parts.forEach((part) => {
    output.set(part, offset);
    offset += part.length;
  });
  return output;
}

function createZipArchive(files) {
  const encoder = new TextEncoder();
  const localParts = [];
  const centralParts = [];
  let offset = 0;

  files.forEach((file) => {
    const nameBytes = encoder.encode(file.name);
    const dataBytes = typeof file.content === "string" ? encoder.encode(file.content) : file.content;
    const checksum = crc32(dataBytes);

    const localHeader = new Uint8Array(30 + nameBytes.length);
    writeUint32(localHeader, 0, 0x04034b50);
    writeUint16(localHeader, 4, 20);
    writeUint16(localHeader, 6, 0);
    writeUint16(localHeader, 8, 0);
    writeUint16(localHeader, 10, 0);
    writeUint16(localHeader, 12, 0);
    writeUint32(localHeader, 14, checksum);
    writeUint32(localHeader, 18, dataBytes.length);
    writeUint32(localHeader, 22, dataBytes.length);
    writeUint16(localHeader, 26, nameBytes.length);
    writeUint16(localHeader, 28, 0);
    localHeader.set(nameBytes, 30);
    localParts.push(localHeader, dataBytes);

    const centralHeader = new Uint8Array(46 + nameBytes.length);
    writeUint32(centralHeader, 0, 0x02014b50);
    writeUint16(centralHeader, 4, 20);
    writeUint16(centralHeader, 6, 20);
    writeUint16(centralHeader, 8, 0);
    writeUint16(centralHeader, 10, 0);
    writeUint16(centralHeader, 12, 0);
    writeUint16(centralHeader, 14, 0);
    writeUint32(centralHeader, 16, checksum);
    writeUint32(centralHeader, 20, dataBytes.length);
    writeUint32(centralHeader, 24, dataBytes.length);
    writeUint16(centralHeader, 28, nameBytes.length);
    writeUint16(centralHeader, 30, 0);
    writeUint16(centralHeader, 32, 0);
    writeUint16(centralHeader, 34, 0);
    writeUint16(centralHeader, 36, 0);
    writeUint32(centralHeader, 38, 0);
    writeUint32(centralHeader, 42, offset);
    centralHeader.set(nameBytes, 46);
    centralParts.push(centralHeader);

    offset += localHeader.length + dataBytes.length;
  });

  const centralDirectory = concatUint8Arrays(centralParts);
  const endRecord = new Uint8Array(22);
  writeUint32(endRecord, 0, 0x06054b50);
  writeUint16(endRecord, 8, files.length);
  writeUint16(endRecord, 10, files.length);
  writeUint32(endRecord, 12, centralDirectory.length);
  writeUint32(endRecord, 16, offset);
  writeUint16(endRecord, 20, 0);

  return concatUint8Arrays([...localParts, centralDirectory, endRecord]);
}

function moodleFields(fields) {
  const rows = fields.filter(([, value]) => value && value !== "-").map(([key, value]) =>
    `<dt><strong>${escapeHtml(t(key))}</strong></dt><dd>${renderMarkdown(value)}</dd>`
  );
  return rows.length ? `<dl>${rows.join("")}</dl>` : "";
}

function moodleCourseGuide(sessionIds) {
  const { meta } = getState();
  const designed = splitMinutesToPedagogicalTime(totalExportDesignedMinutes(sessionIds), getDayHours());
  const dayUnit = currentLang() === "en" ? "d" : "j";
  return moodleFields([
    ["metaDescriptionLabel", meta.description], ["metaCommandLabel", meta.command],
    ["metaPersonasLabel", meta.personas], ["outcomesLabel", slidersToString(meta.sliders)],
    ["metaDeliveryLabel", labelForDeliveryMode(meta.modeDelivery)],
    ["metaSchoolSystemLabel", labelForSchoolSystem(meta.schoolSystem)],
    ["metaLevelLabel", labelForSchoolLevel(meta.schoolLevel)], ["metaSizeLabel", meta.sizeClass],
    ["metaDesignersLabel", meta.designers], ["metaTrainersLabel", meta.trainers],
    ["metaLearningLabel", formatPedagogicalTime(meta.learningDays, meta.learningHours, meta.learningMinutes, dayUnit)],
    ["metaDesignedLabel", formatPedagogicalTime(designed.days, designed.hours, designed.minutes, dayUnit)],
    ["metaDayLabel", `${getDayHours()} h`], ["metaTeacherMaterialsLabel", meta.teacherMaterials]
  ]);
}

function moodleSessionGuide(session, titles) {
  const details = moodleFields([
    ["sessionObjectivesLabel", session.objectives], ["sessionIntentionsLabel", session.intentions],
    ["sessionNotesLabel", session.notes]
  ]);
  return details + session.activities.map((activity, index) => {
    const tools = (activity.tools || []).map(id => {
      const tool = SELECTABLE_TOOLS_DATA.find(candidate => candidate.id === id);
      return tool ? formatCompetencyLabel(tool, currentLang()) : id;
    });
    return `<h3>${escapeHtml(titles[index])}</h3>` + moodleFields([
      ["groupTitleType", labelForType(activity.type)], ["gridColDuration", `${activity.duration || 0} min`],
      ["groupTitleGroup", labelForGroupMode(activity.groupMode)],
      ["groupTitleTeaching", labelForTeachingMode(activity.teachingMode)],
      ["groupTitlePacing", labelForSyncMode(activity.syncMode)],
      ["groupTitleMode", labelForLocationMode(activity.locationMode)],
      ["groupTitleEvaluation", labelForEvaluationMode(activity.evaluationMode)],
      ["gridColAias", aiasSummary(activity.aias)], ["toolsAriaLabel", tools.join(", ")],
      ["activityDescriptionLabel", activity.description], ["activityNotesLabel", activity.notes]
    ]);
  }).join("");
}

// Contenu commun aux deux exports Moodle : les fiches enseignant ne sont préparées que pour l’export complet.
function moodleExportPlan(scope, sessionIds) {
  const entries = getExportSessionEntries(sessionIds);
  if (!entries.length) throw new Error(t("exportMoodleEmpty"));
  const full = normalizeExportScope(scope) === "full";
  return {
    full,
    courseTitle: getState().meta.name || t("exportMoodleCourse"),
    courseGuide: full ? moodleCourseGuide(sessionIds) : "",
    sections: entries.map(({ session, sessionIndex }) => {
      const number = sessionIndex + 1;
      const title = session.title || defaultSessionTitle(number);
      const titles = session.activities.map((activity, index) =>
        `${number}.${index + 1} ${String(activity.title || "").trim() || t("activityLabel")}`
      );
      return {
        number, title, name: `${number}. ${title}`,
        guide: full ? moodleSessionGuide(session, titles) : "",
        activities: session.activities.map((activity, index) => ({
          title: titles[index], body: renderMarkdown(activity.instructions || "")
        }))
      };
    })
  };
}

function moodleGuideTitle(title) {
  return `${t("exportMoodleGuide")} — ${title}`;
}

function buildCommonCartridgeExportDocument(scope = "full", sessionIds = null) {
  const plan = moodleExportPlan(scope, sessionIds);
  const language = currentLang();
  const resources = [];
  const files = [];

  function page(id, title, body, role) {
    const path = `web_resources/${id}.html`;
    files.push({ name: path, content: `<!doctype html>
<html lang="${language}"><head><meta charset="utf-8"><title>${escapeHtml(title)}</title></head>
<body>${body || `<p>${escapeHtml(title)}</p>`}</body></html>` });
    resources.push(`<resource identifier="res_${id}" type="webcontent" href="${path}">
      <metadata><lomr:lom><lomr:educational><lomr:intendedEndUserRole>
        <lomr:source>IMSGLC_CC_Rolesv1p1</lomr:source><lomr:value>${role}</lomr:value>
      </lomr:intendedEndUserRole></lomr:educational></lomr:lom></metadata>
      <file href="${path}"/>
    </resource>`);
    return `<item identifier="item_${id}" identifierref="res_${id}"><title>${escapeXml(title)}</title></item>`;
  }

  const sections = plan.sections.map((section, position) => {
    const { number } = section;
    const pages = [];
    if (plan.full) {
      if (position === 0) {
        pages.push(page("course", moodleGuideTitle(plan.courseTitle), plan.courseGuide, "Instructor"));
      }
      if (section.guide) pages.push(page(`guide_${number}`, moodleGuideTitle(section.title), section.guide, "Instructor"));
    }
    section.activities.forEach((activity, index) => {
      pages.push(page(`activity_${number}_${index + 1}`, activity.title, activity.body, "Learner"));
    });
    if (!section.activities.length) pages.push(page(`moment_${number}`, section.title, "", "Learner"));
    return `<item identifier="section_${number}"><title>${escapeXml(section.name)}</title>${pages.join("\n")}</item>`;
  });

  const manifest = `<?xml version="1.0" encoding="UTF-8"?>
<manifest xmlns="http://www.imsglobal.org/xsd/imsccv1p1/imscp_v1p1" identifier="scenarisation"
  xmlns:lomm="http://ltsc.ieee.org/xsd/imsccv1p1/LOM/manifest"
  xmlns:lomr="http://ltsc.ieee.org/xsd/imsccv1p1/LOM/resource">
  <metadata>
    <schema>IMS Common Cartridge</schema><schemaversion>1.1.0</schemaversion>
    <lomm:lom><lomm:general><lomm:title><lomm:string language="${language}">${escapeXml(plan.courseTitle)}</lomm:string></lomm:title></lomm:general></lomm:lom>
  </metadata>
  <organizations><organization identifier="org" structure="rooted-hierarchy">
    <item identifier="root">${sections.join("\n")}</item>
  </organization></organizations>
  <resources>${resources.join("\n")}</resources>
</manifest>`;
  return createZipArchive([
    { name: "imsmanifest.xml", content: manifest.replace(XML_INVALID_CHARACTERS, "") },
    ...files
  ]);
}

const XML_INVALID_CHARACTERS = /[\x00-\x08\x0b\x0c\x0e-\x1f\ufffe\uffff]/g;

// Sauvegarde Moodle sans donn\u00e9es d\u2019utilisateurs, calqu\u00e9e sur celles que produit Moodle.
// Annoncer la 4.1 LTS \u00e9vite l\u2019avertissement \u00ab sauvegarde plus r\u00e9cente que le site \u00bb \u00e0 partir de cette version.
const MOODLE_BACKUP_VERSION = "2022112800";
const MOODLE_BACKUP_RELEASE = "4.1";
const MOODLE_NULL = "$@NULL@$";
const MOODLE_EMPTY_ROLES = "<roles>\n  <role_overrides>\n  </role_overrides>\n  <role_assignments>\n  </role_assignments>\n</roles>";
const MOODLE_EMPTY_FILTERS = "<filters>\n  <filter_actives>\n  </filter_actives>\n  <filter_configs>\n  </filter_configs>\n</filters>";
const MOODLE_EMPTY_GRADE_HISTORY = "<grade_history>\n  <grade_grades>\n  </grade_grades>\n</grade_history>";

// Moodle limite les noms de section et de page \u00e0 255 caract\u00e8res dans ses versions 4.x.
function clipText(value, length) {
  return Array.from(String(value ?? "")).slice(0, length).join("");
}

function moodleXmlFields(fields, indent) {
  return Object.entries(fields).map(([name, value]) =>
    `${indent}<${name}>${value === null ? MOODLE_NULL : escapeXml(value)}</${name}>`
  ).join("\n");
}

function buildMoodleBackupExportDocument(scope = "full", sessionIds = null, now = Date.now()) {
  const plan = moodleExportPlan(scope, sessionIds);
  const time = Math.floor(now / 1000);
  const startDate = Math.floor(now / 86400000) * 86400;
  const fullName = clipText(plan.courseTitle, 254);
  const shortName = clipText(plan.courseTitle, 100);
  const filename = "scenarisation.mbz";
  const sections = [];
  const activities = [];
  const files = [];
  const xml = (name, body) => files.push({
    name, content: `<?xml version="1.0" encoding="UTF-8"?>\n${body.replace(XML_INVALID_CHARACTERS, "")}\n`
  });

  function addSection(name) {
    const section = { id: sections.length + 1, number: sections.length, name, modules: [] };
    sections.push(section);
    return section;
  }

  // Les fiches enseignant sont masqu\u00e9es aux \u00e9l\u00e8ves ; les consignes restent visibles.
  function addPage(section, name, content, visible) {
    const id = activities.length + 1;
    activities.push({ id, section, name: clipText(name, 255), content, visible: visible ? 1 : 0 });
    section.modules.push(id);
  }

  const general = addSection(null);
  if (plan.courseGuide) addPage(general, moodleGuideTitle(plan.courseTitle), plan.courseGuide, false);
  plan.sections.forEach((moment) => {
    const section = addSection(clipText(moment.name, 255));
    if (moment.guide) addPage(section, moodleGuideTitle(moment.title), moment.guide, false);
    moment.activities.forEach(activity => addPage(section, activity.title, activity.body, true));
  });

  const setting = (level, owner, name, value) => `      <setting>
        <level>${level}</level>${owner ? `\n        <${level}>${owner}</${level}>` : ""}
        <name>${escapeXml(name)}</name>
        <value>${escapeXml(value)}</value>
      </setting>`;
  const rootSettings = {
    filename, imscc11: 0, users: 0, anonymize: 0, role_assignments: 0, activities: 1, blocks: 1, files: 1,
    filters: 1, comments: 0, badges: 1, calendarevents: 1, userscompletion: 0, logs: 0, grade_histories: 0,
    groups: 1, competencies: 1, customfield: 1, contentbankcontent: 1, xapistate: 0, legacyfiles: 1
  };
  const settings = [
    ...Object.entries(rootSettings).map(([name, value]) => setting("root", "", name, value)),
    ...sections.flatMap((section) => {
      const key = `section_${section.id}`;
      return [
        setting("section", key, `${key}_included`, 1),
        setting("section", key, `${key}_userinfo`, 0),
        ...section.modules.flatMap((id) => [
          setting("activity", `page_${id}`, `page_${id}_included`, 1),
          setting("activity", `page_${id}`, `page_${id}_userinfo`, 0)
        ])
      ];
    })
  ];

  xml("moodle_backup.xml", `<moodle_backup>
  <information>
${moodleXmlFields({
    name: filename, moodle_version: MOODLE_BACKUP_VERSION, moodle_release: `${MOODLE_BACKUP_RELEASE} (Build: 20221128)`,
    backup_version: MOODLE_BACKUP_VERSION, backup_release: MOODLE_BACKUP_RELEASE, backup_date: time,
    mnet_remoteusers: 0, include_files: 1, include_file_references_to_external_content: 0,
    original_wwwroot: "https://scenarisation.eu", original_site_identifier_hash: "4e3d573d2260a524f7d719d536642a7f",
    original_course_id: 2, original_course_format: "topics", original_course_fullname: fullName,
    original_course_shortname: shortName, original_course_startdate: startDate, original_course_enddate: 0,
    original_course_contextid: 2, original_system_contextid: 1
  }, "    ")}
    <details>
      <detail backup_id="36773a247937616de883246d7d6ffc46">
        <type>course</type>
        <format>moodle2</format>
        <interactive>1</interactive>
        <mode>10</mode>
        <execution>1</execution>
        <executiontime>0</executiontime>
      </detail>
    </details>
    <contents>
      <activities>
${activities.map(activity => `        <activity>
${moodleXmlFields({
    moduleid: activity.id, sectionid: activity.section.id, modulename: "page", title: activity.name,
    directory: `activities/page_${activity.id}`, insubsection: ""
  }, "          ")}
        </activity>`).join("\n")}
      </activities>
      <sections>
${sections.map(section => `        <section>
${moodleXmlFields({
    sectionid: section.id, title: section.name ?? String(section.number),
    directory: `sections/section_${section.id}`, parentcmid: "", modname: ""
  }, "          ")}
        </section>`).join("\n")}
      </sections>
      <course>
        <courseid>2</courseid>
        <title>${escapeXml(shortName)}</title>
        <directory>course</directory>
      </course>
    </contents>
    <settings>
${settings.join("\n")}
    </settings>
  </information>
</moodle_backup>`);

  xml("course/course.xml", `<course id="2" contextid="2">
${moodleXmlFields({
    shortname: shortName, fullname: fullName, idnumber: "", summary: "", summaryformat: 1, format: "topics",
    showgrades: 1, newsitems: 0, startdate: startDate, enddate: 0, marker: 0, maxbytes: 0, legacyfiles: 0,
    showreports: 0, visible: 1, groupmode: 0, groupmodeforce: 0, defaultgroupingid: 0, lang: "", theme: "",
    timecreated: time, timemodified: time, requested: 0, showactivitydates: 0, showcompletionconditions: 1,
    pdfexportfont: null, enablecompletion: 1, completionnotify: 0, enableaitools: null
  }, "  ")}
  <category id="1">
    <name>Sc\u00e9narisation</name>
    <description>${MOODLE_NULL}</description>
  </category>
  <tags>
  </tags>
  <customfields>
  </customfields>
  <courseformatoptions>
${[["hiddensections", 1], ["coursedisplay", 0]].map(([name, value]) => `    <courseformatoption>
${moodleXmlFields({ format: "topics", sectionid: 0, name, value }, "      ")}
    </courseformatoption>`).join("\n")}
  </courseformatoptions>
</course>`);
  xml("course/inforef.xml", "<inforef>\n</inforef>");
  xml("course/roles.xml", MOODLE_EMPTY_ROLES);
  xml("course/enrolments.xml", "<enrolments>\n  <enrols>\n  </enrols>\n</enrolments>");
  xml("course/filters.xml", MOODLE_EMPTY_FILTERS);
  xml("course/calendar.xml", "<events>\n</events>");
  xml("course/competencies.xml", "<course_competencies>\n  <competencies>\n  </competencies>\n  <user_competencies>\n  </user_competencies>\n</course_competencies>");
  xml("course/completiondefaults.xml", "<course_completion_defaults>\n</course_completion_defaults>");
  xml("course/contentbank.xml", "<contents>\n</contents>");

  sections.forEach((section) => {
    const directory = `sections/section_${section.id}`;
    xml(`${directory}/section.xml`, `<section id="${section.id}">
${moodleXmlFields({
      number: section.number, name: section.name, summary: "", summaryformat: 1,
      sequence: section.modules.join(","), visible: 1, availabilityjson: null, component: null, itemid: null,
      timemodified: time
    }, "  ")}
</section>`);
    xml(`${directory}/inforef.xml`, "<inforef>\n</inforef>");
  });

  activities.forEach((activity) => {
    const directory = `activities/page_${activity.id}`;
    xml(`${directory}/module.xml`, `<module id="${activity.id}" version="${MOODLE_BACKUP_VERSION}">
${moodleXmlFields({
      modulename: "page", sectionid: activity.section.id, sectionnumber: activity.section.number, idnumber: "",
      added: time, score: 0, indent: 0, visible: activity.visible, visibleoncoursepage: 1,
      visibleold: activity.visible, groupmode: 0, groupingid: 0, completion: 0, completiongradeitemnumber: null,
      completionpassgrade: 0, completionview: 0, completionexpected: 0, availability: null, showdescription: 0,
      downloadcontent: 1, lang: ""
    }, "  ")}
  <tags>
  </tags>
</module>`);
    xml(`${directory}/page.xml`, `<activity id="${activity.id}" moduleid="${activity.id}" modulename="page" contextid="${100 + activity.id}">
  <page id="${activity.id}">
${moodleXmlFields({
      name: activity.name, intro: "", introformat: 1, content: activity.content, contentformat: 1,
      legacyfiles: 0, legacyfileslast: null, display: 5,
      displayoptions: 'a:2:{s:10:"printintro";s:1:"0";s:17:"printlastmodified";s:1:"1";}',
      revision: 1, timemodified: time
    }, "    ")}
  </page>
</activity>`);
    xml(`${directory}/inforef.xml`, "<inforef>\n</inforef>");
    xml(`${directory}/roles.xml`, MOODLE_EMPTY_ROLES);
    xml(`${directory}/grades.xml`, "<activity_gradebook>\n  <grade_items>\n  </grade_items>\n  <grade_letters>\n  </grade_letters>\n</activity_gradebook>");
    xml(`${directory}/grade_history.xml`, MOODLE_EMPTY_GRADE_HISTORY);
    xml(`${directory}/filters.xml`, MOODLE_EMPTY_FILTERS);
    xml(`${directory}/calendar.xml`, "<events>\n</events>");
    xml(`${directory}/competencies.xml`, "<course_module_competencies>\n  <competencies>\n  </competencies>\n</course_module_competencies>");
  });

  // Sans gradebook.xml, Moodle cr\u00e9e lui-m\u00eame le carnet de notes du cours restaur\u00e9.
  xml("files.xml", "<files>\n</files>");
  xml("groups.xml", "<groups>\n  <groupings>\n  </groupings>\n</groups>");
  xml("roles.xml", "<roles_definition>\n</roles_definition>");
  xml("scales.xml", "<scales_definition>\n</scales_definition>");
  xml("outcomes.xml", "<outcomes_definition>\n</outcomes_definition>");
  xml("questions.xml", "<question_categories>\n</question_categories>");
  xml("completion.xml", "<course_completion>\n</course_completion>");
  xml("badges.xml", "<badges>\n</badges>");
  xml("grade_history.xml", MOODLE_EMPTY_GRADE_HISTORY);
  return createZipArchive(files);
}

let wordListNumberingInstances = [];
let wordNextListNumberId = 1;

function resetWordNumbering() {
  wordListNumberingInstances = [];
  wordNextListNumberId = 1;
}

function registerWordList(ordered = false) {
  const numId = wordNextListNumberId;
  wordNextListNumberId += 1;
  wordListNumberingInstances.push({ numId, abstractNumId: ordered ? 1 : 0 });
  return numId;
}

function wordRun(value, options = {}) {
  const properties = [];
  if (options.bold) properties.push("<w:b/>");
  if (options.italic) properties.push("<w:i/>");
  if (options.hyperlink) {
    properties.push('<w:color w:val="0563C1"/>');
    properties.push('<w:u w:val="single"/>');
  }
  const runProperties = properties.length ? `<w:rPr>${properties.join("")}</w:rPr>` : "";
  return `<w:r>${runProperties}<w:t xml:space="preserve">${escapeXml(value)}</w:t></w:r>`;
}

function wordPlainTextRuns(value, options = {}) {
  return String(value ?? "")
    .split("\n")
    .map((line, index) => `${index ? "<w:r><w:br/></w:r>" : ""}${line ? wordRun(line, options) : ""}`)
    .join("");
}

function wordHyperlink(label, url, options = {}) {
  const safeUrl = String(url || "").replaceAll('"', "%22");
  const instruction = escapeXml(`HYPERLINK "${safeUrl}"`);
  return `<w:fldSimple w:instr="${instruction}">${wordPlainTextRuns(label, { ...options, hyperlink: true })}</w:fldSimple>`;
}

function wordInlineRuns(value, options = {}, depth = 0) {
  const source = String(value ?? "");
  if (!source || depth > 4) return wordPlainTextRuns(source, options);

  const tokenPattern = /\$\$([\s\S]+?)\$\$|\$([^$\n]+?)\$|\[([^\]\n]+)\]\(((?:https?:\/\/|mailto:)[^\s)<]+)\)|\*\*([^*\n]+)\*\*|\*([^*\n]+)\*/gi;
  const runs = [];
  let cursor = 0;
  let match;

  while ((match = tokenPattern.exec(source))) {
    if (match.index > cursor) runs.push(wordPlainTextRuns(source.slice(cursor, match.index), options));
    if (match[1] !== undefined || match[2] !== undefined) {
      runs.push(wordMath(match[1] ?? match[2]));
    } else if (match[3] !== undefined) {
      runs.push(wordHyperlink(match[3], match[4], options));
    } else if (match[5] !== undefined) {
      runs.push(wordInlineRuns(match[5], { ...options, bold: true }, depth + 1));
    } else {
      runs.push(wordInlineRuns(match[6], { ...options, italic: true }, depth + 1));
    }
    cursor = tokenPattern.lastIndex;
  }

  if (!runs.length) return wordPlainTextRuns(source, options);
  if (cursor < source.length) runs.push(wordPlainTextRuns(source.slice(cursor), options));
  return runs.join("");
}

function wordParagraph(text, style = "", options = {}) {
  const properties = [];
  if (style) properties.push(`<w:pStyle w:val="${style}"/>`);
  if (options.spacingBefore || options.spacingAfter) {
    properties.push(
      `<w:spacing${options.spacingBefore ? ` w:before="${options.spacingBefore}"` : ""}${options.spacingAfter ? ` w:after="${options.spacingAfter}"` : ""}/>`
    );
  }
  if (options.numId) {
    properties.push(`<w:numPr><w:ilvl w:val="${Math.max(0, Math.min(8, Number(options.numLevel) || 0))}"/><w:numId w:val="${options.numId}"/></w:numPr>`);
  }
  if (options.indentLeft || options.indentRight) {
    properties.push(`<w:ind${options.indentLeft ? ` w:left="${options.indentLeft}"` : ""}${options.indentRight ? ` w:right="${options.indentRight}"` : ""}/>`);
  }
  if (options.align) properties.push(`<w:jc w:val="${options.align}"/>`);
  if (options.keepNext) properties.push("<w:keepNext/>");
  if (options.shading) properties.push(`<w:shd w:fill="${options.shading}"/>`);
  const paragraphProperties = properties.length ? `<w:pPr>${properties.join("")}</w:pPr>` : "";
  return `<w:p>${paragraphProperties}${wordInlineRuns(text, { bold: Boolean(options.bold), italic: Boolean(options.italic) })}</w:p>`;
}

function wordMarkdownBlocks(value, options = {}) {
  const defaultStyle = options.style || "BodyText";
  const tableMode = Boolean(options.tableMode);
  const lines = String(value ?? "").replace(/\r\n?/g, "\n").split("\n");
  const paragraphs = [];
  let paragraphLines = [];
  let activeList = null;
  let displayMathLines = null;

  const closeList = () => {
    activeList = null;
  };
  const flushParagraph = () => {
    if (!paragraphLines.length) return;
    paragraphs.push(wordParagraph(paragraphLines.join("\n"), defaultStyle));
    paragraphLines = [];
  };

  lines.forEach((line) => {
    const trimmed = line.trim();
    if (displayMathLines) {
      if (trimmed === "$$") {
        paragraphs.push(wordMathParagraph(displayMathLines.join("\n")));
        displayMathLines = null;
      } else {
        displayMathLines.push(line);
      }
      return;
    }
    if (trimmed === "$$") {
      flushParagraph();
      closeList();
      displayMathLines = [];
      return;
    }
    const singleLineMath = trimmed.match(/^\$\$([\s\S]+)\$\$$/);
    if (singleLineMath) {
      flushParagraph();
      closeList();
      paragraphs.push(wordMathParagraph(singleLineMath[1]));
      return;
    }
    if (!trimmed) {
      flushParagraph();
      closeList();
      return;
    }

    const heading = trimmed.match(/^(#{1,6})\s+(.+)$/);
    if (heading) {
      flushParagraph();
      closeList();
      const headingStyle = tableMode
        ? "TableHeading"
        : heading[1].length === 1
          ? "Heading1"
          : heading[1].length === 2
            ? "Heading2"
            : "Heading3";
      paragraphs.push(wordParagraph(heading[2], headingStyle));
      return;
    }

    const unordered = line.match(/^(\s*)[-*+]\s+(.+)$/);
    const ordered = line.match(/^(\s*)\d+[.)]\s+(.+)$/);
    if (unordered || ordered) {
      flushParagraph();
      const isOrdered = Boolean(ordered);
      if (!activeList || activeList.ordered !== isOrdered) {
        activeList = { ordered: isOrdered, numId: registerWordList(isOrdered) };
      }
      const match = ordered || unordered;
      const indentation = match[1].replaceAll("\t", "  ").length;
      paragraphs.push(wordParagraph(match[2], tableMode ? "TableText" : "ListParagraph", {
        numId: activeList.numId,
        numLevel: Math.floor(indentation / 2)
      }));
      return;
    }

    const quote = trimmed.match(/^>\s?(.*)$/);
    if (quote) {
      flushParagraph();
      closeList();
      paragraphs.push(wordParagraph(quote[1], tableMode ? "TableQuote" : "Quote"));
      return;
    }

    closeList();
    paragraphLines.push(line);
  });

  flushParagraph();
  if (displayMathLines) {
    paragraphs.push(wordParagraph(`$$\n${displayMathLines.join("\n")}`, defaultStyle));
  }
  return paragraphs.length ? paragraphs.join("") : wordParagraph("", defaultStyle);
}

function wordSpacer(size = 160) {
  return `<w:p><w:pPr><w:spacing w:after="${size}"/></w:pPr></w:p>`;
}

function wordTableCell(content, options = {}) {
  const width = options.width || 4500;
  const shading = options.shading ? `<w:shd w:fill="${options.shading}"/>` : "";
  const text = Array.isArray(content) ? content.join("\n") : content;
  const cellContent = options.markdown
    ? wordMarkdownBlocks(text, { style: options.style || "TableText", tableMode: true })
    : wordParagraph(text, options.style || "TableText", { bold: Boolean(options.bold) });
  return `<w:tc><w:tcPr><w:tcW w:w="${width}" w:type="dxa"/>${shading}</w:tcPr>${cellContent}</w:tc>`;
}

function wordTable(rows, widths = []) {
  const tableRows = rows
    .map((row) => {
      const cells = row
        .map((cell, cellIndex) =>
          wordTableCell(cell.text ?? cell, {
            width: widths[cellIndex] || 4500,
            shading: cell.shading,
            bold: cell.bold,
            style: cell.style,
            markdown: cell.markdown
          })
        )
        .join("");
      return `<w:tr>${cells}</w:tr>`;
    })
    .join("");
  return `<w:tbl>
    <w:tblPr>
      <w:tblW w:w="0" w:type="auto"/>
      <w:tblBorders>
        <w:top w:val="single" w:sz="6" w:space="0" w:color="D8DEE9"/>
        <w:left w:val="single" w:sz="6" w:space="0" w:color="D8DEE9"/>
        <w:bottom w:val="single" w:sz="6" w:space="0" w:color="D8DEE9"/>
        <w:right w:val="single" w:sz="6" w:space="0" w:color="D8DEE9"/>
        <w:insideH w:val="single" w:sz="6" w:space="0" w:color="D8DEE9"/>
        <w:insideV w:val="single" w:sz="6" w:space="0" w:color="D8DEE9"/>
      </w:tblBorders>
      <w:tblCellMar>
        <w:top w:w="90" w:type="dxa"/>
        <w:left w:w="120" w:type="dxa"/>
        <w:bottom w:w="90" w:type="dxa"/>
        <w:right w:w="120" w:type="dxa"/>
      </w:tblCellMar>
    </w:tblPr>
    ${tableRows}
  </w:tbl>`;
}

function wordFieldTable(rows) {
  return wordTable(
    rows.map(([label, value]) => [
      { text: label, bold: true, shading: "EEF2F7" },
      { text: value || "-", markdown: true }
    ]),
    [3000, 6300]
  );
}

function buildStudentWordBody(sessionIds = null) {
  const body = [];
  const studentExport = buildStudentInstructionsData(sessionIds);
  body.push(wordParagraph(studentExport.title, "Title"));
  body.push(wordParagraph("Consignes pour les élèves", "Heading1"));
  studentExport.sessions.forEach((session) => {
    body.push(wordParagraph(`${session.number}. ${session.title}`, "Heading2"));
    session.activities.forEach((activity) => {
      body.push(wordParagraph(activity.title ? `Activité ${activity.number} — ${activity.title}` : `Activité ${activity.number}`, "Heading3"));
      body.push(wordMarkdownBlocks(activity.instructions || "-", { style: "BodyText" }));
      body.push(wordSpacer(90));
    });
  });
  return body;
}

function buildFullWordBody(sessionIds = null) {
  const designed = splitMinutesToPedagogicalTime(totalExportDesignedMinutes(sessionIds), getDayHours());
  const body = [];
  body.push(wordParagraph(getState().meta.name || "Scénario pédagogique", "Title"));
  body.push(wordParagraph("Paramètres", "Heading1"));
  body.push(wordFieldTable([
    ["Mode", labelForDeliveryMode(getState().meta.modeDelivery)],
    ["Système scolaire", labelForSchoolSystem(getState().meta.schoolSystem)],
    ["Niveau", labelForSchoolLevel(getState().meta.schoolLevel)],
    ["Taille du groupe", getState().meta.sizeClass || "-"],
    ["Concepteur(s)", getState().meta.designers || "-"],
    ["Enseignant(s)", getState().meta.trainers || "-"],
    [
      "Durée prévue",
      formatPedagogicalTime(
        getState().meta.learningDays,
        getState().meta.learningHours,
        getState().meta.learningMinutes
      )
    ],
    ["Durée conçue", formatPedagogicalTime(designed.days, designed.hours, designed.minutes)],
    ["1 jour", `${getDayHours()} heures`]
  ]));
  body.push(wordSpacer(120));
  if (getState().meta.description) {
    body.push(wordParagraph("Description", "Heading2"));
    body.push(wordMarkdownBlocks(getState().meta.description, { style: "BodyText" }));
    body.push(wordSpacer(80));
  }
  if (getState().meta.command) {
    body.push(wordParagraph("Commande institutionnelle", "Heading2"));
    body.push(wordMarkdownBlocks(getState().meta.command, { style: "BodyText" }));
    body.push(wordSpacer(80));
  }
  if (getState().meta.teacherMaterials) {
    body.push(wordParagraph("Matériel enseignant", "Heading2"));
    body.push(wordMarkdownBlocks(getState().meta.teacherMaterials, { style: "BodyText" }));
    body.push(wordSpacer(80));
  }
  if (getState().meta.personas) {
    body.push(wordParagraph("Objectifs", "Heading2"));
    body.push(wordMarkdownBlocks(getState().meta.personas, { style: "BodyText" }));
    body.push(wordSpacer(80));
  }
  if (Array.isArray(getState().meta.sliders) && getState().meta.sliders.length) {
    body.push(wordParagraph("Acquis d'apprentissage", "Heading2"));
    const outcomeListId = registerWordList(false);
    getState().meta.sliders.forEach((outcome) => {
      const label = outcome.verb || outcome.categoryLabel || "";
      body.push(wordParagraph(`${label}${label && outcome.text ? " : " : ""}${outcome.text || ""}`, "ListParagraph", { numId: outcomeListId }));
    });
    body.push(wordSpacer(100));
  }
  body.push(wordParagraph("Séances", "Heading1"));

  getExportSessionEntries(sessionIds).forEach(({ session, sessionIndex }) => {
    body.push(wordParagraph(`${sessionIndex + 1}. ${session.title || defaultSessionTitle(sessionIndex + 1)}`, "Heading2"));
    const sessionRows = [];
    if (session.objectives) sessionRows.push(["Objectifs", session.objectives]);
    if (session.intentions) sessionRows.push(["Choix pédagogiques", session.intentions]);
    if (session.notes) sessionRows.push(["Notes", session.notes]);
    if (sessionRows.length) {
      body.push(wordFieldTable(sessionRows));
      body.push(wordSpacer(80));
    }
    session.activities.forEach((activity, activityIndex) => {
      let toolLabels = "";
      if (activity.tools && activity.tools.length) {
        toolLabels = activity.tools
          .map((id) => SELECTABLE_TOOLS_DATA.find((tool) => tool.id === id))
          .filter(Boolean)
          .map((tool) => formatCompetencyLabel(tool, "fr"))
          .join(", ");
      }
      body.push(wordParagraph(`${sessionIndex + 1}.${activityIndex + 1} ${labelForType(activity.type)}`, "Heading3"));
      body.push(wordFieldTable([
        ...(activity.title ? [["Titre", activity.title]] : []),
        ...(outcomesLine(activity) ? [["Acquis visés", outcomesLine(activity)]] : []),
        ["Durée", `${activity.duration} min`],
        ["Groupe", labelForGroupMode(activity.groupMode)],
        ["Enseignement", labelForTeachingMode(activity.teachingMode)],
        ["Rythme", labelForSyncMode(activity.syncMode)],
        ["Modalité", labelForLocationMode(activity.locationMode)],
        ["Évaluation", labelForEvaluationMode(activity.evaluationMode)],
        ["AIAS", aiasSummary(activity.aias)],
        ["Description", activity.description || "-"],
        ["Consignes pour les élèves", activity.instructions || "-"],
        ["Compétences", toolLabels || "-"]
      ]));
      body.push(wordSpacer(activityIndex === session.activities.length - 1 ? 150 : 70));
    });
  });
  return body;
}

function buildWordExportDocument(scope = "full", sessionIds = null) {
  resetWordNumbering();
  const body = normalizeExportScope(scope) === "students"
    ? buildStudentWordBody(sessionIds)
    : buildFullWordBody(sessionIds);

  const documentXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math">
  <w:body>
    ${body.join("\n    ")}
    <w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr>
  </w:body>
</w:document>`;

  const stylesXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:docDefaults>
    <w:rPrDefault><w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial"/><w:sz w:val="21"/><w:color w:val="1F2937"/></w:rPr></w:rPrDefault>
    <w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="276" w:lineRule="auto"/></w:pPr></w:pPrDefault>
  </w:docDefaults>
  <w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>
  <w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/><w:next w:val="BodyText"/><w:qFormat/><w:pPr><w:spacing w:after="340"/></w:pPr><w:rPr><w:b/><w:color w:val="123B6D"/><w:sz w:val="36"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="BodyText"/><w:uiPriority w:val="9"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="420" w:after="180"/><w:outlineLvl w:val="0"/></w:pPr><w:rPr><w:b/><w:color w:val="145BB4"/><w:sz w:val="30"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:next w:val="BodyText"/><w:uiPriority w:val="9"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="300" w:after="140"/><w:outlineLvl w:val="1"/></w:pPr><w:rPr><w:b/><w:color w:val="1F4D7A"/><w:sz w:val="25"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="Heading3"><w:name w:val="heading 3"/><w:basedOn w:val="Normal"/><w:next w:val="BodyText"/><w:uiPriority w:val="9"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="220" w:after="100"/><w:outlineLvl w:val="2"/></w:pPr><w:rPr><w:b/><w:color w:val="243B53"/><w:sz w:val="22"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="BodyText"><w:name w:val="Body Text"/><w:basedOn w:val="Normal"/><w:pPr><w:spacing w:after="140"/></w:pPr><w:rPr><w:sz w:val="21"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="TableText"><w:name w:val="Table Text"/><w:basedOn w:val="Normal"/><w:pPr><w:spacing w:after="0"/></w:pPr><w:rPr><w:sz w:val="19"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="TableHeading"><w:name w:val="Table Heading"/><w:basedOn w:val="TableText"/><w:next w:val="TableText"/><w:pPr><w:keepNext/><w:spacing w:before="100" w:after="50"/></w:pPr><w:rPr><w:b/><w:color w:val="1F4D7A"/><w:sz w:val="20"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="Quote"><w:name w:val="Quote"/><w:basedOn w:val="BodyText"/><w:pPr><w:spacing w:after="120"/><w:ind w:left="540" w:right="240"/><w:shd w:fill="F3F6FA"/></w:pPr><w:rPr><w:i/><w:color w:val="475569"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="TableQuote"><w:name w:val="Table Quote"/><w:basedOn w:val="TableText"/><w:pPr><w:spacing w:after="40"/><w:ind w:left="300" w:right="120"/><w:shd w:fill="F3F6FA"/></w:pPr><w:rPr><w:i/><w:color w:val="475569"/></w:rPr></w:style>
  <w:style w:type="paragraph" w:styleId="ListParagraph"><w:name w:val="List Paragraph"/><w:basedOn w:val="Normal"/><w:pPr><w:spacing w:after="90"/><w:ind w:left="720"/></w:pPr><w:rPr><w:sz w:val="21"/></w:rPr></w:style>
</w:styles>`;

  const numberingLevelXml = (level, ordered) => {
    const left = 720 + (level * 360);
    const bullets = ["•", "◦", "▪"];
    const levelText = ordered
      ? `${Array.from({ length: level + 1 }, (_, index) => `%${index + 1}`).join(".")}.`
      : bullets[level % bullets.length];
    return `<w:lvl w:ilvl="${level}">
      <w:start w:val="1"/>
      <w:numFmt w:val="${ordered ? "decimal" : "bullet"}"/>
      <w:lvlText w:val="${levelText}"/>
      <w:lvlJc w:val="left"/>
      <w:pPr><w:tabs><w:tab w:val="num" w:pos="${left}"/></w:tabs><w:ind w:left="${left}" w:hanging="360"/></w:pPr>
      ${ordered ? "" : '<w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial"/></w:rPr>'}
    </w:lvl>`;
  };
  const numberingXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:abstractNum w:abstractNumId="0"><w:multiLevelType w:val="hybridMultilevel"/>${Array.from({ length: 9 }, (_, level) => numberingLevelXml(level, false)).join("")}</w:abstractNum>
  <w:abstractNum w:abstractNumId="1"><w:multiLevelType w:val="multilevel"/>${Array.from({ length: 9 }, (_, level) => numberingLevelXml(level, true)).join("")}</w:abstractNum>
  ${wordListNumberingInstances.map(({ numId, abstractNumId }) => {
    const restartOverrides = abstractNumId === 1
      ? Array.from({ length: 9 }, (_, level) => `<w:lvlOverride w:ilvl="${level}"><w:startOverride w:val="1"/></w:lvlOverride>`).join("")
      : "";
    return `<w:num w:numId="${numId}"><w:abstractNumId w:val="${abstractNumId}"/>${restartOverrides}</w:num>`;
  }).join("")}
</w:numbering>`;

  return createZipArchive([
    {
      name: "[Content_Types].xml",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
  <Override PartName="/word/numbering.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/>
</Types>`
    },
    {
      name: "_rels/.rels",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>`
    },
    {
      name: "word/_rels/document.xml.rels",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering" Target="numbering.xml"/>
</Relationships>`
    },
    { name: "word/document.xml", content: documentXml },
    { name: "word/styles.xml", content: stylesXml },
    { name: "word/numbering.xml", content: numberingXml }
  ]);
}

function buildStudentSpreadsheetRows(sessionIds = null) {
  const rows = [STUDENT_SPREADSHEET_COLUMNS.map((column) => column.label)];
  const studentExport = buildStudentInstructionsData(sessionIds);
  studentExport.sessions.forEach((session) => {
    if (!session.activities.length) {
      rows.push([studentExport.title, session.number, session.title, "", "", ""]);
      return;
    }
    session.activities.forEach((activity) => {
      rows.push([
        studentExport.title,
        session.number,
        session.title,
        activity.number,
        activity.title,
        activity.instructions
      ]);
    });
  });
  return rows;
}

function buildSpreadsheetRows(scope = "full", sessionIds = null) {
  if (normalizeExportScope(scope) === "students") return buildStudentSpreadsheetRows(sessionIds);
  const designed = splitMinutesToPedagogicalTime(totalExportDesignedMinutes(sessionIds), getDayHours());
  const metaLearningTime = formatPedagogicalTime(
    getState().meta.learningDays,
    getState().meta.learningHours,
    getState().meta.learningMinutes
  );
  const metaDesignedTime = formatPedagogicalTime(designed.days, designed.hours, designed.minutes);
  const rows = [];
  rows.push(SPREADSHEET_COLUMNS.map((column) => column.label));

  getExportSessionEntries(sessionIds).forEach(({ session, sessionIndex }) => {
    if (!session.activities.length) {
      rows.push(
        [
          sessionIndex + 1,
          session.title || "",
          session.objectives || "",
          session.intentions || "",
          session.notes || "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          "",
          getState().meta.name || "",
          labelForDeliveryMode(getState().meta.modeDelivery),
          labelForSchoolSystem(getState().meta.schoolSystem),
          labelForSchoolLevel(getState().meta.schoolLevel),
          getState().meta.sizeClass || "",
          getState().meta.designers || "",
          getState().meta.trainers || "",
          metaLearningTime,
          metaDesignedTime,
          getDayHours(),
          getState().meta.description || "",
          getState().meta.command || "",
          getState().meta.teacherMaterials || "",
          getState().meta.personas || "",
          spreadsheetOutcomesCell(),
          ""
        ]
      );
      return;
    }

    session.activities.forEach((activity, activityIndex) => {
      rows.push(
        [
          sessionIndex + 1,
          session.title || "",
          session.objectives || "",
          session.intentions || "",
          session.notes || "",
          activityIndex + 1,
          activity.title || "",
          labelForType(activity.type),
          activity.duration,
          labelForGroupMode(activity.groupMode),
          labelForTeachingMode(activity.teachingMode),
          labelForSyncMode(activity.syncMode),
          labelForLocationMode(activity.locationMode),
          labelForEvaluationMode(activity.evaluationMode),
          aiasSummary(activity.aias),
          activity.description || "",
          activity.instructions || "",
          activity.notes || "",
          (activity.tools || [])
            .map((id) => {
              const tool = SELECTABLE_TOOLS_DATA.find((candidate) => candidate.id === id);
              return tool ? formatCompetencyShortCode(tool) : id;
            })
            .join(";"),
          getState().meta.name || "",
          labelForDeliveryMode(getState().meta.modeDelivery),
          labelForSchoolSystem(getState().meta.schoolSystem),
          labelForSchoolLevel(getState().meta.schoolLevel),
          getState().meta.sizeClass || "",
          getState().meta.designers || "",
          getState().meta.trainers || "",
          metaLearningTime,
          metaDesignedTime,
          getDayHours(),
          getState().meta.description || "",
          getState().meta.command || "",
          getState().meta.teacherMaterials || "",
          getState().meta.personas || "",
          spreadsheetOutcomesCell(),
          outcomeNumbers(activity)
        ]
      );
    });
  });

  return rows;
}

const SPREADSHEET_COLUMNS = [
  { key: "session_index", label: "N° de séance", width: 12 },
  { key: "session_title", label: "Titre de la séance", width: 20 },
  { key: "session_objectives", label: "Objectifs de la séance", width: 34 },
  { key: "session_intentions", label: "Choix pédagogiques de la séance", width: 34 },
  { key: "session_notes", label: "Notes de la séance", width: 24 },
  { key: "activity_index", label: "N° d'activité", width: 12 },
  { key: "activity_title", label: "Titre de l'activité", width: 26 },
  { key: "learning_type", label: "Type d'apprentissage", width: 18 },
  { key: "duration_minutes", label: "Durée (minutes)", width: 16 },
  { key: "group_size", label: "Organisation du groupe", width: 18 },
  { key: "teaching_mode", label: "Enseignement", width: 24 },
  { key: "pacing", label: "Rythme", width: 14 },
  { key: "delivery_mode", label: "Modalité", width: 22 },
  { key: "assessment", label: "Évaluation", width: 18 },
  { key: "aias", label: "AIAS", width: 28 },
  { key: "activity_description", label: "Description de l'activité", width: 34 },
  { key: "activity_instructions", label: "Consignes pour les élèves", width: 34 },
  { key: "activity_notes", label: "Notes de l'activité", width: 24 },
  { key: "activity_competencies", label: "Compétences", width: 22 },
  { key: "design_title", label: "Titre du scénario", width: 22 },
  { key: "design_mode", label: "Mode du scénario", width: 16 },
  { key: "design_school_system", label: "Système scolaire", width: 22 },
  { key: "design_level", label: "Niveau", width: 30 },
  { key: "design_group_size", label: "Taille du groupe", width: 16 },
  { key: "design_designers", label: "Concepteur(s)", width: 18 },
  { key: "design_trainers", label: "Enseignant(s)", width: 18 },
  { key: "design_learning_time", label: "Durée prévue", width: 22 },
  { key: "design_designed_time", label: "Durée conçue", width: 16 },
  { key: "design_day_hours", label: "Heures par jour", width: 14 },
  { key: "design_description", label: "Description du scénario", width: 30 },
  { key: "design_institutional_brief", label: "Commande institutionnelle", width: 30 },
  { key: "design_teacher_materials", label: "Matériel enseignant", width: 30 },
  { key: "design_personas", label: "Personas", width: 26 },
  { key: "design_sliders", label: "Objectifs / curseurs", width: 26 },
  { key: "activity_outcomes", label: "Acquis visés (rangs)", width: 18 }
];

const STUDENT_SPREADSHEET_COLUMNS = [
  { key: "design_title", label: "Titre du scénario", width: 28 },
  { key: "session_index", label: "N° de séance", width: 12 },
  { key: "session_title", label: "Titre de la séance", width: 24 },
  { key: "activity_index", label: "N° d’activité", width: 12 },
  { key: "activity_title", label: "Titre de l’activité", width: 28 },
  { key: "activity_instructions", label: "Consignes pour les élèves", width: 60 }
];

function buildExcelExportDocument(scope = "full", sessionIds = null) {
  const normalizedScope = normalizeExportScope(scope);
  const columns = normalizedScope === "students" ? STUDENT_SPREADSHEET_COLUMNS : SPREADSHEET_COLUMNS;
  const rows = buildSpreadsheetRows(normalizedScope, sessionIds);
  const columnsXml = columns
    .map((column, index) => {
      const columnIndex = index + 1;
      return `<col min="${columnIndex}" max="${columnIndex}" width="${column.width}" customWidth="1"/>`;
    })
    .join("");
  const sheetRows = rows
    .map((row, rowIndex) => {
      const cells = row
        .map((cell, cellIndex) => {
          const reference = `${excelColumnName(cellIndex + 1)}${rowIndex + 1}`;
          return `<c r="${reference}" t="inlineStr"><is><t xml:space="preserve">${escapeXml(cell)}</t></is></c>`;
        })
        .join("");
      return `<row r="${rowIndex + 1}">${cells}</row>`;
    })
    .join("");

  const sheetXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetViews><sheetView workbookViewId="0"/></sheetViews>
  <sheetFormatPr defaultRowHeight="15"/>
  <cols>${columnsXml}</cols>
  <sheetData>${sheetRows}</sheetData>
</worksheet>`;

  const workbookXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets>
    <sheet name="${normalizedScope === "students" ? "Consignes élèves" : "Scénario"}" sheetId="1" r:id="rId1"/>
  </sheets>
</workbook>`;

  return createZipArchive([
    {
      name: "[Content_Types].xml",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
  <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
</Types>`
    },
    {
      name: "_rels/.rels",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>`
    },
    {
      name: "xl/_rels/workbook.xml.rels",
      content: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
</Relationships>`
    },
    { name: "xl/workbook.xml", content: workbookXml },
    { name: "xl/worksheets/sheet1.xml", content: sheetXml }
  ]);
}

function excelColumnName(index) {
  let column = "";
  let value = Math.max(1, Number(index) || 1);
  while (value > 0) {
    value -= 1;
    column = String.fromCharCode(65 + (value % 26)) + column;
    value = Math.floor(value / 26);
  }
  return column;
}

return {
  normalizeExportScope, exportSessionKey, getExportSessionEntries,
  buildStudentInstructionsData, buildMarkdownExport, buildHtmlExportDocument, buildMoodleBackupExportDocument,
  buildCommonCartridgeExportDocument, buildWordExportDocument, SPREADSHEET_COLUMNS, buildSpreadsheetRows,
  buildExcelExportDocument, createZipArchive
};
};
})();
