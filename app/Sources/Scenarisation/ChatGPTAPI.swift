import Foundation
import os

struct ChatGPTEventStream {
    private var dataLines: [String] = []
    private var eventName = ""
    private(set) var text = ""
    private(set) var completed = false
    /// Jetons écrits par le modèle, dont ceux de sa réflexion, lorsque le service les indique.
    private(set) var outputTokens: Int?
    private(set) var reasoningTokens: Int?
    private var pendingSize = 0

    mutating func consume(_ line: String) throws {
        if line.isEmpty {
            defer { dataLines = []; eventName = ""; pendingSize = 0 }
            guard !dataLines.isEmpty else { return }
            let data = dataLines.joined(separator: "\n")
            if data == "[DONE]" { return }
            guard let root = try JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any] else {
                throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT est invalide."))
            }
            let kind = root["type"] as? String ?? eventName
            switch kind {
            case "response.output_text.delta":
                text += root["delta"] as? String ?? ""
                guard text.utf8.count <= 20_000_000 else { throw ScenarioError.invalid(L10n.tr("La proposition ChatGPT est trop volumineuse.")) }
            case "response.completed":
                let response = root["response"] as? [String: Any]
                if text.isEmpty, let output = response?["output"] as? [[String: Any]] {
                    text = output.flatMap { $0["content"] as? [[String: Any]] ?? [] }
                        .filter { $0["type"] as? String == "output_text" }
                        .compactMap { $0["text"] as? String }.joined()
                }
                if let usage = response?["usage"] as? [String: Any] {
                    outputTokens = usage["output_tokens"] as? Int
                    reasoningTokens = (usage["output_tokens_details"] as? [String: Any])?["reasoning_tokens"] as? Int
                }
                completed = true
            case "response.failed", "error":
                let error = ((root["response"] as? [String: Any])?["error"] as? [String: Any])
                    ?? (root["error"] as? [String: Any]) ?? root
                throw OAuthServiceError(status: 200, code: error["code"] as? String)
            case "response.incomplete":
                throw ScenarioError.invalid(L10n.tr("ChatGPT a interrompu la proposition. Réessayez avec une demande plus courte."))
            default: break
            }
        } else if line.hasPrefix("data:") {
            let value = String(line.dropFirst(5)).removingPrefixSpace
            pendingSize += value.utf8.count
            guard pendingSize <= 20_000_000 else { throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT est trop volumineux.")) }
            dataLines.append(value)
        } else if line.hasPrefix("event:") {
            eventName = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
        }
    }

    func result() throws -> String {
        guard completed, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ScenarioError.invalid(L10n.tr("La réponse ChatGPT est incomplète. Aucune proposition n’a été appliquée."))
        }
        return text
    }
}

private extension String {
    var removingPrefixSpace: String { hasPrefix(" ") ? String(dropFirst()) : self }
}

enum ChatGPTAPI {
    static func models(token: String, sessionConfiguration: URLSessionConfiguration = .ephemeral) async throws -> [AIModel] {
        var request = URLRequest(url: URL(string: ChatGPTProtocol.resource + "/models")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let data = try await ChatGPTOAuthClient(sessionConfiguration: sessionConfiguration).data(request)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = root["models"] as? [[String: Any]] else {
            throw ScenarioError.invalid(L10n.tr("ChatGPT n’a pas renvoyé les modèles disponibles pour ce compte."))
        }
        var seen = Set<String>()
        return entries.compactMap { entry in
            guard entry["visibility"] as? String == "list", let slug = entry["slug"] as? String,
                  !slug.isEmpty, seen.insert(slug).inserted else { return nil }
            return AIModel(id: slug, name: entry["display_name"] as? String)
        }
    }

    /// Modèles qui ont refusé le réglage du raisonnement pendant cette session.
    private static let withoutReasoning = OSAllocatedUnfairLock(initialState: Set<String>())

    static func response(model: String, effort: AIEffort = .low, system: String, prompt: String, token: String,
                         sessionConfiguration: URLSessionConfiguration = .ephemeral) async throws -> String {
        let patience = effort.patience
        let refusesReasoning = withoutReasoning.withLock { $0.contains(model) }
        guard !refusesReasoning else {
            return try await response(model: model, system: system, prompt: prompt, token: token, effort: nil,
                patience: patience, sessionConfiguration: sessionConfiguration)
        }
        do {
            return try await response(model: model, system: system, prompt: prompt, token: token,
                effort: effort.rawValue, patience: patience, sessionConfiguration: sessionConfiguration)
        } catch let error as OAuthServiceError where error.status == 400 {
            // Un modèle sans raisonnement réglable refuse ce paramètre : on réessaie sans lui, une fois.
            let text = try await response(model: model, system: system, prompt: prompt, token: token, effort: nil,
                patience: patience, sessionConfiguration: sessionConfiguration)
            _ = withoutReasoning.withLock { $0.insert(model) }
            Logger(subsystem: "eu.scenarisation.mac", category: "assistant")
                .notice("ChatGPT : le modèle \(model, privacy: .public) refuse l’effort de raisonnement \(effort.rawValue, privacy: .public) ; réglage par défaut conservé")
            return text
        }
    }

    private static func response(model: String, system: String, prompt: String, token: String, effort: String?,
                                 patience: Double, sessionConfiguration: URLSessionConfiguration) async throws -> String {
        var request = URLRequest(url: URL(string: ChatGPTProtocol.resource + "/responses")!)
        // Le flux peut rester muet pendant toute la réflexion : une réflexion plus longue attend davantage.
        request.httpMethod = "POST"; request.timeoutInterval = 180 * patience
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        var body: [String: Any] = [
            "model": model, "instructions": system, "input": [["role": "user", "content": prompt]],
            "store": false, "stream": true
        ]
        if let effort { body["reasoning"] = ["effort": effort] }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        // Le premier texte arrive quand la réflexion du modèle est finie : le reste est le temps d’écriture.
        let clock = ContinuousClock(), sent = clock.now
        var firstByte: Duration?, firstText: Duration?
        let transfer = try await BoundedResponse.openStream(for: request, sessionConfiguration: sessionConfiguration)
        defer { transfer.cancel() }
        guard let http = transfer.response as? HTTPURLResponse else { throw ScenarioError.invalid(L10n.tr("Réponse ChatGPT invalide.")) }
        guard (200..<300).contains(http.statusCode) else {
            var data = Data()
            for try await chunk in transfer.chunks {
                let remaining = 16_384 - data.count
                guard remaining > 0 else { break }
                data.append(chunk.prefix(remaining))
                if data.count >= 16_384 { break }
            }
            let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let code = (root?["error"] as? [String: Any])?["code"] as? String
            throw OAuthServiceError(status: http.statusCode, code: code)
        }
        // Some gateways return JSON, or omit/mislabel the SSE content type.
        // Inspect that body before deciding whether inference failed.
        if http.value(forHTTPHeaderField: "Content-Type")?.lowercased().contains("text/event-stream") != true {
            var data = Data()
            let marker = Data("output_text.delta".utf8)
            for try await chunk in transfer.chunks {
                try Task.checkCancellation()
                if firstByte == nil, !chunk.isEmpty { firstByte = sent.duration(to: clock.now) }
                guard data.count + chunk.count <= 20_000_000 else {
                    throw ScenarioError.invalid(L10n.tr("La réponse ChatGPT est trop volumineuse."))
                }
                let scanFrom = max(0, data.count - marker.count)
                data.append(chunk)
                if firstText == nil, data[scanFrom...].range(of: marker) != nil {
                    firstText = sent.duration(to: clock.now)
                }
            }
            try Task.checkCancellation()
            let stream = try nonStreamingResult(data, response: http)
            logTiming(model: model, effort: effort, delivery: "reçue sans flux déclaré (\(http.mimeType ?? "sans type"))",
                firstByte: firstByte, firstText: firstText, total: sent.duration(to: clock.now), stream: stream)
            return try stream.result()
        }
        var stream = ChatGPTEventStream()
        var line = Data()
        // AsyncBytes.lines skips blank lines on some macOS versions. SSE needs
        // those delimiters to distinguish complete events from partial data.
        for try await chunk in transfer.chunks {
            try Task.checkCancellation()
            if firstByte == nil, !chunk.isEmpty { firstByte = sent.duration(to: clock.now) }
            var cursor = chunk.startIndex
            while let newline = chunk[cursor...].firstIndex(of: 10) {
                var slice = chunk[cursor..<newline]
                let text: String
                if line.isEmpty {
                    if slice.last == 13 { slice = slice.dropLast() }
                    guard slice.count <= 20_000_000 else { throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT est trop volumineux.")) }
                    guard let decoded = String(data: slice, encoding: .utf8) else {
                        throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT n’est pas encodé correctement."))
                    }
                    text = decoded
                } else {
                    guard line.count + slice.count <= 20_000_000 else {
                        throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT est trop volumineux."))
                    }
                    line.append(contentsOf: slice)
                    if line.last == 13 { line.removeLast() }
                    guard let decoded = String(data: line, encoding: .utf8) else {
                        throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT n’est pas encodé correctement."))
                    }
                    text = decoded
                    line.removeAll(keepingCapacity: true)
                }
                try stream.consume(text)
                if firstText == nil, !stream.text.isEmpty { firstText = sent.duration(to: clock.now) }
                if stream.completed { break }
                cursor = chunk.index(after: newline)
            }
            if stream.completed { break }
            if cursor < chunk.endIndex {
                let tail = chunk[cursor...]
                guard line.count + tail.count <= 20_000_000 else {
                    throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT est trop volumineux."))
                }
                line.append(contentsOf: tail)
            }
        }
        if !stream.completed {
            if !line.isEmpty {
                if line.last == 13 { line.removeLast() }
                guard let text = String(data: line, encoding: .utf8) else { throw ScenarioError.invalid(L10n.tr("Le flux ChatGPT est invalide.")) }
                try stream.consume(text)
            }
            try stream.consume("")
        }
        try Task.checkCancellation()
        let result = try stream.result()
        logTiming(model: model, effort: effort, delivery: "diffusée", firstByte: firstByte, firstText: firstText,
            total: sent.duration(to: clock.now), stream: stream)
        return result
    }

    /// Durées et volumes seulement : jamais le contenu de la demande ni de la réponse.
    private static func logTiming(model: String, effort: String?, delivery: String, firstByte: Duration?,
                                  firstText: Duration?, total: Duration, stream: ChatGPTEventStream) {
        func seconds(_ duration: Duration?) -> Double {
            guard let duration else { return -1 }
            return Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        }
        Logger(subsystem: "eu.scenarisation.mac", category: "assistant").notice("""
            ChatGPT \(model, privacy: .public), effort \(effort ?? "par défaut", privacy: .public), réponse \(delivery, privacy: .public) : \
            premier octet après \(seconds(firstByte), format: .fixed(precision: 1)) s, \
            premier texte après \(seconds(firstText), format: .fixed(precision: 1)) s, \
            fin après \(seconds(total), format: .fixed(precision: 1)) s ; \
            \(stream.outputTokens ?? -1) jetons écrits, dont \(stream.reasoningTokens ?? -1) de réflexion
            """)
    }

    private static func nonStreamingResult(_ data: Data, response: HTTPURLResponse) throws -> ChatGPTEventStream {
        if let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            if let error = root["error"] as? [String: Any] {
                throw OAuthServiceError(status: response.statusCode, code: error["code"] as? String)
            }
            if root["status"] as? String == "failed" {
                throw OAuthServiceError(status: response.statusCode, code: nil)
            }
            // A buffered response is usable only if it explicitly finished.
            // A JSON-shaped scenario alone is never evidence of completion.
            guard root["object"] as? String == "response", root["status"] as? String == "completed" else {
                throw ScenarioError.invalid(L10n.tr("La réponse ChatGPT est incomplète. Aucune proposition n’a été appliquée."))
            }
            var stream = ChatGPTEventStream()
            let event = try JSONSerialization.data(withJSONObject: ["type": "response.completed", "response": root])
            try stream.consume("data: " + String(decoding: event, as: UTF8.self))
            try stream.consume("")
            _ = try stream.result()
            return stream
        }
        if let body = String(data: data, encoding: .utf8) {
            let start = body.trimmingCharacters(in: .whitespacesAndNewlines)
            if start.hasPrefix("data:") || start.hasPrefix("event:") || start.hasPrefix(":") {
                var stream = ChatGPTEventStream()
                for line in body.components(separatedBy: "\n") {
                    try stream.consume(line.hasSuffix("\r") ? String(line.dropLast()) : line)
                    if stream.completed { break }
                }
                if !stream.completed { try stream.consume("") }
                _ = try stream.result()
                return stream
            }
        }
        // Never expose the response body: it may contain account information
        // or content from the user's scenario.
        throw ScenarioError.invalid(L10n.fmt("ChatGPT a renvoyé une réponse illisible (HTTP %lld). Réessayez ; si le problème persiste, vérifiez votre connexion réseau et l’accès à votre abonnement dans « Gérer l’utilisation ».", response.statusCode))
    }
}
