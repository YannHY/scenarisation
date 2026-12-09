import Foundation
import Testing
@testable import Scenarisation

@Suite("Aperçu des propositions de l’assistant")
struct ProposalDiffTests {
    private func french<T>(_ body: () throws -> T) rethrows -> T {
        try L10n.$languageOverride.withValue("fr") { try body() }
    }

    @Test func identicalProposalHasNothingToApply() {
        let scenario = Scenario.template()
        var proposal = scenario
        // L’affichage (détails masqués, disposition) n’est pas une modification du contenu.
        proposal.fields["intentionsCollapsed"] = .bool(true)
        proposal.meta["boardLayout"] = .string("grid")
        #expect(ProposalDiff(current: scenario, proposed: proposal).isEmpty)
    }

    @Test func activityTitleChangeIsListedAndHighlighted() {
        french {
            let scenario = Scenario.template()
            var proposal = scenario
            proposal.moments[1].activities[0]["title"] = "Exercices guidés"
            proposal.moments[1].activities[0]["instructions"] = "Nouvelle consigne"
            let diff = ProposalDiff(current: scenario, proposed: proposal)
            #expect(diff.lines.count == 1)
            #expect(diff.lines.first?.kind == .modified)
            #expect(diff.lines.first?.text.contains("titre, consignes") == true)
            let momentID = proposal.moments[1].id, activityID = proposal.moments[1].activities[0].id
            #expect(diff.proposed.kind(activityID) == .modified)
            #expect(diff.current.kind(activityID) == .modified)
            #expect(diff.proposed.showsMoment(momentID))
            #expect(!diff.proposed.showsMoment(proposal.moments[0].id))
        }
    }

    @Test func emptyFieldsFilledInByTheAssistantAreNotChanges() {
        var scenario = Scenario.template()
        scenario.moments[0].activities[0].fields.removeValue(forKey: "notes")
        var proposal = scenario
        proposal.moments[0].activities[0]["notes"] = ""
        #expect(ProposalDiff(current: scenario, proposed: proposal).isEmpty)
    }

    @Test func addedRemovedAndReorderedElementsAreReported() {
        french {
            let scenario = Scenario.template()
            var proposal = scenario
            var extra = Activity.blank(); extra["title"] = "Bilan"
            proposal.moments[2].activities.append(extra)
            proposal.moments.remove(at: 0)
            let diff = ProposalDiff(current: scenario, proposed: proposal)
            #expect(diff.proposed.kind(extra.id) == .added)
            #expect(diff.current.kind(scenario.moments[0].id) == .removed)
            #expect(diff.lines.contains { $0.kind == .added && $0.text.contains("« Bilan »") })
            #expect(diff.lines.contains { $0.kind == .removed && $0.text.hasPrefix("Moment supprimé") })

            var swapped = scenario
            swapped.moments.swapAt(0, 1)
            #expect(ProposalDiff(current: scenario, proposed: swapped).lines.map(\.text) == ["Ordre des moments modifié"])
        }
    }

    @Test func renumberedIdentifiersFallBackToPosition() {
        let scenario = Scenario.template()
        var proposal = scenario
        proposal.moments[0]["id"] = UUID().uuidString
        proposal.moments[0]["objectives"] = "Objectif reformulé"
        let diff = ProposalDiff(current: scenario, proposed: proposal)
        // Apparié par position : une seule modification, pas un moment supprimé puis ajouté.
        #expect(diff.lines.count == 1)
        #expect(diff.lines.first?.kind == .modified)
    }

    @Test func scenarioOutcomesAreReported() {
        french {
            let scenario = Scenario.template()
            var proposal = scenario
            proposal.meta["sliders"] = .array([.object(["id": .string("o1"), "category": .string("apply"),
                                                         "verb": .string("Expliquer"), "text": .string("un choix")])])
            #expect(ProposalDiff(current: scenario, proposed: proposal).lines.map(\.text) == ["Scénario · acquis d’apprentissage"])
        }
    }
}
