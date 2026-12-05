import SwiftUI

/// Accueil de l’iPad : en-tête illustré, les quatre entrées de l’accueil Mac, le dernier scénario modifié,
/// puis tous les scénarios, qu’ils soient enregistrés sur l’iPad ou seulement sur le compte scenarisation.eu
/// (créés sur le site, sur le Mac ou sur un autre appareil).
struct PadHomeView: View {
    @ObservedObject private var library = PadLibrary.shared
    @ObservedObject private var account = SiteAccountModel.shared
    @State private var listing = AccountListing()
    @State private var showModels = false
    @State private var showImport = false
    @State private var search = ""
    @State private var scope = HomeScope.all
    @State private var pendingDelete: PadLibraryItem?
    /// Scénario du compte en cours de téléchargement.
    @State private var opening: Int?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    if search.isEmpty {
                        header
                        actions
                        if let featured, let item = featured.file { resume(featured, item: item) }
                    }
                    scenarios
                }
                .padding(.horizontal, 28).padding(.top, 4).padding(.bottom, 40)
            }
            .background(StudioStyle.canvas)
            .searchable(text: $search, prompt: "Rechercher un scénario")
            // L’en-tête porte déjà le nom de l’app.
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .refreshable { library.reload(); await refreshAccount() }
            .task(id: account.networkAvailable) { await refreshAccount() }
        }
        .background {
            if let workspace = account.workspace { AccountListingMirror(workspace: workspace, listing: $listing) }
        }
        .onChange(of: account.workspace == nil) { _, missing in if missing { listing = AccountListing() } }
        .onAppear { library.reload() }
        .sheet(isPresented: $showModels) {
            TemplateLibrary { scenario in showModels = false; library.create(scenario) }
        }
        .fileImporter(isPresented: $showImport, allowedContentTypes: ScenarioImporter.contentTypes) { result in
            switch result {
            case .success(let url): library.importFile(url)
            case .failure(let error): library.message = error.localizedDescription
            }
        }
        .confirmationDialog("Supprimer ce scénario de l’iPad ?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { if let item = pendingDelete { library.delete(item) }; pendingDelete = nil }
            } message: {
                Text(pendingDelete?.linked == true
                     ? "Le fichier est supprimé de l’iPad. Le scénario reste sur votre compte scenarisation.eu."
                     : "Le fichier est définitivement supprimé de l’iPad.")
            }
    }

    // MARK: Données

    /// Fichiers de l’iPad et scénarios du compte réunis en une seule liste, du plus récemment modifié au plus ancien.
    /// Un scénario présent des deux côtés n’apparaît qu’une fois, sous la date de sa dernière modification connue.
    private var entries: [HomeEntry] {
        var linked = Set<Int>()
        var result = library.items.map { item -> HomeEntry in
            let remoteID = item.identity.flatMap { $0.accountKey == listing.accountKey ? listing.remoteIDs[$0.id] : nil }
            let site = remoteID.flatMap { id in designs.first { $0.id == id } }
            if let remoteID { linked.insert(remoteID) }
            let siteDate = site.flatMap { SiteLibraryDate.parse($0.updatedAt) } ?? .distantPast
            return HomeEntry(id: item.url.absoluteString, title: item.title, modified: max(item.modified, siteDate),
                             file: item, site: site)
        }
        for site in designs where !linked.contains(site.id) {
            result.append(HomeEntry(id: "site-\(site.id)", title: site.title.isEmpty ? "Sans titre" : site.title,
                                    modified: SiteLibraryDate.parse(site.updatedAt) ?? .distantPast, file: nil, site: site))
        }
        return result.sorted { $0.modified > $1.modified }
    }

    private var designs: [SiteDesignSummary] {
#if DEBUG
        if let demo = HomeDemo.designs { return listing.designs + demo }
#endif
        return listing.designs
    }

    /// Dernier scénario de l’iPad modifié, mis en avant pour reprendre le travail.
    private var featured: HomeEntry? { entries.first { $0.file != nil } }

    private var visible: [HomeEntry] {
        let hidden = search.isEmpty ? featured?.id : nil
        return entries.filter { entry in
            entry.id != hidden && scope.includes(entry)
                && (search.isEmpty || entry.title.localizedStandardContains(search))
        }
    }

    private func refreshAccount() async {
        guard account.networkAvailable, let workspace = account.workspace else { return }
        try? await workspace.refresh()
    }

    // MARK: En-tête

    /// Le carnet illustré ouvre la ligne, comme une marque, et le texte s’aligne à sa droite.
    private var header: some View {
        HStack(alignment: .center, spacing: 28) {
            WelcomeIllustration().frame(width: 230, height: 166)
            VStack(alignment: .leading, spacing: 8) {
                Text("Scénarisation").font(.system(size: 40, weight: .bold))
                Text("Concevez, analysez et partagez vos scénarios pédagogiques.")
                    .font(.title3).foregroundStyle(.secondary)
                accountStatus.padding(.top, 14)
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var accountStatus: some View {
        if let name = displayedUser {
            HStack(spacing: 12) {
                Text(name.prefix(1).uppercased()).font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white).frame(width: 34, height: 34)
                    .background(LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.72)],
                                               startPoint: .top, endPoint: .bottom), in: Circle())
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
        connected ? "Connecté à scenarisation.eu" : "Session déconnectée · scénarios de l’iPad disponibles"
    }

    // MARK: Entrées

    private var actions: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14, alignment: .top)], spacing: 14) {
            tile("Créer un scénario", detail: "Partir d’une page blanche.", icon: "plus", tint: .accentColor,
                 perform: createBlank)
            tile("Importer un modèle", detail: "Adapter un modèle de la bibliothèque.", icon: "layers",
                 tint: StudioStyle.color("practice")) { showModels = true }
            tile("Ouvrir un fichier", detail: "JSON, Markdown, Excel, Word, HTML ou LDJ.", icon: "folder",
                 tint: StudioStyle.color("read")) { showImport = true }
            tile("Créer avec l’IA", detail: "Dialoguer avec l’assistant de votre choix.", icon: "wand",
                 tint: StudioStyle.color("discuss")) { library.create(.blank(), startWithAI: true) }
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
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: "Reprendre")
            Button { library.open(item.url) } label: {
                HStack(alignment: .top, spacing: 26) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            Text(modifiedText(entry, prefix: true))
                            origin(entry)
                        }
                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(entry.title).font(.title2.weight(.semibold)).foregroundStyle(.primary)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        HStack(spacing: 8) {
                            stat(minutes(item.minutes), icon: "clock")
                            stat(count(item.moments.count, "moment"), icon: "moment")
                            stat(count(item.activities.count, "activité"), icon: "list")
                        }
                        Spacer(minLength: 6)
                        TypeStrip(activities: item.activities, height: 8)
                        HStack(spacing: 6) { Text("Ouvrir"); FA(name: "arrow", size: 11) }
                            .font(.callout.weight(.semibold)).foregroundStyle(.tint)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !item.moments.isEmpty {
                        Divider()
                        momentList(item.moments).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(22).frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
                .studioCard(radius: 20)
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain).hoverLift()
            .contextMenu { fileMenu(item) }
        }
    }

    private func momentList(_ moments: [Moment]) -> some View {
        let shown = 5
        return VStack(alignment: .leading, spacing: 11) {
            Text("Déroulé").font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
            ForEach(Array(moments.prefix(shown).enumerated()), id: \.offset) { _, moment in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(moment["title"].isEmpty ? "Moment sans titre" : moment["title"])
                            .font(.callout.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                        TypeStrip(activities: moment.activities, height: 4)
                    }
                    Text(minutes(moment.duration)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        .frame(minWidth: 52, alignment: .trailing)
                }
            }
            if moments.count > shown {
                let rest = moments.count - shown
                Text(rest == 1 ? "et 1 autre moment" : "et \(rest) autres moments")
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

    private var scenarios: some View {
        let all = entries
        let shown = visible
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                SectionTitle(text: search.isEmpty ? "Mes scénarios" : "Résultats")
                if !all.isEmpty { Text("\(all.count)").font(.title3).foregroundStyle(.tertiary).monospacedDigit() }
                Spacer(minLength: 12)
                if !all.isEmpty {
                    Picker("Afficher", selection: $scope) {
                        ForEach(HomeScope.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
            }
            if all.isEmpty {
                ContentUnavailableView {
                    Label("Aucun scénario pour l’instant", systemImage: "square.stack")
                } description: {
                    Text("Créez un scénario ou importez un modèle\u{00A0}: il apparaîtra ici, comme ceux de votre compte scenarisation.eu.")
                }
                .padding(.vertical, 20)
            } else if shown.isEmpty {
                if !search.isEmpty { ContentUnavailableView.search(text: search).padding(.top, 20) }
                else {
                    Text(scope.emptyText).font(.callout).foregroundStyle(.secondary).padding(.vertical, 12)
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16, alignment: .top)], spacing: 16) {
                    ForEach(shown) { entry in
                        if let item = entry.file { fileCard(entry, item: item) }
                        else if let site = entry.site { siteCard(entry, site: site) }
                    }
                }
            }
        }
    }

    private func fileCard(_ entry: HomeEntry, item: PadLibraryItem) -> some View {
        Button { library.open(item.url) } label: {
            cardBody(entry) {
                TypeStrip(activities: item.activities)
                Text("\(minutes(item.minutes)) · \(count(item.moments.count, "moment")) · \(count(item.activities.count, "activité"))")
                    .font(.caption).foregroundStyle(.tertiary).lineLimit(1)
            }
        }
        .buttonStyle(.plain).hoverLift()
        .contextMenu { fileMenu(item) }
    }

    /// Scénario du compte absent de l’iPad : il est téléchargé dans la bibliothèque à l’ouverture.
    private func siteCard(_ entry: HomeEntry, site: SiteDesignSummary) -> some View {
        Button { openSite(site) } label: {
            cardBody(entry) {
                Capsule().fill(StudioStyle.line).frame(height: 6).accessibilityHidden(true)
                HStack(spacing: 6) {
                    if opening == site.id { ProgressView().controlSize(.mini) }
                    Text(opening == site.id ? "Téléchargement…"
                         : site.sharedWithMe ? SiteLibraryDate.sharing(site) : "Sur votre compte")
                        .lineLimit(1)
                }
                .font(.caption).foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain).hoverLift()
        .disabled(opening != nil || !online)
        .contextMenu {
            Button { openSite(site) } label: { Label("Ouvrir sur l’iPad", systemImage: "icloud.and.arrow.down") }
                .disabled(opening != nil || !online)
        }
    }

    private func cardBody<Footer: View>(_ entry: HomeEntry, @ViewBuilder footer: () -> Footer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(modifiedText(entry))
                Spacer(minLength: 4)
                origin(entry)
            }
            .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(entry.title).font(.headline).foregroundStyle(.primary).lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 2)
            footer()
        }
        .padding(16).frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .studioCard()
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// Provenance : fichier lié au compte, scénario partagé ou scénario resté sur le compte.
    @ViewBuilder private func origin(_ entry: HomeEntry) -> some View {
        if entry.shared {
            Image(systemName: "person.2.fill").accessibilityLabel(entry.site.map(SiteLibraryDate.sharing) ?? "Partagé")
        }
        if entry.file == nil {
            Image(systemName: "icloud.and.arrow.down").accessibilityLabel("Sur votre compte, à télécharger")
        } else if entry.file?.linked == true {
            Image(systemName: "checkmark.icloud").accessibilityLabel("Lié à votre compte")
        }
    }

    @ViewBuilder private func fileMenu(_ item: PadLibraryItem) -> some View {
        Button { library.open(item.url) } label: { Label("Ouvrir", systemImage: "doc.text") }
        Button { library.duplicate(item) } label: { Label("Dupliquer", systemImage: "plus.square.on.square") }
        ShareLink(item: item.url) { Label("Partager le fichier JSON", systemImage: "square.and.arrow.up") }
        Divider()
        Button(role: .destructive) { pendingDelete = item } label: { Label("Supprimer…", systemImage: "trash") }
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
            Button { PadPresenter.open("site-account") } label: {
                Label(account.user == nil ? "Mon compte" : "Mes scénarios en ligne", systemImage: "person.crop.circle")
            }
            Button { PadPresenter.open("settings") } label: { Label("Réglages de l’assistant", systemImage: "gearshape") }
            Button { HelpCenter.shared.select(.start); PadPresenter.open("help") } label: { Label("Aide", systemImage: "questionmark.circle") }
        }
    }

    private func createBlank() {
        var scenario = Scenario.blank()
        scenario.fields["topPanelCollapsed"] = .bool(false)
        library.create(scenario)
    }

    private var online: Bool {
#if DEBUG
        if HomeDemo.designs != nil { return true }
#endif
        return account.networkAvailable
    }

    private func modifiedText(_ entry: HomeEntry, prefix: Bool = false) -> String {
        guard entry.modified > .distantPast else { return prefix ? "Date de modification inconnue" : "Date inconnue" }
        let relative = entry.modified.formatted(.relative(presentation: .named))
        return prefix ? "Modifié \(relative)" : relative.prefix(1).uppercased() + relative.dropFirst()
    }

    private func minutes(_ value: Double) -> String { "\(value.formatted()) min" }
    private func count(_ value: Int, _ noun: String) -> String { "\(value) \(noun)\(value > 1 ? "s" : "")" }
}

// MARK: - Liste unifiée

/// Scénario de l’accueil : un fichier de l’iPad (lié ou non au compte) ou un scénario resté sur le compte.
private struct HomeEntry: Identifiable {
    let id: String
    let title: String
    let modified: Date
    let file: PadLibraryItem?
    let site: SiteDesignSummary?
    var shared: Bool { site?.shared == true || site?.sharedWithMe == true }
}

private enum HomeScope: String, CaseIterable, Identifiable {
    case all, device, account, shared
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: "Tous"
        case .device: "Sur l’iPad"
        case .account: "Sur le compte"
        case .shared: "Partagés"
        }
    }
    var emptyText: String {
        switch self {
        case .all: ""
        case .device: "Aucun scénario n’est encore enregistré sur l’iPad."
        case .account: "Aucun scénario du compte n’est en attente de téléchargement. Ceux déjà ouverts sur l’iPad figurent sous «\u{00A0}Sur l’iPad\u{00A0}»."
        case .shared: "Aucun scénario partagé pour l’instant."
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

/// Ce que l’accueil retient du compte : la liste du site et le scénario du site auquel chaque fichier lié correspond.
private struct AccountListing: Equatable {
    var accountKey: String?
    var designs: [SiteDesignSummary] = []
    var remoteIDs: [UUID: Int] = [:]
    var refreshing = false
}

/// Recopie la liste du compte observé, qui peut apparaître ou disparaître avec la connexion.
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
/// Captures et essais : `--home-demo` ajoute à l’accueil des scénarios fictifs du compte, sans connexion.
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
