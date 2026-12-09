import SwiftUI

/// Accueil et bibliothèque de l’iPad : barre latérale (tous les scénarios, favoris, partagés,
/// dossiers avec couleurs et glisser-déposer, étiquettes à bascule) et grille filtrable par date,
/// étiquette, recherche et tri.
struct PadHomeView: View {
    @ObservedObject private var library = PadLibrary.shared
    @ObservedObject private var account = SiteAccountModel.shared
    @ObservedObject private var organization = OrganizationStore.shared
    @State private var listing = AccountListing()

    @State private var sidebarSelection: LibrarySidebarItem? = .all
    /// Barre latérale repliée à l’ouverture : l’accueil occupe tout l’écran, le bouton de la barre d’outils la déplie.
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var showModels = false
    @State private var showImport = false
    @State private var search = ""
    @State private var scope = HomeScope.all
    @State private var dateFilter: LibraryDateFilter = .all
    @State private var tagFilter: String? = nil
    @State private var sortOrder: LibrarySortOrder = .recent

    @State private var pendingDelete: PadLibraryItem?
    @State private var opening: Int?
    @State private var creatingFolder = false
    @State private var editingFolder: ScenarioOrgFolder?
    @State private var deletingFolder: ScenarioOrgFolder?
    @State private var organizingEntry: PadOrganizeTarget?

    private var accountKey: String? { listing.accountKey ?? account.workspace?.account.key }

    var body: some View {
        let allEntries = makeEntries()
        let counts = sidebarCounts(allEntries)
        let tags = availableTags(allEntries)
        let featuredEntry = allEntries.first { $0.file != nil }
        let shownEntries = filteredEntries(allEntries, featured: featuredEntry)
        NavigationSplitView(columnVisibility: $columnVisibility) {
            OrganizationSidebar(
                organization: organization,
                selection: $sidebarSelection,
                accountKey: accountKey,
                counts: counts,
                tags: tags,
                onDropOntoFolder: { folderID, keys in
                    guard !keys.isEmpty else { return false }
                    for key in keys {
                        if let entry = allEntries.first(where: { $0.primaryKey == key }) {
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
            .navigationTitle("Scénarisation")
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    if showsHomeHero {
                        header
                        actions
                        if let featuredEntry, let item = featuredEntry.file { resume(featuredEntry, item: item) }
                    } else if let folder = activeFolder {
                        folderBanner(folder, count: counts.folders[folder.id] ?? 0)
                    }
                    scenarios(all: allEntries, shown: shownEntries, tags: tags)
                }
                .padding(.horizontal, 28).padding(.top, 8).padding(.bottom, 40)
            }
            .background(StudioStyle.canvas)
            .searchable(text: $search, prompt: "Rechercher un scénario, dossier ou étiquette")
            .navigationTitle(showsHomeHero ? "" : currentSectionTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .refreshable { library.reload(); await refreshAccount() }
            .task(id: account.networkAvailable) { await refreshAccount() }
        }
        .navigationSplitViewStyle(.balanced)
        .background {
            if let workspace = account.workspace { AccountListingMirror(workspace: workspace, listing: $listing) }
        }
        .onChange(of: account.workspace == nil) { _, missing in if missing { listing = AccountListing() } }
        .onAppear { library.reload() }
        .sheet(isPresented: $showModels) {
            TemplateLibrary { scenario in showModels = false; createInActiveContext(scenario) }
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
        .sheet(item: $organizingEntry) { target in
            ScenarioOrganizationSheet(
                organization: organization,
                scenarioTitle: target.title,
                primaryKey: target.primaryKey,
                fallbacks: target.fallbacks,
                accountKey: accountKey,
                suggestedTags: tags.map(\.tag)
            )
        }
        .fileImporter(isPresented: $showImport, allowedContentTypes: ScenarioImporter.contentTypes) { result in
            switch result {
            case .success(let url): library.importFile(url)
            case .failure(let error): library.message = error.localizedDescription
            }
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
        .confirmationDialog("Supprimer ce scénario de l’iPad ?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { if let item = pendingDelete { library.delete(item) }; pendingDelete = nil }
            } message: {
                Text(pendingDelete?.linked == true
                     ? L10n.tr("Le fichier est supprimé de l’iPad. Le scénario reste sur votre compte scenarisation.eu.")
                     : L10n.tr("Le fichier est définitivement supprimé de l’iPad."))
            }
    }

    // MARK: Données

    private func makeEntries() -> [HomeEntry] {
        let root = ScenarioFolder.current
        let currentDesigns = designs
        let designsByID = Dictionary(currentDesigns.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var linked = Set<Int>()
        var result = library.items.map { item -> HomeEntry in
            let remoteID = item.identity.flatMap { $0.accountKey == listing.accountKey ? listing.remoteIDs[$0.id] : nil }
            let site = remoteID.flatMap { designsByID[$0] }
            if let remoteID { linked.insert(remoteID) }
            let siteDate = site.flatMap { SiteLibraryDate.parse($0.updatedAt) } ?? .distantPast
            let keys = OrganizationStore.keys(remoteID: remoteID, syncIdentity: item.identity,
                                              fileURL: item.url, accountKey: accountKey, root: root)
            return HomeEntry(
                id: item.url.absoluteString,
                title: item.title,
                modified: max(item.modified, siteDate),
                primaryKey: keys.primary,
                fallbacks: keys.fallbacks,
                file: item,
                site: site
            )
        }
        let remoteAccountKey = accountKey ?? "offline"
        for site in currentDesigns where !linked.contains(site.id) {
            let key = OrganizationStore.remoteKey(accountKey: remoteAccountKey, remoteID: site.id)
            result.append(HomeEntry(
                id: "site-\(site.id)",
                title: site.title.isEmpty ? L10n.tr("Sans titre") : site.title,
                modified: SiteLibraryDate.parse(site.updatedAt) ?? .distantPast,
                primaryKey: key,
                fallbacks: [],
                file: nil,
                site: site
            ))
        }
        return result.sorted { $0.modified > $1.modified }
    }

    private func org(of entry: HomeEntry) -> ItemOrganization {
        organization.organization(for: entry.primaryKey, fallbacks: entry.fallbacks)
    }

    private func sidebarCounts(_ all: [HomeEntry]) -> LibrarySidebarCounts {
        var counts = LibrarySidebarCounts()
        counts.all = all.count
        for entry in all {
            let itemOrg = org(of: entry)
            if itemOrg.isFavorite { counts.favorites += 1 }
            if entry.shared { counts.shared += 1 }
            if let fid = itemOrg.folderID { counts.folders[fid, default: 0] += 1 }
        }
        return counts
    }

    private func availableTags(_ all: [HomeEntry]) -> [(tag: String, count: Int)] {
        organization.allTags(for: all.map { ($0.primaryKey, $0.fallbacks) })
    }

    private var activeFolder: ScenarioOrgFolder? {
        if case .folder(let id)? = sidebarSelection { return organization.folder(id: id) }
        return nil
    }

    private var activeTagSelection: String? {
        if let tagFilter { return tagFilter }
        if case .tag(let tag)? = sidebarSelection { return tag }
        return nil
    }

    private var hasFilters: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || dateFilter != .all || tagFilter != nil
    }

    private var showsHomeHero: Bool {
        (sidebarSelection ?? .all) == .all && !hasFilters
    }

    private var currentSectionTitle: String {
        if !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return L10n.tr("Résultats") }
        switch sidebarSelection ?? .all {
        case .all: return L10n.tr("Mes scénarios")
        case .favorites: return L10n.tr("Favoris")
        case .shared: return L10n.tr("Partagés")
        case .folder(let id): return organization.folder(id: id)?.name ?? L10n.tr("Dossier")
        case .tag(let tag): return "#\(tag)"
        }
    }

    private var designs: [SiteDesignSummary] {
#if DEBUG
        if let demo = HomeDemo.designs { return listing.designs + demo }
#endif
        return listing.designs
    }

    private func filteredEntries(_ all: [HomeEntry], featured: HomeEntry?) -> [HomeEntry] {
        let hidden = showsHomeHero && scope == .all ? featured?.id : nil
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = all.filter { entry in
            guard entry.id != hidden else { return false }
            let itemOrg = org(of: entry)
            switch sidebarSelection ?? .all {
            case .all: break
            case .favorites: if !itemOrg.isFavorite { return false }
            case .shared: if !entry.shared { return false }
            case .folder(let id): if itemOrg.folderID != id { return false }
            case .tag(let tag):
                if !itemOrg.tags.contains(where: { OrganizationText.matches($0, tag) }) { return false }
            }
            if !scope.includes(entry) { return false }
            if let tagFilter, !itemOrg.tags.contains(where: { OrganizationText.matches($0, tagFilter) }) { return false }
            if !dateFilter.matches(entry.modified) { return false }
            if !query.isEmpty {
                let folderName = organization.folder(id: itemOrg.folderID)?.name ?? ""
                let fields = [entry.title, folderName, entry.site?.owner ?? ""] + itemOrg.tags
                if !OrganizationText.matchesQuery(query, in: fields) { return false }
            }
            return true
        }
        return filtered.sorted { lhs, rhs in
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

    private func refreshAccount() async {
        guard account.networkAvailable, let workspace = account.workspace else { return }
        try? await workspace.refresh()
    }

    // MARK: En-tête

    private var header: some View {
        HStack(alignment: .center, spacing: 28) {
            WelcomeIllustration().frame(width: 210, height: 152)
            VStack(alignment: .leading, spacing: 8) {
                Text("Scénarisation").font(.system(size: 38, weight: .bold))
                Text("Concevez, analysez et partagez vos scénarios pédagogiques.")
                    .font(.title3).foregroundStyle(.secondary)
                accountStatus.padding(.top, 10)
            }
            Spacer(minLength: 0)
        }
    }

    private func folderBanner(_ folder: ScenarioOrgFolder, count folderCount: Int) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "folder.fill")
                .font(.title2)
                .foregroundStyle(folder.color.color)
                .frame(width: 44, height: 44)
                .background(StudioStyle.field, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(folder.name).font(.title2.weight(.bold))
                Text(self.count(folderCount, singular: L10n.tr("scénario"), plural: L10n.tr("scénarios")))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            Button { createBlank() } label: { Label("Nouveau", systemImage: "plus") }
                .studioButtons(prominent: true)
            Button { editingFolder = folder } label: { Label("Modifier", systemImage: "pencil") }
                .studioButtons()
            Button(role: .destructive) { deletingFolder = folder } label: {
                Label("Supprimer", systemImage: "trash").labelStyle(.iconOnly)
            }
            .studioButtons()
        }
        .padding(18)
        .studioCard(radius: 18)
    }

    @ViewBuilder private var accountStatus: some View {
        if let name = displayedUser {
            HStack(spacing: 12) {
                Text(name.prefix(1).uppercased()).font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white).frame(width: 34, height: 34)
                    .background(Color.primary.opacity(0.75), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.callout.weight(.semibold))
                    Text(sessionText).font(.caption).foregroundStyle(.secondary)
                }
                if account.action == .connecting {
                    ProgressView().controlSize(.small).padding(.leading, 6)
                } else if !connected {
                    Button("Se reconnecter") { account.connect() }.studioButtons().padding(.leading, 6)
                } else if listing.refreshing {
                    ProgressView().controlSize(.small).padding(.leading, 6)
                }
            }
        } else {
            HStack(spacing: 16) {
                Text("Connectez votre compte scenarisation.eu pour retrouver ici les scénarios créés sur le site ou sur le Mac.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if account.action == .connecting { ProgressView().controlSize(.small) }
                else { Button("Se connecter") { account.connect() }.studioButtons(prominent: true) }
            }
        }
    }

    private var displayedUser: String? {
#if DEBUG
        if HomeDemo.designs != nil { return "Yann Houry" }
#endif
        return account.user?.username
    }
    private var connected: Bool {
#if DEBUG
        if HomeDemo.designs != nil { return true }
#endif
        return account.auth.connected
    }
    private var sessionText: String {
        connected ? L10n.tr("Connecté à scenarisation.eu") : L10n.tr("Session déconnectée · scénarios de l’iPad disponibles")
    }

    // MARK: Entrées

    private var actions: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 14, alignment: .top)], spacing: 14) {
            tile(L10n.tr("Créer un scénario"), detail: L10n.tr("Partir d’une page blanche."), icon: "plus", tint: .accentColor,
                 perform: createBlank)
            tile(L10n.tr("Importer un modèle"), detail: L10n.tr("Adapter un modèle de la bibliothèque."), icon: "layers",
                 tint: StudioStyle.color("practice")) { showModels = true }
            tile(L10n.tr("Ouvrir un fichier"), detail: L10n.tr("JSON, Markdown, Excel, Word, HTML ou LDJ."), icon: "folder",
                 tint: StudioStyle.color("read")) { showImport = true }
            tile(L10n.tr("Créer avec l’IA"), detail: L10n.tr("Dialoguer avec l’assistant de votre choix."), icon: "wand",
                 tint: StudioStyle.color("discuss")) { createInActiveContext(.blank(), startWithAI: true) }
        }
    }

    private func tile(_ title: String, detail: String, icon: String, tint: Color, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(alignment: .leading, spacing: 14) {
                FA(name: icon, size: 18).foregroundStyle(.white).frame(width: 44, height: 44)
                    .background(LinearGradient(colors: [tint, tint.opacity(0.78)], startPoint: .top, endPoint: .bottom),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: tint.opacity(0.3), radius: 6, y: 3)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(.primary).lineLimit(1)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                        .lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
                }
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(radius: 20, interactive: true)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain).hoverLift()
    }

    // MARK: Reprendre

    private func resume(_ entry: HomeEntry, item: PadLibraryItem) -> some View {
        let itemOrg = org(of: entry)
        return VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: L10n.tr("Reprendre"))
            Button { library.open(item.url) } label: {
                HStack(alignment: .top, spacing: 26) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            Text(modifiedText(entry, prefix: true))
                            origin(entry)
                            Spacer(minLength: 4)
                            favoriteButton(entry, isFavorite: itemOrg.isFavorite)
                        }
                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(entry.title).font(.title2.weight(.semibold)).foregroundStyle(.primary)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        HStack(spacing: 8) {
                            stat(minutes(item.minutes), icon: "clock")
                            stat(count(item.momentSummaries.count, singular: L10n.tr("moment"), plural: L10n.tr("moments")), icon: "moment")
                            stat(count(item.activityCount, singular: L10n.tr("activité"), plural: L10n.tr("activités")), icon: "list")
                        }
                        if !itemOrg.tags.isEmpty {
                            ScenarioTagChips(tags: itemOrg.tags, activeTag: activeTagSelection, onTap: toggleTagFilter)
                        }
                        Spacer(minLength: 6)
                        TypeStrip(segments: item.segments, height: 8).equatable()
                        HStack(spacing: 6) { Text("Ouvrir"); FA(name: "arrow", size: 11) }
                            .font(.callout.weight(.semibold)).foregroundStyle(.tint)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !item.momentSummaries.isEmpty {
                        Divider()
                        momentList(item.momentSummaries).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(22).frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
                .studioCard(radius: 20)
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain).hoverLift()
            .draggable(entry.primaryKey)
            .contextMenu { entryContextMenu(entry, itemOrg: itemOrg) }
        }
    }

    private func momentList(_ moments: [PadLibraryItem.MomentSummary]) -> some View {
        let shown = 5
        return VStack(alignment: .leading, spacing: 11) {
            Text("Déroulé").font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
            ForEach(Array(moments.prefix(shown).enumerated()), id: \.offset) { _, moment in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(moment.title.isEmpty ? L10n.tr("Moment sans titre") : moment.title)
                            .font(.callout.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                        TypeStrip(segments: moment.segments, height: 4).equatable()
                    }
                    Text(minutes(moment.duration)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        .frame(minWidth: 52, alignment: .trailing)
                }
            }
            if moments.count > shown {
                let rest = moments.count - shown
                Text(rest == 1 ? L10n.tr("et 1 autre moment") : L10n.fmt("et %lld autres moments", rest))
                    .font(.caption).foregroundStyle(.tertiary)
            }
        }
    }

    private func stat(_ text: String, icon: String) -> some View {
        Label { Text(text) } icon: { FA(name: icon, size: 11) }
            .font(.callout.weight(.medium)).foregroundStyle(.secondary)
            .padding(.horizontal, 11).padding(.vertical, 6)
            .background(StudioStyle.field, in: Capsule())
    }

    // MARK: Scénarios

    private func scenarios(all: [HomeEntry], shown: [HomeEntry], tags: [(tag: String, count: Int)]) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SectionTitle(text: currentSectionTitle)
                Text("\(shown.count)").font(.title3).foregroundStyle(.tertiary).monospacedDigit()
                Spacer(minLength: 12)
                if !all.isEmpty && activeFolder == nil {
                    Picker("Afficher", selection: $scope) {
                        ForEach(HomeScope.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
            }

            if !all.isEmpty {
                LibraryFilterBar(
                    dateFilter: $dateFilter,
                    tagFilter: $tagFilter,
                    sortOrder: $sortOrder,
                    availableTags: tags,
                    hasExternalFilters: !search.isEmpty || scope != .all,
                    onReset: {
                        search = ""
                        scope = .all
                        if case .tag = sidebarSelection { sidebarSelection = .all }
                    }
                )
            }

            if all.isEmpty {
                ContentUnavailableView {
                    Label("Aucun scénario pour l’instant", systemImage: "square.stack")
                } description: {
                    Text("Créez un scénario ou importez un modèle\u{00A0}: il apparaîtra ici, comme ceux de votre compte scenarisation.eu.")
                }
                .padding(.vertical, 20)
            } else if shown.isEmpty {
                if !search.isEmpty {
                    ContentUnavailableView.search(text: search).padding(.top, 20)
                } else {
                    ContentUnavailableView {
                        Label(emptyCollectionTitle, systemImage: "square.stack")
                    } description: {
                        Text(emptyCollectionDescription)
                    } actions: {
                        if dateFilter != .all || tagFilter != nil || scope != .all {
                            Button("Réinitialiser les filtres") {
                                dateFilter = .all; tagFilter = nil; scope = .all
                                if case .tag = sidebarSelection { sidebarSelection = .all }
                            }.studioButtons()
                        }
                    }
                    .padding(.vertical, 16)
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16, alignment: .top)], spacing: 16) {
                    ForEach(shown) { entry in
                        let itemOrg = org(of: entry)
                        if let item = entry.file { fileCard(entry, item: item, itemOrg: itemOrg) }
                        else if let site = entry.site { siteCard(entry, site: site, itemOrg: itemOrg) }
                    }
                }
            }
        }
    }

    private var emptyCollectionTitle: String {
        if dateFilter != .all || tagFilter != nil { return L10n.tr("Aucun résultat") }
        switch sidebarSelection ?? .all {
        case .favorites: return L10n.tr("Aucun favori")
        case .folder: return L10n.tr("Dossier vide")
        case .shared: return L10n.tr("Aucun scénario partagé")
        case .tag: return L10n.tr("Aucun scénario avec cette étiquette")
        case .all: return L10n.tr("Aucun scénario")
        }
    }

    private var emptyCollectionDescription: String {
        if dateFilter != .all || tagFilter != nil {
            return L10n.tr("Modifiez la période ou l’étiquette pour voir d’autres scénarios.")
        }
        switch sidebarSelection ?? .all {
        case .favorites: return L10n.tr("Touchez l’étoile d’un scénario pour l’ajouter à vos favoris.")
        case .folder: return L10n.tr("Glissez un scénario dans ce dossier ou utilisez le menu contextuel Classer.")
        default: return scope.emptyText
        }
    }

    private func fileCard(_ entry: HomeEntry, item: PadLibraryItem, itemOrg: ItemOrganization) -> some View {
        Button { library.open(item.url) } label: {
            cardBody(entry, itemOrg: itemOrg) {
                TypeStrip(segments: item.segments).equatable()
                Text("\(minutes(item.minutes)) · \(count(item.momentSummaries.count, singular: L10n.tr("moment"), plural: L10n.tr("moments"))) · \(count(item.activityCount, singular: L10n.tr("activité"), plural: L10n.tr("activités")))")
                    .font(.caption).foregroundStyle(.tertiary).lineLimit(1)
            }
        }
        .buttonStyle(.plain).hoverLift()
        .draggable(entry.primaryKey)
        .contextMenu { entryContextMenu(entry, itemOrg: itemOrg) }
    }

    private func siteCard(_ entry: HomeEntry, site: SiteDesignSummary, itemOrg: ItemOrganization) -> some View {
        Button { openSite(site) } label: {
            cardBody(entry, itemOrg: itemOrg) {
                Capsule().fill(StudioStyle.line).frame(height: 6).accessibilityHidden(true)
                HStack(spacing: 6) {
                    if opening == site.id { ProgressView().controlSize(.mini) }
                    Text(opening == site.id ? L10n.tr("Téléchargement…")
                         : site.sharedWithMe ? SiteLibraryDate.sharing(site) : L10n.tr("Sur votre compte"))
                        .lineLimit(1)
                }
                .font(.caption).foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain).hoverLift()
        .disabled(opening != nil || !online)
        .draggable(entry.primaryKey)
        .contextMenu { entryContextMenu(entry, itemOrg: itemOrg) }
    }

    private func cardBody<Footer: View>(_ entry: HomeEntry, itemOrg: ItemOrganization, @ViewBuilder footer: () -> Footer) -> some View {
        let folder = activeFolder == nil ? organization.folder(id: itemOrg.folderID) : nil
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(modifiedText(entry))
                Spacer(minLength: 4)
                origin(entry)
                favoriteButton(entry, isFavorite: itemOrg.isFavorite)
            }
            .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(entry.title).font(.headline).foregroundStyle(.primary).lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            if let folder {
                FolderPillBadge(folder: folder) { sidebarSelection = .folder(folder.id) }
            }
            if !itemOrg.tags.isEmpty {
                ScenarioTagChips(tags: itemOrg.tags, activeTag: activeTagSelection, limit: 3, onTap: toggleTagFilter)
            }
            Spacer(minLength: 2)
            footer()
        }
        .padding(16).frame(maxWidth: .infinity, minHeight: 162, alignment: .topLeading)
        .studioCard()
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func favoriteButton(_ entry: HomeEntry, isFavorite: Bool) -> some View {
        Button {
            organization.toggleFavorite(for: entry.primaryKey, fallbacks: entry.fallbacks)
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
                .font(.subheadline)
                .foregroundStyle(isFavorite ? Color.orange : .secondary)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isFavorite ? "Retirer des favoris" : "Ajouter aux favoris")
    }

    @ViewBuilder private func origin(_ entry: HomeEntry) -> some View {
        if entry.shared {
            Image(systemName: "person.2.fill").accessibilityLabel(entry.site.map(SiteLibraryDate.sharing) ?? L10n.tr("Partagé"))
        }
        if entry.file == nil {
            Image(systemName: "icloud.and.arrow.down").accessibilityLabel("Sur votre compte, à télécharger")
        } else if entry.file?.linked == true {
            Image(systemName: "checkmark.icloud").accessibilityLabel("Lié à votre compte")
        }
    }

    @ViewBuilder private func entryContextMenu(_ entry: HomeEntry, itemOrg: ItemOrganization) -> some View {
        if let item = entry.file {
            Button { library.open(item.url) } label: { Label("Ouvrir", systemImage: "doc.text") }
        } else if let site = entry.site {
            Button { openSite(site) } label: { Label("Ouvrir sur l’iPad", systemImage: "icloud.and.arrow.down") }
                .disabled(opening != nil || !online)
        }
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
            organizingEntry = PadOrganizeTarget(id: entry.id, title: entry.title,
                                                primaryKey: entry.primaryKey, fallbacks: entry.fallbacks)
        } label: { Label("Classer (dossier et étiquettes)…", systemImage: "tag") }

        if let item = entry.file {
            Divider()
            Button { library.duplicate(item) } label: { Label("Dupliquer", systemImage: "plus.square.on.square") }
            ShareLink(item: item.url) { Label("Partager le fichier JSON", systemImage: "square.and.arrow.up") }
            Divider()
            Button(role: .destructive) { pendingDelete = item } label: { Label("Supprimer…", systemImage: "trash") }
        }
    }

    private func toggleTagFilter(_ tapped: String) {
        if let current = tagFilter, OrganizationText.matches(current, tapped) {
            tagFilter = nil
        } else if case .tag(let current)? = sidebarSelection, OrganizationText.matches(current, tapped) {
            sidebarSelection = .all
        } else {
            tagFilter = tapped
        }
    }

    private func openSite(_ site: SiteDesignSummary) {
        guard let workspace = account.workspace, opening == nil else { return }
        opening = site.id
        Task {
            defer { opening = nil }
            do {
                let record = try await workspace.downloadToMac(site.id)
                try await SiteDocumentOpener.open(record.id, workspace: workspace)
            } catch { library.message = error.localizedDescription }
        }
    }

    // MARK: Barre d’outils

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button { creatingFolder = true } label: { Label("Nouveau dossier", systemImage: "folder.badge.plus") }
            Button { PadPresenter.open("site-account") } label: {
                Label(account.user == nil ? L10n.tr("Mon compte") : L10n.tr("Mes scénarios en ligne"), systemImage: "person.crop.circle")
            }
            Button { PadPresenter.open("settings") } label: { Label("Réglages de l’assistant", systemImage: "gearshape") }
            Button { HelpCenter.shared.select(.start); PadPresenter.open("help") } label: { Label("Aide", systemImage: "questionmark.circle") }
        }
    }

    private func createBlank() {
        var scenario = Scenario.blank()
        scenario.fields["topPanelCollapsed"] = .bool(false)
        createInActiveContext(scenario)
    }

    /// Crée le scénario dans le dossier, favori ou étiquette actuellement affiché (comme Audience).
    private func createInActiveContext(_ scenario: Scenario, startWithAI: Bool = false) {
        guard let url = library.create(scenario, startWithAI: startWithAI) else { return }
        let key = OrganizationStore.fileKey(for: url)
        switch sidebarSelection {
        case .folder(let id): organization.move(key, to: id)
        case .favorites: organization.setFavorite(true, for: key)
        case .tag(let tag): organization.setTags([tag], for: key)
        default: break
        }
    }

    private var online: Bool {
#if DEBUG
        if HomeDemo.designs != nil { return true }
#endif
        return account.networkAvailable
    }

    private func modifiedText(_ entry: HomeEntry, prefix: Bool = false) -> String {
        guard entry.modified > .distantPast else { return prefix ? L10n.tr("Date de modification inconnue") : L10n.tr("Date inconnue") }
        let relative = entry.modified.formatted(.relative(presentation: .named).locale(L10n.locale))
        return prefix ? L10n.fmt("Modifié %@", relative) : relative.prefix(1).uppercased() + relative.dropFirst()
    }

    private func minutes(_ value: Double) -> String { "\(value.formatted()) min" }
    private func count(_ value: Int, singular: String, plural: String) -> String { "\(value) \(value > 1 ? plural : singular)" }
}

// MARK: - Liste unifiée

private struct PadOrganizeTarget: Identifiable {
    let id: String
    let title: String
    let primaryKey: String
    let fallbacks: [String]
}

private struct HomeEntry: Identifiable {
    let id: String
    let title: String
    let modified: Date
    let primaryKey: String
    let fallbacks: [String]
    let file: PadLibraryItem?
    let site: SiteDesignSummary?
    var shared: Bool { site?.shared == true || site?.sharedWithMe == true }
}

private enum HomeScope: String, CaseIterable, Identifiable {
    case all, device, account, shared
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: L10n.tr("Tous")
        case .device: L10n.tr("Sur l’iPad")
        case .account: L10n.tr("Sur le compte")
        case .shared: L10n.tr("Partagés")
        }
    }
    var emptyText: String {
        switch self {
        case .all: ""
        case .device: L10n.tr("Aucun scénario n’est encore enregistré sur l’iPad.")
        case .account: L10n.tr("Aucun scénario du compte n’est en attente de téléchargement. Ceux déjà ouverts sur l’iPad figurent sous «\u{00A0}Sur l’iPad\u{00A0}».")
        case .shared: L10n.tr("Aucun scénario partagé pour l’instant.")
        }
    }
    func includes(_ entry: HomeEntry) -> Bool {
        switch self {
        case .all: true
        case .device: entry.file != nil
        case .account: entry.file == nil
        case .shared: entry.shared
        }
    }
}

private struct AccountListing: Equatable {
    var accountKey: String?
    var designs: [SiteDesignSummary] = []
    var remoteIDs: [UUID: Int] = [:]
    var refreshing = false
}

private struct AccountListingMirror: View {
    @ObservedObject var workspace: SiteSyncWorkspace
    @Binding var listing: AccountListing

    private var current: AccountListing {
        AccountListing(accountKey: workspace.account.key, designs: workspace.remoteDesigns,
                       remoteIDs: Dictionary(workspace.records.compactMap { record in record.remoteID.map { (record.id, $0) } },
                                             uniquingKeysWith: { first, _ in first }),
                       refreshing: workspace.refreshing)
    }

    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .onAppear { listing = current }
            .onChange(of: current) { _, value in listing = value }
    }
}

#if DEBUG
private enum HomeDemo {
    static let designs: [SiteDesignSummary]? = {
        guard ProcessInfo.processInfo.arguments.contains("--home-demo") else { return nil }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX"); format.dateFormat = "yyyy-MM-dd HH:mm:ss"
        func ago(_ hours: Double) -> String { format.string(from: Date().addingTimeInterval(-hours * 3600)) }
        return [
            SiteDesignSummary(id: -1, title: "La Révolution française en débat", revision: 4, updatedAt: ago(3)),
            SiteDesignSummary(id: -2, title: "Écrire un portrait\u{00A0}: atelier d’écriture", revision: 2, updatedAt: ago(30),
                              role: "editor", owner: "Marie", shared: true),
            SiteDesignSummary(id: -3, title: "Fonctions affines\u{00A0}: situations concrètes", revision: 7, updatedAt: ago(26 * 24)),
        ]
    }()
}
#endif
