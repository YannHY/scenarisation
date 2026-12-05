import Foundation
import os

struct AssistantTurn: Codable, Equatable, Sendable {
    enum Role: String, Codable, Sendable { case user, assistant }
    let role: Role
    let content: String
    /// Documents joints par l’enseignant à ce message.
    var documents: [AssistantDocument]? = nil
}

struct AssistantReply: Sendable {
    let message: String
    let proposal: Scenario?
}

/// Ce que l’enseignant voit pendant l’attente : rien de particulier pendant la préparation, puis les
/// moments d’un plan, cochés à mesure que leur rédaction parallèle se termine.
struct AssistantProgress: Equatable, Sendable {
    var moments: [String] = []
    var finished: Set<Int> = []
}

@MainActor
enum AssistantConversation {
    typealias Generate = @MainActor @Sendable (String, String) async throws -> String
    typealias Progress = @MainActor (AssistantProgress) -> Void
    static let maximumToolCalls = 6
    /// Rédactions simultanées d’un plan : au-delà, les suivantes attendent qu’une se termine.
    static let maximumParallelDrafts = 6
    static let maximumPlannedMoments = 30

    static func reply(scenario: Scenario, history: [AssistantTurn], profile: String = "", configuration: AIConfiguration, key: String,
                      sessionConfiguration: URLSessionConfiguration = .ephemeral,
                      progress: Progress = { _ in }) async throws -> AssistantReply {
        // Un modèle local traite les demandes l’une après l’autre : un plan rédigé en plusieurs fois
        // le ralentirait. Il garde donc la proposition en une seule réponse.
        let parallel = !configuration.service.isLocal && !configuration.isOnThisMac
        return try await reply(scenario: scenario, history: history, profile: profile,
                               parallelDrafts: parallel ? maximumParallelDrafts : 0, progress: progress) { system, user in
            try await AIClient.generate(system: system, user: user, configuration: configuration, key: key,
                sessionConfiguration: sessionConfiguration)
        }
    }

    static func reply(scenario: Scenario, history: [AssistantTurn], profile: String = "",
                      parallelDrafts: Int = maximumParallelDrafts, progress: Progress = { _ in },
                      generate: @escaping Generate) async throws -> AssistantReply {
        let system = AssistantPrompt.dialogue(profile: profile, plans: parallelDrafts > 1)
        var working = scenario
        var exchanges: [JSONValue] = []
        var rejected = false, unreadable = false
        let clock = ContinuousClock(), start = clock.now
        var requests = 0
        // Durées et tailles seulement, jamais de contenu. Pour les lire :
        // log show --last 1h --predicate 'subsystem == "eu.scenarisation.mac" AND category == "assistant"'
        defer {
            log.notice("Réponse de l’assistant : \(requests) requête(s), \(seconds(start.duration(to: clock.now)), format: .fixed(precision: 1)) s au total")
        }
        for turn in 0...maximumToolCalls {
            try Task.checkCancellation()
            let user = try context(scenario: working, history: history, exchanges: exchanges)
            let sent = clock.now
            let raw = try await generate(system, user)
            requests += 1
            log.notice("Requête \(requests) : \(seconds(sent.duration(to: clock.now)), format: .fixed(precision: 1)) s, \(system.utf8.count + user.utf8.count) octets envoyés, \(raw.utf8.count) reçus")
            try Task.checkCancellation()
            let root: [String: JSONValue]
            do { root = try object(from: raw) }
            catch let error as ScenarioError where !unreadable && turn < maximumToolCalls {
                // Une réponse hors protocole (phrase, JSON tronqué) est redemandée une fois plutôt que
                // d’obliger l’enseignant à tout relancer.
                unreadable = true
                exchanges.append(.object(["assistant": .object(["texte_illisible": .string(String(raw.prefix(1_000)))]),
                    "result": .object(["error": .string(error.localizedDescription + " Renvoie un seul objet JSON conforme au protocole, sans texte autour.")])]))
                continue
            }
            // Older/smaller models may still return a bare scenario.
            if root["kind"] == nil, root["meta"] != nil, root["sessions"] != nil {
                let result = try AssistantTools.validated(AssistantTools.completed(root, reference: working), reference: scenario)
                return AssistantReply(message: summary(result), proposal: result)
            }
            switch root["kind"]?.string {
            case "message":
                let text = try message(root)
                // Smaller models tend to describe the repair of a rejected
                // proposal instead of sending it; ask once for the proposal.
                guard rejected, turn < maximumToolCalls else { return AssistantReply(message: text, proposal: nil) }
                rejected = false
                exchanges.append(exchange(root, result: .object(["error": .string(
                    "L’enseignant n’a reçu ni ce message ni la proposition rejetée. Fournis maintenant la proposition corrigée (kind=proposal avec scenario), ou ta question s’il manque vraiment une information.")])))
            case "proposal", "plan":
                let text = try message(root)
                var proposed = working, completedProposal = false
                do {
                    var value = root["scenario"]
                    if root["kind"]?.string == "plan" {
                        guard case .object(let plan)? = value else {
                            throw ScenarioError.invalid("Le plan doit contenir scenario, avec meta et sessions.")
                        }
                        let draft = try await drafted(plan: plan, working: working, reference: scenario, history: history,
                            profile: profile, limit: max(1, parallelDrafts), progress: progress, generate: generate)
                        requests += draft.requests
                        value = .object(draft.scenario)
                    }
                    if let value {
                        guard case .object(let fields) = value else { throw ScenarioError.invalid("Le scénario proposé doit être un objet JSON.") }
                        proposed = AssistantTools.completed(fields, reference: working)
                        completedProposal = true
                    }
                    let result = try AssistantTools.validated(proposed, reference: scenario)
                    return AssistantReply(message: text, proposal: result)
                } catch let error as ScenarioError {
                    progress(AssistantProgress())
                    // Return the actual validator result so the model can repair
                    // a proposal; nothing has touched the open document. The rejected
                    // proposal becomes the working copy: the model then corrects only
                    // the faulty element by its id instead of rewriting the whole scenario.
                    var request = root
                    var next = "La proposition refusée est maintenant scenario, avec ses identifiants. Corrige seulement l’erreur : renvoie par leur id les éléments concernés, sans réécrire le reste."
                    if completedProposal {
                        working = proposed
                        request["scenario"] = .string("(devenu scenario)")
                    } else if root["kind"]?.string == "plan" {
                        // Plan incomplet ou moment impossible à rédiger : le scénario ouvert n’a pas changé.
                        next = "Corrige le plan, ou fournis la proposition complète (kind=proposal) en rédigeant toi-même ses moments."
                    }
                    exchanges.append(exchange(request, result: .object(["error": .string(error.localizedDescription), "next": .string(next)])))
                    rejected = true
                }
            case "tool":
                guard turn < maximumToolCalls else { break }
                let calls = try toolCalls(root)
                guard calls.count <= maximumCallsPerTurn else {
                    exchanges.append(exchange(root, result: .object(["error": .string("Regroupe au plus \(maximumCallsPerTurn) appels par tour.")])))
                    continue
                }
                var results: [JSONValue] = []
                for (name, arguments) in calls {
                    do { results.append(try AssistantTools.run(name, arguments: arguments, scenario: &working, reference: scenario)) }
                    catch let error as ScenarioError { results.append(.object(["error": .string(error.localizedDescription)])) }
                }
                exchanges.append(exchange(root, result: root["calls"] == nil ? results[0] : .array(results)))
            default: throw invalidReply()
            }
        }
        throw ScenarioError.invalid("L’assistant n’a pas terminé sa proposition dans le nombre d’étapes prévu. Précisez votre demande ou demandez une modification plus courte.")
    }

    static let maximumCallsPerTurn = 12
    private static let log = Logger(subsystem: "eu.scenarisation.mac", category: "assistant")

    /// Un tour peut regrouper plusieurs appels : chaque aller-retour avec le modèle coûte plusieurs secondes.
    private static func toolCalls(_ root: [String: JSONValue]) throws -> [(String, [String: JSONValue])] {
        var entries = [root]
        if let calls = root["calls"] {
            guard case .array(let values) = calls, !values.isEmpty else { throw invalidReply() }
            entries = values.map(\.object)
        }
        // Sans paramètres, certains modèles omettent arguments : l’outil reçoit alors un objet vide.
        return try entries.map { call in
            guard case .string(let name)? = call["name"] else { throw invalidReply() }
            return (name, call["arguments"]?.object ?? [:])
        }
    }

    private static func seconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }

    /// Un plan donne le déroulé de chaque moment ; leurs activités sont rédigées en même temps, chacune
    /// par une demande distincte. Le modèle écrit à débit constant : quatre moments rédigés ensemble
    /// prennent à peu près le temps d’un seul. Renvoie la proposition allégée complète.
    private static func drafted(plan: [String: JSONValue], working: Scenario, reference: Scenario, history: [AssistantTurn],
                                profile: String, limit: Int, progress: Progress,
                                generate: @escaping Generate) async throws -> (scenario: [String: JSONValue], requests: Int) {
        guard case .array(let sessions)? = plan["sessions"], !sessions.isEmpty else {
            throw ScenarioError.invalid("Le plan doit contenir sessions, la liste de ses moments.")
        }
        let existing = Dictionary(working.moments.map { ($0.id, $0) }) { first, _ in first }
        var targets: [Int] = [], overview: [JSONValue] = []
        for value in sessions {
            guard case .object(let entry) = value else { throw ScenarioError.invalid("Chaque moment du plan doit être un objet.") }
            let current = existing[entry["id"]?.string ?? ""]
            let title = entry["title"]?.string ?? current?["title"] ?? ""
            let outline = (entry["outline"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !outline.isEmpty else {
                // Moment conservé par son id, ou déjà rédigé dans le plan : il sert seulement de contexte.
                let minutes = entry["activities"] == nil ? current?.duration ?? 0 : Moment(fields: entry).duration
                overview.append(.object(["title": .string(title), "minutes": .number(minutes), "written": .bool(true)]))
                continue
            }
            guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, case .number(let minutes)? = entry["duration"],
                  minutes.isFinite, minutes > 0, minutes <= 100_000 else {
                throw ScenarioError.invalid("Chaque moment à rédiger indique title, duration (minutes, nombre positif) et outline.")
            }
            targets.append(overview.count)
            var summary: [String: JSONValue] = ["title": .string(title), "duration": .number(minutes), "outline": .string(outline)]
            if let tools = entry["tools"] { summary["tools"] = tools }
            overview.append(.object(summary))
        }
        guard !targets.isEmpty else { return (plan, 0) }
        guard targets.count <= maximumPlannedMoments else {
            throw ScenarioError.invalid("Le plan compte plus de \(maximumPlannedMoments) moments à rédiger : regroupe-les.")
        }
        let shared: [String: JSONValue] = [
            "conversation": conversation(history),
            "plan": .object(["meta": .object(working.meta.merging(plan["meta"]?.object ?? [:]) { _, new in new }),
                             "sessions": .array(overview)])]
        let system = AssistantPrompt.drafting(profile: profile)
        let write: @MainActor @Sendable (Int) async throws -> (Int, [String: JSONValue], Int) = { index in
            let entry = sessions[index].object
            return try await draftMoment(index, entry: entry, title: overview[index].object["title"]?.string ?? "",
                current: existing[entry["id"]?.string ?? ""], shared: shared, system: system,
                working: working, reference: reference, generate: generate)
        }
        var state = AssistantProgress(moments: targets.map { overview[$0].object["title"]?.string ?? "" })
        progress(state)
        let clock = ContinuousClock(), start = clock.now
        var moments = sessions, requests = 0
        try await withThrowingTaskGroup(of: (Int, [String: JSONValue], Int).self) { group in
            var queue = targets.makeIterator()
            for _ in 0..<limit {
                guard let index = queue.next() else { break }
                group.addTask { try await write(index) }
            }
            while let (index, moment, attempts) = try await group.next() {
                moments[index] = .object(moment)
                requests += attempts
                if let position = targets.firstIndex(of: index) { state.finished.insert(position) }
                progress(state)
                if let next = queue.next() { group.addTask { try await write(next) } }
            }
        }
        log.notice("Plan : \(targets.count) moment(s) rédigé(s) en parallèle en \(seconds(start.duration(to: clock.now)), format: .fixed(precision: 1)) s, \(requests) requête(s)")
        var result = plan
        result["sessions"] = .array(moments)
        return (result, requests)
    }

    /// Rédige un moment du plan ; une réponse illisible, incomplète ou d’une autre durée est redemandée
    /// une fois avec la raison du refus.
    private static func draftMoment(_ index: Int, entry: [String: JSONValue], title: String, current: Moment?,
                                    shared: [String: JSONValue], system: String, working: Scenario, reference: Scenario,
                                    generate: Generate) async throws -> (Int, [String: JSONValue], Int) {
        let minutes = entry["duration"]?.number ?? 0
        var context = shared
        context["moment_index"] = .number(Double(index))
        if let current { context["current_moment"] = .object(current.fields) }
        for attempt in 1...2 {
            let user = String(decoding: try JSONEncoder().encode(JSONValue.object(context)), as: UTF8.self)
            let clock = ContinuousClock(), sent = clock.now
            let raw = try await generate(system, user)
            log.notice("Moment \(index + 1), essai \(attempt) : \(seconds(sent.duration(to: clock.now)), format: .fixed(precision: 1)) s, \(system.utf8.count + user.utf8.count) octets envoyés, \(raw.utf8.count) reçus")
            try Task.checkCancellation()
            do {
                let reply = try object(from: raw)
                guard case .array(let activities)? = reply["activities"], !activities.isEmpty else {
                    throw ScenarioError.invalid("Renvoie activities, la liste complète des activités de ce moment.")
                }
                var moment = entry
                for key in ["outline", "duration", "tools"] { moment[key] = nil }
                for key in ["objectives", "intentions"] { if case .string? = reply[key] { moment[key] = reply[key] } }
                moment["activities"] = .array(activities)
                // Vérifié sur une copie, comme une proposition : les identifiants définitifs sont attribués
                // une fois le plan assemblé.
                var candidate = AssistantTools.completed(["sessions": .array([.object(moment)])], reference: working)
                candidate.meta["name"] = .string(title)
                let checked = try AssistantTools.validated(candidate, reference: reference).moments[0]
                for activity in checked.activities { try AssistantTools.requireComplete(activity) }
                // Une durée inexacte est signalée une fois ; la seconde rédaction est acceptée telle quelle,
                // l’enseignant voit la durée dans la proposition.
                if attempt == 1, abs(checked.duration - minutes) >= 0.5 {
                    throw ScenarioError.invalid("Les activités durent \(checked.duration.formatted()) min au lieu des \(minutes.formatted()) min prévues pour ce moment.")
                }
                return (index, moment, attempt)
            } catch let error as ScenarioError {
                guard attempt == 1 else {
                    throw ScenarioError.invalid("La rédaction du moment « \(title) » a échoué : \(error.localizedDescription)")
                }
                context["previous_attempt"] = .object(["reply": .string(String(raw.prefix(2_000))),
                    "error": .string(error.localizedDescription)])
            }
        }
        throw ScenarioError.invalid("La rédaction du moment « \(title) » a échoué.")
    }

    private static func conversation(_ history: [AssistantTurn]) -> JSONValue {
        .array(history.map { turn in
            var entry: [String: JSONValue] = ["role": .string(turn.role.rawValue), "content": .string(turn.content)]
            if let documents = turn.documents, !documents.isEmpty {
                entry["documents"] = .array(documents.map { document in
                    var value: [String: JSONValue] = ["name": .string(document.name), "text": .string(document.text)]
                    if document.truncated { value["truncated"] = .bool(true) }
                    return .object(value)
                })
            }
            return .object(entry)
        })
    }

    private static func context(scenario: Scenario, history: [AssistantTurn], exchanges: [JSONValue]) throws -> String {
        let value = JSONValue.object([
            "conversation": conversation(history),
            "scenario": .object(scenario.fields), "analysis": AssistantTools.analysis(scenario),
            "tool_exchanges": .array(exchanges)
        ])
        let data = try JSONEncoder().encode(value)
        guard data.count <= 20_000_000 else {
            throw ScenarioError.invalid("L’échange est trop volumineux. Commencez une nouvelle conversation ou réduisez le scénario.")
        }
        return String(decoding: data, as: UTF8.self)
    }

    private static func exchange(_ request: [String: JSONValue], result: JSONValue) -> JSONValue {
        .object(["assistant": .object(request), "result": result])
    }

    private static func object(from raw: String) throws -> [String: JSONValue] {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            var lines = text.components(separatedBy: "\n")
            guard lines.count >= 3, lines.last?.trimmingCharacters(in: .whitespaces) == "```" else { throw invalidReply() }
            lines.removeFirst(); lines.removeLast(); text = lines.joined(separator: "\n")
        }
        guard text.utf8.count <= 20_000_000 else { throw invalidReply() }
        if case .object(let root)? = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)) { return root }
        // Without a JSON mode, a local model may wrap its object in a sentence.
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end,
              case .object(let root)? = try? JSONDecoder().decode(JSONValue.self, from: Data(text[start...end].utf8)) else {
            throw invalidReply()
        }
        return root
    }

    private static func message(_ root: [String: JSONValue]) throws -> String {
        guard case .string(let value) = root["message"],
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw invalidReply() }
        return value
    }

    private static func invalidReply() -> ScenarioError {
        .invalid("Le modèle n’a pas renvoyé un échange valide. Réessayez ou choisissez un autre modèle.")
    }

    private static func summary(_ scenario: Scenario) -> String {
        "Proposition prête : \(scenario.name), \(scenario.moments.count) moments, \(scenario.duration.formatted()) min."
    }
}
