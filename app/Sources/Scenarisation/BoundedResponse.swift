import Foundation
import os

/// Limits actual received bytes, including ignored fields and unterminated lines.
enum BoundedResponse {
    static let limit = 20_000_000

    static func data(for request: URLRequest, session: URLSession, limit: Int = BoundedResponse.limit) async throws -> (Data, URLResponse) {
        let (bytes, response) = try await session.bytes(for: request)
        defer { bytes.task.cancel() }
        guard response.expectedContentLength <= Int64(limit) else { throw tooLarge }
        var data = Data()
        for try await byte in bytes {
            if data.count % 4096 == 0 { try Task.checkCancellation() }
            guard data.count < limit else { throw tooLarge }
            data.append(byte)
        }
        return (data, response)
    }

    /// Flux HTTP reçu par blocs (`Data`) via `URLSessionDataDelegate`, sans redirection et hors du
    /// `@MainActor` : évite le surcoût d’une suspension `async` par octet sur les réponses longues.
    struct ChunkedStream: Sendable {
        let response: URLResponse
        let chunks: AsyncThrowingStream<Data, Error>
        private let cancelClosure: @Sendable () -> Void

        init(response: URLResponse, chunks: AsyncThrowingStream<Data, Error>, cancel: @escaping @Sendable () -> Void) {
            self.response = response
            self.chunks = chunks
            self.cancelClosure = cancel
        }

        func cancel() { cancelClosure() }
    }

    static func openStream(for request: URLRequest,
                           sessionConfiguration: URLSessionConfiguration = .ephemeral) async throws -> ChunkedStream {
        try Task.checkCancellation()
        let delegate = StreamDelegate()
        let response = try await delegate.start(request: request, configuration: sessionConfiguration)
        return ChunkedStream(response: response, chunks: delegate.chunks) { delegate.cancel() }
    }

    private final class StreamDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        private struct State {
            var responseContinuation: CheckedContinuation<URLResponse, Error>?
            var streamContinuation: AsyncThrowingStream<Data, Error>.Continuation?
            var session: URLSession?
            var task: URLSessionDataTask?
            var cancelled = false
        }

        private let state = OSAllocatedUnfairLock(initialState: State())
        let chunks: AsyncThrowingStream<Data, Error>

        override init() {
            let (stream, continuation) = AsyncThrowingStream<Data, Error>.makeStream()
            chunks = stream
            super.init()
            state.withLock { $0.streamContinuation = continuation }
            continuation.onTermination = { [weak self] _ in self?.cancel() }
        }

        func start(request: URLRequest, configuration: URLSessionConfiguration) async throws -> URLResponse {
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    let task: URLSessionDataTask? = state.withLock { state in
                        guard !state.cancelled else { return nil }
                        state.responseContinuation = continuation
                        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
                        let task = session.dataTask(with: request)
                        state.session = session
                        state.task = task
                        return task
                    }
                    if let task { task.resume() }
                    else { continuation.resume(throwing: CancellationError()) }
                }
            } onCancel: { [weak self] in
                self?.cancel()
            }
        }

        func cancel() {
            let cleanup: (CheckedContinuation<URLResponse, Error>?,
                          AsyncThrowingStream<Data, Error>.Continuation?,
                          URLSessionDataTask?,
                          URLSession?) = state.withLock { state in
                state.cancelled = true
                let response = state.responseContinuation
                state.responseContinuation = nil
                let stream = state.streamContinuation
                state.streamContinuation = nil
                let task = state.task
                state.task = nil
                let session = state.session
                state.session = nil
                return (response, stream, task, session)
            }
            cleanup.0?.resume(throwing: CancellationError())
            cleanup.1?.finish(throwing: CancellationError())
            cleanup.2?.cancel()
            cleanup.3?.invalidateAndCancel()
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            // Never forward credentials to a redirect destination.
            completionHandler(nil)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                        completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
            let (cancelled, continuation): (Bool, CheckedContinuation<URLResponse, Error>?) = state.withLock { state in
                let continuation = state.responseContinuation
                state.responseContinuation = nil
                return (state.cancelled, continuation)
            }
            if cancelled {
                completionHandler(.cancel)
                continuation?.resume(throwing: CancellationError())
            } else {
                completionHandler(.allow)
                continuation?.resume(returning: response)
            }
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            let stream = state.withLock { $0.cancelled ? nil : $0.streamContinuation }
            stream?.yield(data)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            let cleanup: (CheckedContinuation<URLResponse, Error>?,
                          AsyncThrowingStream<Data, Error>.Continuation?,
                          URLSession?) = state.withLock { state in
                let response = state.responseContinuation
                state.responseContinuation = nil
                let stream = state.streamContinuation
                state.streamContinuation = nil
                state.task = nil
                let session = state.session
                state.session = nil
                return (response, stream, session)
            }
            if let error {
                cleanup.0?.resume(throwing: error)
                cleanup.1?.finish(throwing: error)
                cleanup.2?.invalidateAndCancel()
            } else {
                cleanup.0?.resume(throwing: ScenarioError.invalid(L10n.tr("Réponse réseau invalide.")))
                cleanup.1?.finish()
                cleanup.2?.finishTasksAndInvalidate()
            }
        }
    }

    static var tooLarge: ScenarioError { .invalid(L10n.tr("La réponse du serveur est trop volumineuse.")) }

    struct Lines: AsyncSequence {
        typealias Element = String
        let bytes: URLSession.AsyncBytes
        var limit: Int = BoundedResponse.limit
        func makeAsyncIterator() -> Iterator { Iterator(source: bytes.makeAsyncIterator(), limit: limit) }

        struct Iterator: AsyncIteratorProtocol {
            var source: URLSession.AsyncBytes.Iterator
            let limit: Int
            var received = 0
            mutating func next() async throws -> String? {
                var line = Data()
                while let byte = try await source.next() {
                    if received % 4096 == 0 { try Task.checkCancellation() }
                    guard received < limit else { throw BoundedResponse.tooLarge }
                    received += 1
                    if byte == 10 { return String(decoding: line, as: UTF8.self) }
                    if byte != 13 { line.append(byte) }
                }
                return line.isEmpty ? nil : String(decoding: line, as: UTF8.self)
            }
        }
    }
}
