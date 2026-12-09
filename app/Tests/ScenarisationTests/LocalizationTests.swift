import Foundation
import Testing
@testable import Scenarisation

@Suite("Localisation français / anglais")
struct LocalizationTests {
    @Test func stringLookupAndFormattingSwitchBetweenFrenchAndEnglish() {
        L10n.$languageOverride.withValue("fr") {
            #expect(!L10n.isEnglish)
            #expect(L10n.tr("Accueil") == "Accueil")
            #expect(L10n.fmt("%lld moments", 3) == "3 moments")
            #expect(L10n.tr("Évaluation") == "Évaluation")
        }
        L10n.$languageOverride.withValue("en") {
            #expect(L10n.isEnglish)
            #expect(L10n.tr("Accueil") == "Home")
            #expect(L10n.tr("Évaluation") == "Assessment")
            #expect(L10n.tr("Lire / Regarder / Écouter") == "Read / Watch / Listen")
            #expect(L10n.fmt("Proposition prête : %@", "Lesson 1") == "Proposal ready: Lesson 1")
            #expect(L10n.fmt("%lld activités", 4) == "4 activities")
        }
    }

    @Test func pedagogyAndBlankScenarioSwitchLanguage() {
        L10n.$languageOverride.withValue("fr") {
            let blank = Scenario.blank()
            #expect(blank.name == "Sans titre")
            #expect(blank.meta["uiLanguage"]?.string == "fr")
            #expect(Moment.blank()["title"] == "Nouveau moment")
            #expect(Pedagogy.label("read", in: Pedagogy.types) == "Lire / Regarder / Écouter")
            #expect(Pedagogy.label("whole", in: Pedagogy.groups) == "Groupe entier")
        }
        L10n.$languageOverride.withValue("en") {
            let blank = Scenario.blank()
            #expect(blank.name == "Untitled")
            #expect(blank.meta["uiLanguage"]?.string == "en")
            #expect(Moment.blank()["title"] == "New moment")
            #expect(Pedagogy.label("read", in: Pedagogy.types) == "Read / Watch / Listen")
            #expect(Pedagogy.label("investigate", in: Pedagogy.types) == "Investigate")
            #expect(Pedagogy.label("whole", in: Pedagogy.groups) == "Whole class")
            #expect(Pedagogy.label("subgroups", in: Pedagogy.groups) == "Sub-groups")
            #expect(Pedagogy.label("directed", in: Pedagogy.teaching) == "Directed")
            #expect(Pedagogy.label("formative", in: Pedagogy.evaluations) == "Formative")
            #expect(ExportContent.aias["1"] == "1 · No AI")
        }
    }

    @Test func bundledCatalogsProvideEnglishMetadata() throws {
        let schools = try SchoolCatalog.bundled.get()
        let competencies = try CompetencyCatalog.bundled.get()
        let bloom = try BloomCategory.bundled.get()
        let templates = try ScenarioTemplate.bundled.get()

        L10n.$languageOverride.withValue("en") {
            let switzerland = schools.systems.first { $0.value == "switzerland" }
            #expect(switzerland?.choice.label == "Switzerland (HarmoS)")
            let bloomRemember = bloom.first { $0.id == "souvenir" }
            #expect(bloomRemember?.localizedID == "remember")
            #expect(bloomRemember?.localizedLabel == "Remember")
            #expect(bloomRemember?.localizedVerbs.contains("Define") == true)
            #expect(bloomRemember?.matches(id: "remember") == true)
            #expect(bloomRemember?.matches(id: "souvenir") == true)
            #expect(competencies.frameworks.contains { $0.localizedLabel != $0.labelFr || !$0.localizedLabel.isEmpty })
            #expect(templates.contains { $0.entry.localizedTitle != $0.entry.titleFr })
        }
    }

    @Test func assistantToolsAndPromptsWorkInEnglish() throws {
        try L10n.$languageOverride.withValue("en") {
            #expect(AssistantPrompt.dialogue.contains("You support a teacher in English"))
            #expect(AssistantPrompt.dialogue.contains("- understand:"))
            #expect(AssistantPlanning.welcome.contains("Let’s design your learning scenario together."))

            var scenario = Scenario.blank()
            let reference = scenario
            let result = try AssistantTools.run(
                "add_outcome",
                arguments: [
                    "category": .string("understand"),
                    "verb": .string("Explain"),
                    "text": .string("Explain photosynthesis in their own words.")
                ],
                scenario: &scenario,
                reference: reference
            )
            #expect(result.object["outcome_id"]?.string.isEmpty == false)
            let slider = try #require(scenario.meta["sliders"]?.array.first?.object)
            #expect(slider["category"]?.string == "understand")
            #expect(slider["categoryLabel"]?.string == "Understand")
            #expect(slider["verb"]?.string == "Explain")

            let catalog = try AssistantTools.run("catalog", arguments: ["topic": .string("bloom")], scenario: &scenario, reference: reference)
            let first = try #require(catalog.object["items"]?.array.first?.object)
            #expect(first["id"]?.string == "remember")
            #expect(first["label"]?.string == "Remember")
        }
    }

    @Test @MainActor func everyHelpTopicLoadsInEnglishWithAnchors() {
        L10n.$languageOverride.withValue("en") {
            #expect(HelpTopic.start.title == "Getting started")
            #expect(HelpTopic.bloom.title == "Bloom’s Taxonomy")
            for topic in HelpTopic.allCases {
                let html = HelpCenter.page(topic.pageName)
                #expect(!html.contains("could not be found"))
                #expect(!html.contains("Cette page est introuvable"))
                if topic.anchor != "content" {
                    #expect(html.contains("id=\"\(topic.anchor)\""))
                }
            }
            let bloom = HelpCenter.page("bloom")
            #expect(bloom.contains("Revised Bloom's Taxonomy"))
            #expect(bloom.components(separatedBy: "class=\"bloom-verb\"").count - 1 == 80)
            let helpSite = HelpCenter.page("help-site")
            #expect(helpSite.contains("Understand learning design"))
            let cf = HelpCenter.page("cadre-conversationnel")
            #expect(cf.contains("The Conversational Framework"))
            let ld = HelpCenter.page("learning-design")
            #expect(ld.contains("What is learning design?"))
        }
    }

    @Test func englishExportsRoundTripOnImport() throws {
        try L10n.$languageOverride.withValue("en") {
            var scenario = Scenario.blank()
            scenario.meta["name"] = .string("Ecosystems Workshop")
            scenario.meta["description"] = .string("Grade 7 science introduction.")
            scenario.meta["personas"] = .string("Guide students to observe food webs.")
            scenario.meta["sizeClass"] = .string("24 students")
            var moment = Moment.blank(title: "Field Observation")
            moment["objectives"] = "Identify producers and consumers."
            var activity = Activity.blank()
            activity["type"] = "investigate"
            activity.duration = 25
            activity["description"] = "Observe pond organisms"
            activity["instructions"] = "Record three organisms and explain their role."
            activity["teachingMode"] = "guided"
            activity["groupMode"] = "subgroups"
            activity["evaluationMode"] = "formative"
            activity.aiasSelection = "2"
            moment.activities = [activity]
            scenario.moments = [moment]
            let allMoments = Set(scenario.moments.map(\.id))

            // Markdown export & re-import
            let md = ScenarioExporter.markdown(scenario, students: false)
            #expect(md.contains("## Description"))
            #expect(md.contains("## Field Observation"))
            #expect(md.contains("### Activity 1 — 25 min"))
            #expect(md.contains("**Instructions for learners**"))
            let fromMD = try ScenarioImporter.decode(Data(md.utf8), filename: "workshop.md")
            #expect(fromMD.name == "Ecosystems Workshop")
            #expect(fromMD.moments.count == 1)
            #expect(fromMD.moments[0]["title"] == "Field Observation")
            #expect(fromMD.moments[0].activities.count == 1)
            #expect(fromMD.moments[0].activities[0].duration == 25)
            #expect(fromMD.moments[0].activities[0]["type"] == "investigate")
            #expect(fromMD.moments[0].activities[0]["instructions"] == "Record three organisms and explain their role.")

            // CSV export & re-import
            let csvData = try ScenarioExporter.data(scenario, format: .csv, students: false, moments: allMoments)
            let csv = String(decoding: csvData, as: UTF8.self)
            #expect(csv.contains("Session #"))
            #expect(csv.contains("Learning type"))
            let fromCSV = try ScenarioImporter.decode(csvData, filename: "workshop.csv")
            #expect(fromCSV.moments.count == 1)
            #expect(fromCSV.moments[0]["title"] == "Field Observation")
            #expect(fromCSV.moments[0].activities[0].duration == 25)

            // Excel export & re-import
            let xlsx = ScenarioExporter.excel(scenario, students: false)
            let fromXLSX = try ScenarioImporter.decode(xlsx, filename: "workshop.xlsx")
            #expect(fromXLSX.moments.count == 1)
            #expect(fromXLSX.moments[0].activities[0]["description"] == "Observe pond organisms")

            // HTML export & re-import (both untouched and modified visible HTML to verify text-level parsing!)
            let html = try ScenarioExporter.htmlDocument(scenario, students: false)
            #expect(html.contains("<html lang=\"en\">"))
            #expect(html.contains("Exported from Scénarisation on"))
            #expect(html.contains("Learning Scenario"))
            let fromHTML = try ScenarioImporter.decode(Data(html.utf8), filename: "workshop.html")
            #expect(fromHTML.name == "Ecosystems Workshop")
            #expect(fromHTML.moments.count == 1)
            #expect(fromHTML.moments[0].activities[0].duration == 25)
            let editedHTML = html.replacingOccurrences(of: "Observe pond organisms", with: "Observe forest organisms")
            let fromEditedHTML = try ScenarioImporter.decode(Data(editedHTML.utf8), filename: "edited.html")
            #expect(fromEditedHTML.moments.count == 1)
            #expect(fromEditedHTML.moments[0].activities[0]["description"] == "Observe forest organisms")

            // Word export & re-import
            let docx = try ScenarioExporter.data(scenario, format: .word, students: false, moments: allMoments)
            let fromDOCX = try ScenarioImporter.decode(docx, filename: "workshop.docx")
            #expect(fromDOCX.name == "Ecosystems Workshop")
            #expect(fromDOCX.moments.count == 1)
            #expect(fromDOCX.moments[0].activities[0].duration == 25)

            // Cross-language import: French Markdown imports cleanly when app is in English!
            let frenchMD = L10n.$languageOverride.withValue("fr") { ScenarioExporter.markdown(scenario, students: false) }
            let importedFrench = try ScenarioImporter.decode(Data(frenchMD.utf8), filename: "fr.md")
            #expect(importedFrench.moments[0].activities[0]["type"] == "investigate")
            #expect(importedFrench.moments[0].activities[0]["groupMode"] == "subgroups")
            #expect(importedFrench.moments[0].activities[0]["teachingMode"] == "guided")
            #expect(importedFrench.moments[0].activities[0]["evaluationMode"] == "formative")
        }
    }
}
