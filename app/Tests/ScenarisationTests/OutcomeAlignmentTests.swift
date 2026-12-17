import Foundation
import Testing
@testable import Scenarisation

@Suite("Alignement pédagogique et vérification du scénario")
struct OutcomeAlignmentTests {
    private func activity(_ type: String = "practice", duration: Double = 10, evaluation: String = "none",
                          group: String = "subgroups", aias: String = "not_applicable", title: String = "",
                          outcomes: [String] = []) -> Activity {
        var activity = Activity.blank()
        activity["type"] = type
        activity["title"] = title
        activity.duration = duration
        activity["evaluationMode"] = evaluation
        activity["groupMode"] = group
        activity.aiasSelection = aias
        activity.outcomeIDs = outcomes
        return activity
    }

    private func scenario(_ moments: [[Activity]], outcomes: [String] = []) -> Scenario {
        var scenario = Scenario.blank()
        scenario.meta["sliders"] = .array(outcomes.map {
            .object(["id": .string($0), "verb": .string("Expliquer"), "text": .string($0)])
        })
        scenario.moments = moments.enumerated().map { index, activities in
            var moment = Moment.blank(title: "Moment \(index + 1)")
            moment.activities = activities
            return moment
        }
        return scenario
    }

    private func ids(_ scenario: Scenario) -> [String] { ScenarioVerification.findings(scenario).map(\.id) }

    /// Quatre types, des sous-groupes, un acquis travaillé puis évalué.
    private func balanced() -> Scenario {
        scenario([[activity("read", outcomes: ["o1"]), activity("discuss", outcomes: ["o1"]),
                   activity("practice", evaluation: "formative", outcomes: ["o1"]), activity("produce", outcomes: ["o1"])]],
                 outcomes: ["o1"])
    }

    @Test func outcomeLinksAppearWithTheFirstLinkAndThenStay() {
        var item = Activity.blank()
        item.outcomeIDs = []
        #expect(item.fields["outcomeIds"] == nil)
        item.outcomeIDs = ["a", "b"]
        #expect(item.fields["outcomeIds"] == .array([.string("a"), .string("b")]))
        // Vidée, la liste reste dans le document : une fusion compare alors deux listes.
        item.outcomeIDs = []
        #expect(item.fields["outcomeIds"] == .array([]))
        item.fields["outcomeIds"] = .array([.string("a"), .number(12), .string("a"), .string(""), .null])
        #expect(item.outcomeIDs == ["a", "12"])
    }

    @Test func outcomesAreLabelledAndNeedAnIdentifier() {
        var document = Scenario.blank()
        document.meta["sliders"] = .array([
            .object(["id": .string("o1"), "verb": .string("Expliquer"), "text": .string("le cycle")]),
            .object(["id": .number(7), "categoryLabel": .string("Appliquer"), "text": .string("un protocole")]),
            .object(["verb": .string("Sans identifiant"), "text": .string("ignoré")]),
            .object(["id": .string("o3")])
        ])
        #expect(document.outcomes.map(\.id) == ["o1", "7", "o3"])
        #expect(document.outcomes.map(\.label) == ["Expliquer · le cycle", "Appliquer · un protocole", "Acquis sans intitulé"])
    }

    @Test func alignmentSeparatesTheFourStatuses() {
        let document = scenario([[
            activity(title: "Cours", outcomes: ["worked", "aligned"]),
            activity(evaluation: "summative", outcomes: ["assessedOnly", "aligned"]),
            activity(evaluation: "diagnostic", outcomes: ["diagnosed", "ghost"]),
            activity()
        ]], outcomes: ["untargeted", "worked", "assessedOnly", "aligned", "diagnosed"])
        let alignment = OutcomeAlignment(document)
        #expect(alignment.rows.map(\.status) == [.untargeted, .notAssessed, .notDeveloped, .aligned, .notAssessed])
        #expect(alignment.unlinked.count == 1)
        #expect(alignment.rows[1].developing.map(\.label) == ["1.1 Cours"])
        #expect(alignment.rows[3].assessing.map(\.label) == ["1.2 Pratiquer"])
        let found = ids(document)
        #expect(found.contains("VE-02") && found.contains("VE-03") && found.contains("VE-04"))
    }

    @Test func formativeActivityDevelopsAndAssesses() {
        let document = scenario([[activity(evaluation: "formative", outcomes: ["o1"])]], outcomes: ["o1"])
        #expect(OutcomeAlignment(document).rows.first?.status == .aligned)
    }

    @Test func deletingAnOutcomeRemovesItsLinks() {
        var document = scenario([[activity(outcomes: ["o1", "o2"]), activity(outcomes: ["o1"]), activity()]], outcomes: ["o1", "o2"])
        document.removeOutcomeLinks("o1")
        let activities = document.moments[0].activities
        #expect(activities.map(\.outcomeIDs) == [["o2"], [], []])
        #expect(activities[1].fields["outcomeIds"] == .array([]))
        #expect(activities[2].fields["outcomeIds"] == nil)
    }

    @Test func simultaneousEditsOfLinksAndSettingsMergeWithoutLoss() {
        var base = scenario([[activity(outcomes: ["o1"]), activity()]], outcomes: ["o1", "o2", "o3"])
        base.verificationSettings.dominantTypeShare = 80
        var local = base
        local.moments[0].activities[0].outcomeIDs = []
        local.verificationSettings.dominantTypeShare = 60
        var remote = base
        remote.moments[0].activities[0].outcomeIDs = ["o1", "o2"]
        remote.moments[0].activities[1].outcomeIDs = ["o3"]
        remote.verificationSettings.receptionRunMinutes = 45
        remote.verificationSettings.ignored = ["VE-07"]
        let merged = ScenarioMerge.merge(base: base, local: local, remote: remote)
        #expect(merged.conflicts.isEmpty)
        #expect(merged.scenario.moments[0].activities.map(\.outcomeIDs) == [["o2"], ["o3"]])
        let settings = merged.scenario.verificationSettings
        #expect(settings.dominantTypeShare == 60 && settings.receptionRunMinutes == 45 && settings.ignored == ["VE-07"])
    }

    @Test func outcomesNotLinkedYetRaiseOnePieceOfAdvice() {
        var document = scenario([[activity(), activity(evaluation: "formative")]], outcomes: ["o1", "o2"])
        let findings = ScenarioVerification.findings(document)
        #expect(findings.map(\.id) == ["VE-06"] && findings[0].warning == false)
        #expect(findings[0].message.hasPrefix("Aucune activité ne vise encore d’acquis"))
        document.moments[0].activities[0].outcomeIDs = ["o1"]
        #expect(ids(document) == ["VE-02", "VE-03", "VE-05"])
    }

    @Test func roundedShareAndReferenceOrderDecideTheDominantType() {
        var document = scenario([[activity("read", duration: 61, outcomes: ["o1"]),
                                  activity("discuss", duration: 20, evaluation: "formative", outcomes: ["o1"]),
                                  activity("produce", duration: 20, outcomes: ["o1"])]], outcomes: ["o1"])
        #expect(!ids(document).contains("VE-08"))
        document.moments[0].activities[0].duration = 63
        #expect(ScenarioVerification.findings(document).first { $0.id == "VE-08" }?.message.contains("61\u{00a0}%") == true)

        var tie = scenario([[activity("produce", duration: 30, outcomes: ["o1"]),
                             activity("read", duration: 30, evaluation: "formative", outcomes: ["o1"]),
                             activity("discuss", duration: 10, outcomes: ["o1"])]], outcomes: ["o1"])
        tie.verificationSettings.dominantTypeShare = 40
        #expect(ScenarioVerification.findings(tie).first { $0.id == "VE-08" }?.message.contains("Lire / Regarder / Écouter") == true)
    }

    @Test func legacyAIASLevelCountsAsDecided() {
        var document = balanced()
        document.moments[0].activities[3]["evaluationMode"] = "summative"
        document.moments[0].activities[3].fields["aias"] = .number(3)
        #expect(!ids(document).contains("VE-13"))
        document.moments[0].activities[3].fields["aias"] = .object(["status": .string("undecided"), "level": .number(2)])
        #expect(!ids(document).contains("VE-13"))
        document.moments[0].activities[3].fields["aias"] = .object(["status": .string("undecided"), "level": .null])
        #expect(ids(document).contains("VE-13"))
    }

    @Test func balancedAndEmptyScenariosRaiseNoFinding() {
        #expect(ids(balanced()).isEmpty)
        #expect(ids(Scenario.blank()).isEmpty)
        #expect(ids(scenario([[]], outcomes: ["o1"])).isEmpty)
    }

    @Test func balanceRulesWaitForThreeActivities() {
        #expect(ids(scenario([[activity(group: "whole"), activity(group: "whole")]])) == ["VE-06"])
        let three = ids(scenario([[activity("read", group: "whole"), activity("discuss", group: "whole"),
                                   activity("practice", group: "whole")]]))
        #expect(three == ["VE-06", "VE-07", "VE-10", "VE-12"])
    }

    @Test func emptyMomentComesFirstAndCannotBeIgnored() {
        var document = balanced()
        document.moments.append(Moment.blank(title: "Vide"))
        document.verificationSettings.ignored = ["VE-01"]
        let first = ScenarioVerification.findings(document).first
        #expect(first?.id == "VE-01" && first?.warning == true && first?.ignored == false)
        #expect(first?.details == ["2. Vide"])
    }

    @Test func dominantTypeFollowsTheThreshold() {
        var document = balanced()
        document.moments[0].activities[1].duration = 60
        let finding = ScenarioVerification.findings(document).first { $0.id == "VE-08" }
        #expect(finding?.message == "Le type « Discuter » occupe 67\u{00a0}% du temps conçu (seuil\u{00a0}: 60\u{00a0}%).")
        document.verificationSettings.dominantTypeShare = 80
        #expect(!ids(document).contains("VE-08"))
    }

    @Test func singleTypeIsReportedAsLackOfVariety() {
        let found = ids(scenario([[activity("produce"), activity("produce"), activity("produce"),
                                   activity("produce", evaluation: "formative")]]))
        #expect(found.contains("VE-09") && !found.contains("VE-08"))
    }

    @Test func receptionRunsAreAddedUpWithinAMoment() {
        var document = balanced()
        var long = Moment.blank(title: "Exposé")
        long.activities = [activity("read", duration: 20, outcomes: ["o1"]), activity("read", duration: 15, outcomes: ["o1"]),
                           activity("produce", duration: 30, outcomes: ["o1"]), activity("read", duration: 25, outcomes: ["o1"])]
        var next = Moment.blank(title: "Suite")
        next.activities = [activity("read", duration: 25, outcomes: ["o1"])]
        document.moments += [long, next]
        // Deux longues suites dans un même moment comptent pour un moment, avec la plus longue.
        var double = Moment.blank(title: "Double exposé")
        double.activities = [activity("read", duration: 40, outcomes: ["o1"]), activity("discuss", duration: 5, outcomes: ["o1"]),
                             activity("read", duration: 45, outcomes: ["o1"])]
        document.moments.append(double)
        let finding = ScenarioVerification.findings(document).first { $0.id == "VE-11" }
        #expect(finding?.details == ["2. Exposé (35 min)", "4. Double exposé (45 min)"])
        #expect(finding?.message.hasSuffix("dans 2 moments.") == true)
    }

    @Test func highStakesAssessmentMustStateTheRoleOfAI() {
        var document = balanced()
        document.moments[0].activities[3]["evaluationMode"] = "summative"
        document.moments[0].activities[3].aiasSelection = "undecided"
        #expect(ids(document).contains("VE-13"))
        document.moments[0].activities[3].aiasSelection = "2"
        #expect(!ids(document).contains("VE-13"))
    }

    @Test func settingsAreClampedAndStoredOnlyWhenChanged() {
        var document = balanced()
        #expect(document.meta["verification"] == nil)
        document.verificationSettings = VerificationSettings()
        #expect(document.meta["verification"] == nil)
        document.verificationSettings.ignored = ["VE-07", "VE-02", "VE-99", "VE-07"]
        #expect(document.verificationSettings.ignored == ["VE-07"])
        #expect(document.meta["verification"] == .object(["ignored": .array([.string("VE-07")])]))
        document.verificationSettings.dominantTypeShare = 80
        document.verificationSettings.ignored = []
        document.verificationSettings.dominantTypeShare = 60
        // Revenus aux valeurs par défaut, les réglages se vident sans que la clé disparaisse.
        #expect(document.meta["verification"] == .object(["thresholds": .object([:]), "ignored": .array([])]))
        #expect(document.verificationSettings == VerificationSettings())
        document.meta["verification"] = .object(["thresholds": .object([
            "dominantTypeShare": .number(500), "receptionRunMinutes": .string("x"), "minLearningTypes": .number(1)])])
        let settings = document.verificationSettings
        #expect(settings.dominantTypeShare == 95 && settings.receptionRunMinutes == 30 && settings.minLearningTypes == 2)
    }

    /// Le scénario de démonstration du site donne les mêmes constats dans l’app.
    @Test func findingsMatchTheWebEditorOnASharedDocument() throws {
        func item(_ title: String, _ type: String, _ duration: Int, _ evaluation: String = "none", _ outcomes: [String] = []) -> String {
            let links = outcomes.isEmpty ? "" : #","outcomeIds":["# + outcomes.map { "\"\($0)\"" }.joined(separator: ",") + "]"
            return #"{"id":"\#(title)","title":"\#(title)","type":"\#(type)","duration":\#(duration),"groupMode":"whole","# +
                #""evaluationMode":"\#(evaluation)","aias":{"version":"2.1","status":"undecided","level":null}\#(links)}"#
        }
        let json = #"{"meta":{"name":"Démo","sliders":[{"id":"o1","verb":"Expliquer","text":"a"},{"id":"o2","verb":"Réaliser","text":"b"},"# +
            #"{"id":"o3","verb":"Interpréter","text":"c"},{"id":"o4","verb":"Rédiger","text":"d"}]},"sessions":["# +
            #"{"id":"s1","title":"Découvrir","activities":[\#(item("Vidéo", "read", 20, "none", ["o1"])),\#(item("Exposé", "read", 25, "none", ["o1"])),\#(item("Quiz", "practice", 10, "formative"))]},"# +
            #"{"id":"s2","title":"Expérimenter","activities":[\#(item("Lecture", "read", 10, "none", ["o2"])),\#(item("Démonstration", "read", 15, "none", ["o2"])),\#(item("Contrôle", "read", 20, "summative", ["o3"]))]},"# +
            #"{"id":"s3","title":"Conclure","activities":[]}]}"#
        let document = try Scenario.decode(Data(json.utf8))
        #expect(ids(document) == ["VE-01", "VE-02", "VE-03", "VE-04", "VE-05", "VE-08", "VE-09", "VE-10", "VE-11", "VE-12", "VE-13"])
        #expect(try Scenario.decode(document.encoded()).moments[0].activities[0].outcomeIDs == ["o1"])
    }

    @Test func messagesAreTranslated() {
        L10n.$languageOverride.withValue("en") {
            let found = ScenarioVerification.findings(scenario([[activity(group: "whole"), activity(group: "whole"),
                                                                 activity(group: "whole")]]))
            #expect(found.first { $0.id == "VE-06" }?.message == "No learning outcome is defined: add some in the settings to check the alignment.")
            #expect(found.first { $0.id == "VE-12" }?.message == "Every activity is run with the whole class: no individual or small-group work.")
            #expect(OutcomeStatus.notDeveloped.label == "Assessed without being developed")
        }
    }
}

@Suite("Acquis visés dans les exports et le tableur")
struct OutcomeExportTests {
    private func linked() -> Scenario {
        var scenario = Scenario.template()
        scenario.meta["sliders"] = .array([
            .object(["id": .string("o1"), "verb": .string("Expliquer"), "text": .string("un choix")]),
            .object(["id": .string("o2"), "verb": .string("Produire"), "text": .string("un bilan")])
        ])
        scenario.moments[0].activities[0].outcomeIDs = ["o2", "o1"]
        scenario.moments[2].activities[0].outcomeIDs = ["o2"]
        return scenario
    }

    @Test func richExportsNameTheTargetedOutcomesForTeachersOnly() throws {
        let scenario = linked()
        let teacher = try ScenarioExporter.htmlDocument(scenario, students: false)
        #expect(teacher.contains("Acquis visés"))
        #expect(teacher.contains("Expliquer · un choix\u{00a0}; Produire · un bilan"))
        #expect(!(try ScenarioExporter.htmlDocument(scenario, students: true)).contains("Acquis visés"))
    }

    @Test func tableCarriesOutcomeLinksAsRanks() throws {
        let rows = ScenarioExporter.rows(linked(), students: false)
        #expect(rows[0].last == "Acquis visés (rangs)")
        #expect(rows.dropFirst().map { $0.last ?? "" } == ["1;2", "", "2"])
        #expect(rows.allSatisfy { $0.count == rows[0].count })

        let imported = try ScenarioTableReader.scenario(rows)
        let outcomes = imported.outcomes.map(\.id)
        #expect(outcomes.count == 2)
        #expect(imported.moments[0].activities[0].outcomeIDs == outcomes)
        #expect(imported.moments[1].activities[0].outcomeIDs.isEmpty)
        #expect(imported.moments[2].activities[0].outcomeIDs == [outcomes[1]])
    }

    /// Acquis vide, saut de ligne, barre verticale et point-virgule : les rangs ne se décalent pas.
    @Test func tableRanksSurviveSeparatorsInsideOutcomeText() throws {
        var scenario = linked()
        scenario.meta["sliders"] = .array([
            .object(["id": .string("blank"), "text": .string("")]),
            .object(["id": .string("multi"), "text": .string("ligne 1\nligne 2")]),
            .object(["id": .string("pipe"), "text": .string("observer | noter")]),
            .object(["id": .string("semi"), "text": .string("lire ; résumer")]),
            .object(["id": .string("last"), "text": .string("expliquer")])
        ])
        scenario.moments[0].activities[0].outcomeIDs = ["last", "multi", "blank"]
        scenario.moments[1].activities[0].outcomeIDs = ["semi"]
        scenario.moments[2].activities[0].outcomeIDs = ["pipe"]
        let rows = ScenarioExporter.rows(scenario, students: false)
        #expect(rows.dropFirst().map { $0.last ?? "" } == ["1;4", "3", "2"])
        let imported = try ScenarioTableReader.scenario(rows)
        let labels = Dictionary(uniqueKeysWithValues: imported.outcomes.map { ($0.id, $0.label) })
        #expect(imported.outcomes.map(\.label) == ["ligne 1 ligne 2", "observer / noter", "lire ; résumer", "expliquer"])
        #expect(imported.moments.map { $0.activities[0].outcomeIDs.compactMap { labels[$0] } }
                == [["ligne 1 ligne 2", "expliquer"], ["lire ; résumer"], ["observer / noter"]])
    }

    /// La ligne « Acquis visés » du Markdown exporté par le site rétablit les liens sans toucher aux consignes.
    @Test func siteMarkdownRestoresOutcomeLinks() throws {
        let markdown = """
        # Photosynthèse

        ## Paramètres
        ### Acquis d'apprentissage
        - Expliquer : le rôle de la lumière
        - Comparer : deux milieux

        ## Séances

        ## 1. Découvrir
        ### 1.1 Pratiquer
        - Titre: Expérience
        - Acquis visés: Comparer · deux milieux\u{00a0}; Expliquer · le rôle de la lumière
        - Durée: 20 min
        - Description: Observer une plante.
        - Consignes pour les élèves: Notez vos observations.
        ### 1.2 Lire / Regarder / Écouter
        - Durée: 10 min
        - Description: -
        - Consignes pour les élèves: Lisez le document.
        - Acquis visés: Expliquer · le rôle de la lumière
        """
        let imported = try ScenarioTextReader.markdown(markdown)
        let outcomes = imported.outcomes
        #expect(outcomes.map(\.label) == ["Expliquer · le rôle de la lumière", "Comparer · deux milieux"])
        let activities = imported.moments[0].activities
        #expect(activities[0].outcomeIDs == outcomes.map(\.id))
        #expect(activities[0]["description"] == "Observer une plante.")
        #expect(activities[0]["instructions"] == "Notez vos observations.")
        #expect(activities[1].outcomeIDs == [outcomes[0].id])
        #expect(activities[1]["instructions"] == "Lisez le document.")
        #expect(activities.allSatisfy { $0.fields["_outcomeLabels"] == nil })
    }
}
