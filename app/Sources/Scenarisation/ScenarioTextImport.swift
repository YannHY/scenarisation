import Foundation

/// Reads the site's teacher/student Markdown and the native app's Markdown.
/// HTML and Word readers translate structural elements into these same records.
enum ScenarioTextReader {
    private enum Target {
        case meta(String), moment(String), activity(String), outcomes, none
    }

    static func markdown(_ source: String) throws -> Scenario {
        let lines = source.components(separatedBy: "\n")
        guard let title = lines.first(where: { $0.hasPrefix("# ") }) else {
            throw ScenarioError.invalid(L10n.tr("Le fichier ne contient pas de titre de scénario reconnu."))
        }
        var result = Scenario.blank()
        result.meta["name"] = .string(ImportValues.clean(String(title.dropFirst(2))))
        var moment: Moment?; var activity: Activity?
        var target = Target.none; var buffer: [String] = []
        var hasStructure = false
        let students = lines.contains { ["## consignes pour les eleves", "## instructions for students", "## instructions for learners", "## student instructions"].contains(ImportValues.token($0)) }
        let metaSections = [
            "description": "description",
            "commande institutionnelle": "command", "institutional brief": "command", "institutional mandate": "command",
            "materiel enseignant": "teacherMaterials", "teacher materials": "teacherMaterials",
            "objectifs": "personas", "objectives": "personas"
        ]

        func flush() {
            let value = ImportValues.clean(buffer.joined(separator: "\n"))
            switch target {
            case .meta(let key): result.meta[key] = .string(value)
            case .moment(let key): moment?[key] = value
            case .activity(let key): activity?[key] = value
            case .outcomes: result.meta["sliders"] = ImportValues.outcomes(value)
            case .none: break
            }
            buffer = []; target = .none
        }
        func finishActivity() {
            flush()
            if let activity { moment?.activities.append(activity) }
            activity = nil
        }
        func finishMoment() {
            finishActivity()
            if let moment { result.moments.append(moment) }
            moment = nil
        }
        func begin(_ next: Target, _ value: String = "") {
            flush(); target = next
            if !value.isEmpty { buffer = [value] }
        }
        func metaField(_ label: String, value: String) {
            switch label {
            case "mode", "mode du scenario", "scenario mode": result.meta["modeDelivery"] = .string(ImportValues.choice(value, key: "locationMode"))
            case "systeme scolaire", "school system": result.meta["schoolSystem"] = .string(ImportValues.school(value))
            case "niveau", "level": result.meta["schoolLevel"] = .string(ImportValues.school(value, system: result.meta["schoolSystem"]?.string ?? ""))
            case "taille du groupe", "group size": result.meta["sizeClass"] = .string(value)
            case "concepteur(s)", "designer(s)": result.meta["designers"] = .string(value)
            case "enseignant(s)", "teacher(s)": result.meta["trainers"] = .string(value)
            case "duree prevue", "learning time", "planned time": ImportValues.learningTime(value, into: &result)
            case "1 jour", "heures par jour", "1 day", "hours per day":
                if let match = ImportValues.captures("([0-9]+(?:[.,][0-9]+)?)", value), let hours = Double(match[0].replacingOccurrences(of: ",", with: ".")), hours > 0, hours <= 24 {
                    result.meta["dayHours"] = .number(hours)
                }
            default: break
            }
        }
        let activityFields = ["titre", "title", "duree", "duration", "groupe", "group", "enseignement", "teaching", "rythme", "pacing",
                              "modalite", "mode of delivery", "delivery mode", "evaluation", "assessment", "aias", "description",
                              "consignes", "consignes pour les eleves", "instructions", "instructions for students", "instructions for learners", "student instructions",
                              "notes", "competences", "competencies", "acquis vises", "targeted outcomes"]
        // Libellés des acquis visés, gardés le temps de lire tout le document : les acquis peuvent venir après.
        let pendingOutcomes = "_outcomeLabels"
        var fence: String?
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                let marker = String(trimmed.prefix(3))
                if fence == marker { fence = nil } else if fence == nil { fence = marker }
                buffer.append(line); continue
            }
            if fence != nil { buffer.append(line); continue }
            if line == title { continue }
            if let heading = ImportValues.captures("^##\\s+(.+)$", line) {
                let normalized = ImportValues.token(heading[0])
                if ["parametres", "settings", "seances", "sessions", "consignes pour les eleves", "instructions for students", "instructions for learners", "student instructions"].contains(normalized) {
                    finishMoment(); hasStructure = true; continue
                }
                if moment == nil, let key = metaSections[normalized] { begin(.meta(key)); continue }
                if moment == nil, ["acquis d'apprentissage", "learning outcomes"].contains(normalized) { begin(.outcomes); continue }
                finishMoment(); hasStructure = true
                let name = heading[0].replacingOccurrences(of: "^\\d+\\.\\s*", with: "", options: .regularExpression)
                moment = Moment.blank(title: ImportValues.clean(name))
                continue
            }
            if let heading = ImportValues.captures("^###\\s+(.+)$", line) {
                let normalized = ImportValues.token(heading[0])
                if moment == nil {
                    if let key = metaSections[normalized] { begin(.meta(key)); continue }
                    if ["acquis d'apprentissage", "learning outcomes"].contains(normalized) { begin(.outcomes); continue }
                }
                let web = ImportValues.captures("^\\d+\\.\\d+\\s+(.+)$", heading[0])
                let native = ImportValues.captures("^(?:Activit[eé]|Activity)\\s+\\d+(?:\\.\\d+)?(?:\\s*[—–-]\\s*(.+))?$", heading[0])
                if moment != nil && (web != nil || native != nil) {
                    finishActivity(); activity = Activity.blank()
                    if let web { activity?["type"] = ImportValues.choice(web[0], key: "type") }
                    if let suffix = native?.first, !suffix.isEmpty {
                        if ImportValues.captures("^\\s*[0-9]+(?:[.,][0-9]+)?\\s*(?:min|minutes?|m|h|heures?|hours?)\\s*$", suffix) != nil {
                            activity?.duration = try ImportValues.duration(suffix)
                        } else {
                            activity?["title"] = ImportValues.clean(suffix)
                        }
                    }
                    target = students ? .activity("instructions") : .activity("description")
                    continue
                }
                if moment != nil, ["objectifs", "objectives", "intentions pedagogiques", "pedagogical intentions", "pedagogical choices", "notes de l'enseignant", "teacher notes"].contains(normalized) {
                    finishActivity()
                    if ["objectifs", "objectives"].contains(normalized) { target = .moment("objectives") }
                    else if ["notes de l'enseignant", "teacher notes"].contains(normalized) { target = .moment("notes") }
                    else { target = .moment("intentions") }
                    continue
                }
            }
            if let quote = ImportValues.captures("^>\\s*(Objectifs|Objectives|Choix p[eé]dagogiques|Pedagogical choices|Pedagogical intentions|Notes)\\s*:\\s*(.*)$", line), moment != nil {
                let key = ImportValues.token(quote[0])
                begin(.moment(["objectifs", "objectives"].contains(key) ? "objectives" : key == "notes" ? "notes" : "intentions"), quote[1])
                continue
            }
            if line.hasPrefix(">"), case .moment = target {
                buffer.append(line.replacingOccurrences(of: "^> ?", with: "", options: .regularExpression)); continue
            }
            if let bold = ImportValues.captures("^\\*\\*(Consignes pour les [eé]l[eè]ves|Instructions for students|Instructions for learners|Student instructions|Notes)\\*\\*\\s*$", line), activity != nil {
                begin(.activity(ImportValues.token(bold[0]) == "notes" ? "notes" : "instructions")); continue
            }
            if activity == nil, moment == nil, let hours = ImportValues.captures("^-\\s*(?:1 jour|1 day)\\s*=\\s*(.+)$", line) {
                flush(); metaField("1 jour", value: hours[0]); continue
            }
            if let field = ImportValues.captures("^-\\s*([^:]+):\\s*(.*)$", line) {
                let label = ImportValues.token(field[0]); let value = ImportValues.clean(field[1])
                if activity != nil, activityFields.contains(label) {
                    flush()
                    switch label {
                    case "titre", "title":
                        if !value.isEmpty {
                            activity?["title"] = value
                            target = students ? .activity("instructions") : .activity("description")
                        } else {
                            target = .activity("title"); buffer = []
                        }
                    case "duree", "duration": activity?.duration = try ImportValues.duration(value)
                    case "groupe", "group", "enseignement", "teaching", "rythme", "pacing", "modalite", "mode of delivery", "delivery mode", "evaluation", "assessment":
                        let map = ["groupe": "groupMode", "group": "groupMode", "enseignement": "teachingMode", "teaching": "teachingMode",
                                   "rythme": "syncMode", "pacing": "syncMode", "modalite": "locationMode", "mode of delivery": "locationMode", "delivery mode": "locationMode",
                                   "evaluation": "evaluationMode", "assessment": "evaluationMode"]
                        let key = map[label]!
                        activity?[key] = ImportValues.choice(value, key: key)
                    case "aias": if var item = activity { ImportValues.aias(value, activity: &item); activity = item }
                    case "competences", "competencies": activity?.fields["tools"] = ImportValues.tools(value)
                    case "acquis vises", "targeted outcomes": activity?.fields[pendingOutcomes] = .string(value)
                    default:
                        let key = ["consignes", "consignes pour les eleves", "instructions", "instructions for students", "instructions for learners", "student instructions"].contains(label) ? "instructions" : label
                        target = .activity(key); buffer = [value]
                    }
                    continue
                }
                if moment == nil {
                    if let key = metaSections[label] { begin(.meta(key), value); continue }
                    if ["acquis d'apprentissage", "learning outcomes"].contains(label) { begin(.outcomes, value); continue }
                    if ["mode", "mode du scenario", "scenario mode", "systeme scolaire", "school system", "niveau", "level",
                        "taille du groupe", "group size", "concepteur(s)", "designer(s)", "enseignant(s)", "teacher(s)",
                        "duree prevue", "learning time", "planned time", "duree concue", "designed time", "1 jour", "1 day", "heures par jour", "hours per day"].contains(label) {
                        flush(); metaField(label, value: value); continue
                    }
                }
            }
            // Native Markdown presents activity modalities on one compact line.
            if activity != nil, case .activity("description") = target,
               buffer.allSatisfy({ ImportValues.clean($0).isEmpty }), line.contains(" · ") {
                flush()
                let parts = line.components(separatedBy: " · ")
                if parts.count >= 5 {
                    for (value, key) in zip(parts, ["type", "groupMode", "teachingMode", "locationMode", "evaluationMode"]) {
                        activity?[key] = ImportValues.choice(value, key: key)
                    }
                    if parts.count > 5, var item = activity { ImportValues.aias(parts[5], activity: &item); activity = item }
                    target = .activity("description"); continue
                }
            }
            // The native moment duration is a computed summary, not a field.
            let tok = ImportValues.token(line)
            if activity == nil, moment != nil, tok.hasPrefix("duree :") || tok.hasPrefix("duration:") || tok.hasPrefix("duration :") { continue }
            buffer.append(line)
        }
        finishMoment()
        guard hasStructure else { throw ScenarioError.invalid(L10n.tr("Aucune structure de scénario reconnue. Importez un fichier Markdown exporté par Scénarisation.")) }
        // Les exports nomment les acquis visés par leur libellé « Verbe · intitulé » : retrouver les acquis
        // du document qui les portent. Un libellé modifié à la main ne rétablit pas son lien.
        let labelled = result.outcomes.map { (id: $0.id, label: ImportValues.token($0.label)) }
        result.moments = result.moments.map { moment in
            var moment = moment
            moment.activities = moment.activities.map { activity in
                var activity = activity
                guard let value = activity.fields.removeValue(forKey: pendingOutcomes)?.string, !value.isEmpty else { return activity }
                let wanted = ImportValues.token(value)
                let parts = wanted.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                var matched = labelled.filter { parts.contains($0.label) }
                // Un point-virgule dans l’intitulé d’un acquis fausse le découpage : chercher alors le libellé entier.
                if matched.count < parts.count { matched = labelled.filter { wanted.contains($0.label) } }
                activity.outcomeIDs = matched.map(\.id)
                return activity
            }
            return moment
        }
        return result
    }
}
