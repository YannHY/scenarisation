import SwiftUI
#if os(macOS)
import AppKit
#endif

struct DocumentSyncLabel: View {
    let identity: SyncDocumentIdentity?
    @ObservedObject var workspace: SiteSyncWorkspace
    var body: some View {
        let record = identity.flatMap { $0.accountKey == workspace.account.key ? workspace.record($0.id) : nil }
        Label(record?.status.label ?? L10n.tr("Synchroniser"), systemImage: record?.status.symbol ?? "icloud")
    }
}

/// Rapproche la fenêtre et sa copie suivie : la saisie est regroupée avant d’être écrite dans la copie
/// locale, puis envoyée sur le site quelques secondes plus tard ; une version reçue du site (ou d’un
/// collègue) revient dans la fenêtre, fusionnée avec ce qui a été saisi entre-temps.
struct DocumentSyncObserver: View {
    @Binding var document: ScenarioDocument
    @Binding var checkpoint: Scenario
    @ObservedObject var workspace: SiteSyncWorkspace
    var collaboration: CollaborationSession? = nil
    var online = false
    /// Demande un enregistrement immédiat avant d’ouvrir la feuille de synchronisation.
    var flushTrigger = false
    /// Vrai lorsque le scénario est partagé avec ce compte en consultation seule.
    var readOnly: Binding<Bool>? = nil
    let onError: (String) -> Void
    @State private var stageTask: Task<Void, Never>?
    @State private var syncTask: Task<Void, Never>?

    private struct PresenceTarget: Hashable { let record: UUID?; let remote: Int?; let online: Bool }
    private var identity: SyncDocumentIdentity? {
        document.syncIdentity.flatMap { $0.accountKey == workspace.account.key ? $0 : nil }
    }
    private var recordVersion: UInt64 {
        identity.map { workspace.recordVersion(for: $0.id) } ?? 0
    }

    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .onAppear {
                stage(persistAsync: false)
                updateReadOnly()
                scheduleSync()
            }
            .onDisappear {
                stageTask?.cancel(); stageTask = nil
                syncTask?.cancel(); syncTask = nil
                flushStage(persistAsync: false)
                readOnly?.wrappedValue = false
            }
            .onChange(of: flushTrigger) { _, active in
                if active { flushStage(persistAsync: false) }
            }
            .onChange(of: document.scenario) { _, current in
                guard current != checkpoint else { return }
                scheduleStageAndSync()
            }
            .onChange(of: recordVersion) { _, _ in
                reconcileFromWorkspace()
                updateReadOnly()
            }
            .task(id: PresenceTarget(record: identity?.id, remote: identity.flatMap { workspace.record($0.id)?.remoteID },
                                     online: online)) {
                guard let collaboration, online, let id = identity?.id, workspace.record(id)?.remoteID != nil else { return }
                await collaboration.run(workspace: workspace, recordID: id)
            }
    }

    private func updateReadOnly() {
        let value = identity.flatMap { workspace.record($0.id)?.isReadOnly } ?? false
        if let readOnly, readOnly.wrappedValue != value { readOnly.wrappedValue = value }
    }

    /// Regroupe les frappes avant d’écrire la copie locale (400 ms) puis de synchroniser (1 s ou 3 s).
    private func scheduleStageAndSync() {
        stageTask?.cancel()
        stageTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            flushStage(persistAsync: true)
        }
        scheduleSync()
    }

    private func scheduleSync() {
        syncTask?.cancel()
        guard let identity, workspace.record(identity.id) != nil else { return }
        let recordID = identity.id
        let delay: Double = collaboration?.shared == true ? 1 : 3
        syncTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, SiteAccountModel.shared.networkAvailable else { return }
            flushStage(persistAsync: true)
            // Un envoi n’est jamais interrompu à mi-chemin : il s’exécute hors de cette tâche annulable.
            Task { await workspace.synchronizeAutomatically(recordID) }
        }
    }

    /// À l’ouverture, la fenêtre doit correspondre à la copie suivie.
    private func stage(persistAsync: Bool) {
        guard let identity, workspace.record(identity.id) != nil else { return }
        do {
            try workspace.stage(identity, scenario: document.scenario, previous: checkpoint, persistAsync: persistAsync)
            checkpoint = document.scenario
        } catch { onError(error.localizedDescription) }
    }

    private func flushStage(persistAsync: Bool) {
        stageTask?.cancel(); stageTask = nil
        guard let identity, let stored = workspace.record(identity.id)?.local else { return }
        if stored == document.scenario { checkpoint = stored; return }
        if stored != checkpoint {
            reconcileFromWorkspace(persistAsync: persistAsync)
            return
        }
        do {
            let previous = checkpoint
            try workspace.stage(identity, scenario: document.scenario, previous: previous, persistAsync: persistAsync)
            collaboration?.noteLocalChange(from: previous, to: document.scenario)
            checkpoint = document.scenario
        } catch { onError(error.localizedDescription) }
    }

    private func reconcileFromWorkspace(persistAsync: Bool = true) {
        guard let identity, let stored = workspace.record(identity.id)?.local else { return }
        if stored == document.scenario { checkpoint = stored; return }
        if stored != checkpoint {
            // La copie a changé hors de cette fenêtre : modifications du site ou d’un collègue.
            stageTask?.cancel(); stageTask = nil
            let next = document.scenario == checkpoint ? stored
                : ScenarioMerge.merge(base: checkpoint, local: document.scenario, remote: stored).scenario
            checkpoint = stored
            document.scenario = next
            if next != stored {
                do {
                    try workspace.stage(identity, scenario: next, previous: stored, persistAsync: persistAsync)
                    checkpoint = next
                } catch { onError(error.localizedDescription) }
            }
        }
    }
}

struct SiteAccountView: View {
    @ObservedObject var model: SiteAccountModel = .shared

    var body: some View {
        SiteLibraryShellView(model: model, workspace: model.workspace)
            .desktopFrame(minWidth: 760, minHeight: 520)
            .onAppear {
                // Avec la navigation au clavier, le premier bouton de la liste recevrait d’office le cadre de focus.
#if os(macOS)
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(250))
                    let window = NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("site-account") == true } ?? NSApp.keyWindow
                    window?.makeFirstResponder(nil)
                }
#endif
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let message = model.auth.storageMessage {
                    Label(message, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.vertical, 10)
                        .background(.bar)
                }
            }
            .alert("Mon compte", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
                Button("Fermer") { model.message = nil }
            } message: { Text(model.message ?? "") }
    }
}

private struct SiteConnectionButton: View {
    @ObservedObject var model: SiteAccountModel
    var body: some View {
        HStack(spacing: 12) {
            if model.action == .connecting {
                ProgressView().controlSize(.small)
                Text("Connexion dans le navigateur…").font(.callout).foregroundStyle(.secondary)
                Button("Annuler") { model.cancelConnection() }
            } else if model.action == .disconnecting {
                ProgressView().controlSize(.small)
                Text("Déconnexion…").foregroundStyle(.secondary)
            } else {
                Button(model.user == nil ? LocalizedStringKey("Se connecter à Scénarisation") : LocalizedStringKey("Reconnecter mon compte")) { model.connect() }
                    .studioButtons(prominent: true).disabled(model.busy)
            }
        }
    }
}

/// Menu « Compte » de la barre d’outils : les actions suivent l’état de la session.
private struct SiteAccountMenu: View {
    @ObservedObject var model: SiteAccountModel
    var locked = false
    /// Envoi ou actualisation en cours : publié par l’espace de travail, que ce menu n’observe pas.
    var syncing = false
    var body: some View {
        let unavailable = model.busy || locked
        let state = AccountState(model, syncing: syncing)
        Menu {
            if let user = model.user {
                Section {
                    Text(user.username)
                    Label(state.status, systemImage: state.menuSymbol)
                }
            }
            Link("Ouvrir scenarisation.eu", destination: URL(string: "https://scenarisation.eu/profile.php")!)
            Divider()
            if model.workspace != nil && model.auth.connected {
                Button("Se déconnecter") { model.disconnect() }.disabled(unavailable)
            } else {
                Button(model.user == nil ? LocalizedStringKey("Se connecter à Scénarisation") : LocalizedStringKey("Reconnecter mon compte")) { model.connect() }
                    .disabled(unavailable)
            }
        } label: {
            Label {
                Text("Compte")
            } icon: {
                // Pastille d’état : verte une fois synchronisé, bleue pendant l’échange, orange si la session est perdue.
                Image(systemName: state.symbol)
                    .symbolRenderingMode(state.badge == nil ? .monochrome : .palette)
                    .foregroundStyle(state.badge ?? .primary, .primary)
            }
        }
        .help(model.user.map { "\($0.username) · \(state.status)" } ?? L10n.tr("Se connecter à Scénarisation"))
        .accessibilityValue(state.status)
    }
}

/// État du compte affiché par l’icône de la barre d’outils et en tête de son menu.
private struct AccountState {
    let symbol: String
    let menuSymbol: String
    let badge: Color?
    let status: String

    @MainActor init(_ model: SiteAccountModel, syncing: Bool) {
        if model.user == nil {
            symbol = "person.crop.circle"; menuSymbol = "person.crop.circle"; badge = nil
            status = L10n.tr("Non connecté")
        } else if !model.auth.connected {
            symbol = "person.crop.circle.badge.exclamationmark"; menuSymbol = "exclamationmark.triangle"; badge = .orange
            status = L10n.tr("Session déconnectée · copies locales disponibles")
        } else if model.action != .idle || syncing {
            symbol = "person.crop.circle.badge.clock"; menuSymbol = "arrow.triangle.2.circlepath"; badge = .accentColor
            status = L10n.tr("Synchronisation en cours…")
        } else {
            symbol = "person.crop.circle.badge.checkmark"; menuSymbol = "checkmark.circle"; badge = .green
            status = L10n.tr("Connecté à scenarisation.eu · synchronisé")
        }
    }
}

private struct SiteLibraryRefreshID: Hashable {
    let workspace: ObjectIdentifier?
    let available: Bool
}

private struct LibraryUnifiedEntry: Identifiable {
    let id: String
    let title: String
    let modified: Date
    let primaryKey: String
    let fallbacks: [String]
    let localFile: LocalScenarioFile?
    let record: SiteSyncRecord?
    let summary: SiteDesignSummary?

    var shared: Bool { summary?.shared == true || summary?.sharedWithMe == true }
    var sharedWithMe: Bool { summary?.sharedWithMe == true }
    var isOnDevice: Bool { localFile != nil || record != nil }
}

private enum LibrarySourceFilter: String, CaseIterable, Identifiable {
    case all, local, remote
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: L10n.tr("Tous")
        case .local: L10n.fmt("Sur %@", Platform.thisDevice)
        case .remote: L10n.tr("Sur le site")
        }
    }
}

private struct WorkspaceObserverState: Equatable {
    var records: [SiteSyncRecord] = []
    var remoteDesigns: [SiteDesignSummary] = []
    var syncing: Set<UUID> = []
    var refreshing = false
}

private struct WorkspaceObserverBridge: View {
    @ObservedObject var workspace: SiteSyncWorkspace
    @Binding var state: WorkspaceObserverState

    private var snapshot: WorkspaceObserverState {
        WorkspaceObserverState(records: workspace.records, remoteDesigns: workspace.remoteDesigns,
                               syncing: workspace.syncing, refreshing: workspace.refreshing)
    }

    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .onAppear { state = snapshot }
            .onChange(of: snapshot) { _, next in state = next }
    }
}

private struct OrganizeTarget: Identifiable {
    let id: String
    let title: String
    let primaryKey: String
    let fallbacks: [String]
}

private struct SiteLibraryShellView: View {
    @ObservedObject var model: SiteAccountModel
    let workspace: SiteSyncWorkspace?
    @ObservedObject private var organization = OrganizationStore.shared
    @StateObject private var scanner = LocalFolderScanner()
    @State private var wsState = WorkspaceObserverState()

    @State private var sidebarSelection: LibrarySidebarItem? = .all
    @State private var search = ""
    @State private var dateFilter: LibraryDateFilter = .all
    @State private var tagFilter: String? = nil
    @State private var sortOrder: LibrarySortOrder = .recent
    @State private var sourceFilter: LibrarySourceFilter = .all

    @State private var opening: Int?
    @State private var examining: UUID?
    @State private var removingRecord: SiteSyncRecord?
    @State private var removingRemote: SiteDesignSummary?
    @State private var removingFile: LocalScenarioFile?
    @State private var deleting: Set<String> = []

    @State private var creatingFolder = false
    @State private var editingFolder: ScenarioOrgFolder?
    @State private var deletingFolder: ScenarioOrgFolder?
    @State private var organizingTarget: OrganizeTarget?

    private var accountKey: String? { workspace?.account.key }

    private var allEntries: [LibraryUnifiedEntry] {
        var result: [LibraryUnifiedEntry] = []
        var usedRecordIDs = Set<UUID>()
        var usedRemoteIDs = Set<Int>()
        let recordsByID = Dictionary(wsState.records.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let remotesByID = Dictionary(wsState.remoteDesigns.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // Lu une seule fois : `ScenarioFolder.current` interroge le disque.
        let root = ScenarioFolder.current

        // 1. Fichiers locaux du dossier des scénarios
        for file in scanner.files {
            let record = file.identity.flatMap { $0.accountKey == accountKey ? recordsByID[$0.id] : nil }
            let remoteID = record?.remoteID
            let summary = remoteID.flatMap { remotesByID[$0] }
            if let record { usedRecordIDs.insert(record.id) }
            if let remoteID { usedRemoteIDs.insert(remoteID) }
            let siteDate = summary.flatMap { SiteLibraryDate.parse($0.updatedAt) } ?? .distantPast
            let keys = OrganizationStore.keys(remoteID: remoteID, syncIdentity: file.identity,
                                              fileURL: file.url, accountKey: accountKey, root: root)
            result.append(LibraryUnifiedEntry(
                id: "file-\(file.url.standardizedFileURL.path)",
                title: file.title,
                modified: max(file.modified, siteDate),
                primaryKey: keys.primary,
                fallbacks: keys.fallbacks,
                localFile: file,
                record: record,
                summary: summary
            ))
        }

        // 2. Scénarios suivis dans le compte (sans fichier local dans ScenarioFolder)
        if let workspace {
            for record in wsState.records where !usedRecordIDs.contains(record.id) {
                let summary = record.remoteID.flatMap { remotesByID[$0] }
                if let remoteID = record.remoteID { usedRemoteIDs.insert(remoteID) }
                let identity = SyncDocumentIdentity(id: record.id, accountKey: workspace.account.key)
                let keys = OrganizationStore.keys(remoteID: record.remoteID, syncIdentity: identity,
                                                  fileURL: nil, accountKey: workspace.account.key, root: root)
                let date = max(record.lastSyncedAt ?? .distantPast,
                               summary.flatMap { SiteLibraryDate.parse($0.updatedAt) } ?? .distantPast)
                result.append(LibraryUnifiedEntry(
                    id: "rec-\(record.id.uuidString)",
                    title: record.local.name.isEmpty ? L10n.tr("Sans titre") : record.local.name,
                    modified: date,
                    primaryKey: keys.primary,
                    fallbacks: keys.fallbacks,
                    localFile: nil,
                    record: record,
                    summary: summary
                ))
            }

            // 3. Scénarios uniquement sur le site
            for summary in wsState.remoteDesigns where !usedRemoteIDs.contains(summary.id) {
                let key = OrganizationStore.remoteKey(accountKey: workspace.account.key, remoteID: summary.id)
                result.append(LibraryUnifiedEntry(
                    id: "remote-\(summary.id)",
                    title: summary.title.isEmpty ? L10n.tr("Sans titre") : summary.title,
                    modified: SiteLibraryDate.parse(summary.updatedAt) ?? .distantPast,
                    primaryKey: key,
                    fallbacks: [],
                    localFile: nil,
                    record: nil,
                    summary: summary
                ))
            }
        }

        return result
    }

    private func org(of entry: LibraryUnifiedEntry) -> ItemOrganization {
        organization.organization(for: entry.primaryKey, fallbacks: entry.fallbacks)
    }

    // `allEntries` n’est calculé qu’une fois par affichage (dans `body`), puis transmis.
    private func sidebarCounts(_ entries: [LibraryUnifiedEntry]) -> LibrarySidebarCounts {
        var counts = LibrarySidebarCounts()
        counts.all = entries.count
        for entry in entries {
            let itemOrg = org(of: entry)
            if itemOrg.isFavorite { counts.favorites += 1 }
            if entry.shared { counts.shared += 1 }
            if let fid = itemOrg.folderID { counts.folders[fid, default: 0] += 1 }
        }
        return counts
    }

    private func availableTags(_ entries: [LibraryUnifiedEntry]) -> [(tag: String, count: Int)] {
        organization.allTags(for: entries.map { ($0.primaryKey, $0.fallbacks) })
    }

    private var activeTagSelection: String? {
        if let tagFilter { return tagFilter }
        if case .tag(let sidebarTag)? = sidebarSelection { return sidebarTag }
        return nil
    }

    private func filteredEntries(_ all: [LibraryUnifiedEntry]) -> [LibraryUnifiedEntry] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let entries = all.filter { entry in
            let itemOrg = org(of: entry)
            switch sidebarSelection ?? .all {
            case .all: break
            case .favorites: if !itemOrg.isFavorite { return false }
            case .shared: if !entry.shared { return false }
            case .folder(let id): if itemOrg.folderID != id { return false }
            case .tag(let tag):
                if !itemOrg.tags.contains(where: { OrganizationText.matches($0, tag) }) { return false }
            }
            if let tagFilter, !itemOrg.tags.contains(where: { OrganizationText.matches($0, tagFilter) }) {
                return false
            }
            if !dateFilter.matches(entry.modified) { return false }
            switch sourceFilter {
            case .all: break
            case .local: if !entry.isOnDevice { return false }
            case .remote: if entry.summary == nil { return false }
            }
            if !query.isEmpty {
                let folderName = organization.folder(id: itemOrg.folderID)?.name ?? ""
                let fields = [entry.title, folderName, entry.summary?.owner ?? ""] + itemOrg.tags
                if !OrganizationText.matchesQuery(search, in: fields) { return false }
            }
            return true
        }
        return entries.sorted { lhs, rhs in
            switch sortOrder {
            case .recent:
                if lhs.modified != rhs.modified { return lhs.modified > rhs.modified }
            case .oldest:
                if lhs.modified != rhs.modified { return lhs.modified < rhs.modified }
            case .title:
                let order = lhs.title.localizedStandardCompare(rhs.title)
                if order != .orderedSame { return order == .orderedAscending }
            }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }

    private var headerTitle: String {
        switch sidebarSelection ?? .all {
        case .all: L10n.tr("Tous les scénarios")
        case .favorites: L10n.tr("Favoris")
        case .shared: L10n.tr("Partagés")
        case .folder(let id): organization.folder(id: id)?.name ?? L10n.tr("Dossier")
        case .tag(let tag): "#\(tag)"
        }
    }

    private var activeFolder: ScenarioOrgFolder? {
        if case .folder(let id)? = sidebarSelection { return organization.folder(id: id) }
        return nil
    }

    var body: some View {
        let entries = allEntries
        let tags = availableTags(entries)
        NavigationSplitView {
            OrganizationSidebar(
                organization: organization,
                selection: $sidebarSelection,
                accountKey: accountKey,
                counts: sidebarCounts(entries),
                tags: tags,
                onDropOntoFolder: { folderID, keys in
                    guard !keys.isEmpty else { return false }
                    for key in keys {
                        if let entry = entries.first(where: { $0.primaryKey == key }) {
                            organization.move(entry.primaryKey, fallbacks: entry.fallbacks, to: folderID)
                        } else {
                            organization.move(key, to: folderID)
                        }
                    }
                    return true
                },
                onCreateFolder: { creatingFolder = true },
                onRenameFolder: { editingFolder = $0 },
                onDeleteFolder: { deletingFolder = $0 }
            )
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } detail: {
            detailContent(filteredEntries(entries), tags: tags)
        }
        .background {
            if let workspace {
                WorkspaceObserverBridge(workspace: workspace, state: $wsState)
            }
        }
        .onChange(of: workspace == nil) { _, missing in
            if missing { wsState = WorkspaceObserverState() }
        }
        .onAppear { scanner.reload() }
        .task(id: SiteLibraryRefreshID(workspace: workspace.map(ObjectIdentifier.init), available: model.networkAvailable)) {
            scanner.reload()
            guard model.networkAvailable, let workspace else { return }
            do { try await workspace.refresh() }
            catch is CancellationError {}
            catch { model.message = error.localizedDescription }
        }
        .sheet(isPresented: $creatingFolder) {
            FolderEditorSheet { name, color in
                let folder = try organization.createFolder(name: name, color: color, accountKey: accountKey)
                sidebarSelection = .folder(folder.id)
            }
        }
        .sheet(item: $editingFolder) { folder in
            FolderEditorSheet(editing: folder) { name, color in
                try organization.renameFolder(folder.id, to: name, accountKey: accountKey)
                organization.setFolderColor(folder.id, to: color)
            }
        }
        .sheet(item: $organizingTarget) { target in
            ScenarioOrganizationSheet(
                organization: organization,
                scenarioTitle: target.title,
                primaryKey: target.primaryKey,
                fallbacks: target.fallbacks,
                accountKey: accountKey,
                suggestedTags: tags.map(\.tag)
            )
        }
        .sheet(isPresented: Binding(get: { examining != nil }, set: { if !$0 { examining = nil } })) {
            if let id = examining, let workspace { SiteConflictView(workspace: workspace, recordID: id) }
        }
        .confirmationDialog("Supprimer ce dossier ?", isPresented: Binding(
            get: { deletingFolder != nil }, set: { if !$0 { deletingFolder = nil } }), presenting: deletingFolder) { folder in
                Button("Supprimer le dossier", role: .destructive) {
                    if sidebarSelection == .folder(folder.id) { sidebarSelection = .all }
                    organization.deleteFolder(folder.id)
                }
            } message: { folder in
                Text(L10n.fmt("Les scénarios du dossier «\u{00A0}%@\u{00A0}» seront conservés.", folder.name))
            }
        .confirmationDialog(sharedWithMe(removingRecord?.remoteID) ? LocalizedStringKey("Quitter ce scénario partagé ?") : LocalizedStringKey("Supprimer ce scénario ?"),
                            isPresented: Binding(get: { removingRecord != nil }, set: { if !$0 { removingRecord = nil } }),
                            presenting: removingRecord) { record in
                Button(sharedWithMe(record.remoteID) ? LocalizedStringKey("Quitter le partage") : LocalizedStringKey("Supprimer"), role: .destructive) { removeRecord(record) }
            } message: { record in Text(removalWarning(record)) }
        .confirmationDialog(removingRemote?.sharedWithMe == true ? LocalizedStringKey("Quitter ce scénario partagé ?") : LocalizedStringKey("Supprimer ce scénario ?"),
                            isPresented: Binding(get: { removingRemote != nil }, set: { if !$0 { removingRemote = nil } }),
                            presenting: removingRemote) { summary in
                Button(summary.sharedWithMe ? LocalizedStringKey("Quitter le partage") : LocalizedStringKey("Supprimer"), role: .destructive) { removeRemote(summary) }
            } message: { summary in
                Text(summary.sharedWithMe ? Self.leaveWarning : L10n.tr("Il sera définitivement supprimé de votre compte scenarisation.eu."))
            }
        .confirmationDialog("Placer ce scénario dans la Corbeille ?", isPresented: Binding(
            get: { removingFile != nil }, set: { if !$0 { removingFile = nil } }), presenting: removingFile) { file in
                Button("Supprimer", role: .destructive) { trashLocalFile(file) }
            } message: { _ in
                Text("Le fichier local sera déplacé dans la Corbeille.")
            }
    }

    // MARK: Contenu principal

    private func detailContent(_ shown: [LibraryUnifiedEntry], tags: [(tag: String, count: Int)]) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                accountStrip
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if let folder = activeFolder {
                        Image(systemName: "folder.fill").foregroundStyle(folder.color.color)
                    }
                    Text(headerTitle).font(.title2.weight(.semibold))
                    Text("\(shown.count)").font(.callout).foregroundStyle(.secondary).monospacedDigit()
                    Spacer(minLength: 12)
                    if let folder = activeFolder {
                        Button("Renommer…") { editingFolder = folder }.studioButtons().controlSize(.small)
                        Button(role: .destructive) { deletingFolder = folder } label: {
                            Image(systemName: "trash")
                        }.studioButtons().controlSize(.small).help("Supprimer le dossier")
                    } else if workspace != nil {
                        Picker("Source", selection: $sourceFilter) {
                            ForEach(LibrarySourceFilter.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().fixedSize()
                    }
                }
                LibraryFilterBar(
                    dateFilter: $dateFilter,
                    tagFilter: $tagFilter,
                    sortOrder: $sortOrder,
                    availableTags: tags,
                    hasExternalFilters: !search.isEmpty || sourceFilter != .all || (sidebarSelection != nil && sidebarSelection != .all),
                    onReset: {
                        search = ""
                        sourceFilter = .all
                        if case .tag = sidebarSelection { sidebarSelection = .all }
                    }
                )
            }
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 12)

            Divider()

            if shown.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(shown) { entry in
                        scenarioRow(entry)
                            .draggable(entry.primaryKey)
                    }
                }
                .plainInsetList()
            }
        }
        .searchable(text: $search, prompt: "Rechercher un scénario, dossier ou étiquette")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { creatingFolder = true } label: { Label("Nouveau dossier", systemImage: "folder.badge.plus") }
                    .help("Nouveau dossier")
            }
            if workspace != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        scanner.reload()
                        guard let workspace else { return }
                        Task { do { try await workspace.refresh() } catch { model.message = error.localizedDescription } }
                    } label: {
                        if wsState.refreshing { ProgressView().controlSize(.small) }
                        else { Label("Actualiser", systemImage: "arrow.clockwise") }
                    }
                    .help("Actualiser la liste des scénarios").keyboardShortcut("r")
                    .disabled(wsState.refreshing || !model.networkAvailable)
                }
            }
            ToolbarItem(placement: .primaryAction) { SiteAccountMenu(model: model, locked: opening != nil,
                                                                            syncing: wsState.refreshing || !wsState.syncing.isEmpty) }
        }
    }

    /// Invitation à connecter un compte. Une fois connecté, l’état du compte et de la synchronisation
    /// s’affiche dans l’icône Compte de la barre d’outils et en tête de son menu.
    @ViewBuilder private var accountStrip: some View {
        if model.user == nil {
            HStack(spacing: 12) {
                Image(systemName: "icloud").foregroundStyle(.secondary)
                Text("Connectez votre compte scenarisation.eu pour synchroniser vos scénarios, dossiers, étiquettes et favoris.")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 8)
                SiteConnectionButton(model: model).controlSize(.small)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(StudioStyle.field, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(emptyTitle, systemImage: "square.stack")
        } description: {
            Text(emptyDescription)
        } actions: {
            if dateFilter != .all || tagFilter != nil || !search.isEmpty {
                Button("Réinitialiser les filtres") {
                    search = ""; dateFilter = .all; tagFilter = nil; sourceFilter = .all
                    if case .tag = sidebarSelection { sidebarSelection = .all }
                }
                .studioButtons()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyTitle: String {
        if !search.isEmpty || dateFilter != .all || tagFilter != nil { return L10n.tr("Aucun résultat") }
        switch sidebarSelection ?? .all {
        case .favorites: return L10n.tr("Aucun favori")
        case .shared: return L10n.tr("Aucun scénario partagé")
        case .folder: return L10n.tr("Dossier vide")
        case .tag: return L10n.tr("Aucun scénario avec cette étiquette")
        case .all: return L10n.tr("Aucun scénario")
        }
    }

    private var emptyDescription: String {
        if !search.isEmpty || dateFilter != .all || tagFilter != nil {
            return L10n.tr("Modifiez votre recherche ou vos filtres pour afficher d’autres scénarios.")
        }
        switch sidebarSelection ?? .all {
        case .favorites: return L10n.tr("Cliquez sur l’étoile d’un scénario pour le retrouver ici.")
        case .folder: return L10n.tr("Glissez un scénario dans ce dossier ou utilisez le bouton Classer.")
        default: return L10n.tr("Les scénarios de votre dossier local et de votre compte scenarisation.eu apparaissent ici.")
        }
    }

    private func scenarioRow(_ entry: LibraryUnifiedEntry) -> some View {
        let itemOrg = org(of: entry)
        let folder = activeFolder == nil ? organization.folder(id: itemOrg.folderID) : nil
        return HStack(alignment: .center, spacing: 12) {
            Button {
                organization.toggleFavorite(for: entry.primaryKey, fallbacks: entry.fallbacks)
            } label: {
                Image(systemName: itemOrg.isFavorite ? "star.fill" : "star")
                    .foregroundStyle(itemOrg.isFavorite ? Color.orange : .secondary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .help(itemOrg.isFavorite ? "Retirer des favoris" : "Ajouter aux favoris")
            .accessibilityLabel(itemOrg.isFavorite ? "Retirer des favoris" : "Ajouter aux favoris")

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(entry.title).fontWeight(.medium).lineLimit(1)
                    if let folder {
                        FolderPillBadge(folder: folder) { sidebarSelection = .folder(folder.id) }
                    }
                }
                HStack(spacing: 6) {
                    if let record = entry.record {
                        Image(systemName: record.status.symbol).foregroundStyle(tint(record.status)).accessibilityHidden(true)
                        Text(record.status.label)
                    } else if entry.localFile != nil {
                        Image(systemName: "internaldrive").accessibilityHidden(true)
                        Text(L10n.fmt("Sur %@", Platform.thisDevice))
                    } else if let summary = entry.summary {
                        Image(systemName: summary.sharedWithMe ? "person.2" : "icloud").accessibilityHidden(true)
                        Text(summary.sharedWithMe ? SiteLibraryDate.sharing(summary) : L10n.tr("Sur le site"))
                    }
                    if entry.modified > .distantPast {
                        Text("·")
                        Text(entry.modified.formatted(.relative(presentation: .named).locale(L10n.locale)))
                    }
                    if let summary = entry.summary, summary.shared == true, entry.record != nil {
                        Text("·")
                        Image(systemName: "person.2.fill").accessibilityHidden(true)
                        Text(SiteLibraryDate.sharing(summary))
                    }
                }
                .font(.caption).foregroundStyle(.secondary)

                if !itemOrg.tags.isEmpty {
                    ScenarioTagChips(tags: itemOrg.tags, activeTag: activeTagSelection) { tapped in
                        if let current = tagFilter, OrganizationText.matches(current, tapped) {
                            tagFilter = nil
                        } else if case .tag(let current)? = sidebarSelection, OrganizationText.matches(current, tapped) {
                            sidebarSelection = .all
                        } else {
                            tagFilter = tapped
                        }
                    }
                }
            }

            Spacer(minLength: 10)

            rowTrailingActions(entry)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { open(entry) }
        .contextMenu { entryContextMenu(entry, org: itemOrg) }
    }

    @ViewBuilder private func rowTrailingActions(_ entry: LibraryUnifiedEntry) -> some View {
        if let record = entry.record {
            if wsState.syncing.contains(record.id) {
                ProgressView().controlSize(.small)
            } else if record.status == .conflict {
                Button("Examiner") { examining = record.id }
            } else if record.status == .missing, let workspace {
                Button("Conserver une copie") {
                    do { openRecord(try workspace.copyDeleted(record.id).id) }
                    catch { model.message = error.localizedDescription }
                }
            } else if workspace != nil {
                Button { synchronize(record.id) } label: {
                    Label("Synchroniser", systemImage: "arrow.triangle.2.circlepath")
                }.labelStyle(.iconOnly).buttonStyle(.borderless).help("Synchroniser ce scénario").disabled(!model.networkAvailable)
            }
        } else if let summary = entry.summary, opening == summary.id {
            ProgressView().controlSize(.small)
        }

        Button {
            organizingTarget = OrganizeTarget(id: entry.id, title: entry.title,
                                              primaryKey: entry.primaryKey, fallbacks: entry.fallbacks)
        } label: {
            Label("Classer", systemImage: "slider.horizontal.3")
        }
        .labelStyle(.iconOnly).buttonStyle(.borderless).help("Classer (dossier, étiquettes, favori)")

        Button { open(entry) } label: {
            Label("Ouvrir", systemImage: entry.isOnDevice ? "arrow.up.forward.square" : "icloud.and.arrow.down")
        }
        .labelStyle(.iconOnly).buttonStyle(.borderless)
        .help(entry.isOnDevice ? "Ouvrir ce scénario" : "Ouvrir sur \(Platform.thisDevice)")
        .disabled(!entry.isOnDevice && (opening != nil || !model.networkAvailable))

        Button(role: .destructive) { requestDelete(entry) } label: {
            Label(entry.sharedWithMe ? LocalizedStringKey("Quitter le partage") : LocalizedStringKey("Supprimer"),
                  systemImage: entry.sharedWithMe ? "person.crop.circle.badge.minus" : "trash")
        }
        .labelStyle(.iconOnly).buttonStyle(.borderless)
        .help(entry.sharedWithMe ? LocalizedStringKey("Quitter ce scénario partagé") : LocalizedStringKey("Supprimer ce scénario"))
        .disabled(deleteDisabled(entry))
    }

    @ViewBuilder private func entryContextMenu(_ entry: LibraryUnifiedEntry, org itemOrg: ItemOrganization) -> some View {
        Button { open(entry) } label: { Label("Ouvrir", systemImage: "doc.text") }
            .disabled(!entry.isOnDevice && (opening != nil || !model.networkAvailable))
        Divider()
        Button {
            organization.toggleFavorite(for: entry.primaryKey, fallbacks: entry.fallbacks)
        } label: {
            Label(itemOrg.isFavorite ? L10n.tr("Retirer des favoris") : L10n.tr("Ajouter aux favoris"),
                  systemImage: itemOrg.isFavorite ? "star.slash" : "star")
        }
        Menu {
            Button {
                organization.move(entry.primaryKey, fallbacks: entry.fallbacks, to: nil)
            } label: {
                if itemOrg.folderID == nil { Label("Aucun dossier", systemImage: "checkmark") }
                else { Text("Aucun dossier") }
            }
            Divider()
            ForEach(organization.visibleFolders(for: accountKey)) { folder in
                Button {
                    organization.move(entry.primaryKey, fallbacks: entry.fallbacks, to: folder.id)
                } label: {
                    if itemOrg.folderID == folder.id { Label(folder.name, systemImage: "checkmark") }
                    else { Text(folder.name) }
                }
            }
            Divider()
            Button { creatingFolder = true } label: { Label("Nouveau dossier…", systemImage: "folder.badge.plus") }
        } label: { Label("Déplacer vers", systemImage: "folder") }

        Button {
            organizingTarget = OrganizeTarget(id: entry.id, title: entry.title,
                                              primaryKey: entry.primaryKey, fallbacks: entry.fallbacks)
        } label: { Label("Classer (dossier et étiquettes)…", systemImage: "tag") }

        Divider()
        Button(role: .destructive) { requestDelete(entry) } label: {
            Label(entry.sharedWithMe ? LocalizedStringKey("Quitter le partage…") : LocalizedStringKey("Supprimer…"),
                  systemImage: entry.sharedWithMe ? "person.crop.circle.badge.minus" : "trash")
        }
        .disabled(deleteDisabled(entry))
    }

    // MARK: Actions

    private func open(_ entry: LibraryUnifiedEntry) {
        if let record = entry.record {
            openRecord(record.id)
        } else if let file = entry.localFile {
#if os(macOS)
            Task {
                do { _ = try await NSDocumentController.shared.openDocument(withContentsOf: file.url, display: true) }
                catch { model.message = error.localizedDescription }
            }
#endif
        } else if let summary = entry.summary {
            download(summary.id)
        }
    }

    private func openRecord(_ id: UUID) {
        guard let workspace else { return }
        Task { do { try await SiteDocumentOpener.open(id, workspace: workspace) } catch { model.message = error.localizedDescription } }
    }

    private func download(_ remoteID: Int) {
        guard let workspace, opening == nil, model.networkAvailable else { return }
        opening = remoteID
        Task {
            defer { opening = nil }
            do {
                let record = try await workspace.downloadToMac(remoteID)
                try await SiteDocumentOpener.open(record.id, workspace: workspace)
                scanner.reload()
            } catch { model.message = error.localizedDescription }
        }
    }

    private func synchronize(_ id: UUID) {
        guard let workspace else { return }
        Task {
            do {
                try await workspace.synchronize(id)
                if workspace.record(id)?.status == .conflict { examining = id }
            } catch { model.message = error.localizedDescription }
        }
    }

    private func deleteDisabled(_ entry: LibraryUnifiedEntry) -> Bool {
        if let record = entry.record {
            return wsState.syncing.contains(record.id) || deleting.contains(record.id.uuidString)
                || (record.remoteID != nil && !record.remoteMissing && !model.networkAvailable)
        }
        if let summary = entry.summary {
            return opening == summary.id || deleting.contains("remote-\(summary.id)") || !model.networkAvailable
        }
        return false
    }

    private func requestDelete(_ entry: LibraryUnifiedEntry) {
        if let record = entry.record { removingRecord = record }
        else if let summary = entry.summary { removingRemote = summary }
        else if let file = entry.localFile { removingFile = file }
    }

    private static var leaveWarning: String { L10n.fmt("Il disparaîtra de votre compte et de %@. Son propriétaire le conserve et peut vous inviter à nouveau.", Platform.thisDevice) }
    private func sharedWithMe(_ remoteID: Int?) -> Bool { workspace?.summary(for: remoteID)?.sharedWithMe == true }

    private func removalWarning(_ record: SiteSyncRecord) -> String {
        if record.remoteID == nil || record.remoteMissing { return L10n.fmt("Il sera définitivement supprimé de %@.", Platform.thisDevice) }
        if sharedWithMe(record.remoteID) {
            return Self.leaveWarning + (record.status == .pending ? " " + L10n.tr("Les modifications pas encore envoyées seront perdues.") : "")
        }
        return L10n.fmt("Il sera définitivement supprimé de %@ et de votre compte scenarisation.eu.", Platform.thisDevice)
    }

    private func removeRecord(_ record: SiteSyncRecord) {
        guard let workspace else { return }
        let key = record.id.uuidString
        deleting.insert(key)
        Task {
            defer { deleting.remove(key); scanner.reload() }
            do {
                if let remoteID = record.remoteID, sharedWithMe(remoteID), let me = model.user?.id {
                    try await workspace.leave(remoteID, userID: me)
                    return
                }
                let url = try workspace.workingFileURL(record.id)
                try await workspace.delete(record.id)
                SiteDeletionCleanup.apply(SyncDocumentIdentity(id: record.id, accountKey: workspace.account.key),
                                          workingFile: url)
            } catch { model.message = error.localizedDescription }
        }
    }

    private func removeRemote(_ summary: SiteDesignSummary) {
        guard let workspace else { return }
        let key = "remote-\(summary.id)"
        deleting.insert(key)
        Task {
            defer { deleting.remove(key) }
            do {
                if summary.sharedWithMe, let me = model.user?.id { try await workspace.leave(summary.id, userID: me) }
                else { try await workspace.deleteRemote(summary) }
            } catch { model.message = error.localizedDescription }
        }
    }

    private func trashLocalFile(_ file: LocalScenarioFile) {
#if os(macOS)
        do {
            try FileManager.default.trashItem(at: file.url, resultingItemURL: nil)
            scanner.reload()
        } catch { model.message = error.localizedDescription }
#endif
    }

    private func tint(_ status: SiteSyncStatus) -> Color {
        switch status {
        case .synced: .green
        case .conflict: .orange
        case .missing: .red
        case .local, .pending: .secondary
        }
    }
}

/// Date de dernière modification renvoyée par le site, affichée lorsqu’elle est lisible.
enum SiteLibraryDate {
    /// Formateurs partagés : en créer à chaque appel coûtait jusqu’à 0,4 ms par date,
    /// pour chaque scénario et à chaque affichage de la bibliothèque.
    /// `ISO8601DateFormatter` est sûr entre threads (documentation Apple), sans être marqué `Sendable`.
    nonisolated(unsafe) private static let iso = ISO8601DateFormatter()
    nonisolated(unsafe) private static let isoFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter
    }()
    private static let plain: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    static func parse(_ text: String) -> Date? {
        iso.date(from: text) ?? isoFractional.date(from: text) ?? plain.date(from: text)
    }
    /// « Partagé par Marie » pour un scénario d’un collègue (« · consultation » s’il ne peut pas le modifier),
    /// « Partagé » pour un scénario de ce compte.
    static func sharing(_ summary: SiteDesignSummary) -> String {
        guard summary.sharedWithMe else { return L10n.tr("Partagé") }
        let label = summary.owner.flatMap { $0.isEmpty ? nil : L10n.fmt("Partagé par %@", $0) } ?? L10n.tr("Partagé avec vous")
        return summary.readOnly ? label + L10n.tr(" · consultation") : label
    }
    static func caption(_ summary: SiteDesignSummary) -> String {
        guard let date = parse(summary.updatedAt) else { return L10n.fmt("Révision %lld", summary.revision) }
        return L10n.fmt("Modifié le %@", date.formatted(date: .abbreviated, time: .omitted))
    }
}

#if os(macOS)
@MainActor
enum SiteDocumentOpener {
    static func open(_ id: UUID, workspace: SiteSyncWorkspace) async throws {
        let identity = SyncDocumentIdentity(id: id, accountKey: workspace.account.key)
        let working = try workspace.workingFileURL(id)
        // Une fenêtre déjà ouverte sur ce scénario, depuis le dossier ou la copie de travail, est réutilisée.
        if let document = NSDocumentController.shared.documents.first(where: { document in
            guard let url = document.fileURL else { return false }
            return url == working || ScenarioFolder.identity(of: url) == identity
        }) {
            document.showWindows()
            document.windowControllers.first?.window?.makeKeyAndOrderFront(nil)
            return
        }
        let file = try SiteFolderFile.url(for: identity, workspace: workspace) ?? workspace.workingFile(id)
        _ = try await NSDocumentController.shared.openDocument(withContentsOf: file, display: true)
    }
}
#endif

@MainActor
enum SiteFolderFile {
    /// Le scénario s’ouvre depuis le dossier des scénarios, sous son titre : le fichier déjà lié
    /// est actualisé avec la dernière version connue, sinon un fichier est créé.
    /// Sans dossier choisi, la copie de travail interne reste utilisée.
    static func url(for identity: SyncDocumentIdentity, workspace: SiteSyncWorkspace) throws -> URL? {
        guard let folder = ScenarioFolder.current, let record = workspace.record(identity.id) else { return nil }
        let data = try ScenarioDocument.data(record.local, identity: identity)
        guard let existing = ScenarioFolder.files(linkedTo: identity, in: folder).first else {
            return try ScenarioFolder.write(data, named: ScenarioFolder.fileName(record.local), in: folder)
        }
        // Seul un fichier antérieur à la dernière synchronisation est remplacé : des modifications
        // faites hors connexion au compte ne sont jamais écrasées.
        let modified = (try? existing.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if (try? Data(contentsOf: existing)) != data, let synced = record.lastSyncedAt, let modified, modified <= synced {
            try data.write(to: existing, options: .atomic)
            ScenarioFolder.hideExtension(existing)
        }
        return existing
    }
}

struct ScenarioSyncSheet: View {
    @Binding var document: ScenarioDocument
    @ObservedObject var workspace: SiteSyncWorkspace
    @ObservedObject var accountModel: SiteAccountModel = .shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow
    @State private var message: String?
    @State private var busy = false

    private var record: SiteSyncRecord? { document.syncIdentity.flatMap { workspace.record($0.id) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Synchroniser le scénario").font(.title2.bold())
                Spacer()
                Button("Fermer") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Label(workspace.account.label, systemImage: "person.crop.circle").foregroundStyle(.secondary)
            Text(document.scenario.name.isEmpty ? L10n.tr("Sans titre") : document.scenario.name).font(.headline)
            if let record {
                Label(record.status.label, systemImage: record.status.symbol)
                if record.remoteConflict != nil {
                    SiteConflictContent(record: record) { duplicate in
                        // Keep the original file's identity stable; the independent copy opens in its own file.
                        if let original = workspace.record(record.id) { document.scenario = original.local }
                        Task {
                            do { try await SiteDocumentOpener.open(duplicate.id, workspace: workspace); dismiss() }
                            catch { message = error.localizedDescription }
                        }
                    }.environmentObject(workspace)
                } else if record.remoteMissing {
                    Text("Votre travail reste sur \(Platform.thisDevice). Vous pouvez en faire une nouvelle copie indépendante.").foregroundStyle(.secondary)
                    Button("Conserver une copie") {
                        do {
                            let duplicate = try workspace.copyDeleted(record.id)
                            Task {
                                do { try await SiteDocumentOpener.open(duplicate.id, workspace: workspace); dismiss() }
                                catch { message = error.localizedDescription }
                            }
                        } catch { message = error.localizedDescription }
                    }
                } else {
                    if let date = record.lastSyncedAt {
                        Text("Dernière synchronisation : \(date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    syncButton
                }
            } else {
                Text("Ce scénario sera enregistré dans votre compte sur scenarisation.eu.").foregroundStyle(.secondary)
                syncButton
            }
            if !accountModel.networkAvailable {
                HStack {
                    Text("Reconnectez votre compte pour synchroniser.").font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Mon compte") { dismiss(); openStudioWindow("site-account", openWindow) }
                }
            }
            if let message { Text(message).font(.callout).foregroundStyle(.red).textSelection(.enabled) }
        }
        .padding(28).desktopFrame(minWidth: 580, maxWidth: 900).disabled(busy).clearsInitialFocus()
    }

    private var syncButton: some View {
        HStack {
            Spacer()
            if busy { ProgressView().controlSize(.small) }
            Button("Synchroniser") {
                busy = true; message = nil
                Task {
                    defer { busy = false }
                    do {
                        if document.syncIdentity.flatMap({ workspace.record($0.id) }) == nil {
                            document.syncIdentity = try workspace.addLocal(document.scenario)
                        }
                        guard let identity = document.syncIdentity else { return }
                        try workspace.stage(identity, scenario: document.scenario, previous: document.scenario)
                        let before = document.scenario
                        try await workspace.synchronize(identity.id)
                        if document.syncIdentity == identity, document.scenario == before,
                           let updated = workspace.record(identity.id), updated.remoteConflict == nil {
                            document.scenario = updated.local
                        }
                    } catch { message = error.localizedDescription }
                }
            }.studioButtons(prominent: true).keyboardShortcut(.defaultAction)
                .disabled(!accountModel.networkAvailable || record.map { workspace.syncing.contains($0.id) } == true)
        }
    }
}

private struct SiteConflictContent: View {
    let record: SiteSyncRecord
    let onKept: (SiteSyncRecord) -> Void
    @EnvironmentObject private var workspace: SiteSyncWorkspace
    @State private var error: String?
    @State private var showJSON = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Le scénario a changé sur \(Platform.theDevice) et sur le site. Conservez les deux versions pour poursuivre votre travail.")
                .foregroundStyle(.secondary)
            DisclosureGroup("Examiner les versions", isExpanded: $showJSON) {
                if showJSON {
                    HStack(alignment: .top, spacing: 16) {
                        version(L10n.fmt("Version %@", Platform.ofTheDevice), record.local)
                        if let remote = record.remoteConflict { version(L10n.fmt("Version du site · révision %lld", remote.revision), remote.document) }
                    }.padding(.top, 8)
                }
            }
            Button("Conserver les deux versions") {
                do { onKept(try workspace.keepBoth(record.id)) }
                catch { self.error = error.localizedDescription }
            }.studioButtons(prominent: true)
            Text("Votre version devient une copie \(Platform.deviceName) indépendante, en attente de synchronisation.")
                .font(.caption).foregroundStyle(.secondary)
            if let error { Text(error).foregroundStyle(.red) }
        }
    }
    private func version(_ title: String, _ scenario: Scenario) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            ScrollView([.horizontal, .vertical]) {
                Text(String(decoding: (try? scenario.encoded()) ?? Data(), as: UTF8.self))
                    .font(.system(.caption, design: .monospaced)).textSelection(.enabled).padding(12)
            }.frame(height: 240).background(StudioStyle.field, in: RoundedRectangle(cornerRadius: 8))
        }.frame(maxWidth: .infinity)
    }
}

private struct SiteConflictView: View {
    @ObservedObject var workspace: SiteSyncWorkspace
    let recordID: UUID
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Examiner le conflit").font(.title2.bold())
                Spacer()
                Button("Fermer") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if let record = workspace.record(recordID), record.remoteConflict != nil {
                SiteConflictContent(record: record) { _ in dismiss() }.environmentObject(workspace)
            }
        }.padding(28).desktopFrame(minWidth: 640, maxWidth: 900).clearsInitialFocus()
    }
}
