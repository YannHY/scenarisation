import SwiftUI

// MARK: - Index léger des fichiers locaux du dossier des scénarios (Mac)

struct LocalScenarioFile: Identifiable, Hashable, Sendable {
    let url: URL
    let title: String
    let modified: Date
    let identity: SyncDocumentIdentity?

    var id: URL { url }
    var linked: Bool { identity != nil }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.url == rhs.url && lhs.modified == rhs.modified }
    func hash(into hasher: inout Hasher) { hasher.combine(url) }
}

private actor LocalScenarioIndexActor {
    private struct CacheEntry {
        let modified: Date
        let size: Int
        let file: LocalScenarioFile
    }
    /// Décodage léger : ne lit que le titre, l’identité de synchronisation et la validité de la structure,
    /// sans allouer les textes de tous les moments et activités.
    private struct Header: Decodable {
        struct Meta: Decodable { let name: String? }
        struct EmptyObject: Decodable {}
        let meta: Meta
        let sessions: [EmptyObject]
        let _scenarisationMac: SyncDocumentIdentity?
    }
    private var cache: [URL: CacheEntry] = [:]

    func load(_ folder: URL) throws -> [LocalScenarioFile] {
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
        let decoder = JSONDecoder()
        var next: [URL: CacheEntry] = [:]
        for url in urls where url.pathExtension.lowercased() == "json" {
            try Task.checkCancellation()
            guard let info = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]),
                  info.isRegularFile == true, let size = info.fileSize, size <= ScenarioImporter.limit else { continue }
            let modified = info.contentModificationDate ?? .distantPast
            if let cached = cache[url], cached.modified == modified, cached.size == size {
                next[url] = cached; continue
            }
            guard let data = try? Data(contentsOf: url),
                  let header = try? decoder.decode(Header.self, from: data) else { continue }
            let name = header.meta.name ?? ""
            let file = LocalScenarioFile(
                url: url,
                title: name.isEmpty ? L10n.tr("Sans titre") : name,
                modified: modified,
                identity: header._scenarisationMac
            )
            next[url] = CacheEntry(modified: modified, size: size, file: file)
        }
        cache = next
        return next.values.map(\.file).sorted { $0.modified > $1.modified }
    }
}

@MainActor
final class LocalFolderScanner: ObservableObject {
    @Published private(set) var files: [LocalScenarioFile] = []
    private let actor = LocalScenarioIndexActor()
    private var task: Task<Void, Never>?

    func reload() {
        task?.cancel()
        guard let folder = ScenarioFolder.current else { files = []; return }
        task = Task { [weak self, actor] in
            do {
                let loaded = try await actor.load(folder)
                try Task.checkCancellation()
                self?.files = loaded
            } catch {}
        }
    }
}

// MARK: - Barre latérale commune (Mac & iPad, inspirée d’Audience et de Voix)

struct LibrarySidebarCounts: Equatable {
    var all: Int = 0
    var favorites: Int = 0
    var shared: Int = 0
    var folders: [String: Int] = [:]
}

struct OrganizationSidebar: View {
    @ObservedObject var organization: OrganizationStore
    @Binding var selection: LibrarySidebarItem?
    let accountKey: String?
    let counts: LibrarySidebarCounts
    let tags: [(tag: String, count: Int)]
    let onDropOntoFolder: (String, [String]) -> Bool
    let onCreateFolder: () -> Void
    let onRenameFolder: (ScenarioOrgFolder) -> Void
    let onDeleteFolder: (ScenarioOrgFolder) -> Void

    @State private var dropTarget: String?

    private var folders: [ScenarioOrgFolder] { organization.visibleFolders(for: accountKey) }

    var body: some View {
        List(selection: $selection) {
            Section {
                collectionRow(.all, title: L10n.tr("Tous les scénarios"), count: counts.all)
                collectionRow(.favorites, title: L10n.tr("Favoris"), count: counts.favorites)
                if counts.shared > 0 {
                    collectionRow(.shared, title: L10n.tr("Partagés"), count: counts.shared)
                }
            }

            Section {
                ForEach(folders) { folder in
                    let count = counts.folders[folder.id] ?? 0
                    NavigationLink(value: LibrarySidebarItem.folder(folder.id)) {
                        HStack(spacing: 8) {
                            Image(systemName: dropTarget == folder.id ? "folder.fill" : "folder")
                                .foregroundStyle(folder.color.color)
                                .accessibilityHidden(true)
                            Text(folder.name).lineLimit(1)
                        }
                        .badge(count)
                    }
                    .listRowBackground(dropTarget == folder.id
                        ? RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.10))
                        : nil)
                    .dropDestination(for: String.self) { keys, _ in
                        dropTarget = nil
                        return onDropOntoFolder(folder.id, keys)
                    } isTargeted: { targeted in
                        if targeted { dropTarget = folder.id }
                        else if dropTarget == folder.id { dropTarget = nil }
                    }
                    .contextMenu {
                        Button { onRenameFolder(folder) } label: { Label("Renommer…", systemImage: "pencil") }
                        Menu {
                            ForEach(FolderColor.allCases) { color in
                                Button {
                                    organization.setFolderColor(folder.id, to: color)
                                } label: {
                                    if folder.color == color {
                                        Label(color.title, systemImage: "checkmark")
                                    } else {
                                        Text(color.title)
                                    }
                                }
                            }
                        } label: { Label("Couleur", systemImage: "paintpalette") }
                        Divider()
                        Button(role: .destructive) { onDeleteFolder(folder) } label: {
                            Label("Supprimer le dossier…", systemImage: "trash")
                        }
                        Divider()
                        Button(action: onCreateFolder) { Label("Nouveau dossier…", systemImage: "folder.badge.plus") }
                    }
                }
                if folders.isEmpty {
                    Button(action: onCreateFolder) {
                        Label("Nouveau dossier", systemImage: "folder.badge.plus")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                HStack {
                    Text("Dossiers")
                    Spacer()
                    Button(action: onCreateFolder) {
                        Image(systemName: "plus")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Nouveau dossier")
                    .accessibilityLabel("Nouveau dossier")
                }
                .contextMenu {
                    Button(action: onCreateFolder) { Label("Nouveau dossier…", systemImage: "folder.badge.plus") }
                }
            }

            if !tags.isEmpty {
                Section("Étiquettes") {
                    ForEach(tags, id: \.tag) { entry in
                        tagRow(entry.tag, count: entry.count)
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func collectionRow(_ item: LibrarySidebarItem, title: String, count: Int) -> some View {
        NavigationLink(value: item) {
            Label(title, systemImage: item.symbol).badge(count)
        }
    }

    /// Une étiquette est un filtre : un second clic/appui sur celle qui est active lève le filtre (comme Audience).
    private func tagRow(_ tag: String, count: Int) -> some View {
        let selected: Bool = {
            if case .tag(let current)? = selection { return OrganizationText.matches(current, tag) }
            return false
        }()
        return Button {
            selection = selected ? .all : .tag(tag)
        } label: {
            HStack {
                Label(tag, systemImage: "number")
                    .foregroundStyle(.primary)
                Spacer(minLength: 6)
                Text("\(count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(selected
            ? RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.11))
            : nil)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Barre de filtres (date, étiquette, tri)

struct LibraryFilterBar: View {
    @Binding var dateFilter: LibraryDateFilter
    @Binding var tagFilter: String?
    @Binding var sortOrder: LibrarySortOrder
    let availableTags: [(tag: String, count: Int)]
    var hasExternalFilters: Bool = false
    var onReset: (() -> Void)? = nil

    private var hasActive: Bool {
        dateFilter != .all || tagFilter != nil || hasExternalFilters
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    Picker("Période", selection: $dateFilter) {
                        ForEach(LibraryDateFilter.allCases) { period in
                            Text(period.label).tag(period)
                        }
                    }
                    .pickerStyle(.inline).labelsHidden()
                } label: {
                    Label(dateFilter == .all ? L10n.tr("Date") : dateFilter.label, systemImage: "calendar")
                        .font(.callout)
                }
                .menuStyle(.button).studioButtons().fixedSize()

                if !availableTags.isEmpty {
                    Menu {
                        Button {
                            tagFilter = nil
                        } label: {
                            if tagFilter == nil { Label("Toutes les étiquettes", systemImage: "checkmark") }
                            else { Text("Toutes les étiquettes") }
                        }
                        Divider()
                        ForEach(availableTags, id: \.tag) { entry in
                            let active = tagFilter.map { OrganizationText.matches($0, entry.tag) } ?? false
                            Button {
                                tagFilter = active ? nil : entry.tag
                            } label: {
                                if active { Label("\(entry.tag) (\(entry.count))", systemImage: "checkmark") }
                                else { Text("\(entry.tag) (\(entry.count))") }
                            }
                        }
                    } label: {
                        Label(tagFilter.map { "#\($0)" } ?? L10n.tr("Étiquette"), systemImage: "tag")
                            .font(.callout)
                    }
                    .menuStyle(.button).studioButtons().fixedSize()
                }

                Menu {
                    Picker("Trier par", selection: $sortOrder) {
                        ForEach(LibrarySortOrder.allCases) { order in
                            Text(order.label).tag(order)
                        }
                    }
                    .pickerStyle(.inline).labelsHidden()
                } label: {
                    Label(sortOrder.label, systemImage: "arrow.up.arrow.down")
                        .font(.callout)
                }
                .menuStyle(.button).studioButtons().fixedSize()

                if hasActive {
                    Button {
                        dateFilter = .all
                        tagFilter = nil
                        onReset?()
                    } label: {
                        Label("Réinitialiser", systemImage: "xmark.circle")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .padding(.leading, 4)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

// MARK: - Feuille de création / renommage de dossier

struct FolderEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let editing: ScenarioOrgFolder?
    let onSave: (String, FolderColor) throws -> Void

    @State private var name: String
    @State private var color: FolderColor
    @State private var error: String?
    @FocusState private var nameFocused: Bool

    init(editing: ScenarioOrgFolder? = nil, onSave: @escaping (String, FolderColor) throws -> Void) {
        self.editing = editing
        self.onSave = onSave
        _name = State(initialValue: editing?.name ?? "")
        _color = State(initialValue: editing?.color ?? .slate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nom") {
                    TextField("Ex. Histoire-géographie, Semestre 1…", text: $name)
                        .focused($nameFocused)
                        .onSubmit(save)
                }
                Section("Couleur de l’icône") {
                    HStack(spacing: 14) {
                        ForEach(FolderColor.allCases) { option in
                            Button { color = option } label: {
                                Circle()
                                    .fill(option.color)
                                    .frame(width: 24, height: 24)
                                    .overlay {
                                        if color == option {
                                            Image(systemName: "checkmark")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.title)
                            .accessibilityAddTraits(color == option ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
                if let error {
                    Section {
                        Text(error).foregroundStyle(.red).font(.callout)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(editing == nil ? L10n.tr("Nouveau dossier") : L10n.tr("Modifier le dossier"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? L10n.tr("Créer") : L10n.tr("Enregistrer"), action: save)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { nameFocused = true }
        }
        .desktopFrame(minWidth: 420, idealWidth: 440, minHeight: 280, idealHeight: 300)
    }

    private func save() {
        do {
            try onSave(name, color)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// MARK: - Feuille de classement d’un scénario (favori, dossier, étiquettes)

struct ScenarioOrganizationSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var organization: OrganizationStore
    let scenarioTitle: String
    let primaryKey: String
    let fallbacks: [String]
    let accountKey: String?
    let suggestedTags: [String]

    @State private var isFavorite: Bool
    @State private var folderID: String?
    @State private var tags: [String]
    @State private var newTagInput = ""
    @State private var showNewFolder = false
    @State private var error: String?

    init(organization: OrganizationStore, scenarioTitle: String, primaryKey: String,
         fallbacks: [String] = [], accountKey: String?, suggestedTags: [String] = []) {
        self.organization = organization
        self.scenarioTitle = scenarioTitle
        self.primaryKey = primaryKey
        self.fallbacks = fallbacks
        self.accountKey = accountKey
        self.suggestedTags = suggestedTags
        let current = organization.organization(for: primaryKey, fallbacks: fallbacks)
        _isFavorite = State(initialValue: current.isFavorite)
        _folderID = State(initialValue: current.folderID)
        _tags = State(initialValue: current.tags)
    }

    private var folders: [ScenarioOrgFolder] { organization.visibleFolders(for: accountKey) }
    private var unusedSuggestions: [String] {
        suggestedTags.filter { candidate in !tags.contains { OrganizationText.matches($0, candidate) } }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(scenarioTitle.isEmpty ? L10n.tr("Sans titre") : scenarioTitle)
                            .font(.headline)
                            .lineLimit(2)
                        Spacer(minLength: 8)
                        Button { isFavorite.toggle() } label: {
                            Image(systemName: isFavorite ? "star.fill" : "star")
                                .foregroundStyle(isFavorite ? Color.orange : .secondary)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.borderless)
                        .help(isFavorite ? "Retirer des favoris" : "Ajouter aux favoris")
                        .accessibilityLabel(isFavorite ? "Retirer des favoris" : "Ajouter aux favoris")
                        .accessibilityAddTraits(isFavorite ? .isSelected : [])
                    }
                }

                Section {
                    HStack(spacing: 8) {
                        Picker("Dossier", selection: $folderID) {
                            Text("Aucun dossier").tag(String?.none)
                            ForEach(folders) { folder in
                                Label { Text(folder.name) } icon: {
                                    Image(systemName: "folder.fill").foregroundStyle(folder.color.color)
                                }
                                .tag(String?.some(folder.id))
                            }
                        }
                        .labelsHidden()
                        Button { showNewFolder = true } label: {
                            Image(systemName: "folder.badge.plus")
                        }
                        .buttonStyle(.borderless)
                        .help("Nouveau dossier")
                        .accessibilityLabel("Nouveau dossier")
                    }
                } header: {
                    Label("Dossier", systemImage: "folder")
                }

                Section {
                    if !tags.isEmpty {
                        FlowLayout(spacing: 6) {
                            ForEach(tags, id: \.self) { tag in
                                HStack(spacing: 5) {
                                    Text("#\(tag)").font(.callout)
                                    Button {
                                        tags.removeAll { OrganizationText.matches($0, tag) }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(L10n.fmt("Retirer %@", tag))
                                }
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(StudioStyle.field, in: Capsule())
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    HStack(spacing: 8) {
                        TextField("Ajouter une étiquette…", text: $newTagInput)
                            .onSubmit(addTypedTags)
                            .help("Séparez plusieurs étiquettes par des virgules (12 maximum).")
                        Button(action: addTypedTags) { Image(systemName: "plus") }
                            .buttonStyle(.borderless)
                            .help("Ajouter l’étiquette")
                            .accessibilityLabel("Ajouter l’étiquette")
                            .disabled(newTagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    if !unusedSuggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Étiquettes existantes").font(.caption).foregroundStyle(.secondary)
                            FlowLayout(spacing: 6) {
                                ForEach(unusedSuggestions.prefix(12), id: \.self) { suggestion in
                                    Button {
                                        tags = OrganizationText.tags(tags + [suggestion])
                                    } label: {
                                        Label(suggestion, systemImage: "plus")
                                            .font(.caption)
                                            .padding(.horizontal, 9).padding(.vertical, 4)
                                            .background(StudioStyle.field, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                } header: {
                    Label("Étiquettes", systemImage: "tag")
                }

                if let error {
                    Section { Text(error).foregroundStyle(.red).font(.callout) }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Classer")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        addTypedTags()
                        let next = ItemOrganization(folderID: folderID, isFavorite: isFavorite, tags: tags)
                        organization.setOrganization(next, for: primaryKey, removingFallbacks: fallbacks)
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showNewFolder) {
            FolderEditorSheet { name, color in
                let created = try organization.createFolder(name: name, color: color, accountKey: accountKey)
                folderID = created.id
            }
        }
        .desktopFrame(minWidth: 460, idealWidth: 500, minHeight: 420, idealHeight: 480)
    }

    private func addTypedTags() {
        let parsed = OrganizationText.tags(from: newTagInput)
        guard !parsed.isEmpty else { return }
        tags = OrganizationText.tags(tags + parsed)
        newTagInput = ""
    }
}

// MARK: - Étiquettes et pastilles réutilisables sur les cartes/lignes

struct ScenarioTagChips: View {
    let tags: [String]
    let activeTag: String?
    var limit: Int = 4
    let onTap: (String) -> Void

    var body: some View {
        if !tags.isEmpty {
            FlowLayout(spacing: 5) {
                ForEach(Array(tags.prefix(limit)), id: \.self) { tag in
                    let active = activeTag.map { OrganizationText.matches($0, tag) } ?? false
                    Button { onTap(tag) } label: {
                        Text("#\(tag)")
                            .font(.caption.weight(active ? .semibold : .regular))
                            .foregroundStyle(active ? Color.platformSurface : .secondary)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(active ? Color.primary : StudioStyle.field, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
                if tags.count > limit {
                    Text("+\(tags.count - limit)")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 4)
                }
            }
        }
    }
}

struct FolderPillBadge: View {
    let folder: ScenarioOrgFolder
    var onTap: (() -> Void)? = nil

    var body: some View {
        let content = HStack(spacing: 5) {
            Circle().fill(folder.color.color).frame(width: 7, height: 7)
            Text(folder.name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(StudioStyle.field, in: Capsule())

        if let onTap {
            Button(action: onTap) { content }.buttonStyle(.plain)
        } else {
            content
        }
    }
}
