import SwiftUI
#if !os(macOS)
import UIKit
#endif

struct BoardDrag: Hashable {
    let moment: String
    var activity: String?
}

enum BoardDropTarget: Hashable {
    case moment, activity(String), end

    func apply(_ drag: BoardDrag, to moment: String, after: Bool, in scenario: inout Scenario) -> Bool {
        var moments = scenario.moments
        guard let source = moments.firstIndex(where: { $0.id == drag.moment }),
              let target = moments.firstIndex(where: { $0.id == moment }) else { return false }
        switch (drag.activity, self) {
        case (nil, .moment):
            guard source != target else { return false }
            let insertion = target + (after ? 1 : 0) - (source < target ? 1 : 0)
            guard insertion != source else { return false }
            let item = moments.remove(at: source)
            moments.insert(item, at: insertion)
        case (let id?, .activity(let anchor)):
            // L’activité se place avant ou après une autre, dans son moment ou dans un autre.
            guard id != anchor,
                  let from = moments[source].activities.firstIndex(where: { $0.id == id }),
                  moments[target].activities.contains(where: { $0.id == anchor }) else { return false }
            let item = moments[source].activities.remove(at: from)
            let insertion = moments[target].activities.firstIndex(where: { $0.id == anchor })! + (after ? 1 : 0)
            guard source != target || insertion != from else { return false }
            moments[target].activities.insert(item, at: insertion)
        case (let id?, .end):
            guard let from = moments[source].activities.firstIndex(where: { $0.id == id }),
                  source != target || from != moments[source].activities.count - 1 else { return false }
            let item = moments[source].activities.remove(at: from)
            moments[target].activities.append(item)
        default: return false
        }
        scenario.moments = moments
        return true
    }
}

struct DropSlot: Hashable {
    let moment: String
    let target: BoardDropTarget
    var horizontal = false
}

private final class DropFrameOwner {}

@Observable final class BoardMotion {
    /// Repère du contenu du tableau. Il ne bouge pas quand on fait défiler la page ou les colonnes :
    /// les cadres des cibles n’ont donc pas à être recalculés à chaque image du défilement.
    static var space: NamedCoordinateSpace { .named("scenario-board") }

    var drag: BoardDrag?
    var offset: CGSize = .zero
    var slot: DropSlot?
    var after = false
    /// Vrai pendant un défilement des colonnes ; ignoré par l’observation pour ne rien redessiner.
    @ObservationIgnored var scrolling = false
    /// Cadres des cibles, dans le repère du tableau, tels que la mise en page les signale.
    @ObservationIgnored var frames: [DropSlot: CGRect] = [:]
    @ObservationIgnored private var frameOwners: [DropSlot: ObjectIdentifier] = [:]
    /// Cadre de l’élément saisi au début du geste : le sien suit ensuite le pointeur
    /// et ne dit plus où il se trouvait dans la liste.
    @ObservationIgnored private var origin: CGRect?

    func setFrame(_ frame: CGRect, for slot: DropSlot, owner: ObjectIdentifier) {
        frames[slot] = frame
        frameOwners[slot] = owner
    }

    func clearFrame(for slot: DropSlot, owner: ObjectIdentifier) {
        guard frameOwners[slot] == owner else { return }
        frames.removeValue(forKey: slot)
        frameOwners.removeValue(forKey: slot)
    }

    private func isOwn(_ slot: DropSlot, _ item: BoardDrag) -> Bool {
        slot.moment == item.moment && slot.target == (item.activity.map(BoardDropTarget.activity) ?? .moment)
    }

    func update(_ item: BoardDrag, location point: CGPoint, translation: CGSize) {
        if drag != item {
            drag = item
            origin = frames.first { isOwn($0.key, item) }?.value
        }
        offset = translation
        let (target, edge) = item.activity == nil ? momentTarget(item, point) : activityTarget(item, point)
        if slot != target { slot = target }
        if after != edge { after = edge }
    }

    /// Un moment s’insère selon la position du pointeur par rapport au milieu des autres moments,
    /// le long de l’axe de la disposition (vertical en liste, horizontal en colonnes).
    private func momentTarget(_ item: BoardDrag, _ point: CGPoint) -> (DropSlot?, Bool) {
        let moments = frames.filter { $0.key.target == .moment }
        guard let horizontal = moments.keys.first?.horizontal else { return (nil, false) }
        func center(_ frame: CGRect) -> CGFloat { horizontal ? frame.midX : frame.midY }
        let others = moments.filter { !isOwn($0.key, item) }.sorted { center($0.value) < center($1.value) }
        guard let last = others.last else { return (nil, false) }
        let position = horizontal ? point.x : point.y
        let insertion = others.firstIndex { position < center($0.value) } ?? others.count
        let current = origin.map { own in others.count(where: { center($0.value) < center(own) }) }
        if insertion == current { return (nil, false) }
        return insertion < others.count ? (others[insertion].key, false) : (last.key, true)
    }

    /// Une activité va dans le moment survolé (ou le plus proche), entre les activités
    /// dont le milieu encadre le pointeur.
    private func activityTarget(_ item: BoardDrag, _ point: CGPoint) -> (DropSlot?, Bool) {
        func distance(_ frame: CGRect) -> CGFloat {
            hypot(max(frame.minX - point.x, 0, point.x - frame.maxX), max(frame.minY - point.y, 0, point.y - frame.maxY))
        }
        let moments = frames.filter { $0.key.target == .moment }
        guard let destination = moments.min(by: { distance($0.value) < distance($1.value) }),
              distance(destination.value) < 40 else { return (nil, false) }
        let moment = destination.key.moment
        let siblings = frames.filter { slot, _ in
            guard slot.moment == moment, case .activity(let id) = slot.target else { return false }
            return id != item.activity
        }.sorted { $0.value.midY < $1.value.midY }
        let insertion = siblings.firstIndex { point.y < $0.value.midY } ?? siblings.count
        if moment == item.moment, let own = origin, insertion == siblings.count(where: { $0.value.midY < own.midY }) {
            return (nil, false)
        }
        guard let last = siblings.last else {
            return (frames.keys.first { $0.moment == moment && $0.target == .end }, false)
        }
        return insertion < siblings.count ? (siblings[insertion].key, false) : (last.key, true)
    }

    func reset() { drag = nil; offset = .zero; slot = nil; after = false; origin = nil }
}

private struct BoardHandle: ViewModifier {
    @Environment(BoardMotion.self) var motion
    @Environment(\.boardDocument) var document
    #if os(macOS)
    @GestureState var dragging = false
    #endif
    let item: BoardDrag

    func body(content: Content) -> some View {
        #if os(macOS)
        content.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 5, coordinateSpace: BoardMotion.space)
            .updating($dragging) { _, state, _ in state = true }
            .onChanged { motion.update(item, location: $0.location, translation: $0.translation) }
            .onEnded { drop(at: $0.location, translation: $0.translation) })
            .onChange(of: dragging) { _, active in if !active && motion.drag == item { motion.reset() } }
        #else
        // Poignée un peu plus grande que son icône, pour le doigt, et signalée au survol du pointeur.
        content
            .contentShape(.interaction, Rectangle().inset(by: -8))
            .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: 6, style: .continuous).inset(by: -4))
            .hoverEffect(.highlight)
            .gesture(BoardPan(changed: { motion.update(item, location: $0, translation: $1) },
                              ended: drop,
                              cancelled: { if motion.drag == item { motion.reset() } }))
        #endif
    }

    private func drop(at location: CGPoint, translation: CGSize) {
        motion.update(item, location: location, translation: translation)
        let slot = motion.slot, after = motion.after
        // La carte rejoint sa nouvelle place (ou revient à l’ancienne) en douceur.
        withAnimation(.snappy(duration: 0.25)) {
            motion.reset()
            if let document, let slot {
                var scenario = document.wrappedValue
                if slot.target.apply(item, to: slot.moment, after: after, in: &scenario) { document.wrappedValue = scenario }
            }
        }
    }
}

#if !os(macOS)
/// Glissement d’une carte sur iPad, au doigt ou en cliquant-glissant au trackpad.
/// Contrairement à `DragGesture`, ce geste UIKit ignore le défilement à deux doigts du trackpad
/// (`allowedScrollTypesMask` vide) : celui-ci fait toujours défiler le tableau, jamais les cartes.
private struct BoardPan: UIGestureRecognizerRepresentable {
    let changed: (CGPoint, CGSize) -> Void
    let ended: (CGPoint, CGSize) -> Void
    let cancelled: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.allowedScrollTypesMask = []
        recognizer.maximumNumberOfTouches = 1
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let location = context.converter.location(in: BoardMotion.space)
        let shift = context.converter.translation(in: BoardMotion.space) ?? .zero
        let translation = CGSize(width: shift.x, height: shift.y)
        switch recognizer.state {
        case .began, .changed: changed(location, translation)
        case .ended: ended(location, translation)
        default: cancelled()
        }
    }
}
#endif

private extension EnvironmentValues { @Entry var boardDocument: Binding<Scenario>? = nil }

private struct BoardDropModifier: ViewModifier {
    @Environment(BoardMotion.self) var motion
    @State private var owner = DropFrameOwner()
    let slot: DropSlot

    func body(content: Content) -> some View {
        let source = motion.drag
        let moving = source.map { slot.moment == $0.moment && slot.target == ($0.activity.map(BoardDropTarget.activity) ?? .moment) } ?? false
        let isTarget = !moving && motion.slot == slot
        let after = isTarget ? motion.after : false
        let alignment: Alignment = slot.horizontal ? (after ? .trailing : .leading) : (after ? .bottom : .top)
        // Le trait se place au milieu de l’espace entre deux cartes (20 pt entre moments,
        // 12 entre activités, 16 au-dessus du bouton « Activité »).
        let gap: CGFloat = (slot.target == .moment ? 10 : slot.target == .end ? 8 : 6) + 1.5
        let ownerID = ObjectIdentifier(owner)
        content
            // Mesuré avant `.offset` : le glissement ne déclenche aucun recalcul des cadres.
            .onGeometryChange(for: CGRect.self) { $0.frame(in: BoardMotion.space) } action: { frame in
                motion.setFrame(frame, for: slot, owner: ownerID)
            }
            .onChange(of: slot) { oldSlot, _ in motion.clearFrame(for: oldSlot, owner: ownerID) }
            .onDisappear { motion.clearFrame(for: slot, owner: ownerID) }
            .shadow(color: moving ? .black.opacity(0.22) : .clear, radius: 14, y: 6)
            .opacity(moving ? 0.92 : 1)
            .offset(moving ? motion.offset : .zero)
            .overlay(alignment: alignment) {
                if isTarget {
                    Capsule().fill(Color.accentColor)
                        .frame(width: slot.horizontal ? 3 : nil, height: slot.horizontal ? nil : 3)
                        .offset(x: slot.horizontal ? (after ? gap : -gap) : 0, y: slot.horizontal ? 0 : (after ? gap : -gap))
                        .allowsHitTesting(false)
                }
            }
            .zIndex(moving || (slot.target == .moment && source?.moment == slot.moment) ? 1 : 0)
    }
}

extension View {
    func boardDrop(moment: String, target: BoardDropTarget, horizontal: Bool = false) -> some View {
        modifier(BoardDropModifier(slot: DropSlot(moment: moment, target: target, horizontal: horizontal)))
    }
    func boardHandle(_ item: BoardDrag) -> some View { modifier(BoardHandle(item: item)) }
    /// Sur Mac, toute la carte se saisit (hors champs et menus, qui gardent la souris) ;
    /// sur iPad, seule la poignée ≡ (`wholeCard: false`) : partout ailleurs, le doigt et
    /// le trackpad font défiler le tableau sans déplacer les cartes.
    @ViewBuilder func boardHandle(_ item: BoardDrag, wholeCard: Bool) -> some View {
        #if os(macOS)
        if wholeCard { boardHandle(item) } else { self }
        #else
        if wholeCard { self } else { boardHandle(item) }
        #endif
    }
}

struct ScenarioBoard: View {
    @State private var motion = BoardMotion()
    @Binding var scenario: Scenario
    @Binding var focusMoment: String?
    /// Disposition affichée : liste, colonnes ou grille (tableau, comme sur le site).
    let layout: String
    let askAI: () -> Void
    let openModels: () -> Void
    @State private var deleteID: String?
    @State private var viewport: CGFloat = 0
    @Environment(\.scenarioReadOnly) private var readOnly
    private var hideDetails: Bool { scenario.fields["intentionsCollapsed"] == .bool(true) }
    private var grid: Bool { layout == "grid" }
    private var columns: Bool { layout != "list" && !grid }
    /// Le tableau occupe la largeur visible, et défile horizontalement s’il n’y tient pas.
    private var gridWidth: CGFloat { max(GridColumns.minimumWidth(hideDetails: hideDetails), viewport - 56) }

    var body: some View {
        let moments = scenario.moments
        Group {
            if moments.isEmpty {
                ContentUnavailableView {
                    Label("Votre scénario commence ici", systemImage: "square.stack.3d.up")
                } description: {
                    Text("Ajoutez un moment, partez d’un modèle ou construisez-le avec l’assistant.")
                } actions: {
                    HStack(spacing: 10) {
                        Button(action: addMoment) { ActionLabel(title: L10n.tr("Créer un moment"), icon: "plus") }.studioButtons(prominent: true)
                        Button(action: openModels) { ActionLabel(title: L10n.tr("Modèles"), icon: "layers") }.studioButtons()
                        Button(action: askAI) { ActionLabel(title: L10n.tr("Assistant IA"), icon: "wand") }.studioButtons()
                    }.controlSize(.large).disabled(readOnly)
                }.frame(maxWidth: .infinity).padding(.vertical, 40)
            } else if layout == "list" {
                // `VStack` mesure la hauteur exacte de chaque moment (pas de saut de barre de défilement
                // ni de cible manquante lors d’un `scrollTo`), tandis que `StableLayer` isole chaque carte.
                VStack(spacing: 20) {
                    ForEach(Array(moments.enumerated()), id: \.element.id) { index, moment in
                        card(moment, index: index, count: moments.count, mode: "list")
                    }
                    addCard
                }
                .frame(maxWidth: 764)
                .frame(maxWidth: .infinity)
                .coordinateSpace(BoardMotion.space)
                .padding(.horizontal, 28).padding(.vertical, 6).padding(.bottom, 14)
                .disabled(readOnly)
            } else if grid {
                ScrollView(.horizontal) {
                    ScenarioGrid(scenario: $scenario, moments: moments, hideDetails: hideDetails, width: gridWidth,
                                 addMoment: addMoment, duplicateMoment: duplicateMoment, moveMoment: moveMoment,
                                 removeMoment: { deleteID = $0 })
                        .coordinateSpace(BoardMotion.space)
                        .padding(.horizontal, 28).padding(.vertical, 6).padding(.bottom, 14)
                        .disabled(readOnly)
                }
                .scrollDisabled(!(gridWidth > viewport - 56))
                .scrollClipDisabled()
                .onScrollPhaseChange { _, phase in motion.scrolling = phase.isScrolling }
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        // `HStack` mesure la hauteur réelle de toutes les colonnes : un `LazyHStack` dans
                        // un défilement horizontal imbriqué plafonne la hauteur et tronque le bas des moments longs.
                        HStack(alignment: .top, spacing: 20) {
                            ForEach(Array(moments.enumerated()), id: \.element.id) { index, moment in
                                card(moment, index: index, count: moments.count, mode: "columns")
                                    .frame(width: 460)
                            }
                            addCard.frame(width: 220)
                        }
                        .coordinateSpace(BoardMotion.space)
                        .padding(.horizontal, 28).padding(.vertical, 6).padding(.bottom, 14)
                        // Désactivé à l’intérieur du défilement : en consultation seule, les colonnes défilent encore.
                        .disabled(readOnly)
                    }
                    .scrollClipDisabled()
                    .onScrollPhaseChange { _, phase in motion.scrolling = phase.isScrolling }
                    .onChange(of: focusMoment) { _, id in
                        if let id { withAnimation(.smooth) { proxy.scrollTo("columns-moment-" + id, anchor: .leading) } }
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            if abs(viewport - width) >= 1 { viewport = width }
        }
        .environment(motion)
        .environment(\.boardDocument, $scenario)
        .onChange(of: layout) { _, _ in
            motion.reset()
        }
        .confirmationDialog("Supprimer ce moment et ses activités ?", isPresented: Binding(
            get: { deleteID != nil }, set: { if !$0 { deleteID = nil } })) {
                Button("Supprimer", role: .destructive) { scenario.moments.removeAll { $0.id == deleteID }; deleteID = nil }
            }
    }

    private func momentBinding(at index: Int, fallback: Moment) -> Binding<Moment> {
        Binding(
            get: { scenario.moment(at: index) ?? fallback },
            set: { scenario.setMoment($0, at: index) }
        )
    }

    private func card(_ moment: Moment, index: Int, count: Int, mode: String) -> some View {
        let momentID = moment.id
        return StableLayer(key: CardKey(value: moment, index: index, count: count, hideDetails: hideDetails)) {
            MomentCard(moment: momentBinding(at: index, fallback: moment), hideDetails: hideDetails,
                       remove: { deleteID = momentID },
                       duplicate: { duplicateMoment(index) }, move: { delta in moveMoment(index, delta) },
                       canMoveUp: index > 0, canMoveDown: index + 1 < count)
        }
        .equatable()
            .id(mode + "-moment-" + momentID)
            .boardDrop(moment: momentID, target: .moment, horizontal: mode == "columns")
    }
    private var addCard: some View {
        AddMomentCard(action: addMoment)
    }
    private func addMoment() {
        let moment = Moment.blank(title: L10n.fmt("Moment %lld", scenario.momentCount + 1))
        scenario.moments.append(moment); focusMoment = moment.id
    }
    private func duplicateMoment(_ index: Int) {
        guard var copy = scenario.moment(at: index) else { return }
        copy["id"] = UUID().uuidString; copy["title"] += L10n.tr(" — copie")
        copy.activities = copy.activities.map { activity in
            var item = activity; item["id"] = UUID().uuidString; return item
        }
        var moments = scenario.moments
        guard moments.indices.contains(index) else { return }
        moments.insert(copy, at: index + 1)
        scenario.moments = moments
    }
    private func moveMoment(_ index: Int, _ delta: Int) {
        let destination = index + delta
        var moments = scenario.moments
        guard moments.indices.contains(index), moments.indices.contains(destination) else { return }
        moments.swapAt(index, destination)
        scenario.moments = moments
    }
}

/// Ne réévalue son contenu que si sa clé change. Les fermetures et liaisons passées aux cartes
/// et au tableau ne sont jamais égales pour SwiftUI : sans cette clé, toute modification du document
/// recalculerait toutes les cartes voisines.
struct StableLayer<Key: Equatable & Sendable, Content: View>: View, Equatable {
    /// Hors de l’acteur principal : SwiftUI compare les clés depuis n’importe quel contexte.
    nonisolated let key: Key
    @ViewBuilder let content: () -> Content
    var body: some View { content() }
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.key == rhs.key }
}

/// Ce dont dépend une carte (ou une ligne de la grille) : son contenu, sa place et l’affichage.
/// Les liaisons et actions qu’elle reçoit lisent le document au moment où elles servent :
/// une carte inchangée garde donc sa vue, et seule celle que l’on modifie se redessine.
struct CardKey<Value: Equatable & Sendable>: Equatable, Sendable {
    let value: Value
    let index: Int
    let count: Int
    let hideDetails: Bool
    var width: CGFloat = 0
}

struct AddMomentCard: View {
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                FA(name: "plus", size: 22)
                Text("Ajouter un moment").font(.callout.weight(.medium))
            }
            .foregroundStyle(hovering ? Color.accentColor : .secondary)
            .frame(maxWidth: .infinity, minHeight: 150)
            .background(hovering ? Color.accentColor.opacity(0.07) : Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(hovering ? Color.accentColor.opacity(0.5) : Color.primary.opacity(0.15), style: StrokeStyle(lineWidth: 1.2, dash: [6, 5])))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain).onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

struct MomentCard: View {
    @Binding var moment: Moment
    let hideDetails: Bool
    let remove: () -> Void
    let duplicate: () -> Void
    let move: (Int) -> Void
    let canMoveUp: Bool
    let canMoveDown: Bool
    @State private var notes = false
    @State private var deleteActivity: String?

    private func field(_ key: String) -> Binding<String> {
        Binding(get: { moment[key] }, set: { moment[key] = $0 })
    }
    private func activityBinding(at index: Int, fallback: Activity) -> Binding<Activity> {
        Binding(
            get: { moment.activity(at: index) ?? fallback },
            set: { moment.setActivity($0, at: index) }
        )
    }
    var body: some View {
        let activities = moment.activities
        let totalDuration = activities.reduce(0) { $0 + $1.duration }
        let segments = activities.map { TypeSegment(type: $0["type"], duration: $0.duration) }
        let momentID = moment.id
        VStack(alignment: .leading, spacing: hideDetails ? 12 : 16) {
            TypeStrip(segments: segments, height: 6).equatable()
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Image(systemName: "line.3.horizontal").font(.system(size: 10, weight: .bold))
                        Text("MOMENT").font(.system(size: 10, weight: .bold)).tracking(0.6)
                    }.foregroundStyle(.tertiary)
                        .padding(.vertical, 3).contentShape(Rectangle())
                        .boardHandle(BoardDrag(moment: momentID), wholeCard: false)
                    TextField("Titre du moment", text: field("title"), axis: .vertical)
                        .textFieldStyle(.plain).font(.title3.weight(.semibold)).lineLimit(1...4)
                }
                Spacer(minLength: 0)
                Menu { actions } label: { FA(name: "other", size: 14).frame(width: 26, height: 26).contentShape(Rectangle()) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().foregroundStyle(.secondary)
                    .help("Déplacer, dupliquer ou supprimer le moment").accessibilityLabel("Actions du moment")
            }
            .help("Glisser pour déplacer le moment")
            if !hideDetails {
                ExpandableText(label: L10n.tr("Objectifs du moment"), text: field("objectives"), aiPurpose: .objectives,
                               focus: "moment:\(momentID):objectives")
                ExpandableText(label: L10n.tr("Intentions pédagogiques"), text: field("intentions"), focus: "moment:\(momentID):intentions")
            }
            Divider()
            HStack {
                Text("Activités").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Label("\(totalDuration.formatted()) min", systemImage: "clock").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
            VStack(spacing: hideDetails ? 8 : 12) {
                ForEach(Array(activities.enumerated()), id: \.element.id) { index, item in
                    let itemID = item.id
                    StableLayer(key: CardKey(value: item, index: index, count: activities.count, hideDetails: hideDetails)) {
                        ActivityCard(activity: activityBinding(at: index, fallback: item), momentID: momentID, hideDetails: hideDetails,
                            duplicate: { duplicateActivity(index) }, remove: { deleteActivity = itemID },
                            move: { offset in
                                let target = index + offset
                                var list = moment.activities
                                if list.indices.contains(index), list.indices.contains(target) {
                                    withAnimation(.snappy) { list.swapAt(index, target); moment.activities = list }
                                }
                            }, canMoveUp: index > 0, canMoveDown: index + 1 < activities.count)
                    }
                    .equatable()
                        .boardDrop(moment: momentID, target: .activity(itemID))
                }
            }
            HStack(spacing: 8) {
                Button { withAnimation(.snappy) { moment.activities.append(.blank()) } } label: { ActionLabel(title: L10n.tr("Activité"), icon: "plus") }
                    .studioButtons().controlSize(.small)
                    .boardDrop(moment: momentID, target: .end)
                    .help("Déposer une activité ici pour la placer à la fin de ce moment")
                Button { withAnimation(.snappy) { notes.toggle() } } label: { ActionLabel(title: L10n.tr("Notes"), icon: "doc") }
                    .buttonStyle(.borderless).foregroundStyle(notes ? Color.accentColor : .secondary).controlSize(.small)
                Spacer()
            }
            if notes { ExpandableText(label: L10n.tr("Notes de l’enseignant"), text: field("notes"), focus: "moment:\(momentID):notes") }
        }
        .environment(\.fieldAIMomentID, momentID)
        .padding(16)
        .studioCard(radius: 20)
        .boardHandle(BoardDrag(moment: momentID), wholeCard: true)
        .overlay { PresenceOutline(item: momentID, cornerRadius: 20) }
        .contextMenu { actions }
        .confirmationDialog("Supprimer cette activité ?", isPresented: Binding(
            get: { deleteActivity != nil }, set: { if !$0 { deleteActivity = nil } })) {
                Button("Supprimer", role: .destructive) { moment.activities.removeAll { $0.id == deleteActivity }; deleteActivity = nil }
            }
    }
    @ViewBuilder private var actions: some View {
        Button("Monter") { move(-1) }.disabled(!canMoveUp)
        Button("Descendre") { move(1) }.disabled(!canMoveDown)
        Button("Dupliquer le moment", action: duplicate)
        Divider()
        Button("Supprimer le moment…", role: .destructive, action: remove)
    }
    private func duplicateActivity(_ index: Int) {
        var copy = moment.activities[index]; copy["id"] = UUID().uuidString
        withAnimation(.snappy) { moment.activities.insert(copy, at: index + 1) }
    }
}

struct ActivityCard: View {
    @Binding var activity: Activity
    let momentID: String
    let hideDetails: Bool
    let duplicate: () -> Void
    let remove: () -> Void
    let move: (Int) -> Void
    let canMoveUp: Bool
    let canMoveDown: Bool
    @State private var showCompetencies = false
    @State private var editingTitle = false
    private var tint: Color { StudioStyle.color(activity["type"]) }
    private func field(_ key: String) -> Binding<String> {
        Binding(get: { activity[key] }, set: { activity[key] = $0 })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                    .help("Glisser pour déplacer l’activité")
                    .boardHandle(BoardDrag(moment: momentID, activity: activity.id), wholeCard: false)
                typeMenu
                HStack(spacing: 4) {
                    FA(name: "clock", size: 10).foregroundStyle(.secondary)
                    TextField("Minutes", value: $activity.duration, format: .number)
                        .labelsHidden().textFieldStyle(.plain).multilineTextAlignment(.trailing).frame(width: 30).font(.system(size: 12, weight: .medium))
                        .onChange(of: activity.duration) { _, value in activity.duration = min(100_000, max(1, value.isFinite ? value : 1)) }
                    Text("min").font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal, 7).frame(height: 26)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous)).help("Durée en minutes")
                mode("groupMode", title: L10n.tr("Groupe"), choices: Pedagogy.groups)
                mode("teachingMode", title: L10n.tr("Enseignement"), choices: Pedagogy.teaching)
                mode("syncMode", title: L10n.tr("Rythme"), choices: Pedagogy.rhythms)
                mode("locationMode", title: L10n.tr("Modalité"), choices: Pedagogy.locations)
                mode("evaluationMode", title: L10n.tr("Évaluation"), choices: Pedagogy.evaluations)
                aiasMenu
                OutcomeMenu(activity: $activity)
                Button { showCompetencies = true } label: { chipIcon(FA(name: "tools", size: 12)) }
                    .buttonStyle(.plain).help("Choisir les compétences").accessibilityLabel("Choisir les compétences")
                Spacer(minLength: 0)
                Menu { actions } label: { FA(name: "other", size: 13).frame(width: 22, height: 26).contentShape(Rectangle()) }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().foregroundStyle(.secondary)
                    .help("Déplacer, dupliquer ou supprimer l’activité").accessibilityLabel("Actions de l’activité")
            }.padding(.horizontal, 9).padding(.vertical, 8)
                .background(tint.opacity(0.21))
            VStack(alignment: .leading, spacing: hideDetails ? 8 : 12) {
                LazyTextField(placeholder: L10n.tr("Titre de l’activité"), text: field("title"),
                              font: .callout.weight(.semibold), editingLines: 1...3, restingLines: 3, editing: $editingTitle)
                if !hideDetails { OutcomeTags(activity: $activity) }
                if !hideDetails, case .array(let tools) = activity.fields["tools"], !tools.isEmpty {
                    CompetencyTags(activity: $activity)
                }
                if !hideDetails {
                    ExpandableText(label: L10n.tr("Description de l’activité"), text: field("description"), aiPurpose: .activityDescription,
                                   focus: "activity:\(activity.id):description")
                    ExpandableText(label: L10n.tr("Consignes pour les élèves"), text: field("instructions"), aiPurpose: .instructions,
                                   focus: "activity:\(activity.id):instructions")
                    if !activity["notes"].isEmpty {
                        ExpandableText(label: L10n.tr("Notes de l’activité"), text: field("notes"), focus: "activity:\(activity.id):notes")
                    }
                }
            }.padding(.horizontal, 12).padding(.vertical, hideDetails ? 10 : 12)
        }
        .environment(\.fieldAIActivityID, activity.id)
        .background(StudioStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(tint.opacity(0.6), lineWidth: 1))
        .overlay { PresenceOutline(item: activity.id, cornerRadius: 14) }
        .boardHandle(BoardDrag(moment: momentID, activity: activity.id), wholeCard: true)
        .animation(.easeOut(duration: 0.2), value: activity["type"])
        .contextMenu { actions }
        .sheet(isPresented: $showCompetencies) { CompetencySheet(activity: $activity) }
    }
    @ViewBuilder private var actions: some View {
        Button("Monter") { move(-1) }.disabled(!canMoveUp)
        Button("Descendre") { move(1) }.disabled(!canMoveDown)
        Button("Dupliquer", action: duplicate)
        Divider()
        Button("Supprimer…", role: .destructive, action: remove)
    }
    private func chipIcon<Content: View>(_ content: Content) -> some View {
        content.foregroundStyle(.primary.opacity(0.75)).frame(width: 26, height: 26)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
    }
    private var typeMenu: some View {
        Menu {
            Picker("Type d’apprentissage", selection: field("type")) {
                ForEach(Pedagogy.types) { choice in Label(choice.label, systemImage: StudioStyle.symbols[choice.id] ?? "circle").tag(choice.id) }
            }.pickerStyle(.inline)
        } label: { TypeBadge(type: activity["type"], size: 26) }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .help(L10n.fmt("Type d’apprentissage : %@", Pedagogy.label(activity["type"], in: Pedagogy.types)))
            .accessibilityLabel(L10n.fmt("Type d’apprentissage : %@", Pedagogy.label(activity["type"], in: Pedagogy.types)))
    }
    private var aiasMenu: some View {
        Menu {
            Picker("AIAS", selection: $activity.aiasSelection) {
                Text("À définir").tag("undecided")
                Text("Non pertinent").tag("not_applicable")
                Text("1 — Sans IA").tag("1")
                Text("2 — Planification").tag("2")
                Text("3 — Collaboration").tag("3")
                Text("4 — IA intégrale").tag("4")
                Text("5 — Exploration").tag("5")
            }.pickerStyle(.inline)
        } label: {
            Group {
                if Int(activity.aiasSelection) != nil { Text(activity.aiasSelection).font(.system(size: 12, weight: .bold)) }
                else { FA(name: "wand", size: 12) }
            }.foregroundStyle(.primary.opacity(0.75)).frame(width: 26, height: 26)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Place de l’IA · AIAS 2.1").accessibilityLabel("AIAS")
    }
    private func mode(_ key: String, title: String, choices: [Choice]) -> some View {
        Menu {
            Picker(title, selection: field(key)) {
                ForEach(choices) { choice in
                    Label(choice.label, systemImage: StudioStyle.symbols[choice.id] ?? "circle").tag(choice.id)
                }
            }.pickerStyle(.inline)
        } label: { chipIcon(FA(name: activity[key], size: 12)) }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help(L10n.fmt("%@ : %@", title, Pedagogy.label(activity[key], in: choices)))
        .accessibilityLabel(L10n.fmt("%@ : %@", title, Pedagogy.label(activity[key], in: choices)))
    }
}

struct CompetencyTags: View {
    @Binding var activity: Activity
    var body: some View {
        let selected = activity.fields["tools"]?.array ?? []
        let catalog = try? CompetencyCatalog.bundled.get()
        FlowLayout(spacing: 6) {
            ForEach(Array(selected.enumerated()), id: \.offset) { _, value in
                let item = catalog?.competency(id: value.string)
                HStack(spacing: 5) {
                    // La bulle couvre toute la pastille, pas seulement les lettres.
                    HStack(spacing: 5) {
                        FA(name: "tools", size: 9).foregroundStyle(.secondary)
                        Text(item.flatMap { catalog?.shortLabel(for: $0) } ?? value.string).lineLimit(1)
                    }
                    .padding(.leading, 9).padding(.vertical, 4).contentShape(Rectangle())
                    .help(item.map { "\(catalog?.context(for: $0) ?? $0.frameworkId)\n\($0.code) · \($0.localizedLabel)" } ?? value.string)
                    Button { activity.fields["tools"] = .array(selected.filter { $0 != value }) } label: {
                        FA(name: "close", size: 8).padding(.trailing, 9).padding(.vertical, 4).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .help("Retirer cette compétence").accessibilityLabel(L10n.fmt("Retirer %@", item?.localizedLabel ?? value.string))
                }
                .font(.system(size: 11, weight: .medium))
                .background(Color.primary.opacity(0.06), in: Capsule())
                .accessibilityElement(children: .contain)
                .accessibilityLabel(item?.localizedLabel ?? value.string)
            }
        }
    }
}
