import Foundation

/// Différences entre le scénario ouvert et une proposition de l’assistant, pour l’aperçu :
/// sans elles, deux versions presque identiques s’affichaient côte à côte sans que l’on voie
/// ce qui change (un titre d’activité, des consignes, un acquis d’apprentissage…).
struct ProposalDiff {
    enum Kind: Equatable, Sendable { case added, removed, modified }

    struct Line: Identifiable, Equatable {
        let id: Int
        let kind: Kind
        let text: String
    }

    /// Repères d’un côté de l’aperçu : moments et activités ajoutés, supprimés ou modifiés (par identifiant).
    struct Side {
        fileprivate(set) var kinds: [String: Kind] = [:]
        /// Moments dont au moins une activité change, ou dont l’ordre des activités change.
        fileprivate(set) var touchedMoments: Set<String> = []

        func kind(_ id: String) -> Kind? { kinds[id] }
        func showsMoment(_ id: String) -> Bool { kinds[id] != nil || touchedMoments.contains(id) }
    }

    private(set) var current = Side()
    private(set) var proposed = Side()
    private(set) var lines: [Line] = []
    var isEmpty: Bool { lines.isEmpty }

    init(current old: Scenario, proposed new: Scenario) {
        let before = ScenarioMerge.withoutViewState(old), after = ScenarioMerge.withoutViewState(new)
        guard before != after else { return }

        // 1. Scénario : titre, description, acquis d’apprentissage, autres paramètres.
        var scenarioFields = Self.changedLabels(before.meta, after.meta, labels: Self.metaLabels, ignoring: [])
        let topIgnored: Set<String> = ["meta", "sessions"]
        if Self.changedKey(before.fields, after.fields, ignoring: topIgnored), !scenarioFields.contains(Self.otherLabel) {
            scenarioFields.append(Self.otherLabel)
        }
        if !scenarioFields.isEmpty { add(.modified, L10n.fmt("Scénario · %@", Self.list(scenarioFields))) }

        // 2. Moments, appariés par identifiant (ou par position si l’assistant les a renumérotés).
        let oldMoments = before.moments, newMoments = after.moments
        let pairs = Self.match(oldMoments.map(\.id), newMoments.map(\.id))
        if Self.reordered(pairs) { add(.modified, L10n.tr("Ordre des moments modifié")) }
        for (index, moment) in newMoments.enumerated() {
            guard let oldIndex = pairs[index] else {
                proposed.kinds[moment.id] = .added
                add(.added, L10n.fmt("Moment ajouté · %@", Self.name(of: moment, index: index)))
                continue
            }
            compare(oldMoments[oldIndex], moment, index: index)
        }
        let matchedOld = Set(pairs.values)
        for (index, moment) in oldMoments.enumerated() where !matchedOld.contains(index) {
            current.kinds[moment.id] = .removed
            add(.removed, L10n.fmt("Moment supprimé · %@", Self.name(of: moment, index: index)))
        }
    }

    private mutating func compare(_ old: Moment, _ new: Moment, index: Int) {
        let momentName = Self.name(of: new, index: index)
        let fields = Self.changedLabels(old.fields, new.fields, labels: Self.momentLabels,
                                        ignoring: ScenarioMerge.viewStateMomentKeys.union(["activities", "id"]))
        if !fields.isEmpty {
            current.kinds[old.id] = .modified; proposed.kinds[new.id] = .modified
            add(.modified, L10n.fmt("Moment modifié · %@ — %@", momentName, Self.list(fields)))
        }
        let oldActivities = old.activities, newActivities = new.activities
        let pairs = Self.match(oldActivities.map(\.id), newActivities.map(\.id))
        if Self.reordered(pairs) {
            current.touchedMoments.insert(old.id); proposed.touchedMoments.insert(new.id)
            add(.modified, L10n.fmt("Ordre des activités modifié · %@", momentName))
        }
        for (position, activity) in newActivities.enumerated() {
            guard let oldPosition = pairs[position] else {
                proposed.kinds[activity.id] = .added; proposed.touchedMoments.insert(new.id)
                add(.added, L10n.fmt("Activité ajoutée · %@ (%@)", Self.name(of: activity, index: position), momentName))
                continue
            }
            let previous = oldActivities[oldPosition]
            let changed = Self.changedLabels(previous.fields, activity.fields, labels: Self.activityLabels, ignoring: ["id"])
            guard !changed.isEmpty else { continue }
            current.kinds[previous.id] = .modified; proposed.kinds[activity.id] = .modified
            current.touchedMoments.insert(old.id); proposed.touchedMoments.insert(new.id)
            add(.modified, L10n.fmt("Activité modifiée · %@ (%@) — %@", Self.name(of: activity, index: position), momentName, Self.list(changed)))
        }
        let matched = Set(pairs.values)
        for (position, activity) in oldActivities.enumerated() where !matched.contains(position) {
            current.kinds[activity.id] = .removed; current.touchedMoments.insert(old.id)
            add(.removed, L10n.fmt("Activité supprimée · %@ (%@)", Self.name(of: activity, index: position), momentName))
        }
    }

    private mutating func add(_ kind: Kind, _ text: String) {
        lines.append(Line(id: lines.count, kind: kind, text: text))
    }

    // MARK: Appariement

    /// Associe chaque élément proposé (indice) à un élément actuel (indice) : d’abord par identifiant,
    /// puis par position lorsque les deux identifiants n’existent que d’un côté.
    static func match(_ old: [String], _ new: [String]) -> [Int: Int] {
        var result: [Int: Int] = [:]
        var oldIndex: [String: Int] = [:]
        for (index, id) in old.enumerated() where oldIndex[id] == nil { oldIndex[id] = index }
        var used = Set<Int>()
        for (index, id) in new.enumerated() {
            if let match = oldIndex[id], !used.contains(match) { result[index] = match; used.insert(match) }
        }
        let oldIDs = Set(old), newIDs = Set(new)
        for index in new.indices where result[index] == nil && !oldIDs.contains(new[index]) {
            if index < old.count, !used.contains(index), !newIDs.contains(old[index]) {
                result[index] = index; used.insert(index)
            }
        }
        return result
    }

    /// Vrai si des éléments conservés changent d’ordre.
    static func reordered(_ pairs: [Int: Int]) -> Bool {
        let order = pairs.sorted { $0.key < $1.key }.map(\.value)
        return order != order.sorted()
    }

    // MARK: Champs et libellés

    private static var otherLabel: String { L10n.tr("autres réglages") }

    private static var metaLabels: [(String, String)] {
        [("name", L10n.tr("titre")), ("description", L10n.tr("description")), ("sliders", L10n.tr("acquis d’apprentissage"))]
    }
    private static var momentLabels: [(String, String)] {
        [("title", L10n.tr("titre")), ("objectives", L10n.tr("objectifs")),
         ("intentions", L10n.tr("intentions pédagogiques")), ("notes", L10n.tr("notes"))]
    }
    private static var activityLabels: [(String, String)] {
        [("title", L10n.tr("titre")), ("description", L10n.tr("description")), ("instructions", L10n.tr("consignes")),
         ("duration", L10n.tr("durée")), ("type", L10n.tr("type d’apprentissage")), ("groupMode", L10n.tr("groupe")),
         ("teachingMode", L10n.tr("enseignement")), ("syncMode", L10n.tr("rythme")), ("locationMode", L10n.tr("modalité")),
         ("evaluationMode", L10n.tr("évaluation")), ("aias", "AIAS"), ("tools", L10n.tr("compétences")), ("outcomeIds", L10n.tr("acquis visés")), ("notes", L10n.tr("notes"))]
    }

    /// Libellés des champs modifiés, dans l’ordre de l’interface ; les autres clés comptent pour « autres réglages ».
    private static func changedLabels(_ old: [String: JSONValue], _ new: [String: JSONValue],
                                      labels: [(String, String)], ignoring: Set<String>) -> [String] {
        var result = labels.filter { key, _ in !ignoring.contains(key) && !same(old[key], new[key]) }.map(\.1)
        let known = Set(labels.map(\.0)).union(ignoring)
        if changedKey(old, new, ignoring: known) { result.append(otherLabel) }
        return result
    }

    private static func changedKey(_ old: [String: JSONValue], _ new: [String: JSONValue], ignoring: Set<String>) -> Bool {
        Set(old.keys).union(new.keys).contains { !ignoring.contains($0) && !same(old[$0], new[$0]) }
    }

    /// Une chaîne vide équivaut à un champ absent : l’assistant complète souvent les champs vides.
    private static func same(_ lhs: JSONValue?, _ rhs: JSONValue?) -> Bool {
        func normalized(_ value: JSONValue?) -> JSONValue? {
            switch value {
            case .string(let text)? where text.isEmpty: nil
            case .array(let items)? where items.isEmpty: nil
            default: value
            }
        }
        return normalized(lhs) == normalized(rhs)
    }

    private static func list(_ labels: [String]) -> String { labels.joined(separator: ", ") }

    static func name(of moment: Moment, index: Int) -> String {
        let title = moment["title"].trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? L10n.fmt("Moment %lld", index + 1) : quoted(title)
    }

    static func name(of activity: Activity, index: Int) -> String {
        for key in ["title", "description", "instructions"] {
            let text = activity[key].trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { return quoted(text) }
        }
        return L10n.fmt("Activité %lld", index + 1)
    }

    private static func quoted(_ text: String) -> String {
        L10n.isEnglish ? "“\(shortened(text))”" : "« \(shortened(text)) »"
    }

    private static func shortened(_ text: String, limit: Int = 60) -> String {
        let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
        return line.count > limit ? String(line.prefix(limit)).trimmingCharacters(in: .whitespaces) + "…" : line
    }
}
