import SwiftUI

// Alignement entre les acquis d’apprentissage et les activités, et vérification du scénario.
// Mêmes données et mêmes règles que le site (js/editor/verification.js) : une activité vise des acquis
// par `outcomeIds`, et `meta.verification` garde les seuils et les conseils ignorés.

struct ScenarioOutcome: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
}

extension EnvironmentValues {
    /// Acquis du scénario affiché, pour les cartes d’activité qui n’ont accès qu’à leur activité.
    @Entry var scenarioOutcomes: [ScenarioOutcome] = []
}

extension JSONValue {
    /// Identifiant lu comme une chaîne, y compris lorsqu’un document l’a enregistré comme un nombre.
    var identifier: String {
        switch self {
        case .string(let value): value
        case .number(let value) where value == value.rounded() && abs(value) < 1e15: String(Int(value))
        case .number(let value): String(value)
        default: ""
        }
    }
}

extension Scenario {
    /// Acquis identifiables du scénario, dans l’ordre des paramètres.
    var outcomes: [ScenarioOutcome] {
        (meta["sliders"]?.array ?? []).compactMap { value in
            let object = value.object
            let id = object["id"]?.identifier ?? ""
            guard !id.isEmpty else { return nil }
            func clean(_ key: String) -> String {
                (object[key]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let verb = clean("verb").isEmpty ? clean("categoryLabel") : clean("verb")
            let label = [verb, clean("text")].filter { !$0.isEmpty }.joined(separator: " · ")
            return ScenarioOutcome(id: id, label: label.isEmpty ? L10n.tr("Acquis sans intitulé") : label)
        }
    }

    /// Retire un acquis supprimé des activités qui le visaient.
    mutating func removeOutcomeLinks(_ outcomeID: String) {
        var moments = self.moments
        var changed = false
        for momentIndex in moments.indices {
            var activities = moments[momentIndex].activities
            for activityIndex in activities.indices where activities[activityIndex].outcomeIDs.contains(outcomeID) {
                activities[activityIndex].outcomeIDs.removeAll { $0 == outcomeID }
                changed = true
            }
            moments[momentIndex].activities = activities
        }
        if changed { self.moments = moments }
    }

    var verificationSettings: VerificationSettings {
        get { VerificationSettings(meta["verification"]) }
        set {
            var meta = self.meta
            // Comme sur le site : seuls les seuils modifiés sont écrits et, une fois créée, la clé reste,
            // même vide. La fusion de modifications simultanées compare alors chaque réglage.
            if let value = newValue.json(replacing: meta["verification"]) { meta["verification"] = value }
            self.meta = meta
        }
    }
}

extension Activity {
    /// Acquis visés. Comme sur le site, la clé apparaît au premier lien puis reste, même vide : si elle
    /// disparaissait, la fusion opposerait « clé absente » et « liste modifiée » et perdrait un lien.
    var outcomeIDs: [String] {
        get {
            var seen = Set<String>()
            return (fields["outcomeIds"]?.array ?? []).map(\.identifier).filter { !$0.isEmpty && seen.insert($0).inserted }
        }
        set {
            if !newValue.isEmpty || fields["outcomeIds"] != nil { fields["outcomeIds"] = .array(newValue.map { .string($0) }) }
        }
    }

    /// Place de l’IA précisée ou jugée non pertinente. Un niveau de 1 à 5 suffit, quel que soit le statut
    /// enregistré, comme le lit le site pour les anciens documents.
    var aiasIsDecided: Bool {
        guard let value = fields["aias"] ?? fields["aiasLevel"] else { return false }
        let level: JSONValue? = if case .object(let object) = value { object["level"] } else { value }
        if case .number(let number)? = level, [1, 2, 3, 4, 5].contains(number) { return true }
        if case .string(let text)? = level, ["1", "2", "3", "4", "5"].contains(text) { return true }
        return value.object["status"]?.string == "not_applicable"
    }
}

// MARK: - Alignement

struct AlignedActivity: Identifiable, Equatable, Sendable {
    let id: String
    /// Numéro du moment et de l’activité, puis titre : « 1.2 Quiz ».
    let label: String
    let evaluation: String
}

enum OutcomeStatus: Sendable {
    case aligned, notAssessed, notDeveloped, untargeted
    var label: String {
        switch self {
        case .aligned: L10n.tr("Travaillé et évalué")
        case .notAssessed: L10n.tr("Non évalué")
        case .notDeveloped: L10n.tr("Évalué sans être travaillé")
        case .untargeted: L10n.tr("Non travaillé")
        }
    }
    var symbol: String {
        switch self {
        case .aligned: "checkmark.circle.fill"
        case .notAssessed, .notDeveloped: "circle.lefthalf.filled"
        case .untargeted: "circle"
        }
    }
}

struct OutcomeAlignment: Sendable {
    struct Row: Identifiable, Sendable {
        let outcome: ScenarioOutcome
        var linked = 0
        var developing: [AlignedActivity] = []
        var assessing: [AlignedActivity] = []
        var id: String { outcome.id }
        var status: OutcomeStatus {
            if linked == 0 { return .untargeted }
            if assessing.isEmpty { return .notAssessed }
            return developing.isEmpty ? .notDeveloped : .aligned
        }
    }

    /// Une évaluation diagnostique mesure le point de départ : elle ne vérifie pas un acquis.
    static let assessingModes: Set<String> = ["formative", "summative", "certificative"]
    /// Une évaluation sommative ou certificative vérifie l’acquis sans le faire travailler.
    static let highStakesModes: Set<String> = ["summative", "certificative"]

    /// Numéro du moment et de l’activité, puis titre ou, à défaut, type d’apprentissage.
    static func label(_ activity: Activity, moment: Int, activity index: Int) -> String {
        let title = activity["title"].trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(moment + 1).\(index + 1) \(title.isEmpty ? Pedagogy.label(activity["type"], in: Pedagogy.types) : title)"
    }

    private(set) var rows: [Row]
    /// Activités qui ne visent aucun acquis existant.
    private(set) var unlinked: [AlignedActivity] = []
    /// Nombre d’activités qui visent au moins un acquis.
    private(set) var linkedCount = 0

    init(_ scenario: Scenario) {
        rows = scenario.outcomes.map { Row(outcome: $0) }
        var rowIndex: [String: Int] = [:]
        for (index, row) in rows.enumerated() where rowIndex[row.id] == nil { rowIndex[row.id] = index }
        for (momentIndex, moment) in scenario.moments.enumerated() {
            for (activityIndex, activity) in moment.activities.enumerated() {
                let item = AlignedActivity(id: activity.id,
                                           label: Self.label(activity, moment: momentIndex, activity: activityIndex),
                                           evaluation: activity["evaluationMode"])
                let targets = activity.outcomeIDs.compactMap { rowIndex[$0] }
                if targets.isEmpty { unlinked.append(item); continue }
                linkedCount += 1
                for target in targets {
                    rows[target].linked += 1
                    if !Self.highStakesModes.contains(item.evaluation) { rows[target].developing.append(item) }
                    if Self.assessingModes.contains(item.evaluation) { rows[target].assessing.append(item) }
                }
            }
        }
    }
}

// MARK: - Vérification

struct VerificationSettings: Equatable, Sendable {
    static let dominantTypeShareRange = 40...95
    static let receptionRunMinutesRange = 10...180
    static let minLearningTypesRange = 2...6

    /// Part maximale du temps conçu occupée par un seul type d’apprentissage (en %).
    var dominantTypeShare = 60
    /// Durée maximale d’activités « Lire / Regarder / Écouter » qui se suivent dans un moment (en minutes).
    var receptionRunMinutes = 30
    /// Nombre minimal de types d’apprentissage différents attendus.
    var minLearningTypes = 3
    /// Conseils écartés pour ce scénario. Un point à corriger ne s’ignore pas.
    var ignored: [String] = []

    init() {}
    init(_ value: JSONValue?) {
        let object = value?.object ?? [:]
        let thresholds = object["thresholds"]?.object ?? [:]
        func read(_ key: String, _ fallback: Int, _ range: ClosedRange<Int>) -> Int {
            guard case .number(let number)? = thresholds[key], number.isFinite else { return fallback }
            return min(range.upperBound, max(range.lowerBound, Int(number.rounded())))
        }
        dominantTypeShare = read("dominantTypeShare", 60, Self.dominantTypeShareRange)
        receptionRunMinutes = read("receptionRunMinutes", 30, Self.receptionRunMinutesRange)
        minLearningTypes = read("minLearningTypes", 3, Self.minLearningTypesRange)
        var seen = Set<String>()
        ignored = (object["ignored"]?.array ?? []).map(\.string)
            .filter { ScenarioVerification.adviceIDs.contains($0) && seen.insert($0).inserted }
    }

    /// Valeur à écrire dans `meta.verification`, ou `nil` s’il n’y a rien à écrire : aucun réglage
    /// ne s’écarte des valeurs par défaut et la clé n’existait pas.
    func json(replacing stored: JSONValue?) -> JSONValue? {
        let previous: [String: JSONValue]? = if case .object(let object)? = stored { object } else { nil }
        let defaults = VerificationSettings()
        var thresholds: [String: JSONValue] = [:]
        if dominantTypeShare != defaults.dominantTypeShare { thresholds["dominantTypeShare"] = .number(Double(dominantTypeShare)) }
        if receptionRunMinutes != defaults.receptionRunMinutes { thresholds["receptionRunMinutes"] = .number(Double(receptionRunMinutes)) }
        if minLearningTypes != defaults.minLearningTypes { thresholds["minLearningTypes"] = .number(Double(minLearningTypes)) }
        var result: [String: JSONValue] = [:]
        if !thresholds.isEmpty || previous?["thresholds"] != nil { result["thresholds"] = .object(thresholds) }
        // Seuls les conseils s’ignorent, une fois chacun : écarter le reste avant d’écrire.
        var seen = Set<String>()
        let advice = ignored.filter { ScenarioVerification.adviceIDs.contains($0) && seen.insert($0).inserted }
        if !advice.isEmpty || previous?["ignored"] != nil { result["ignored"] = .array(advice.map { .string($0) }) }
        return previous == nil && result.isEmpty ? nil : .object(result)
    }
}

struct VerificationFinding: Identifiable, Equatable, Sendable {
    /// Identifiant de la règle, commun au site : « VE-01 » à « VE-13 ».
    let id: String
    /// Point à corriger ; sinon, conseil que l’on peut ignorer.
    let warning: Bool
    let message: String
    let details: [String]
    let ignored: Bool
}

enum ScenarioVerification {
    static let warningIDs: Set<String> = ["VE-01", "VE-02"]
    static let adviceIDs = Set((3...13).map { String(format: "VE-%02d", $0) })
    /// En dessous, un scénario est trop court pour juger de son équilibre.
    static let minimumActivitiesForBalance = 3

    static func findings(_ scenario: Scenario) -> [VerificationFinding] {
        let settings = scenario.verificationSettings
        let moments = scenario.moments
        let activities = moments.flatMap(\.activities)
        // Un scénario encore vide n’appelle aucun constat.
        guard !activities.isEmpty else { return [] }
        var findings: [VerificationFinding] = []
        func add(_ number: Int, _ message: String, _ details: [String] = []) {
            let id = String(format: "VE-%02d", number)
            let warning = warningIDs.contains(id)
            findings.append(VerificationFinding(id: id, warning: warning, message: message, details: details,
                                                ignored: !warning && settings.ignored.contains(id)))
        }
        func plural(_ count: Int, one: String, many: String) -> String { count == 1 ? L10n.tr(one) : L10n.fmt(many, count) }
        func momentName(_ index: Int) -> String {
            let title = moments[index]["title"].trimmingCharacters(in: .whitespacesAndNewlines)
            return "\(index + 1). \(title.isEmpty ? L10n.tr("Sans titre") : title)"
        }
        let balanced = activities.count >= minimumActivitiesForBalance
        let alignment = OutcomeAlignment(scenario)

        let empty = moments.indices.filter { moments[$0].activityCount == 0 }
        if !empty.isEmpty {
            add(1, plural(empty.count, one: "Un moment ne contient aucune activité.",
                          many: "%lld moments ne contiennent aucune activité."), empty.map(momentName))
        }

        if alignment.rows.isEmpty {
            add(6, L10n.tr("Aucun acquis d’apprentissage n’est défini\u{00a0}: ajoutez-en dans les paramètres pour vérifier l’alignement."))
        } else if alignment.linkedCount == 0 {
            // Des acquis existent, mais aucune activité n’en vise : un seul conseil le rappelle,
            // plutôt qu’un point à corriger par acquis.
            add(6, L10n.tr("Aucune activité ne vise encore d’acquis\u{00a0}: reliez-les avec le bouton « Acquis visés » de chaque activité pour vérifier l’alignement."))
        } else {
            func labels(_ status: OutcomeStatus) -> [String] { alignment.rows.filter { $0.status == status }.map(\.outcome.label) }
            let untargeted = labels(.untargeted), notAssessed = labels(.notAssessed), notDeveloped = labels(.notDeveloped)
            if !untargeted.isEmpty {
                add(2, plural(untargeted.count, one: "Un acquis d’apprentissage n’est visé par aucune activité.",
                              many: "%lld acquis d’apprentissage ne sont visés par aucune activité."), untargeted)
            }
            if !notAssessed.isEmpty {
                add(3, plural(notAssessed.count, one: "Un acquis est travaillé, mais aucune activité reliée ne l’évalue.",
                              many: "%lld acquis sont travaillés, mais aucune activité reliée ne les évalue."), notAssessed)
            }
            if !notDeveloped.isEmpty {
                add(4, plural(notDeveloped.count,
                              one: "Un acquis est évalué de façon sommative ou certificative sans activité pour le travailler.",
                              many: "%lld acquis sont évalués de façon sommative ou certificative sans activité pour les travailler."),
                    notDeveloped)
            }
            let assessedUnlinked = alignment.unlinked.filter { OutcomeAlignment.assessingModes.contains($0.evaluation) }
            if !assessedUnlinked.isEmpty {
                add(5, plural(assessedUnlinked.count, one: "Une activité évaluée n’est reliée à aucun acquis.",
                              many: "%lld activités évaluées ne sont reliées à aucun acquis."), assessedUnlinked.map(\.label))
            }
        }

        if balanced, !activities.contains(where: { OutcomeAlignment.assessingModes.contains($0["evaluationMode"]) }) {
            add(7, L10n.tr("Aucune activité n’est évaluée, de façon formative, sommative ou certificative."))
        }

        var minutesByType: [String: Double] = [:]
        var typedActivities = 0
        for activity in activities where !activity["type"].isEmpty && activity["type"] != "undefined" {
            typedActivities += 1
            if activity.duration > 0 { minutesByType[activity["type"], default: 0] += activity.duration }
        }
        let typedMinutes = minutesByType.values.reduce(0, +)
        if balanced, typedMinutes > 0 {
            // À égalité de durée, l’ordre de référence des types départage, comme sur le site.
            let order = ["read", "investigate", "practice", "produce", "discuss", "collaborate"]
            func rank(_ type: String) -> Int { order.firstIndex(of: type) ?? order.count }
            let top = minutesByType.min { ($1.value, rank($0.key), $0.key) < ($0.value, rank($1.key), $1.key) }
            // Avec un seul type, c’est le manque de variété (VE-09) qui porte le message.
            if minutesByType.count > 1, let top {
                // La part affichée est arrondie : c’est elle qui est comparée au seuil.
                let share = Int((top.value / typedMinutes * 100).rounded())
                if share > settings.dominantTypeShare {
                    add(8, L10n.fmt("Le type « %@ » occupe %lld\u{00a0}%% du temps conçu (seuil\u{00a0}: %lld\u{00a0}%%).",
                                    Pedagogy.label(top.key, in: Pedagogy.types), share, settings.dominantTypeShare))
                }
            }
            if typedActivities > settings.minLearningTypes, minutesByType.count < settings.minLearningTypes {
                add(9, minutesByType.count == 1
                    ? L10n.fmt("Un seul type d’apprentissage est mobilisé (repère\u{00a0}: au moins %lld).", settings.minLearningTypes)
                    : L10n.fmt("Seuls %lld types d’apprentissage sont mobilisés (repère\u{00a0}: au moins %lld).",
                               minutesByType.count, settings.minLearningTypes))
            }
            if minutesByType["produce"] == nil {
                add(10, L10n.tr("Aucune activité de type « Produire »\u{00a0}: les élèves ne réalisent aucune production."))
            }
        }

        // Moments où des activités de réception qui se suivent dépassent le seuil, avec leur plus longue suite.
        var runs: [String] = []
        for (index, moment) in moments.enumerated() {
            var minutes = 0.0, longest = 0.0
            for activity in moment.activities {
                minutes = activity["type"] == "read" ? minutes + max(0, activity.duration) : 0
                longest = max(longest, minutes)
            }
            if longest > Double(settings.receptionRunMinutes) { runs.append("\(momentName(index)) (\(longest.formatted()) min)") }
        }
        if !runs.isEmpty {
            add(11, runs.count == 1
                ? L10n.fmt("Réception prolongée\u{00a0}: plus de %lld minutes d’affilée de « Lire / Regarder / Écouter ».", settings.receptionRunMinutes)
                : L10n.fmt("Réception prolongée\u{00a0}: plus de %lld minutes d’affilée de « Lire / Regarder / Écouter » dans %lld moments.",
                           settings.receptionRunMinutes, runs.count), runs)
        }

        if balanced, activities.allSatisfy({ $0["groupMode"].isEmpty || $0["groupMode"] == "whole" }) {
            add(12, L10n.tr("Toutes les activités se déroulent en classe entière\u{00a0}: aucun travail individuel ni en sous-groupes."))
        }

        var undecided: [String] = []
        for (momentIndex, moment) in moments.enumerated() {
            for (activityIndex, activity) in moment.activities.enumerated()
            where OutcomeAlignment.highStakesModes.contains(activity["evaluationMode"]) && !activity.aiasIsDecided {
                undecided.append(OutcomeAlignment.label(activity, moment: momentIndex, activity: activityIndex))
            }
        }
        if !undecided.isEmpty {
            add(13, plural(undecided.count, one: "Une évaluation sommative ou certificative ne précise pas la place de l’IA (AIAS).",
                           many: "%lld évaluations sommatives ou certificatives ne précisent pas la place de l’IA (AIAS)."), undecided)
        }

        // Points à corriger d’abord, puis conseils, chacun dans l’ordre des règles.
        return findings.sorted { ($0.warning ? 0 : 1, $0.id) < ($1.warning ? 0 : 1, $1.id) }
    }
}

// MARK: - Vues

/// Bouton « Acquis visés » d’une activité : un menu à cocher des acquis du scénario.
struct OutcomeMenu: View {
    @Binding var activity: Activity
    @Environment(\.scenarioOutcomes) private var outcomes

    var body: some View {
        let count = activity.outcomeIDs.filter { id in outcomes.contains { $0.id == id } }.count
        Menu {
            if outcomes.isEmpty { Text("Aucun acquis n’est défini dans les paramètres.") }
            ForEach(outcomes) { outcome in
                Toggle(outcome.label, isOn: Binding(get: { activity.outcomeIDs.contains(outcome.id) }, set: { selected in
                    var chosen = Set(activity.outcomeIDs)
                    if selected { chosen.insert(outcome.id) } else { chosen.remove(outcome.id) }
                    // Garder l’ordre des acquis du scénario et écarter les liens vers des acquis supprimés.
                    activity.outcomeIDs = outcomes.map(\.id).filter(chosen.contains)
                }))
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "target").font(.system(size: 12, weight: .medium))
                if count > 0 { Text(count.formatted()).font(.system(size: 11, weight: .bold)) }
            }
            .foregroundStyle(count > 0 ? Color.accentColor : Color.primary.opacity(0.75))
            .padding(.horizontal, count > 0 ? 6 : 0).frame(minWidth: 26, minHeight: 26)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help(L10n.tr("Acquis visés")).accessibilityLabel(L10n.fmt("Acquis visés\u{00a0}: %lld", count))
    }
}

/// Pastilles des acquis visés, sous le titre d’une activité.
struct OutcomeTags: View {
    @Binding var activity: Activity
    @Environment(\.scenarioOutcomes) private var outcomes

    var body: some View {
        let linked = activity.outcomeIDs
        let shown = outcomes.filter { linked.contains($0.id) }
        if !shown.isEmpty {
            FlowLayout(spacing: 6) {
                ForEach(shown) { outcome in
                    HStack(spacing: 5) {
                        HStack(spacing: 5) {
                            Image(systemName: "target").font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                            Text(outcome.label).lineLimit(1).truncationMode(.tail).frame(maxWidth: 240, alignment: .leading)
                        }
                        .padding(.leading, 9).padding(.vertical, 4).contentShape(Rectangle()).help(outcome.label)
                        Button { activity.outcomeIDs = linked.filter { $0 != outcome.id } } label: {
                            FA(name: "close", size: 8).padding(.trailing, 9).padding(.vertical, 4).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                        .help("Retirer cet acquis").accessibilityLabel(L10n.fmt("Retirer %@", outcome.label))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .background(Color.primary.opacity(0.06), in: Capsule())
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(outcome.label)
                }
            }
        }
    }
}

/// Tableau de couverture des acquis par les activités, dans la vue d’analyse.
struct AlignmentSection: View {
    let alignment: OutcomeAlignment

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Alignement pédagogique").font(.headline)
            if alignment.rows.isEmpty {
                Text("Définissez des acquis d’apprentissage dans les paramètres, puis reliez-les aux activités avec le bouton « Acquis visés » de chaque carte.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Grid(alignment: .topLeading, horizontalSpacing: 18, verticalSpacing: 10) {
                    GridRow {
                        Text("Acquis"); Text("Travaillé par"); Text("Évalué par"); Text("État")
                    }.font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(alignment.rows) { row in
                        Divider().gridCellUnsizedAxes(.horizontal)
                        GridRow {
                            Text(row.outcome.label).fontWeight(.medium)
                            activities(row.developing)
                            activities(row.assessing)
                            Label(row.status.label, systemImage: row.status.symbol)
                                .foregroundStyle(row.status == .untargeted ? Color.red : Color.primary)
                        }.font(.callout)
                    }
                }
                if !alignment.unlinked.isEmpty {
                    Text(alignment.unlinked.count == 1 ? L10n.tr("Une activité ne vise aucun acquis.")
                         : L10n.fmt("%lld activités ne visent aucun acquis.", alignment.unlinked.count))
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).studioCard()
    }

    @ViewBuilder private func activities(_ items: [AlignedActivity]) -> some View {
        if items.isEmpty { Text("Aucune activité").foregroundStyle(.secondary) }
        else {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in Text(item.label) }
            }
        }
    }
}

/// Points à corriger et conseils, avec leurs seuils, dans la vue d’analyse.
struct VerificationSection: View {
    let scenario: Scenario
    /// Scénario modifiable : sans lui, les constats s’affichent sans bouton ni seuil.
    let editable: Binding<Scenario>?
    @Environment(\.scenarioReadOnly) private var readOnly

    private var settings: Binding<VerificationSettings>? {
        guard let editable, !readOnly else { return nil }
        return Binding(get: { editable.wrappedValue.verificationSettings },
                       set: { editable.wrappedValue.verificationSettings = $0 })
    }

    var body: some View {
        let findings = ScenarioVerification.findings(scenario)
        let visible = findings.filter { !$0.ignored }
        let ignored = findings.count - visible.count
        VStack(alignment: .leading, spacing: 14) {
            Text("Vérification du scénario").font(.headline)
            if visible.isEmpty {
                Label("Aucun point à signaler.", systemImage: "checkmark.circle").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(visible) { finding in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: finding.warning ? "exclamationmark.triangle.fill" : "lightbulb")
                        .foregroundStyle(finding.warning ? Color.red : Color.secondary).frame(width: 18)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(finding.warning ? L10n.tr("À corriger") : L10n.tr("Conseil")).font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(finding.message)
                        ForEach(Array(finding.details.enumerated()), id: \.offset) { _, detail in
                            Text("• " + detail).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    if !finding.warning, let settings {
                        Button("Ignorer") { settings.wrappedValue.ignored.append(finding.id) }
                            .controlSize(.small).accessibilityLabel(L10n.fmt("Ignorer\u{00a0}: %@", finding.message))
                    }
                }.font(.callout)
                if finding.id != visible.last?.id { Divider() }
            }
            if ignored > 0 {
                HStack(spacing: 10) {
                    Text(ignored == 1 ? L10n.tr("Un conseil ignoré.") : L10n.fmt("%lld conseils ignorés.", ignored))
                        .foregroundStyle(.secondary)
                    if let settings { Button("Réafficher") { settings.wrappedValue.ignored = [] }.controlSize(.small) }
                }.font(.callout)
            }
            if let settings {
                DisclosureGroup("Seuils") {
                    VStack(alignment: .leading, spacing: 8) {
                        threshold(L10n.tr("Part maximale d’un type d’apprentissage"), unit: "%", step: 5,
                                  value: settings.dominantTypeShare, range: VerificationSettings.dominantTypeShareRange)
                        threshold(L10n.tr("Réception d’affilée, au maximum"), unit: "min", step: 5,
                                  value: settings.receptionRunMinutes, range: VerificationSettings.receptionRunMinutesRange)
                        threshold(L10n.tr("Types d’apprentissage attendus, au minimum"), unit: "", step: 1,
                                  value: settings.minLearningTypes, range: VerificationSettings.minLearningTypesRange)
                        Button("Valeurs par défaut") {
                            var value = settings.wrappedValue
                            let ignored = value.ignored
                            value = VerificationSettings()
                            value.ignored = ignored
                            settings.wrappedValue = value
                        }.controlSize(.small)
                    }.padding(.top, 8)
                }.font(.callout)
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).studioCard()
    }

    private func threshold(_ title: String, unit: String, step: Int, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack(spacing: 6) {
                Text(title)
                Spacer(minLength: 8)
                Text(unit.isEmpty ? value.wrappedValue.formatted() : "\(value.wrappedValue.formatted()) \(unit)")
                    .monospacedDigit().foregroundStyle(.secondary)
            }
        }.frame(maxWidth: 460)
    }
}
