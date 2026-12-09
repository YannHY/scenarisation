import SwiftUI
import os

struct CompetencyCatalog: Decodable, Sendable {
    struct Framework: Decodable, Identifiable, Sendable {
        let id: String
        let labelFr: String
        let labelEn: String?
        let groups: [Group]
        let sourceUrl: String
        var localizedLabel: String { L10n.pick(fr: labelFr, en: labelEn) }
    }
    struct Group: Decodable, Identifiable, Sendable {
        let id: String
        let labelFr: String
        let labelEn: String?
        let sourceUrl: String
        var localizedLabel: String { L10n.pick(fr: labelFr, en: labelEn) }
    }
    struct Competency: Decodable, Identifiable, Sendable {
        let id: String
        let frameworkId: String
        let groupId: String
        let code: String
        let labelFr: String
        let labelEn: String?
        let aliases: [String]?
        let descriptionFr: String
        let descriptionEn: String?
        let sourceUrl: String
        var localizedLabel: String { L10n.pick(fr: labelFr, en: labelEn) }
        var localizedDescription: String { L10n.pick(fr: descriptionFr, en: descriptionEn) }
    }
    struct DomainSection: Identifiable {
        let framework: Framework
        let group: Group
        let competencies: [Competency]
        var id: String { framework.id + ":" + group.id }
    }
    private struct SearchEntry: Sendable {
        let text: String
        let words: Set<String>
    }
    private final class SearchIndexCache: Sendable {
        private let entries = OSAllocatedUnfairLock<[String: SearchEntry]?>(initialState: nil)

        func index(for catalog: CompetencyCatalog) -> [String: SearchEntry] {
            if let existing = entries.withLock({ $0 }) { return existing }
            var built: [String: SearchEntry] = [:]
            built.reserveCapacity(catalog.competencies.count)
            for item in catalog.competencies {
                let framework = catalog.frameworksByID[item.frameworkId]
                let group = catalog.groupsByKey["\(item.frameworkId):\(item.groupId)"]
                let text = CompetencyCatalog.normalized([
                    item.id, item.code, item.labelFr, item.labelEn ?? "", item.descriptionFr, item.descriptionEn ?? "",
                    (item.aliases ?? []).joined(separator: " "), framework?.labelFr ?? "", framework?.labelEn ?? "",
                    group?.labelFr ?? "", group?.labelEn ?? ""
                ].joined(separator: " "))
                let words = Set(text.split { !$0.isLetter && !$0.isNumber }.map(String.init))
                built[item.id] = SearchEntry(text: text, words: words)
            }
            let snapshot = built
            entries.withLock { $0 = snapshot }
            return snapshot
        }
    }

    let frameworks: [Framework]
    let competencies: [Competency]
    private let competenciesByID: [String: Competency]
    private let frameworksByID: [String: Framework]
    private let groupsByKey: [String: Group]
    private let searchCache = SearchIndexCache()

    private enum CodingKeys: String, CodingKey { case frameworks, competencies }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let frameworks = try container.decode([Framework].self, forKey: .frameworks)
        let competencies = try container.decode([Competency].self, forKey: .competencies)
        self.frameworks = frameworks
        self.competencies = competencies
        self.competenciesByID = Dictionary(competencies.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.frameworksByID = Dictionary(frameworks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var groups: [String: Group] = [:]
        for framework in frameworks {
            for group in framework.groups { groups["\(framework.id):\(group.id)"] = group }
        }
        self.groupsByKey = groups
    }

    func competency(id: String) -> Competency? { competenciesByID[id] }

    func matching(frameworkID: String = "", groupID: String = "", search: String = "",
                  selectedIDs: Set<String>? = nil) -> [Competency] {
        let terms = Self.normalized(search).split(whereSeparator: \.isWhitespace).map(String.init)
        let index = terms.isEmpty ? nil : searchCache.index(for: self)
        return competencies.filter { item in
            guard (frameworkID.isEmpty || item.frameworkId == frameworkID),
                  (groupID.isEmpty || item.groupId == groupID),
                  selectedIDs.map({ $0.contains(item.id) }) ?? true else { return false }
            guard !terms.isEmpty, let entry = index?[item.id] else { return true }
            return terms.allSatisfy { term in
                // Les sigles courts (IA, AI…) ne doivent pas correspondre à un fragment de mot.
                term.count <= 2 && term.allSatisfy(\.isLetter) ? entry.words.contains(term) : entry.text.contains(term)
            }
        }
    }

    func sections(for items: [Competency]) -> [DomainSection] {
        let byFramework = Dictionary(grouping: items, by: \.frameworkId)
        return frameworks.flatMap { framework in
            let byGroup = Dictionary(grouping: byFramework[framework.id] ?? [], by: \.groupId)
            return framework.groups.compactMap { group -> DomainSection? in
                guard let items = byGroup[group.id], !items.isEmpty else { return nil }
                return DomainSection(framework: framework, group: group, competencies: items)
            }
        }
    }

    func shortLabel(for item: Competency) -> String {
        // Florimont recommence sa numérotation dans chacun des trois domaines.
        let scope = item.frameworkId == "florimont"
            ? groupsByKey["\(item.frameworkId):\(item.groupId)"]?.localizedLabel
            : frameworksByID[item.frameworkId]?.localizedLabel
        return "\(scope ?? item.frameworkId) \(item.code)"
    }

    func context(for item: Competency) -> String {
        guard let framework = frameworksByID[item.frameworkId] else { return item.frameworkId }
        return [framework.localizedLabel, groupsByKey["\(item.frameworkId):\(item.groupId)"]?.localizedLabel]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private static let frLocale = Locale(identifier: "fr_FR")

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: frLocale)
            .replacingOccurrences(of: "’", with: "'")
    }
    static let bundled: Result<CompetencyCatalog, Error> = Result {
        guard let url = Bundle.module.url(forResource: "competencies", withExtension: "json") else {
            throw ScenarioError.invalid(L10n.tr("Le catalogue de compétences est absent de l’application."))
        }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
}

struct SchoolCatalog: Decodable, Sendable {
    struct Option: Decodable, Sendable {
        let value: String
        let labels: [String: String]
        var choice: Choice { Choice(value, labels[L10n.language] ?? labels["fr"] ?? value) }
    }
    let systems: [Option]
    let levels: [String: [Option]]
    static let bundled: Result<SchoolCatalog, Error> = Result {
        guard let url = Bundle.module.url(forResource: "schools", withExtension: "json") else {
            throw ScenarioError.invalid(L10n.tr("Le catalogue des niveaux scolaires est absent de l’application."))
        }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
}

struct SchoolPicker: View {
    @Binding var scenario: Scenario
    private func field(_ key: String) -> Binding<String> {
        Binding(get: { scenario.meta[key]?.string ?? "" }, set: {
            scenario.meta[key] = .string($0)
            if key == "schoolSystem" { scenario.meta["schoolLevel"] = .string("") }
        })
    }
    var body: some View {
        switch SchoolCatalog.bundled {
        case .failure(let error): Text(error.localizedDescription).foregroundStyle(.red)
        case .success(let catalog):
            ChoicePicker(title: L10n.tr("Système scolaire"), selection: field("schoolSystem"),
                         choices: [Choice("", L10n.tr("À définir"))] + catalog.systems.map(\.choice))
            ChoicePicker(title: L10n.tr("Niveau"), selection: field("schoolLevel"), choices: [Choice("", L10n.tr("À définir"))] +
                         (catalog.levels[field("schoolSystem").wrappedValue] ?? []).map(\.choice))
                .disabled(field("schoolSystem").wrappedValue.isEmpty)
        }
    }
}

struct CompetencyPicker: View {
    @Binding var activity: Activity
    @State private var showPicker = false
    private var selected: [String] { (activity.fields["tools"]?.array ?? []).map(\.string) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Compétences").font(.headline)
                Spacer()
                Button("Choisir") { showPicker = true }
            }
            CompetencyTags(activity: $activity)
            if selected.isEmpty { Text("Aucune compétence sélectionnée.").foregroundStyle(.secondary).font(.callout) }
        }
        .sheet(isPresented: $showPicker) { CompetencySheet(activity: $activity) }
    }
}

struct CompetencySheet: View {
    @Binding var activity: Activity
    @Environment(\.dismiss) private var dismiss
    @State private var framework = ""
    @State private var domain = ""
    @State private var search = ""
    @State private var selectionOnly = false
    private var selectedIDs: Set<String> { Set((activity.fields["tools"]?.array ?? []).map(\.string)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Choisir les compétences").font(.title2.bold())
            switch CompetencyCatalog.bundled {
            case .failure(let error): Text(error.localizedDescription).foregroundStyle(.red)
            case .success(let catalog):
                filters(catalog)
                HStack(spacing: 6) {
                    FA(name: "investigate").foregroundStyle(.secondary)
                    TextField("Rechercher par mot-clé, domaine ou code", text: $search).textFieldStyle(.plain)
                        .accessibilityLabel("Rechercher une compétence par mot-clé, domaine ou code")
                    if !search.isEmpty {
                        Button { search = "" } label: { FA(name: "close").foregroundStyle(.secondary) }
                            .buttonStyle(.plain).help("Effacer la recherche").accessibilityLabel("Effacer la recherche")
                    }
                }.padding(.horizontal, 10).padding(.vertical, 7)
                    .background(StudioStyle.field, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                results(catalog)
            }
            HStack {
                Text("\(selectedIDs.count) compétence(s) sélectionnée(s)").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Terminé") { dismiss() }.keyboardShortcut(.defaultAction).studioButtons(prominent: true)
            }
        }.padding(24).desktopFrame(minWidth: 720, idealWidth: 800, minHeight: 580, idealHeight: 680)
            .onChange(of: framework) { _, _ in domain = "" }
    }

    private func filters(_ catalog: CompetencyCatalog) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Référentiel", selection: $framework) {
                Text("Tous les référentiels").tag("")
                ForEach(catalog.frameworks) { Text($0.localizedLabel).tag($0.id) }
            }
            Picker("Domaine", selection: $domain) {
                Text("Tous les domaines").tag("")
                ForEach(catalog.frameworks.first { $0.id == framework }?.groups ?? []) { group in
                    Text(group.localizedLabel).tag(group.id)
                }
            }.disabled(framework.isEmpty)
        }
    }

    private func results(_ catalog: CompetencyCatalog) -> some View {
        let items = catalog.matching(frameworkID: framework, groupID: domain, search: search,
                                     selectedIDs: selectionOnly ? selectedIDs : nil)
        let sections = catalog.sections(for: items)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(items.count) résultat(s)").foregroundStyle(.secondary)
                Spacer()
                Toggle("Afficher la sélection", isOn: $selectionOnly).checkboxStyle()
                if !framework.isEmpty || !domain.isEmpty || !search.isEmpty || selectionOnly {
                    Button("Réinitialiser") { framework = ""; domain = ""; search = ""; selectionOnly = false }
                }
            }.font(.callout)
            List {
                ForEach(sections) { section in
                    Section {
                        ForEach(section.competencies) { item in competencyRow(item, catalog: catalog) }
                    } header: {
                        VStack(alignment: .leading, spacing: 3) {
                            if framework.isEmpty { Text(section.framework.localizedLabel).font(.caption).foregroundStyle(.secondary) }
                            Text(section.group.localizedLabel).font(.callout.weight(.semibold)).foregroundStyle(.primary)
                        }.textCase(nil).padding(.vertical, 6)
                    }
                }
            }
            .plainInsetList()
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                if items.isEmpty {
                    ContentUnavailableView {
                        Label("Aucune compétence trouvée", systemImage: "magnifyingglass")
                    } description: {
                        Text(selectionOnly ? LocalizedStringKey("Modifiez les filtres ou désactivez « Afficher la sélection ».") : LocalizedStringKey("Essayez un autre mot-clé ou élargissez les filtres."))
                    }
                }
            }
        }
    }

    private func competencyRow(_ item: CompetencyCatalog.Competency, catalog: CompetencyCatalog) -> some View {
        Toggle(isOn: Binding(get: { selectedIDs.contains(item.id) }, set: { enabled in
            var tools = activity.fields["tools"]?.array ?? []
            tools.removeAll { $0 == .string(item.id) }
            if enabled { tools.append(.string(item.id)) }
            activity.fields["tools"] = .array(tools)
        })) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.code).font(.caption.monospaced()).foregroundStyle(.secondary)
                Text(item.localizedLabel).fixedSize(horizontal: false, vertical: true)
                if !item.localizedDescription.isEmpty {
                    Text(item.localizedDescription).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                        .help(item.localizedDescription)
                }
            }.padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }
        .checkboxStyle()
        .accessibilityLabel("\(catalog.context(for: item)), \(item.code), \(item.localizedLabel)")
    }
}
