import SwiftUI
#if os(macOS)
import AppKit
#endif

struct ScenarioTemplate: Decodable, Identifiable, Sendable {
    struct Entry: Decodable, Sendable {
        let id: String
        let titleFr: String
        let titleEn: String?
        let summaryFr: String
        let summaryEn: String?
        let family: String
        let familyLabelFr: String
        let familyLabelEn: String?
        let keywords: String
        let minutes: Int
        let momentCount: Int
        let activityCount: Int
        let mode: String
        let placeholdersFr: [String]
        let placeholdersEn: [String]?

        var localizedTitle: String { L10n.pick(fr: titleFr, en: titleEn) }
        var localizedSummary: String { L10n.pick(fr: summaryFr, en: summaryEn) }
        var localizedFamilyLabel: String { L10n.pick(fr: familyLabelFr, en: familyLabelEn) }
    }
    let entry: Entry
    let design: Scenario
    var id: String { entry.id }
    static let bundled: Result<[ScenarioTemplate], Error> = Result {
        guard let url = Bundle.module.url(forResource: "models", withExtension: "json") else {
            throw ScenarioError.invalid(L10n.tr("La bibliothèque de modèles est absente de l’application."))
        }
        return try JSONDecoder().decode([ScenarioTemplate].self, from: Data(contentsOf: url))
    }
}

struct WelcomeView: View {
    let create: () -> Void
    let models: () -> Void
    let open: () -> Void
    let createWithAI: () -> Void
    /// Présent sur l’accueil de l’app uniquement : ouvre le compte et les scénarios du site.
    var account: (() -> Void)? = nil
    var body: some View {
        // Un seul bloc compact, centré dans la fenêtre quelle que soit sa taille ;
        // côte à côte, ou l’un sous l’autre lorsque la largeur manque (iPad en portrait).
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 40) { brand.frame(width: 330); actions }.fixedSize()
            VStack(spacing: 28) { brand.frame(width: 330); actions }.fixedSize()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .ignoresSafeArea(.container, edges: .top)
#if os(macOS)
        .clearsInitialFocus()
#endif
    }
    private var actions: some View {
        VStack(spacing: 12) {
            startRow(L10n.tr("Créer un scénario"), icon: "plus", tint: Color.accentColor,
                     description: L10n.tr("Partez d’une page blanche et donnez forme à votre scénario pédagogique."), perform: create)
            startRow(L10n.tr("Importer un modèle"), icon: "layers", tint: StudioStyle.color("practice"),
                     description: L10n.tr("Parcourez la bibliothèque, visualisez les modèles, puis adaptez celui qui vous convient."), perform: models)
            startRow(L10n.tr("Ouvrir un scénario partagé"), icon: "folder", tint: StudioStyle.color("read"),
                     description: L10n.tr("JSON, Markdown, Excel, CSV, Word, HTML ou LDJ."), perform: open)
            startRow(L10n.tr("Créer avec l’IA"), icon: "wand", tint: StudioStyle.color("discuss"),
                     description: L10n.tr("Construisez votre scénario en dialoguant avec l’assistant de votre choix."), perform: createWithAI)
            if let account {
                startRow(L10n.tr("Mon compte et mes scénarios"), icon: "account", tint: StudioStyle.color("collaborate"),
                         description: L10n.fmt("Retrouvez sur %@ les scénarios de votre compte scenarisation.eu.", Platform.thisDevice), perform: account)
            }
        }.frame(width: 400)
    }
    private var brand: some View {
        VStack(spacing: 18) {
            WelcomeIllustration().frame(width: 330, height: 238)
            VStack(spacing: 6) {
                Text("Scénarisation").font(.system(size: 36, weight: .bold))
                Text("Concevez, analysez et partagez\nvos scénarios pédagogiques.")
                    .font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            Text("Yann Houry & François Jourde").font(.caption).foregroundStyle(.tertiary).padding(.top, 14)
        }
    }
    private func startRow(_ title: String, icon: String, tint: Color, description: String,
                          perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 14) {
                FA(name: icon, size: 18).foregroundStyle(.white).frame(width: 46, height: 46)
                    .background(LinearGradient(colors: [tint, tint.opacity(0.78)], startPoint: .top, endPoint: .bottom),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: tint.opacity(0.35), radius: 6, y: 3)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(description).font(.callout).foregroundStyle(.secondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                FA(name: "arrow", size: 11).foregroundStyle(.tertiary)
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(radius: 20, interactive: true)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }.buttonStyle(.plain).hoverLift()
    }
}


extension View {
    /// Retire le focus que macOS donne d’office au premier bouton d’une fenêtre ou d’une feuille
    /// (« Fermer » entouré de bleu). Le clavier garde ensuite sa navigation et son cadre natifs.
    @ViewBuilder func clearsInitialFocus() -> some View {
#if os(macOS)
        background(InitialFocusReset().frame(width: 0, height: 0))
#else
        self
#endif
    }
}

#if os(macOS)
/// Retirer le focus que macOS donne d’office à chaque activation de la fenêtre qui contient la vue :
/// l’accueil, laissé ouvert puis rappelé par ⌘N, redevient actif sans être recréé. Avec la navigation
/// complète au clavier, ce focus dessine un cadre bleu sur le premier bouton.
private struct InitialFocusReset: NSViewRepresentable {
    func makeNSView(context: Context) -> FocusView { FocusView() }
    func updateNSView(_ nsView: FocusView, context: Context) {}

    final class FocusView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            NotificationCenter.default.addObserver(self, selector: #selector(becameKey(_:)),
                name: NSWindow.didBecomeKeyNotification, object: window)
            if window.isKeyWindow { clearFocus(in: window) }
        }

        @objc private func becameKey(_ notification: Notification) {
            guard let window = notification.object as? NSWindow else { return }
            clearFocus(in: window)
        }

        private func clearFocus(in window: NSWindow) {
            // Laisser AppKit, puis SwiftUI, placer leur focus par défaut avant de le retirer.
            // Un champ de texte en cours de saisie garde le sien.
            for delay in [0.0, 0.15, 0.4] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self, weak window] in
                    guard let self, let window, self.window === window, window.isKeyWindow,
                          !(window.firstResponder is NSText) else { return }
                    window.makeFirstResponder(nil)
                }
            }
        }
    }
}
#endif

struct TemplateLibrary: View {
    let use: (Scenario) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var family = ""
    @State private var duration = ""
    @State private var moments = ""
    @State private var mode = ""
    @State private var type = ""
    @State private var preview: ScenarioTemplate?

    private var filtersActive: Bool { ![family, duration, moments, mode, type].allSatisfy(\.isEmpty) }

    var body: some View {
        NavigationStack {
            Group {
                switch ScenarioTemplate.bundled {
                case .failure(let error):
                    ContentUnavailableView("Modèles indisponibles", systemImage: "exclamationmark.triangle",
                                           description: Text(error.localizedDescription))
                case .success(let templates):
                    if let preview { previewPage(preview) } else { gallery(templates).searchable(text: $search, prompt: "Rechercher un modèle") }
                }
            }
            .navigationTitle(preview?.entry.localizedTitle ?? L10n.tr("Modèles"))
            .navigationSubtitle(preview?.entry.localizedFamilyLabel ?? "")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                if let preview {
                    ToolbarItem(placement: .navigation) {
                        Button { withAnimation(.snappy) { self.preview = nil } } label: { Label("Tous les modèles", systemImage: "chevron.left") }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Importer ce modèle") { use(preview.design) }.keyboardShortcut(.defaultAction)
                    }
                }
            }
        }
        .desktopFrame(minWidth: 820, idealWidth: 980, minHeight: 560, idealHeight: 700)
    }

    private func previewPage(_ item: ScenarioTemplate) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(item.entry.localizedSummary).font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    stat("\(item.entry.minutes) min", icon: "clock")
                    stat(L10n.fmt("%lld moments", item.entry.momentCount), icon: "moment")
                    stat(L10n.fmt("%lld activités", item.entry.activityCount), icon: "list")
                }
                TypeStrip(segments: TypeSegment.from(item.design), height: 8).equatable()
                ScenarioSummary(title: L10n.tr("Aperçu du scénario"), scenario: item.design)
                    .padding(20).studioCard()
            }.padding(24).frame(maxWidth: 820).frame(maxWidth: .infinity)
        }
    }
    private func stat(_ text: String, icon: String) -> some View {
        Label { Text(text) } icon: { FA(name: icon, size: 11) }
            .font(.callout.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 7).glassCapsule()
    }

    private func gallery(_ templates: [ScenarioTemplate]) -> some View {
        let filtered = templates.filter(matches)
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                filters(templates)
                if filtered.isEmpty {
                    ContentUnavailableView("Aucun modèle", systemImage: "magnifyingglass",
                                           description: Text("Aucun modèle ne correspond à ces filtres."))
                        .padding(.top, 40)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 16, alignment: .top)], spacing: 16) {
                        ForEach(filtered) { item in modelCard(item) }
                    }
                }
            }.padding(24)
        }
        .navigationSubtitle(L10n.fmt("%lld modèles", filtered.count))
    }

    private func filters(_ templates: [ScenarioTemplate]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(L10n.tr("Famille"), selection: $family,
                     options: Dictionary(grouping: templates, by: { $0.entry.family }).values.compactMap(\.first)
                        .sorted { $0.entry.localizedFamilyLabel < $1.entry.localizedFamilyLabel }.map { Choice($0.entry.family, $0.entry.localizedFamilyLabel) })
                chip(L10n.tr("Durée"), selection: $duration, options: [Choice("short", L10n.tr("30 min ou moins")), Choice("lesson", L10n.tr("31 à 60 min")), Choice("long", L10n.tr("Plus d’une heure"))])
                chip(L10n.tr("Moments"), selection: $moments, options: [Choice("few", L10n.tr("1 à 3")), Choice("medium", L10n.tr("4 à 5")), Choice("many", L10n.tr("6 et plus"))])
                chip(L10n.tr("Diffusion"), selection: $mode, options: [Choice("onsite", L10n.tr("Présentiel")), Choice("online", L10n.tr("Distanciel")), Choice("hybrid", L10n.tr("Hybride"))])
                chip(L10n.tr("Apprentissage"), selection: $type, options: Pedagogy.types)
                if filtersActive {
                    Button("Réinitialiser") { withAnimation(.snappy) { family = ""; duration = ""; moments = ""; mode = ""; type = "" } }
                        .buttonStyle(.borderless).foregroundStyle(.secondary)
                }
            }.padding(.vertical, 2).padding(.horizontal, 1)
        }
    }
    private func chip(_ title: String, selection: Binding<String>, options: [Choice]) -> some View {
        let current = options.first { $0.id == selection.wrappedValue }
        return Menu {
            Picker(title, selection: selection) {
                Text("Tous").tag("")
                ForEach(options) { Text($0.label).tag($0.id) }
            }.pickerStyle(.inline).labelsHidden()
        } label: {
            Text(current.map { L10n.fmt("%@ : %@", title, $0.label) } ?? title)
        }
        .menuStyle(.button).studioButtons().tint(current == nil ? nil : Color.accentColor).fixedSize()
    }
    private func matches(_ item: ScenarioTemplate) -> Bool {
        let e = item.entry
        return (search.isEmpty || [e.titleFr, e.titleEn ?? "", e.summaryFr, e.summaryEn ?? "", e.keywords].joined(separator: " ").localizedStandardContains(search)) &&
            (family.isEmpty || family == e.family) && (mode.isEmpty || mode == e.mode) &&
            (duration.isEmpty || (duration == "short" && e.minutes <= 30) || (duration == "lesson" && (31...60).contains(e.minutes)) || (duration == "long" && e.minutes > 60)) &&
            (moments.isEmpty || (moments == "few" && e.momentCount <= 3) || (moments == "medium" && (4...5).contains(e.momentCount)) || (moments == "many" && e.momentCount >= 6)) &&
            (type.isEmpty || item.design.moments.flatMap(\.activities).contains { $0["type"] == type })
    }
    private func modelCard(_ item: ScenarioTemplate) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(item.entry.localizedFamilyLabel).font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 6)
                Text("\(item.entry.minutes) min").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
            Text(item.entry.localizedTitle).font(.headline).lineLimit(2, reservesSpace: true)
            Text(item.entry.localizedSummary).font(.callout).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
            Spacer(minLength: 2)
            TypeStrip(segments: TypeSegment.from(item.design)).equatable()
            HStack {
                Text(L10n.fmt("%lld moments · %lld activités", item.entry.momentCount, item.entry.activityCount))
                    .font(.caption).foregroundStyle(.tertiary)
                Spacer()
                Button("Importer") { use(item.design) }.studioButtons().controlSize(.small)
            }
        }
        .padding(16).frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
        .studioCard().hoverLift()
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture { withAnimation(.snappy) { preview = item } }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.entry.localizedTitle)
        .accessibilityAction(named: L10n.tr("Visualiser")) { preview = item }
    }
}
