import SwiftUI

/// Largeurs des colonnes de la vue Grille, reprises de scenarisation.eu (`.grid-col-*`).
/// Titre, description et consignes se partagent la place restante.
struct GridColumns {
    static let number: CGFloat = 32, type: CGFloat = 156, duration: CGFloat = 70, location: CGFloat = 104
    static let group: CGFloat = 108, sync: CGFloat = 92, teaching: CGFloat = 128, evaluation: CGFloat = 108
    static let aias: CGFloat = 150, outcomes: CGFloat = 76, actions: CGFloat = 100
    static let minimumTitle: CGFloat = 170, minimumDescription: CGFloat = 180, minimumInstructions: CGFloat = 200
    private static let fixed = number + type + duration + location + group + sync + teaching + evaluation + aias + outcomes + actions
    static let minimumWidth = minimumWidth(hideDetails: false)
    static func minimumWidth(hideDetails: Bool) -> CGFloat {
        hideDetails ? fixed + minimumTitle : fixed + minimumTitle + minimumDescription + minimumInstructions
    }

    let title: CGFloat
    let description: CGFloat
    let instructions: CGFloat
    let hideDetails: Bool
    init(width: CGFloat, hideDetails: Bool = false) {
        self.hideDetails = hideDetails
        let flexible = max(0, width - Self.fixed)
        if hideDetails {
            title = max(Self.minimumTitle, flexible)
            description = 0
            instructions = 0
        } else {
            title = max(Self.minimumTitle, flexible * 0.26)
            description = max(Self.minimumDescription, (flexible - title) * 0.47)
            instructions = max(Self.minimumInstructions, flexible - title - description)
        }
    }
}

/// Vue « Grille » : le scénario en tableau, un groupe de lignes par moment, comme sur le site.
struct ScenarioGrid: View {
    @Binding var scenario: Scenario
    let moments: [Moment]
    var hideDetails: Bool = false
    let width: CGFloat
    let addMoment: () -> Void
    let duplicateMoment: (Int) -> Void
    let moveMoment: (Int, Int) -> Void
    let removeMoment: (String) -> Void
    @State private var pendingDelete: ActivityReference?

    private struct GridMomentSummary: Equatable, Sendable {
        let title: String
        let duration: Double
    }

    private struct ActivityReference: Equatable {
        let moment: String
        let activity: String
    }

    var body: some View {
        let columns = GridColumns(width: width, hideDetails: hideDetails)
        VStack(spacing: 0) {
            header(columns)
            // Dans un `ScrollView(.horizontal)`, un `LazyVStack` tronque la hauteur verticale sur macOS :
            // `VStack` conserve la hauteur totale exacte tandis que `StableLayer` isole chaque ligne.
            VStack(spacing: 0) {
                ForEach(Array(moments.enumerated()), id: \.element.id) { index, moment in
                    VStack(spacing: 0) { momentRows(moment, index: index, count: moments.count, columns: columns) }
                        .background(StudioStyle.surface)
                        .boardDrop(moment: moment.id, target: .moment)
                }
            }
            Button(action: addMoment) {
                Text("+ Ajouter un moment").font(.system(size: 12))
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(StudioStyle.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    .contentShape(Rectangle())
            }
            .buttonStyle(GridDashedButtonStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
        .frame(width: width, alignment: .topLeading)
        .background(StudioStyle.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
        .confirmationDialog("Supprimer cette activité ?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })) {
                Button("Supprimer", role: .destructive) {
                    if let target = pendingDelete, let index = scenario.moments.firstIndex(where: { $0.id == target.moment }) {
                        scenario.moments[index].activities.removeAll { $0.id == target.activity }
                    }
                    pendingDelete = nil
                }
            }
    }

    private func header(_ columns: GridColumns) -> some View {
        HStack(spacing: 0) {
            headerCell("#", GridColumns.number, center: true)
            headerCell(L10n.tr("Titre"), columns.title)
            headerCell(L10n.tr("Type"), GridColumns.type)
            headerCell(L10n.tr("Durée"), GridColumns.duration)
            headerCell(L10n.tr("Lieu"), GridColumns.location)
            headerCell(L10n.tr("Groupe"), GridColumns.group)
            headerCell(L10n.tr("Sync"), GridColumns.sync)
            headerCell(L10n.tr("Enseignement"), GridColumns.teaching)
            headerCell(L10n.tr("Évaluation"), GridColumns.evaluation)
            headerCell("AIAS", GridColumns.aias)
            headerCell(L10n.tr("Acquis"), GridColumns.outcomes)
            if !columns.hideDetails {
                headerCell(L10n.tr("Description"), columns.description)
                headerCell(L10n.tr("Consignes pour les élèves"), columns.instructions)
            }
            headerCell("", GridColumns.actions)
        }
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.025))
        .overlay(alignment: .bottom) { Rectangle().fill(StudioStyle.line).frame(height: 1) }
    }

    private func headerCell(_ title: String, _ width: CGFloat, center: Bool = false) -> some View {
        Text(title.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(0.45)
            .foregroundStyle(.secondary).lineLimit(1)
            .padding(.horizontal, 8)
            .frame(width: width, alignment: center ? .center : .leading)
    }

    private func momentTitleBinding(at index: Int, fallback: String) -> Binding<String> {
        Binding(
            get: { scenario.moment(at: index)?["title"] ?? fallback },
            set: { value in
                guard var moment = scenario.moment(at: index) else { return }
                moment["title"] = value
                scenario.setMoment(moment, at: index)
            }
        )
    }

    private func activityBinding(moment momentIndex: Int, activity activityIndex: Int, fallback: Activity) -> Binding<Activity> {
        Binding(
            get: { scenario.activity(moment: momentIndex, activity: activityIndex) ?? fallback },
            set: { scenario.setActivity($0, moment: momentIndex, activity: activityIndex) }
        )
    }

    @ViewBuilder private func momentRows(_ moment: Moment, index: Int, count: Int, columns: GridColumns) -> some View {
        let activities = moment.activities
        let totalDuration = activities.reduce(0) { $0 + $1.duration }
        let momentID = moment.id
        // Seules les lignes modifiées se redessinent (voir `CardKey`).
        StableLayer(key: CardKey(value: GridMomentSummary(title: moment["title"], duration: totalDuration),
                                 index: index, count: count, hideDetails: hideDetails)) {
            GridMomentRow(momentID: momentID, number: index + 1,
                          title: momentTitleBinding(at: index, fallback: moment["title"]),
                          duration: totalDuration, duplicate: { duplicateMoment(index) },
                          move: { moveMoment(index, $0) }, remove: { removeMoment(momentID) },
                          canMoveUp: index > 0, canMoveDown: index + 1 < count)
        }
        .equatable()
            .id("grid-moment-" + momentID)
        ForEach(Array(activities.enumerated()), id: \.element.id) { position, item in
            let itemID = item.id
            StableLayer(key: CardKey(value: item, index: position, count: activities.count,
                                     hideDetails: hideDetails, width: width)) {
                GridActivityRow(activity: activityBinding(moment: index, activity: position, fallback: item),
                                momentID: momentID, number: position + 1, columns: columns,
                                canMoveUp: position > 0, canMoveDown: position + 1 < activities.count,
                                move: { offset in
                                    let target = position + offset
                                    guard var m = scenario.moment(at: index) else { return }
                                    var list = m.activities
                                    guard list.indices.contains(position), list.indices.contains(target) else { return }
                                    list.swapAt(position, target)
                                    m.activities = list
                                    scenario.setMoment(m, at: index)
                                },
                                duplicate: {
                                    guard var m = scenario.moment(at: index) else { return }
                                    var list = m.activities
                                    guard list.indices.contains(position) else { return }
                                    var copy = list[position]; copy["id"] = UUID().uuidString
                                    list.insert(copy, at: position + 1)
                                    m.activities = list
                                    scenario.setMoment(m, at: index)
                                },
                                remove: { pendingDelete = ActivityReference(moment: momentID, activity: itemID) })
            }
            .equatable()
                .boardDrop(moment: momentID, target: .activity(itemID))
        }
        Button {
            guard var m = scenario.moment(at: index) else { return }
            m.activities.append(.blank())
            scenario.setMoment(m, at: index)
        } label: {
            Text("+ Activité").font(.system(size: 11))
                .padding(.horizontal, 10).padding(.vertical, 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(StudioStyle.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                .contentShape(Rectangle())
        }
        .buttonStyle(GridDashedButtonStyle())
        .padding(.horizontal, 4).padding(.vertical, 3)
        .overlay(alignment: .bottom) { Rectangle().fill(StudioStyle.line).frame(height: 1) }
        .accessibilityLabel("Ajouter une activité au moment \(index + 1)")
        .boardDrop(moment: momentID, target: .end)
        .help("Déposer une activité ici pour la placer à la fin de ce moment")
    }
}

/// Bouton en pointillés du tableau : gris, puis teinté au survol.
private struct GridDashedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { DashedLabel(configuration: configuration) }
    private struct DashedLabel: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovering = false
        var body: some View {
            configuration.label
                .foregroundStyle(hovering ? Color.accentColor : .secondary)
                .background(hovering ? Color.accentColor.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .opacity(configuration.isPressed ? 0.7 : 1)
                .onHover { hovering = $0 }
        }
    }
}

private struct GridMomentRow: View {
    let momentID: String
    let number: Int
    @Binding var title: String
    let duration: Double
    let duplicate: () -> Void
    let move: (Int) -> Void
    let remove: () -> Void
    let canMoveUp: Bool
    let canMoveDown: Bool
    @FocusState private var focused: Bool
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) {
            Text("MOMENT \(number)").font(.system(size: 11, weight: .bold)).tracking(0.55).foregroundStyle(.secondary)
                .fixedSize()
                .boardHandle(BoardDrag(moment: momentID))
                .help("Glisser pour déplacer le moment")
            TextField("Titre du moment", text: $title)
                .textFieldStyle(.plain).font(.system(size: 13, weight: .semibold)).lineLimit(1).focused($focused)
                .padding(.horizontal, 4).padding(.vertical, 2)
                .frame(width: 260)
                .background(hovering || focused ? Color.primary.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Color.accentColor.opacity(focused ? 0.8 : 0), lineWidth: 2))
                .onHover { hovering = $0 }
            Text("— \(duration.formatted()) min").font(.system(size: 11)).foregroundStyle(.secondary).fixedSize()
            GridActionButton(title: L10n.tr("Dupliquer le moment"), systemImage: "plus.square.on.square", action: duplicate)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.025))
        .overlay(alignment: .bottom) { Rectangle().fill(StudioStyle.line).frame(height: 1) }
        .contextMenu {
            Button("Monter") { move(-1) }.disabled(!canMoveUp)
            Button("Descendre") { move(1) }.disabled(!canMoveDown)
            Button("Dupliquer le moment", action: duplicate)
            Divider()
            Button("Supprimer le moment…", role: .destructive, action: remove)
        }
    }
}

private struct GridActivityRow: View {
    @Binding var activity: Activity
    let momentID: String
    let number: Int
    let columns: GridColumns
    let canMoveUp: Bool
    let canMoveDown: Bool
    let move: (Int) -> Void
    let duplicate: () -> Void
    let remove: () -> Void
    @State private var hovering = false
    private var tint: Color { StudioStyle.color(activity["type"]) }

    private func field(_ key: String) -> Binding<String> {
        Binding(get: { activity[key] }, set: { activity[key] = $0 })
    }

    var body: some View {
        HStack(spacing: 0) {
            Text("\(number)").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                .frame(width: GridColumns.number)
                .boardHandle(BoardDrag(moment: momentID, activity: activity.id))
                .help("Glisser pour déplacer l’activité")
            cell(columns.title) { GridTextCell(label: L10n.tr("Titre de l’activité"), text: field("title"), bold: true) }
            cell(GridColumns.type) {
                HStack(spacing: 5) {
                    Circle().fill(tint).frame(width: 8, height: 8)
                    GridPicker(title: L10n.tr("Type d’apprentissage"), selection: field("type"), choices: Pedagogy.types)
                }
            }
            cell(GridColumns.duration) { duration }
            cell(GridColumns.location) { GridPicker(title: L10n.tr("Lieu"), selection: field("locationMode"), choices: Pedagogy.locations) }
            cell(GridColumns.group) { GridPicker(title: L10n.tr("Groupe"), selection: field("groupMode"), choices: Pedagogy.groups) }
            cell(GridColumns.sync) { GridPicker(title: L10n.tr("Rythme"), selection: field("syncMode"), choices: Pedagogy.rhythms) }
            cell(GridColumns.teaching) { GridPicker(title: L10n.tr("Enseignement"), selection: field("teachingMode"), choices: Pedagogy.teaching) }
            cell(GridColumns.evaluation) { GridPicker(title: L10n.tr("Évaluation"), selection: field("evaluationMode"), choices: Pedagogy.evaluations) }
            cell(GridColumns.aias) { GridAIASPicker(selection: $activity.aiasSelection) }
            cell(GridColumns.outcomes) { OutcomeMenu(activity: $activity) }
            if !columns.hideDetails {
                cell(columns.description) { GridTextCell(label: L10n.tr("Description de l’activité"), text: field("description")) }
                cell(columns.instructions) { GridTextCell(label: L10n.tr("Consignes pour les élèves"), text: field("instructions")) }
            }
            cell(GridColumns.actions) {
                HStack(spacing: 2) {
                    GridActionButton(title: L10n.tr("Monter"), systemImage: "arrow.up") { move(-1) }.disabled(!canMoveUp)
                    GridActionButton(title: L10n.tr("Descendre"), systemImage: "arrow.down") { move(1) }.disabled(!canMoveDown)
                    GridActionButton(title: L10n.tr("Dupliquer l’activité"), systemImage: "plus.square.on.square", action: duplicate)
                    GridActionButton(title: L10n.tr("Supprimer l’activité"), systemImage: "xmark", destructive: true, action: remove)
                }.frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 3)
        .frame(minHeight: 30)
        .background(hovering ? Color.primary.opacity(0.035) : .clear).background(StudioStyle.surface)
        .overlay(alignment: .leading) { Rectangle().fill(tint).frame(width: 3) }
        .overlay(alignment: .bottom) { Rectangle().fill(StudioStyle.line).frame(height: 1) }
        .onHover { hovering = $0 }
        .contextMenu {
            Button("Monter") { move(-1) }.disabled(!canMoveUp)
            Button("Descendre") { move(1) }.disabled(!canMoveDown)
            Button("Dupliquer", action: duplicate)
            Divider()
            Button("Supprimer…", role: .destructive, action: remove)
        }
    }

    private func cell<Content: View>(_ width: CGFloat, @ViewBuilder _ content: () -> Content) -> some View {
        content().padding(.horizontal, 4).frame(width: width, alignment: .leading)
    }

    private var duration: some View {
        HStack(spacing: 3) {
            TextField("Minutes", value: $activity.duration, format: .number)
                .labelsHidden().textFieldStyle(.plain).multilineTextAlignment(.trailing)
                .font(.system(size: 12)).frame(width: 34)
                .padding(.horizontal, 3).padding(.vertical, 3)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .onChange(of: activity.duration) { _, value in activity.duration = min(100_000, max(1, value.isFinite ? value : 1)) }
                .help("Durée en minutes")
            Text("min").font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }
}

/// Menu déroulant d’une cellule : libellé simple et double chevron, comme un `select` du site.
private struct GridPicker: View {
    let title: String
    @Binding var selection: String
    let choices: [Choice]
    var body: some View {
        let label = Pedagogy.label(selection, in: choices)
        Menu {
            Picker(title, selection: $selection) {
                ForEach(choices) { choice in
                    Label(choice.label, systemImage: StudioStyle.symbols[choice.id] ?? "circle").tag(choice.id)
                }
            }.pickerStyle(.inline)
        } label: {
            GridMenuLabel(text: label)
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help(L10n.fmt("%@ : %@", title, label))
        .accessibilityLabel(L10n.fmt("%@ : %@", title, label))
    }
}

private struct GridMenuLabel: View {
    let text: String
    var fill: Color? = nil
    @State private var hovering = false
    var body: some View {
        HStack(spacing: 4) {
            Text(text).lineLimit(1).truncationMode(.tail)
            Spacer(minLength: 2)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .semibold))
                .foregroundStyle(fill == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color(hex: 0x111827).opacity(0.7)))
        }
        .font(.system(size: fill == nil ? 12 : 11, weight: fill == nil ? .regular : .semibold))
        .foregroundStyle(fill == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(Color(hex: 0x111827)))
        .padding(.horizontal, 6).frame(height: 22)
        .background {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(fill ?? (hovering ? Color.primary.opacity(0.06) : .clear))
                .brightness(fill != nil && hovering ? -0.03 : 0)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(fill != nil ? Color(hex: 0x111827).opacity(hovering ? 0.9 : 0.35)
                              : (hovering ? StudioStyle.line : .clear))
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

/// Place de l’IA : pastille colorée selon le niveau AIAS 2.1, aux couleurs du site.
private struct GridAIASPicker: View {
    @Binding var selection: String
    private struct Level: Identifiable, Sendable {
        let id: String
        let label: String
        let color: UInt32
    }
    private static let frenchLevels: [Level] = makeLevels(language: "fr")
    private static let englishLevels: [Level] = makeLevels(language: "en")
    private static func makeLevels(language: String) -> [Level] {
        L10n.$languageOverride.withValue(language) {
            [Level(id: "1", label: L10n.tr("Sans IA"), color: 0x64deff),
             Level(id: "2", label: L10n.tr("Planification"), color: 0xc1ffd2),
             Level(id: "3", label: L10n.tr("Collaboration"), color: 0xcfdeff),
             Level(id: "4", label: L10n.tr("IA intégrale"), color: 0xfffecb),
             Level(id: "5", label: L10n.tr("Exploration"), color: 0xffc1ee)]
        }
    }
    private static var levels: [Level] { L10n.isEnglish ? englishLevels : frenchLevels }
    var body: some View {
        let level = Self.levels.first { $0.id == selection }
        let text = level.map { "AIAS \($0.id) · \($0.label)" } ?? (selection == "not_applicable" ? L10n.tr("Non pertinent") : L10n.tr("À définir"))
        Menu {
            Picker("AIAS", selection: $selection) {
                Text("À définir").tag("undecided")
                Text("Non pertinent").tag("not_applicable")
                ForEach(Self.levels) { level in Text("\(level.id) — \(level.label)").tag(level.id) }
            }.pickerStyle(.inline)
        } label: {
            GridMenuLabel(text: text, fill: level.map { Color(hex: $0.color) })
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
        .help(L10n.fmt("Place de l’IA · AIAS 2.1 : %@", text))
        .accessibilityLabel(L10n.fmt("AIAS : %@", text))
    }
}

/// Texte long d’une cellule : une ligne au repos, plusieurs pendant la saisie.
private struct GridTextCell: View {
    let label: String
    @Binding var text: String
    var bold: Bool = false
    @State private var focused = false
    @State private var hovering = false
    var body: some View {
        LazyTextField(placeholder: label, text: $text, font: .system(size: 12, weight: bold ? .semibold : .regular),
                      editingLines: 1...8, restingLines: 1, editing: $focused)
            .padding(.horizontal, 6).padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(hovering || focused ? Color.primary.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(focused ? Color.accentColor.opacity(0.8) : (hovering ? StudioStyle.line : .clear), lineWidth: focused ? 2 : 1))
            .onHover { hovering = $0 }
            .help(text.isEmpty ? label : text)
            .accessibilityLabel(label)
    }
}

private struct GridActionButton: View {
    let title: String
    let systemImage: String
    var destructive = false
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage).font(.system(size: 10, weight: .semibold))
                .frame(width: 21, height: 21)
                .foregroundStyle(hovering && destructive ? Color.red : (hovering ? Color.primary : Color.secondary))
                .background(hovering ? (destructive ? Color.red.opacity(0.12) : Color.primary.opacity(0.07)) : .clear,
                            in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).opacity(enabled ? 1 : 0.35)
        .help(title).accessibilityLabel(title)
        .onHover { hovering = $0 && enabled }
    }
}
