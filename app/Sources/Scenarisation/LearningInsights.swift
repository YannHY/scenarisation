import SwiftUI
import Charts

struct LearningSlice: Identifiable {
    let id: String
    let label: String
    let minutes: Double
    let color: Color
}

enum LearningStatistics {
    static let palette = [Color(hex: 0x477e99), Color(hex: 0x91b6a0), Color(hex: 0xb997a5), Color(hex: 0xc2c795), Color(hex: 0xaca6be), Color(hex: 0xd7bd95)]
    static func slices(_ scenario: Scenario, key: String, choices: [Choice]) -> [LearningSlice] {
        slices(activities: scenario.moments.flatMap(\.activities), key: key, choices: choices)
    }
    static func slices(activities: [Activity], key: String, choices: [Choice]) -> [LearningSlice] {
        var totals: [String: Double] = [:]
        for activity in activities { totals[activity[key], default: 0] += activity.duration }
        return choices.enumerated().compactMap { index, choice in
            guard let minutes = totals[choice.id], minutes > 0 else { return nil }
            return LearningSlice(id: choice.id, label: choice.label, minutes: minutes,
                                 color: key == "type" ? StudioStyle.color(choice.id) : palette[index % palette.count])
        }
    }
    static func aias(_ scenario: Scenario) -> [LearningSlice] {
        aias(activities: scenario.moments.flatMap(\.activities))
    }
    static func aias(activities: [Activity]) -> [LearningSlice] {
        var totals: [String: Double] = [:]
        for activity in activities { totals[activity.aiasSelection, default: 0] += activity.duration }
        let choices = [Choice("undecided", L10n.tr("À définir")), Choice("not_applicable", L10n.tr("Non pertinent"))] +
            (1...5).map { Choice(String($0), "AIAS \($0)") }
        return choices.enumerated().compactMap { index, choice in
            guard let minutes = totals[choice.id], minutes > 0 else { return nil }
            return LearningSlice(id: choice.id, label: choice.label, minutes: minutes, color: palette[index % palette.count])
        }
    }
}

struct LearningAnalysis: View {
    let scenario: Scenario
    /// Scénario modifiable, pour ignorer un conseil ou régler un seuil de la vérification.
    var editable: Binding<Scenario>? = nil
    var body: some View {
        let activities = scenario.moments.flatMap(\.activities)
        let totalDuration = activities.reduce(0) { $0 + $1.duration }
        VStack(alignment: .leading, spacing: 32) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: L10n.tr("Expérience d’apprentissage"))
                Spacer()
                Label("\(totalDuration.formatted()) min", systemImage: "clock").foregroundStyle(.secondary)
            }
            if activities.isEmpty {
                ContentUnavailableView("Rien à analyser", systemImage: "chart.pie",
                    description: Text("Ajoutez des activités pour analyser l’expérience d’apprentissage."))
            } else {
                if activities.contains(where: { $0["teachingMode"] == "undefined" }) {
                    Text("Certaines activités n’ont pas encore de mode d’enseignement défini.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 18, alignment: .top)], alignment: .leading, spacing: 18) {
                    pie(L10n.tr("Type d’apprentissage"), activities: activities, key: "type", choices: Pedagogy.types)
                    pie(L10n.tr("Modalité"), activities: activities, key: "locationMode", choices: Pedagogy.locations)
                    pie(L10n.tr("Enseignement"), activities: activities, key: "teachingMode", choices: Pedagogy.teaching)
                    pie(L10n.tr("Rythme"), activities: activities, key: "syncMode", choices: Pedagogy.rhythms)
                    pie(L10n.tr("Évaluation"), activities: activities, key: "evaluationMode", choices: Pedagogy.evaluations)
                }
                DistributionBar(title: L10n.tr("Groupe"), slices: LearningStatistics.slices(activities: activities, key: "groupMode", choices: Pedagogy.groups))
                DistributionBar(title: L10n.tr("AIAS · Répartition pondérée par la durée"), slices: LearningStatistics.aias(activities: activities))
                AlignmentSection(alignment: OutcomeAlignment(scenario))
                VerificationSection(scenario: scenario, editable: editable)
            }
        }.padding(.vertical, 8)
    }
    private func pie(_ title: String, activities: [Activity], key: String, choices: [Choice]) -> some View {
        let rows = LearningStatistics.slices(activities: activities, key: key, choices: choices)
        let total = max(1, rows.reduce(0) { $0 + $1.minutes })
        return VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.headline)
            Chart(rows) { row in
                SectorMark(angle: .value("Minutes", row.minutes), innerRadius: .ratio(0.62), angularInset: 1.5)
                    .cornerRadius(4).foregroundStyle(row.color)
            }.frame(height: 160).chartLegend(.hidden)
                .accessibilityLabel(title + " : " + rows.map { "\($0.label), \(($0.minutes / total * 100).formatted(.number.precision(.fractionLength(0)))) %" }.joined(separator: ", "))
            VStack(alignment: .leading, spacing: 6) {
                ForEach(rows) { row in
                    HStack(spacing: 5) {
                        Circle().fill(row.color).frame(width: 8, height: 8)
                        Text(row.label).lineLimit(2)
                        Spacer(minLength: 3)
                        Text("\((row.minutes / total * 100).formatted(.number.precision(.fractionLength(0)))) %")
                    }.font(.caption).foregroundStyle(.secondary)
                }
            }
        }.padding(16).frame(maxWidth: .infinity, minHeight: 330, alignment: .top).studioCard()
    }
}

struct DistributionBar: View {
    let title: String
    let slices: [LearningSlice]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.headline)
            let total = max(1, slices.reduce(0) { $0 + $1.minutes })
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    ForEach(slices) { slice in
                        RoundedRectangle(cornerRadius: 4, style: .continuous).fill(slice.color)
                            .frame(width: max(2, (geometry.size.width - 2 * CGFloat(max(0, slices.count - 1))) * slice.minutes / total))
                            .help("\(slice.label) : \(slice.minutes.formatted()) min")
                    }
                }
            }.frame(height: 24)
            HStack(spacing: 18) {
                ForEach(slices) { slice in
                    HStack(spacing: 5) {
                        Circle().fill(slice.color).frame(width: 8, height: 8)
                        Text("\(slice.label) \((slice.minutes / total * 100).formatted(.number.precision(.fractionLength(0)))) %")
                    }.font(.caption).foregroundStyle(.secondary)
                }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).studioCard()
    }
}

struct TimelineLane: Identifiable {
    let key: String
    let value: String
    let label: String
    var id: String { key + ":" + value }
}

struct ChronologyView: View {
    @Binding var scenario: Scenario
    let selectMoment: (String) -> Void
    @State private var configure = false
    private var lanes: [TimelineLane] {
        let stored = scenario.fields["partitionLineConfig"]?.array
        if let stored {
            return stored.compactMap { value in
                let object = value.object
                guard object["visible"] != .bool(false), let key = object["type"]?.string, let token = object["value"]?.string else { return nil }
                return TimelineLane(key: key, value: token, label: object["label"]?.string ?? token)
            }
        }
        return Pedagogy.locations.map { TimelineLane(key: "locationMode", value: $0.id, label: $0.label) }
    }
    var body: some View {
        let moments = scenario.moments
        let activeLanes = lanes
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: L10n.tr("Chronologie des activités"))
                Spacer()
                Button { configure = true } label: { ActionLabel(title: L10n.tr("Configurer les lignes"), icon: "settings") }
                    .studioButtons()
            }
            if scenario.activityCount == 0 {
                ContentUnavailableView("Aucune activité", systemImage: "chart.bar.xaxis",
                    description: Text("Ajoutez des activités pour afficher leur chronologie."))
            }
            ForEach(moments) { moment in
                let activities = moment.activities
                let momentDuration = activities.reduce(0) { $0 + $1.duration }
                let denominator = max(1, momentDuration)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(moment["title"].isEmpty ? L10n.tr("Sans titre") : moment["title"]).font(.headline)
                        Spacer()
                        Text("\(momentDuration.formatted()) min").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    }.padding(.bottom, 6)
                    ForEach(activeLanes) { lane in
                        HStack(spacing: 12) {
                            Text(lane.label).font(.caption).foregroundStyle(.secondary)
                                .frame(width: 110, alignment: .trailing)
                            GeometryReader { geometry in
                                HStack(spacing: 0) {
                                    ForEach(activities) { activity in
                                        let width = geometry.size.width * activity.duration / denominator
                                        if activity[lane.key] == lane.value {
                                            Button { selectMoment(moment.id) } label: {
                                                Text("\(Pedagogy.label(activity["type"], in: Pedagogy.types).prefix(3).uppercased()) \(activity.duration.formatted())m")
                                                    .font(.system(size: 10, weight: .semibold)).lineLimit(1)
                                                    .frame(width: max(0, width - 2), height: 28).foregroundStyle(.black.opacity(0.75))
                                                    .background(StudioStyle.color(activity["type"]), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                                    .frame(width: width)
                                            }.buttonStyle(.plain).help(activity["title"].isEmpty ? activity["description"] : activity["title"])
                                        } else { Color.clear.frame(width: width, height: 28) }
                                    }
                                }
                            }.frame(height: 28).overlay(alignment: .bottom) { Rectangle().fill(StudioStyle.line).frame(height: 1) }
                        }
                    }
                    HStack { Text("0 %"); Spacer(); Text("25 %"); Spacer(); Text("50 %"); Spacer(); Text("75 %"); Spacer(); Text("100 %") }
                        .font(.caption2).foregroundStyle(.tertiary).padding(.leading, 122)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).studioCard()
            }
        }
        .sheet(isPresented: $configure) { TimelineConfiguration(scenario: $scenario) }
    }
}

struct TimelineConfiguration: View {
    @Binding var scenario: Scenario
    @Environment(\.dismiss) private var dismiss
    @State private var category = "locationMode"
    private var groups: [(String, String, [Choice])] {
        [("locationMode", L10n.tr("Modalité"), Pedagogy.locations), ("groupMode", L10n.tr("Groupe"), Pedagogy.groups),
         ("teachingMode", L10n.tr("Enseignement"), Pedagogy.teaching), ("syncMode", L10n.tr("Rythme"), Pedagogy.rhythms),
         ("evaluationMode", L10n.tr("Évaluation"), Pedagogy.evaluations)]
    }
    private var stored: [JSONValue] {
        scenario.fields["partitionLineConfig"]?.array ?? Pedagogy.locations.map {
            .object(["type": .string("locationMode"), "value": .string($0.id), "label": .string($0.label), "visible": .bool(true)])
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            Form {
                Picker("Dimension", selection: $category) {
                    ForEach(groups, id: \.0) { group in Text(group.1).tag(group.0) }
                }
                Section("Lignes affichées") {
                    ForEach(groups.first { $0.0 == category }?.2 ?? []) { choice in
                        Toggle(choice.label, isOn: Binding(get: {
                            stored.contains { $0.object["type"]?.string == category && $0.object["value"]?.string == choice.id && $0.object["visible"] != .bool(false) }
                        }, set: { enabled in
                            var lines = stored.filter { !($0.object["type"]?.string == category && $0.object["value"]?.string == choice.id) }
                            lines.append(.object(["type": .string(category), "value": .string(choice.id), "label": .string(choice.label), "visible": .bool(enabled)]))
                            scenario.fields["partitionLineConfig"] = .array(lines)
                        }))
                    }
                }
            }.formStyle(.grouped)
            HStack { Spacer(); Button("Terminé") { dismiss() }.keyboardShortcut(.defaultAction).studioButtons(prominent: true) }.padding([.horizontal, .bottom], 20)
        }.frame(width: 460, height: 460)
    }
}
