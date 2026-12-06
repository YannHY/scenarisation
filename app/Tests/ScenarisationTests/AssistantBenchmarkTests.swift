import Foundation
import Testing
@testable import Scenarisation

/// Mesure réelle, sur demande seulement : elle consomme le quota du compte connecté.
/// SCENARISATION_AI_BENCHMARK=sonnet (Claude Code) ou antigravity:<modèle>, grok:<modèle> (outil officiel, ACP)
/// [SCENARISATION_AI_BENCHMARK_RUNS=3] [SCENARISATION_AI_BENCHMARK_EFFORT=low,medium,high] [SCENARISATION_AI_BENCHMARK_REQUEST=seance|sequence|question] swift test --filter AssistantBenchmarkTests
/// SCENARISATION_AI_BENCHMARK_DIR=<dossier existant> y enregistre chaque réponse brute du modèle.
/// SCENARISATION_AI_BENCHMARK_PLANS=0 demande la proposition en une seule réponse, sans plan rédigé en parallèle.
@Suite("Mesure réelle de l’assistant", .serialized,
       .enabled(if: ProcessInfo.processInfo.environment["SCENARISATION_AI_BENCHMARK"] != nil))
@MainActor
struct AssistantBenchmarkTests {
    /// Des demandes complètes : le modèle peut proposer directement, sans question préalable.
    static let requests = [
        "seance": """
        Crée directement, sans me poser de question, une séance de 55 minutes de français en classe de sixième (France), \
        24 élèves, en présentiel : découvrir les caractéristiques du conte merveilleux. Pas de référentiel de compétences. \
        Matériel : vidéoprojecteur et un recueil de contes.
        """,
        "sequence": """
        Crée directement, sans me poser de question, une séquence de quatre séances de 55 minutes de français en classe de \
        sixième (France), 24 élèves, en présentiel : lire, comprendre et écrire un conte merveilleux. Prévois une évaluation \
        diagnostique au début, des évaluations formatives et une évaluation sommative finale (écriture d’un conte). \
        Pas de référentiel de compétences. Matériel : vidéoprojecteur et un recueil de contes.
        """,
        // Demande incomplète : mesure un échange de cadrage, où le modèle pose ses questions.
        "question": "Je voudrais travailler le conte avec mes élèves."]

    /// « sonnet » passe par Claude Code ; « antigravity:modèle » ou « grok:modèle » par l’outil officiel.
    static var target: (provider: AIProvider, model: String)? {
        guard let value = ProcessInfo.processInfo.environment["SCENARISATION_AI_BENCHMARK"] else { return nil }
        let parts = value.split(separator: ":", maxSplits: 1).map(String.init)
        if parts.count == 2, let provider = AIProvider(rawValue: parts[0]), provider.usesACP { return (provider, parts[1]) }
        return (.claude, value)
    }

    @Test func sessionOpeningWithoutGeneration() async throws {
        let target = try #require(Self.target)
        guard target.provider.usesACP else { return }
        let clock = ContinuousClock()
        for _ in 1...3 {
            let start = clock.now
            _ = try await SubscriptionCLIClient.models(provider: target.provider)
            print("[mesure] ouverture d’une session \(target.provider.cliName), sans génération : \(Self.seconds(start.duration(to: clock.now)))")
        }
    }

    /// SCENARISATION_AI_BENCHMARK_EFFORT=low,medium,high compare les niveaux d’effort (réduit seulement par défaut).
    static let efforts = Set((ProcessInfo.processInfo.environment["SCENARISATION_AI_BENCHMARK_EFFORT"] ?? "low")
        .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })

    @Test(arguments: AIEffort.allCases)
    func creation(effort: AIEffort) async throws {
        let target = try #require(Self.target)
        guard Self.efforts.contains(effort.rawValue) else { return }
        let runs = Int(ProcessInfo.processInfo.environment["SCENARISATION_AI_BENCHMARK_RUNS"] ?? "") ?? 1
        for run in 1...max(1, runs) {
            do { try await measure(target, effort: effort, run: run) } catch { Issue.record(error) }
        }
    }

    private func measure(_ target: (provider: AIProvider, model: String), effort: AIEffort, run: Int) async throws {
        let kind = ProcessInfo.processInfo.environment["SCENARISATION_AI_BENCHMARK_REQUEST"] ?? "seance"
        let request = try #require(Self.requests[kind])
        let clock = ContinuousClock(), start = clock.now
        var requests = 0, generated = 0
        let reply: AssistantReply
        do {
            let plans = ProcessInfo.processInfo.environment["SCENARISATION_AI_BENCHMARK_PLANS"] != "0"
            reply = try await AssistantConversation.reply(scenario: .blank(), history: [.init(role: .user, content: request)],
                parallelDrafts: plans ? AssistantConversation.maximumParallelDrafts : 0) { system, user in
                requests += 1
                let number = requests, sent = clock.now
                let text: String
                if target.provider == .claude {
                    let result = try await NativeProcessRun.run(executable: ClaudeCodeClient.executable(),
                        arguments: ClaudeCodeClient.generationArguments(model: target.model, system: system, effort: effort.rawValue),
                        input: Data(user.utf8), timeout: 600)
                    text = try ClaudeCodeClient.response(from: result)
                } else {
                    text = try await SubscriptionCLIClient.generate(provider: target.provider, model: target.model,
                        effort: effort, system: system, prompt: user)
                }
                generated += text.utf8.count
                // Suivi : ce que le modèle a demandé et les erreurs que l’app lui a renvoyées.
                let previous = (try? JSONDecoder().decode(JSONValue.self, from: Data(user.utf8)))?.object["tool_exchanges"]?.array.last
                if let error = previous?.object["result"]?.object["error"]?.string { print("[mesure]   erreur renvoyée : \(error)") }
                let answer = (try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)))?.object ?? [:]
                let tools = ([answer] + (answer["calls"]?.array.map(\.object) ?? [])).compactMap { $0["name"]?.string }
                let nature = answer["kind"]?.string ?? (answer["activities"] != nil ? "moment" : "illisible")
                print("[mesure]   requête \(number) : \(Self.seconds(sent.duration(to: clock.now))), \(text.utf8.count) octets, \(nature) \(tools.joined(separator: ", "))")
                if let directory = ProcessInfo.processInfo.environment["SCENARISATION_AI_BENCHMARK_DIR"] {
                    try? text.write(toFile: directory + "/\(target.provider.rawValue)-\(kind)-\(effort.rawValue)-\(run)-\(number).txt",
                        atomically: true, encoding: .utf8)
                }
                return text
            }
        } catch {
            print("[mesure] échec après \(requests) requête(s) et \(Self.seconds(start.duration(to: clock.now))) : \(error.localizedDescription)")
            throw error
        }
        let label = "effort \(effort.rawValue)"
        guard let proposal = reply.proposal else {
            print("[mesure] \(target.provider.rawValue) \(target.model), \(kind), \(label) : \(Self.seconds(start.duration(to: clock.now))), \(requests) requête(s), message de \(reply.message.count) caractères sans proposition")
            return
        }
        let complete = try JSONEncoder().encode(JSONValue.object(proposal.fields)).count
        print("""
        [mesure] \(target.provider.rawValue) \(target.model), \(kind), \(label) : \(Self.seconds(start.duration(to: clock.now))), \
        \(requests) requête(s), \(generated) octets écrits par le modèle pour un scénario complet de \(complete) octets, \
        \(proposal.moments.count) moments, \(proposal.activityCount) activités, \(Int(proposal.duration)) min
        """)
    }

    private static func seconds(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 1)))
    }
}
