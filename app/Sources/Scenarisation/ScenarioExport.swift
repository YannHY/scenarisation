import SwiftUI
import UniformTypeIdentifiers

enum ScenarioFormat: String, CaseIterable, Identifiable {
    case json, markdown = "md", html, word = "docx", excel = "xlsx", csv, moodle = "mbz", commonCartridge = "imscc"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .json: "JSON"; case .markdown: "Markdown"; case .html: "HTML"; case .word: "Word"; case .excel: "Excel"; case .csv: "CSV"
        case .moodle: "Moodle (.mbz)"; case .commonCartridge: "Common Cartridge (.imscc)"
        }
    }
    /// Cours pour une plateforme d’apprentissage : il faut au moins un moment.
    var isCourse: Bool { self == .moodle || self == .commonCartridge }
}

struct ScenarioExportView: View {
    let scenario: Scenario
    @Environment(\.dismiss) private var dismiss
    @State private var format = ScenarioFormat.json
    @State private var students = false
    @State private var selected: Set<String>
    @State private var error: String?
    /// Fichier prêt à enregistrer, sur iPad, avec le sélecteur de Fichiers.
    @State private var exported: ExportedFile?
    init(scenario: Scenario) {
        self.scenario = scenario
        _selected = State(initialValue: Set(scenario.moments.map(\.id)))
    }
    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    Picker("Contenu", selection: $students) {
                        Text("Enseignant").tag(false)
                        Text("Élève").tag(true)
                    }.pickerStyle(.segmented)
                    Picker("Format", selection: $format) { ForEach(ScenarioFormat.allCases) { Text($0.label).tag($0) } }
                } header: {
                    Text("Exporter le scénario")
                } footer: {
                    Text(footer)
                }
                Section(L10n.fmt("Moments à exporter (%lld/%lld)", selected.count, scenario.moments.count)) {
                    ForEach(scenario.moments) { moment in
                        Toggle(moment["title"].isEmpty ? L10n.tr("Sans titre") : moment["title"], isOn: Binding(
                            get: { selected.contains(moment.id) }, set: { if $0 { selected.insert(moment.id) } else { selected.remove(moment.id) } }))
                    }
                }
                if let error { Section { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) } }
            }.formStyle(.grouped)
            HStack {
                Button("Fermer") { dismiss() }.keyboardShortcut(.cancelAction).studioButtons()
                Spacer()
                Button { export() } label: { ActionLabel(title: L10n.tr("Exporter…"), icon: "export") }
                    .disabled((format.isCourse || !scenario.moments.isEmpty) && selected.isEmpty)
                    .keyboardShortcut(.defaultAction).studioButtons(prominent: true)
            }.padding([.horizontal, .bottom], 20).padding(.top, 4)
        }
#if os(macOS)
        .frame(width: 540, height: 560)
#else
        .fileExporter(isPresented: Binding(get: { exported != nil }, set: { if !$0 { exported = nil } }),
                      document: exported, contentType: exported?.type ?? .data, defaultFilename: exported?.name) { result in
            switch result {
            case .success: dismiss()
            case .failure(let failure): error = failure.localizedDescription
            }
        }
#endif
    }
    private var footer: String {
        switch format {
        case .moodle:
            if selected.isEmpty { return L10n.tr("Sélectionnez au moins un moment pour ce format.") }
            return L10n.tr("Dans Moodle, utilisez « Restaurer » avec le fichier .mbz.")
                + (students ? "" : " " + L10n.tr("Les notes figurent dans des fiches enseignant masquées aux élèves."))
        case .commonCartridge:
            if selected.isEmpty { return L10n.tr("Sélectionnez au moins un moment pour ce format.") }
            return L10n.tr("Dans Moodle, utilisez « Restaurer » avec le fichier .imscc sans le décompresser. D’autres plateformes acceptent aussi ce format.")
                + (students ? "" : " " + L10n.tr("Les notes sont incluses. Vérifiez la visibilité des fiches enseignant avant d’ouvrir le cours aux élèves."))
        default:
            return students ? L10n.tr("Les moments, les activités et les consignes destinées aux élèves.") : L10n.tr("Toutes les informations du scénario pédagogique.")
        }
    }

    private func export() {
        do {
            let data = try ScenarioExporter.data(scenario, format: format, students: students, moments: selected)
            let type = UTType(filenameExtension: format.rawValue) ?? .data
            let filename = scenario.name.isEmpty ? "scenario" : scenario.name.replacingOccurrences(of: "/", with: "-")
            let suffix = students ? L10n.tr(" — élèves") : ""
#if os(macOS)
            let panel = NSSavePanel()
            panel.allowedContentTypes = [type]
            panel.nameFieldStringValue = filename + suffix + "." + format.rawValue
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try data.write(to: url, options: .atomic)
            dismiss()
#else
            exported = ExportedFile(data: data, type: type, name: filename + suffix)
#endif
        } catch { self.error = error.localizedDescription }
    }
}

enum ScenarioExporter {
    static func scoped(_ source: Scenario, students: Bool, moments: Set<String>) -> Scenario {
        var result = source
        result.moments = source.moments.filter { moments.contains($0.id) }
        if students {
            var clean = Scenario.blank()
            clean.meta["name"] = .string(source.name)
            clean.moments = result.moments.map { moment in
                var copy = Moment.blank(title: moment["title"])
                copy["id"] = moment.id
                copy.activities = moment.activities.map { activity in
                    var item = Activity.blank(); item["id"] = activity.id
                    item["title"] = activity["title"]
                    item.duration = activity.duration; item["type"] = activity["type"]
                    item["instructions"] = activity["instructions"]
                    return item
                }
                return copy
            }
            result = clean
        }
        return result
    }
    static func data(_ source: Scenario, format: ScenarioFormat, students: Bool, moments: Set<String>) throws -> Data {
        let scenario = scoped(source, students: students, moments: moments)
        switch format {
        case .json: return try scenario.encoded()
        case .markdown: return Data(markdown(scenario, students: students).utf8)
        case .html: return Data(try htmlDocument(scenario, students: students).utf8)
        case .csv:
            let text = rows(scenario, students: students).map { $0.map { "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: ",") }.joined(separator: "\r\n")
            return Data(("\u{feff}" + text).utf8)
        case .word: return try ExportWord.document(scenario, students: students)
        case .excel: return excel(scenario, students: students)
        case .moodle: return ExportMoodleBackup.document(try MoodleCourse(scenario, students: students))
        case .commonCartridge: return ExportCommonCartridge.document(try MoodleCourse(scenario, students: students))
        }
    }
    static func markdown(_ scenario: Scenario, students: Bool) -> String {
        var parts = ["# " + scenario.name]
        if !students {
            for (key, title) in [("description", L10n.tr("Description")), ("command", L10n.tr("Commande institutionnelle")),
                ("teacherMaterials", L10n.tr("Matériel enseignant")), ("personas", L10n.tr("Objectifs"))] {
                if let text = scenario.meta[key]?.string, !text.isEmpty { parts.append("## \(title)\n\n\(text)") }
            }
            let outcomes = scenario.meta["sliders"]?.array ?? []
            if !outcomes.isEmpty { parts.append("## \(L10n.tr("Acquis d’apprentissage"))\n\n" + outcomes.map { "- " + ($0.object["text"]?.string ?? "") }.joined(separator: "\n")) }
        }
        for moment in scenario.moments {
            parts.append("## \(moment["title"])\n\n\(L10n.fmt("Durée\u{a0}: %@ min", moment.duration.formatted()))")
            if !students {
                if !moment["objectives"].isEmpty { parts.append("### \(L10n.tr("Objectifs"))\n\n" + moment["objectives"]) }
                if !moment["intentions"].isEmpty { parts.append("### \(L10n.tr("Intentions pédagogiques"))\n\n" + moment["intentions"]) }
            }
            for (index, activity) in moment.activities.enumerated() {
                parts.append("### \(L10n.fmt("Activité %lld — %@ min", index + 1, activity.duration.formatted()))")
                if !activity["title"].isEmpty { parts.append("- \(L10n.tr("Titre")): \(activity["title"])") }
                if !students {
                    parts.append([Pedagogy.label(activity["type"], in: Pedagogy.types), Pedagogy.label(activity["groupMode"], in: Pedagogy.groups),
                        Pedagogy.label(activity["teachingMode"], in: Pedagogy.teaching), Pedagogy.label(activity["locationMode"], in: Pedagogy.locations),
                        Pedagogy.label(activity["evaluationMode"], in: Pedagogy.evaluations), L10n.fmt("AIAS\u{a0}: %@", activity.aiasSelection)].joined(separator: " · "))
                    parts.append(activity["description"])
                }
                parts.append("**\(L10n.tr("Consignes pour les élèves"))**\n\n" + activity["instructions"])
                if !students && !activity["notes"].isEmpty { parts.append("**\(L10n.tr("Notes"))**\n\n" + activity["notes"]) }
            }
            if !students && !moment["notes"].isEmpty { parts.append("### \(L10n.tr("Notes de l’enseignant"))\n\n" + moment["notes"]) }
        }
        return parts.joined(separator: "\n\n") + "\n"
    }
    static func xml(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
            .unicodeScalars.filter { $0.value >= 32 || [9, 10, 13].contains($0.value) }.map(String.init).joined()
    }
    static func html(_ scenario: Scenario, students: Bool) -> String {
        (try? htmlDocument(scenario, students: students)) ?? ""
    }
    /// Page autonome et hors ligne. Les formules $…$ et $$…$$ sont composées à l’ouverture par KaTeX (MIT),
    /// intégré seulement si le scénario en contient.
    static func htmlDocument(_ scenario: Scenario, students: Bool) throws -> String {
        try ExportHTML.document(scenario, students: students, math: RichText.containsMath(markdown(scenario, students: students)))
    }

    static let frenchHeaders = ["N° de séance", "Titre de la séance", "Objectifs de la séance", "Choix pédagogiques de la séance", "Notes de la séance",
        "N° d'activité", "Titre de l'activité", "Type d'apprentissage", "Durée (minutes)", "Organisation du groupe", "Enseignement", "Rythme", "Modalité", "Évaluation", "AIAS",
        "Description de l'activité", "Consignes pour les élèves", "Notes de l'activité", "Compétences", "Titre du scénario", "Mode du scénario", "Système scolaire",
        "Niveau", "Taille du groupe", "Concepteur(s)", "Enseignant(s)", "Durée prévue", "Durée conçue", "Heures par jour", "Description du scénario",
        "Commande institutionnelle", "Matériel enseignant", "Personas", "Objectifs / curseurs", "Acquis visés (rangs)"]
    static let englishHeaders = ["Session #", "Session title", "Session objectives", "Session pedagogical choices", "Session notes",
        "Activity #", "Activity title", "Learning type", "Duration (minutes)", "Group mode", "Teaching", "Pacing", "Mode of delivery", "Assessment", "AIAS",
        "Activity description", "Instructions for students", "Activity notes", "Competencies", "Scenario title", "Scenario mode", "School system",
        "Level", "Group size", "Designer(s)", "Teacher(s)", "Learning time", "Designed time", "Hours per day", "Scenario description",
        "Institutional brief", "Teacher materials", "Objectives", "Learning outcomes", "Targeted outcomes (ranks)"]
    static var headers: [String] { L10n.isEnglish ? englishHeaders : frenchHeaders }
    static func rows(_ scenario: Scenario, students: Bool) -> [[String]] {
        let studentHeaders = L10n.isEnglish
            ? ["Scenario title", "Session #", "Session title", "Activity #", "Activity title", "Instructions for students"]
            : ["Titre du scénario", "N° de séance", "Titre de la séance", "N° d’activité", "Titre de l’activité", "Consignes pour les élèves"]
        var result = [students ? studentHeaders : headers]
        // Acquis tels que le tableur les écrit : sans saut de ligne ni barre verticale dans le texte, puisque
        // l’import s’en sert pour les séparer. Un acquis vide est omis, et les rangs suivent cette liste.
        let writtenOutcomes: [(id: String, text: String)] = (scenario.meta["sliders"]?.array ?? []).compactMap { value in
            let text = ImportValues.clean((value.object["text"]?.string ?? "")
                .replacingOccurrences(of: "\\s*[\\n\\r]+\\s*", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "\\s*\\|\\s*", with: " / ", options: .regularExpression))
            return text.isEmpty ? nil : (value.object["id"]?.identifier ?? "", text)
        }
        let outcomeIDs = writtenOutcomes.map(\.id)
        func meta(_ key: String) -> String {
            guard let value = scenario.meta[key] else { return "" }
            if case .number(let number) = value { return String(number) }
            return value.string
        }
        for (sessionIndex, moment) in scenario.moments.enumerated() {
            let activities = moment.activities.isEmpty ? [Activity.blank()] : moment.activities
            for (index, activity) in activities.enumerated() {
                if students { result.append([scenario.name, String(sessionIndex + 1), moment["title"], moment.activities.isEmpty ? "" : String(index + 1), moment.activities.isEmpty ? "" : activity["title"], activity["instructions"]]); continue }
                var activityRow = [String(sessionIndex + 1), moment["title"], moment["objectives"], moment["intentions"], moment["notes"], String(index + 1), activity["title"],
                    activity["type"], moment.activities.isEmpty ? "" : String(activity.duration), activity["groupMode"], activity["teachingMode"], activity["syncMode"],
                    activity["locationMode"], activity["evaluationMode"], activity.aiasSelection, activity["description"], activity["instructions"], activity["notes"],
                    (activity.fields["tools"]?.array ?? []).map(\.string).joined(separator: " | ")]
                if moment.activities.isEmpty { for column in 5..<19 { activityRow[column] = "" } }
                let planned = (scenario.meta["learningDays"]?.number ?? 0) * (scenario.meta["dayHours"]?.number ?? 7) * 60 +
                    (scenario.meta["learningHours"]?.number ?? 0) * 60 + (scenario.meta["learningMinutes"]?.number ?? 0)
                let metadata = [scenario.name, meta("modeDelivery"), meta("schoolSystem"), meta("schoolLevel"), meta("sizeClass"), meta("designers"), meta("trainers"),
                    "\(planned) min", "\(scenario.duration) min", meta("dayHours"), meta("description"), meta("command"), meta("teacherMaterials"), meta("personas"),
                    writtenOutcomes.map(\.text).joined(separator: " | ")]
                // Rang des acquis visés dans la colonne des acquis : l’import rétablit les liens sans les identifiants.
                let ranks = moment.activities.isEmpty ? [] : Set(activity.outcomeIDs.compactMap { id in outcomeIDs.firstIndex(of: id).map { $0 + 1 } })
                result.append(activityRow + metadata + [ranks.sorted().map(String.init).joined(separator: ";")])
            }
        }
        return result
    }

    private static let packageRelationships = "http://schemas.openxmlformats.org/package/2006/relationships"
    private static let documentRelationships = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
    static func excel(_ scenario: Scenario, students: Bool) -> Data {
        let sheetRows = rows(scenario, students: students).enumerated().map { rowIndex, values in
            let cells = values.enumerated().map { index, value in
                "<c r=\"\(column(index + 1))\(rowIndex + 1)\" t=\"inlineStr\"><is><t xml:space=\"preserve\">\(xml(value))</t></is></c>"
            }.joined()
            return "<row r=\"\(rowIndex + 1)\">\(cells)</row>"
        }.joined()
        return StoredZip.archive([
            ("[Content_Types].xml", "<?xml version=\"1.0\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/></Types>"),
            ("_rels/.rels", "<?xml version=\"1.0\"?><Relationships xmlns=\"\(packageRelationships)\"><Relationship Id=\"rId1\" Type=\"\(documentRelationships)/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>"),
            ("xl/workbook.xml", "<?xml version=\"1.0\"?><workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"\(documentRelationships)\"><sheets><sheet name=\"\(xml(L10n.tr("Scénario")))\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>"),
            ("xl/_rels/workbook.xml.rels", "<?xml version=\"1.0\"?><Relationships xmlns=\"\(packageRelationships)\"><Relationship Id=\"rId1\" Type=\"\(documentRelationships)/worksheet\" Target=\"worksheets/sheet1.xml\"/></Relationships>"),
            ("xl/worksheets/sheet1.xml", "<?xml version=\"1.0\"?><worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><sheetData>\(sheetRows)</sheetData></worksheet>")])
    }
    static func column(_ value: Int) -> String {
        var n = value; var result = ""
        while n > 0 { n -= 1; result = String(UnicodeScalar(65 + n % 26)!) + result; n /= 26 }
        return result
    }
}

// A small standards-compliant ZIP writer for OOXML exports; no shell process or dependency.
enum StoredZip {
    static func archive(_ files: [(String, String)]) -> Data {
        var archive = Data(); var central = Data()
        for (name, text) in files {
            let nameData = Data(name.utf8); let content = Data(text.utf8)
            let offset = UInt32(archive.count); let checksum = crc32(content)
            archive.le(UInt32(0x04034b50)); archive.le(UInt16(20)); archive.le(UInt16(0x0800)); archive.le(UInt16(0))
            archive.le(UInt16(0)); archive.le(UInt16(33)); archive.le(checksum)
            archive.le(UInt32(content.count)); archive.le(UInt32(content.count)); archive.le(UInt16(nameData.count)); archive.le(UInt16(0))
            archive.append(nameData); archive.append(content)
            central.le(UInt32(0x02014b50)); central.le(UInt16(20)); central.le(UInt16(20)); central.le(UInt16(0x0800)); central.le(UInt16(0))
            central.le(UInt16(0)); central.le(UInt16(33)); central.le(checksum); central.le(UInt32(content.count)); central.le(UInt32(content.count))
            central.le(UInt16(nameData.count)); central.le(UInt16(0)); central.le(UInt16(0)); central.le(UInt16(0)); central.le(UInt16(0)); central.le(UInt32(0)); central.le(offset)
            central.append(nameData)
        }
        let centralOffset = UInt32(archive.count)
        archive.append(central)
        archive.le(UInt32(0x06054b50)); archive.le(UInt16(0)); archive.le(UInt16(0))
        archive.le(UInt16(files.count)); archive.le(UInt16(files.count)); archive.le(UInt32(central.count)); archive.le(centralOffset); archive.le(UInt16(0))
        return archive
    }
    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xffffffff
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 { crc = (crc >> 1) ^ (crc & 1 == 1 ? 0xedb88320 : 0) }
        }
        return crc ^ 0xffffffff
    }
}
private extension Data {
    mutating func le<T: FixedWidthInteger>(_ value: T) {
        var value = value.littleEndian
        Swift.withUnsafeBytes(of: &value) { append(contentsOf: $0) }
    }
}
