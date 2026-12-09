import Foundation

enum AssistantTools {
    static func run(_ name: String, arguments: [String: JSONValue], scenario: inout Scenario,
                    reference: Scenario) throws -> JSONValue {
        switch name {
        case "catalog": return try catalog(arguments)
        case "analyze": return analysis(scenario)
        case "validate":
            _ = try validated(scenario, reference: reference)
            return .object(["valid": .bool(true), "scope": .string(L10n.tr("Structure et identifiants ; la qualité pédagogique reste à apprécier."))])
        case "add_outcome":
            let category = arguments["category"]?.string ?? ""
            let verb = arguments["verb"]?.string ?? ""
            let text = (arguments["text"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let bloom = try BloomCategory.bundled.get().first(where: { $0.matches(id: category) }),
                  bloom.allVerbs.contains(verb), !text.isEmpty else {
                throw ScenarioError.invalid(L10n.tr("Choisissez une catégorie et un verbe du catalogue Bloom et formulez un acquis observable."))
            }
            let useEnglish = bloomUsesEnglish(bloom, verb: verb)
            let id = UUID().uuidString
            var candidate = scenario
            var outcomes = candidate.meta["sliders"]?.array ?? []
            outcomes.append(.object(["id": .string(id),
                "category": .string(useEnglish ? (bloom.idEn ?? bloom.id) : bloom.id),
                "categoryLabel": .string(useEnglish ? (bloom.labelEn ?? bloom.label) : bloom.label),
                "verb": .string(verb), "text": .string(text)]))
            candidate.meta["sliders"] = .array(outcomes)
            // Outcomes may be prepared before the first moment/activity exists.
            // The final proposal still goes through the complete validator.
            scenario = candidate
            return .object(["outcome_id": .string(id)])
        case "add_moment":
            guard case .object(let fields) = arguments["moment"],
                  !(fields["title"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  case .array(let entries) = fields["activities"], !entries.isEmpty else {
                throw ScenarioError.invalid(L10n.tr("Le nouveau moment doit avoir un titre et des activités complètes."))
            }
            var moment = Moment.blank()
            moment.fields.merge(fields) { _, new in new }
            moment["id"] = UUID().uuidString
            moment.activities = try entries.map { value in
                guard case .object(let fields) = value else { throw ScenarioError.invalid(L10n.tr("Activité invalide.")) }
                var activity = Activity.blank()
                activity.fields.merge(fields) { _, new in new }
                activity["id"] = UUID().uuidString
                expandAIAS(&activity.fields)
                try requireComplete(activity)
                return activity
            }
            var candidate = scenario
            var moments = candidate.moments
            let index = try integer(arguments["index"], fallback: moments.count, maximum: moments.count)
            moments.insert(moment, at: index); candidate.moments = moments
            scenario = try validated(candidate, reference: reference)
            return .object(["moment_id": .string(moment.id), "minutes": .number(moment.duration),
                "activity_ids": .array(moment.activities.map { .string($0.id) })])
        case "update_activity":
            let id = arguments["activity_id"]?.string ?? ""
            let allowed: Set<String> = ["title", "description", "instructions", "notes", "duration", "type", "groupMode",
                "teachingMode", "syncMode", "locationMode", "evaluationMode", "aias", "tools"]
            guard !id.isEmpty, case .object(let changes) = arguments["changes"], !changes.isEmpty,
                  Set(changes.keys).isSubset(of: allowed) else {
                throw ScenarioError.invalid(L10n.tr("Précisez l’activité et uniquement les champs modifiables ; son identifiant doit être conservé."))
            }
            var candidate = scenario
            var moments = candidate.moments
            guard let momentIndex = moments.firstIndex(where: { $0.activities.contains { $0.id == id } }),
                  let activityIndex = moments[momentIndex].activities.firstIndex(where: { $0.id == id }) else {
                throw ScenarioError.invalid(L10n.tr("Cette activité n’existe pas dans le scénario préparé."))
            }
            var activities = moments[momentIndex].activities
            activities[activityIndex].fields.merge(changes) { _, new in new }
            expandAIAS(&activities[activityIndex].fields)
            moments[momentIndex].activities = activities; candidate.moments = moments
            scenario = try validated(candidate, reference: reference)
            return .object(["activity_id": .string(id), "updated": .bool(true)])
        default:
            throw ScenarioError.invalid(L10n.tr("Cet outil n’est pas disponible dans Scénarisation."))
        }
    }

    /// Une activité nouvellement rédigée précise toujours son contenu pédagogique.
    static func requireComplete(_ activity: Activity) throws {
        guard activity["type"] != "undefined", activity["teachingMode"] != "undefined",
              activity.aiasSelection != "undecided",
              !activity["description"].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !activity["instructions"].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ScenarioError.invalid(L10n.tr("Définissez le type, l’enseignement, AIAS, la description et les consignes des nouvelles activités."))
        }
    }

    /// Le modèle n’écrit que ce qui change, ce qui raccourcit nettement ses réponses : un moment, une
    /// activité ou un acquis existants (désignés par leur id) gardent leurs autres champs ; un nouvel
    /// élément reçoit un identifiant et les valeurs par défaut sans enjeu. Le contenu pédagogique (type,
    /// durée, description, consignes, enseignement, AIAS) n’est jamais deviné : la validation stricte
    /// qui suit le réclame toujours.
    static func completed(_ proposed: [String: JSONValue], reference: Scenario) -> Scenario {
        var fields = reference.fields.merging(proposed) { _, new in new }
        if case .object(let meta)? = proposed["meta"] {
            var merged = reference.meta.merging(meta) { _, new in new }
            if case .array(let outcomes)? = meta["sliders"] {
                let existing = records(reference.meta["sliders"]?.array ?? [])
                let bloom = (try? BloomCategory.bundled.get()) ?? []
                merged["sliders"] = .array(outcomes.map { value in
                    guard case .object(let outcome) = value else { return value }
                    var result = record(outcome, existing: existing, defaults: [:])
                    // Un verbe rangé dans une autre catégorie que celle annoncée est reclassé : un refus
                    // obligerait le modèle à réécrire tout le scénario pour ce seul détail.
                    if outcome["verb"] != nil || outcome["category"] != nil,
                       case let (category, verb)? = bloomMatch(category: result["category"]?.string ?? "", verb: result["verb"]?.string ?? "", in: bloom) {
                        let useEnglish = bloomUsesEnglish(category, verb: verb)
                        let canonicalID = useEnglish ? (category.idEn ?? category.id) : category.id
                        result["category"] = .string(canonicalID); result["verb"] = .string(verb)
                        if outcome["categoryLabel"] == nil || !category.matches(id: outcome["category"]?.string ?? "") {
                            result["categoryLabel"] = .string(useEnglish ? (category.labelEn ?? category.label) : category.label)
                        }
                    }
                    return .object(result)
                })
            }
            fields["meta"] = .object(merged)
        }
        if case .array(let sessions)? = proposed["sessions"] {
            let moments = records(reference.moments.map { .object($0.fields) })
            let activities = records(reference.moments.flatMap(\.activities).map { .object($0.fields) })
            fields["sessions"] = .array(sessions.map { value in
                guard case .object(let moment) = value else { return value }
                var result = record(moment, existing: moments, defaults: momentDefaults)
                if case .array(let items)? = moment["activities"] {
                    result["activities"] = .array(items.map { value in
                        guard case .object(let activity) = value else { return value }
                        var result = record(activity, existing: activities, defaults: activityDefaults)
                        expandAIAS(&result)
                        return .object(result)
                    })
                }
                return .object(result)
            })
        }
        return Scenario(fields: fields)
    }

    private static let momentDefaults: [String: JSONValue] = ["objectives": .string(""), "intentions": .string(""),
        "notes": .string(""), "notesExpanded": .bool(false)]
    private static let activityDefaults: [String: JSONValue] = ["title": .string(""), "groupMode": .string("whole"), "syncMode": .string("sync"),
        "locationMode": .string("onsite"), "evaluationMode": .string("none"), "notes": .string(""), "tools": .array([])]

    private static func records(_ values: [JSONValue]) -> [String: [String: JSONValue]] {
        Dictionary(values.map(\.object).filter { !($0["id"]?.string ?? "").isEmpty }.map { ($0["id"]!.string, $0) }) { first, _ in first }
    }

    private static func record(_ proposed: [String: JSONValue], existing: [String: [String: JSONValue]],
                               defaults: [String: JSONValue]) -> [String: JSONValue] {
        let id = proposed["id"]?.string ?? ""
        if let current = existing[id] { return current.merging(proposed) { _, new in new } }
        var result = defaults.merging(proposed) { _, new in new }
        if id.isEmpty { result["id"] = .string(UUID().uuidString) }
        return result
    }

    /// La catégorie annoncée si elle contient le verbe (à la casse et aux accents près), sinon la
    /// première catégorie qui le contient ; nil pour un verbe absent du catalogue.
    private static func bloomMatch(category: String, verb: String, in bloom: [BloomCategory]) -> (BloomCategory, String)? {
        func spelling(in category: BloomCategory) -> String? {
            let preferred = category.localizedVerbs
            if let hit = preferred.first(where: { $0.compare(verb, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
                return hit
            }
            return category.allVerbs.first { $0.compare(verb, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
        }
        if let stated = bloom.first(where: { $0.matches(id: category) }), let exact = spelling(in: stated) { return (stated, exact) }
        return bloom.lazy.compactMap { category in spelling(in: category).map { (category, $0) } }.first
    }

    private static func bloomUsesEnglish(_ category: BloomCategory, verb: String) -> Bool {
        let inEnglish = category.verbsEn?.contains(where: { $0.compare(verb, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) == true
        let inFrench = category.verbs.contains(where: { $0.compare(verb, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame })
        return (L10n.isEnglish && inEnglish) || (!inFrench && inEnglish)
    }

    /// aias peut s’écrire en abrégé : un niveau de 1 à 5 ou un statut.
    static func expandAIAS(_ fields: inout [String: JSONValue]) {
        var activity = Activity(fields: fields)
        switch fields["aias"] {
        case .number(let level)? where [1, 2, 3, 4, 5].contains(level): activity.aiasSelection = String(Int(level))
        case .string(let value)? where ["1", "2", "3", "4", "5", "not_applicable", "undecided"].contains(value):
            activity.aiasSelection = value
        case .object(var value)? where value["version"] == nil:
            value["version"] = .string("2.1"); activity.fields["aias"] = .object(value)
        default: return
        }
        fields = activity.fields
    }

    static func validated(_ scenario: Scenario, reference: Scenario) throws -> Scenario {
        let result = try Scenario.decode(scenario.encoded(), strict: true)
        let existing = Set(reference.moments.flatMap(\.activities).flatMap { $0.fields["tools"]?.array ?? [] }.map(\.string))
        let catalog = try CompetencyCatalog.bundled.get()
        let known = Set(catalog.competencies.map(\.id))
        for activity in result.moments.flatMap(\.activities) {
            for value in activity.fields["tools"]?.array ?? [] {
                guard case .string(let id) = value, existing.contains(id) || known.contains(id) else {
                    throw ScenarioError.invalid(L10n.tr("Une compétence ajoutée est inconnue. Consultez le catalogue et utilisez son identifiant exact."))
                }
            }
        }
        let bloom = try BloomCategory.bundled.get()
        let previous = reference.meta["sliders"]?.array ?? []
        if let value = result.meta["sliders"], value != reference.meta["sliders"] {
            guard case .array = value else {
                throw ScenarioError.invalid(L10n.tr("Les acquis d’apprentissage doivent être une liste."))
            }
        }
        for value in result.meta["sliders"]?.array ?? [] where !previous.contains(value) {
            let outcome = value.object
            guard let category = bloom.first(where: { $0.matches(id: outcome["category"]?.string ?? "") }),
                  category.allVerbs.contains(outcome["verb"]?.string ?? ""),
                  !(outcome["text"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ScenarioError.invalid(L10n.fmt("Acquis refusé (catégorie « %@ », verbe « %@ ») : un acquis ajouté ou modifié doit utiliser une catégorie et un verbe de Bloom connus et un texte observable.", outcome["category"]?.string ?? "", outcome["verb"]?.string ?? ""))
            }
        }
        let system = result.meta["schoolSystem"]?.string ?? ""
        let level = result.meta["schoolLevel"]?.string ?? ""
        if system != (reference.meta["schoolSystem"]?.string ?? "") || level != (reference.meta["schoolLevel"]?.string ?? "") {
            let schools = try SchoolCatalog.bundled.get()
            guard (system.isEmpty && level.isEmpty) ||
                    (schools.systems.contains { $0.value == system } && (level.isEmpty ||
                        (schools.levels[system] ?? []).contains { $0.value == level })) else {
                throw ScenarioError.invalid(L10n.tr("Le système scolaire et le niveau doivent correspondre aux identifiants du catalogue."))
            }
        }
        return result
    }

    static func analysis(_ scenario: Scenario) -> JSONValue {
        let activities = scenario.moments.flatMap(\.activities)
        func distribution(_ key: String) -> JSONValue {
            .object(Dictionary(grouping: activities, by: { $0[key] }).mapValues { .number($0.reduce(0) { $0 + $1.duration }) })
        }
        let planned = (scenario.meta["learningDays"]?.number ?? 0) * (scenario.meta["dayHours"]?.number ?? 7) * 60
            + (scenario.meta["learningHours"]?.number ?? 0) * 60 + (scenario.meta["learningMinutes"]?.number ?? 0)
        return .object(["minutes": .number(scenario.duration), "planned_minutes": .number(planned),
            "activities": .number(Double(scenario.activityCount)), "moments": .number(Double(scenario.moments.count)),
            "minutes_by_type": distribution("type"), "minutes_by_evaluation": distribution("evaluationMode"),
            "minutes_by_group": distribution("groupMode"),
            "moments_without_objectives": .array(scenario.moments.filter { $0["objectives"].isEmpty }.map { .string($0.id) })])
    }

    private static func catalog(_ arguments: [String: JSONValue]) throws -> JSONValue {
        let topic = arguments["topic"]?.string ?? ""
        let search = (arguments["search"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let items: [JSONValue]
        switch topic {
        case "frameworks":
            items = try CompetencyCatalog.bundled.get().frameworks.map {
                .object(["id": .string($0.id), "label": .string($0.localizedLabel),
                         "groups": .array($0.groups.map { .object(["id": .string($0.id), "label": .string($0.localizedLabel)]) })])
            }
        case "competencies":
            let catalog = try CompetencyCatalog.bundled.get()
            let framework = arguments["framework"]?.string ?? ""
            guard catalog.frameworks.contains(where: { $0.id == framework }) else {
                throw ScenarioError.invalid(L10n.tr("Choisissez un référentiel du catalogue frameworks avant de chercher ses compétences."))
            }
            let group = arguments["group"]?.string ?? ""
            guard group.isEmpty || catalog.frameworks.first(where: { $0.id == framework })?.groups.contains(where: { $0.id == group }) == true else {
                throw ScenarioError.invalid(L10n.tr("Choisissez un domaine appartenant au référentiel sélectionné."))
            }
            items = catalog.matching(frameworkID: framework, groupID: group, search: search).map {
                .object(["id": .string($0.id), "code": .string($0.code), "label": .string($0.localizedLabel),
                    "description": .string($0.localizedDescription), "groupId": .string($0.groupId),
                    "context": .string(catalog.context(for: $0))])
            }
        case "school_systems":
            items = try SchoolCatalog.bundled.get().systems.map { .object(["id": .string($0.value), "label": .string($0.choice.label)]) }
        case "school_levels":
            let catalog = try SchoolCatalog.bundled.get()
            let system = arguments["system"]?.string ?? ""
            guard catalog.systems.contains(where: { $0.value == system }) else {
                throw ScenarioError.invalid(L10n.tr("Choisissez un système scolaire du catalogue school_systems."))
            }
            items = (catalog.levels[system] ?? []).map { .object(["id": .string($0.value), "label": .string($0.choice.label)]) }
        case "bloom":
            items = try BloomCategory.bundled.get().map {
                .object(["id": .string($0.localizedID), "label": .string($0.localizedLabel), "verbs": .array($0.localizedVerbs.map { .string($0) })])
            }
        default: throw ScenarioError.invalid(L10n.tr("Catalogue inconnu. Utilisez frameworks, competencies, school_systems, school_levels ou bloom."))
        }
        let filtered = topic == "competencies" ? items : items.filter { search.isEmpty || searchable($0).localizedStandardContains(search) }
        let offset = try integer(arguments["offset"], fallback: 0, maximum: filtered.count)
        let end = min(offset + 40, filtered.count)
        return .object(["items": .array(Array(filtered[offset..<end])), "total": .number(Double(filtered.count)),
            "nextOffset": end < filtered.count ? .number(Double(end)) : .null])
    }

    private static func searchable(_ value: JSONValue) -> String {
        switch value {
        case .object(let fields): fields.values.map(searchable).joined(separator: " ")
        case .array(let values): values.map(searchable).joined(separator: " ")
        case .string(let text): text
        default: ""
        }
    }

    private static func integer(_ value: JSONValue?, fallback: Int, maximum: Int) throws -> Int {
        guard let value else { return fallback }
        guard case .number(let number) = value, number.isFinite, number >= 0, number <= Double(maximum), number.rounded() == number else {
            throw ScenarioError.invalid(L10n.tr("La position demandée est invalide."))
        }
        return Int(number)
    }
}
