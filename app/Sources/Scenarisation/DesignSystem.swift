import SwiftUI

// MARK: - Palette et symboles

enum StudioStyle {
    /// Fond des cartes : blanc en clair, gris élevé en sombre (couleur système, suit le mode).
    static let surface = Color.platformSurface
    /// Fond de la zone de travail.
    static let canvas = Color.platformCanvas
    /// Fond discret des champs de saisie.
    static let field = Color.primary.opacity(0.055)
    static let line = Color.primary.opacity(0.09)
    static let muted = Color.secondary
    /// Couleurs des types d’apprentissage, partagées avec les exports HTML et Word.
    static let typeHex: [String: UInt32] = ["undefined": 0xc4c9d1, "read": 0x4fd1c5, "investigate": 0xf28b88,
        "practice": 0xb98af0, "produce": 0x8fd16a, "discuss": 0x6aa8f2, "collaborate": 0xf0b242]
    static func hex(_ type: String) -> UInt32 { typeHex[type] ?? typeHex["undefined"]! }
    static let colors: [String: Color] = typeHex.mapValues { Color(hex: $0) }
    static func color(_ type: String) -> Color { colors[type] ?? colors["undefined"]! }

    /// Noms internes → symboles SF Symbols (iconographie native de macOS).
    static let symbols: [String: String] = ["plus": "plus", "layers": "square.stack.3d.up", "import": "square.and.arrow.down",
        "export": "square.and.arrow.up", "save": "tray.and.arrow.down", "folder": "folder", "eye": "eye",
        "list": "list.bullet", "columns": "rectangle.split.3x1", "grid": "tablecells", "close": "xmark",
        "copy": "plus.square.on.square", "clock": "clock", "expand": "arrow.up.left.and.arrow.down.right",
        "chevron": "chevron.down", "arrow": "arrow.right", "back": "chevron.left", "wand": "sparkles",
        "tools": "graduationcap",
        // Options pédagogiques : équivalents SF Symbols des icônes Font Awesome du site
        // (scenarisation.eu, js/editor/config.js). Garder les deux tables alignées.
        "undefined": "circle", "read": "book", "investigate": "magnifyingglass",
        "practice": "dumbbell", "produce": "compass.drawing", "discuss": "bubble.left.and.bubble.right",
        "collaborate": "person.3", "whole": "person.3", "subgroups": "person.2", "individual": "person",
        "directed": "rectangle.inset.filled.and.person.filled",
        "guided": "point.topleft.down.to.point.bottomright.curvepath",
        "supported": "figure.and.child.holdinghands", "independent": "figure.walk",
        "sync": "clock", "async": "calendar", "onsite": "building.columns",
        "location_based": "mappin.and.ellipse", "online": "desktopcomputer", "hybrid": "shuffle",
        "other": "ellipsis", "none": "circle", "diagnostic": "magnifyingglass", "formative": "square.and.pencil",
        "summative": "graduationcap", "certificative": "rosette", "sidebar": "sidebar.leading",
        "settings": "slider.horizontal.3", "analysis": "chart.pie", "chronology": "chart.bar.xaxis",
        "board": "rectangle.split.3x1", "moment": "square.stack", "doc": "doc.text", "sliders": "slider.horizontal.3",
        "account": "person.crop.circle"]
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// Icône SF Symbol nommée par le vocabulaire interne de l’app.
struct FA: View {
    let name: String
    var size: CGFloat = 13
    var body: some View {
        Image(systemName: StudioStyle.symbols[name] ?? StudioStyle.symbols["undefined"]!)
            .font(.system(size: size, weight: .medium)).accessibilityHidden(true)
    }
}

/// Dispose les éléments de gauche à droite et revient à la ligne selon la largeur disponible.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    struct Cache {
        var width: CGFloat?
        var size: CGSize = .zero
        var positions: [CGPoint] = []
        var sizes: [CGSize] = []
        var valid = false
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache.valid = false }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let layout = compute(width: proposal.width, subviews: subviews, cache: &cache)
        return layout.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let layout = compute(width: bounds.width, subviews: subviews, cache: &cache)
        for (index, position) in layout.positions.enumerated() where index < subviews.count {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                                  anchor: .topLeading, proposal: ProposedViewSize(layout.sizes[index]))
        }
    }

    private func compute(width: CGFloat?, subviews: Subviews, cache: inout Cache) -> Cache {
        if cache.valid, cache.width == width, cache.positions.count == subviews.count { return cache }
        let available = width.flatMap { $0.isFinite ? max(0, $0) : nil } ?? .greatestFiniteMagnitude
        var positions: [CGPoint] = []
        var sizes: [CGSize] = []
        positions.reserveCapacity(subviews.count)
        sizes.reserveCapacity(subviews.count)
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0
        for subview in subviews {
            let ideal = subview.sizeThatFits(.unspecified)
            let size = ideal.width <= available ? ideal : subview.sizeThatFits(ProposedViewSize(width: available, height: nil))
            if x > 0 && x + size.width > available {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            sizes.append(size)
            usedWidth = max(usedWidth, x + size.width)
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        cache = Cache(width: width, size: CGSize(width: usedWidth, height: y + rowHeight),
                      positions: positions, sizes: sizes, valid: true)
        return cache
    }
}

// MARK: - Liquid Glass et surfaces

extension View {
    /// Surface Liquid Glass sur macOS 26, matériau translucide avant.
    @ViewBuilder func glassSurface(radius: CGFloat = 18, interactive: Bool = false) -> some View {
        if #available(macOS 26, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: .rect(cornerRadius: radius))
        } else {
            self.background(.regularMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
        }
    }
    @ViewBuilder func glassCapsule(interactive: Bool = false) -> some View {
        if #available(macOS 26, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: .capsule)
        } else {
            self.background(.regularMaterial, in: Capsule()).overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
        }
    }
    /// Boutons de commande : verre sur macOS 26, boutons bordés avant.
    @ViewBuilder func studioButtons(prominent: Bool = false) -> some View {
        if #available(macOS 26, *) {
            if prominent { self.buttonStyle(.glassProminent) } else { self.buttonStyle(.glass) }
        } else {
            if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
        }
    }
    /// Carte de contenu : fond système, bord à peine visible et ombre douce (le verre est réservé aux contrôles).
    func studioCard(radius: CGFloat = 16, shadow: Bool = true) -> some View {
        self.background(StudioStyle.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
            .shadow(color: .black.opacity(shadow ? 0.07 : 0), radius: 12, y: 4)
    }
    /// Légère élévation au survol, pour les cartes cliquables.
    func hoverLift() -> some View { modifier(HoverLift()) }
}

private struct HoverLift: ViewModifier {
    @State private var hovering = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering ? 1.012 : 1)
            .shadow(color: .black.opacity(hovering ? 0.12 : 0), radius: 16, y: 8)
            .animation(.spring(duration: 0.28, bounce: 0.25), value: hovering)
            .onHover { hovering = $0 }
    }
}

// MARK: - Composants

struct ActionLabel: View {
    let title: String
    let icon: String
    var body: some View { Label { Text(title) } icon: { FA(name: icon, size: 12) } }
}

struct IconButton: View {
    let title: String
    let icon: String
    var size: CGFloat = 12
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            FA(name: icon, size: size).frame(width: 26, height: 26)
                .background(hovering ? Color.primary.opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(.secondary).help(title).accessibilityLabel(title)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

/// L’accueil et l’aide reprennent le même fichier que l’icône de l’application.
struct BrandMark: View {
    var body: some View {
        Platform.appIcon.resizable().scaledToFit().accessibilityHidden(true)
    }
}

struct StudioField: View {
    let label: String
    @Binding var text: String
    var multiline = false
    @FocusState private var focused: Bool
    var body: some View {
        TextField(label, text: $text, axis: multiline ? .vertical : .horizontal)
            .lineLimit(multiline ? 2...20 : 1...1)
            .textFieldStyle(.plain).multilineTextAlignment(.leading).focused($focused)
            .padding(.horizontal, 10).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
            .background(StudioStyle.field, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(focused ? 0.65 : 0), lineWidth: 2))
            .animation(.easeOut(duration: 0.15), value: focused)
            .accessibilityLabel(label)
    }
}

/// Champ de texte qui n’existe que pendant la saisie : au repos, un simple `Text`.
/// Les trois dispositions du tableau restent montées et se redessinent à chaque frappe ;
/// un `TextField(axis: .vertical)` (un `NSTextView` sur Mac) par activité et par disposition
/// ralentissait alors toute l’édition. Le clic, la touche Tab ou VoiceOver ouvrent la saisie.
struct LazyTextField: View {
    let placeholder: String
    @Binding var text: String
    var font: Font = .body
    /// Lignes pendant la saisie, puis au repos.
    var editingLines: ClosedRange<Int> = 1...3
    var restingLines: Int = 3
    @Binding var editing: Bool
    @FocusState private var fieldFocused: Bool
    @FocusState private var restFocused: Bool
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        if editing {
            TextField(placeholder, text: $text, axis: .vertical)
                .textFieldStyle(.plain).font(font).lineLimit(editingLines)
                .focused($fieldFocused)
                .task { fieldFocused = true }
                .onChange(of: fieldFocused) { _, focused in if !focused { editing = false } }
        } else {
            Text(text.isEmpty ? placeholder : text)
                .font(font).foregroundStyle(text.isEmpty ? .tertiary : .primary)
                .lineLimit(restingLines)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .focusable(enabled, interactions: .edit)
                .focused($restFocused)
                .onChange(of: restFocused) { _, focused in if focused && enabled { editing = true } }
                .onTapGesture { if enabled { editing = true } }
                .accessibilityLabel(placeholder)
                .accessibilityValue(text)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { if enabled { editing = true } }
        }
    }
}

/// Champ long affiché avec son rendu Markdown et LaTeX. Les flèches (ou un clic sur le contenu)
/// ouvrent l’éditeur agrandi, seul endroit où l’on saisit le texte et où l’Aide IA est proposée.
struct ExpandableText: View {
    let label: String
    @Binding var text: String
    var aiPurpose: FieldAIPurpose? = nil
    /// Emplacement du champ (`activity:<id>:<champ>`…), pour signaler aux collègues qu’on le modifie.
    var focus: String? = nil
    @State private var expanded = false
    @Environment(CollaborationSession.self) private var collaboration: CollaborationSession?
    @Environment(\.isEnabled) private var enabled
    @Environment(\.scenarioReadOnly) private var readOnly
    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    /// Rendu web (formules) : un calque doit capter le clic. Le rendu natif laisse passer les clics des cases à cocher.
    private var usesWebPreview: Bool { RichText.containsMath(text) }
    private var taskToggle: ((Int) -> Void)? {
        guard enabled, !readOnly, !usesWebPreview else { return nil }
        return { toggleTask($0) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(label).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                if let focus { FieldPresence(field: focus).padding(.leading, 4) }
                Spacer()
                IconButton(title: L10n.fmt("Agrandir et modifier : %@", label), icon: "expand", size: 10) { expanded = true }
            }
            Group {
                if isEmpty {
                    Text("Cliquer pour rédiger").font(.callout).foregroundStyle(.tertiary)
                } else {
                    MarkdownPreview(text: text, onToggleTask: taskToggle).equatable()
                }
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(StudioStyle.field.opacity(0.6), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { expanded = true }
            // Le calque capte le clic avant le rendu web, pour ouvrir l’éditeur agrandi.
            .overlay { Color.clear.contentShape(Rectangle()).onTapGesture { expanded = true }.allowsHitTesting(usesWebPreview) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(isEmpty ? L10n.tr("Vide") : text)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Ouvre l’éditeur agrandi")
            .accessibilityAction { expanded = true }
        }
        .sheet(isPresented: $expanded) {
            MarkdownEditorSheet(label: label, text: $text, aiPurpose: aiPurpose, collaborationField: focus) { expanded = false }
                .environment(collaboration)
        }
        .onChange(of: expanded) { _, open in
            guard let focus, let collaboration else { return }
            if open { collaboration.editingField = focus }
            else if collaboration.editingField == focus { collaboration.editingField = nil }
        }
    }
}

extension ExpandableText {
    /// Case cochée dans l’aperçu, comme sur le site lorsque le champ n’est pas en cours de saisie.
    private func toggleTask(_ line: Int) {
        if let toggled = RichText.toggleTask(text, line: line) { text = toggled }
    }
}

/// Segment léger pour la bande de proportions, sans conserver les activités complètes.
struct TypeSegment: Hashable, Sendable {
    let type: String
    let duration: Double

    static func from(_ scenario: Scenario) -> [TypeSegment] {
        guard case .array(let sessions)? = scenario.fields["sessions"] else { return [] }
        var segments: [TypeSegment] = []
        for session in sessions {
            guard case .object(let moment) = session, case .array(let activities)? = moment["activities"] else { continue }
            for item in activities {
                guard case .object(let dict) = item else { continue }
                segments.append(TypeSegment(type: dict["type"]?.string ?? "undefined", duration: dict["duration"]?.number ?? 10))
            }
        }
        return segments
    }

    static func from(_ moment: Moment) -> [TypeSegment] {
        guard case .array(let activities)? = moment.fields["activities"] else { return [] }
        var segments: [TypeSegment] = []
        segments.reserveCapacity(activities.count)
        for item in activities {
            guard case .object(let dict) = item else { continue }
            segments.append(TypeSegment(type: dict["type"]?.string ?? "undefined", duration: dict["duration"]?.number ?? 10))
        }
        return segments
    }
}

/// Bande de proportions des types d’activité, dessinée en une seule passe dans un `Canvas`.
struct TypeStrip: View, Equatable {
    let segments: [TypeSegment]
    var height: CGFloat = 6

    init(segments: [TypeSegment], height: CGFloat = 6) {
        self.segments = segments
        self.height = height
    }

    init(activities: [Activity], height: CGFloat = 6) {
        self.segments = activities.map { TypeSegment(type: $0["type"], duration: $0.duration) }
        self.height = height
    }

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let radius = size.height / 2
            if segments.isEmpty {
                let path = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: radius)
                context.fill(path, with: .color(StudioStyle.color("undefined").opacity(0.5)))
                return
            }
            let total = max(1, segments.reduce(0) { $0 + $1.duration })
            let spacing: CGFloat = 2
            let available = max(0, size.width - spacing * CGFloat(segments.count - 1))
            var x: CGFloat = 0
            for segment in segments {
                let width = max(2, available * CGFloat(segment.duration / total))
                let rect = CGRect(x: x, y: 0, width: min(width, max(0, size.width - x)), height: size.height)
                if rect.width > 0 {
                    context.fill(Path(roundedRect: rect, cornerRadius: min(radius, rect.width / 2)),
                                 with: .color(StudioStyle.color(segment.type)))
                }
                x += width + spacing
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Pastille d’un type d’activité : symbole sur fond teinté.
struct TypeBadge: View {
    let type: String
    var size: CGFloat = 26
    var body: some View {
        FA(name: type, size: size * 0.46).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [StudioStyle.color(type), StudioStyle.color(type).opacity(0.78)],
                                       startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

/// Titre de section de contenu, dans le style des réglages macOS.
struct SectionTitle: View {
    let text: String
    var body: some View { Text(text).font(.title2.weight(.semibold)) }
}
