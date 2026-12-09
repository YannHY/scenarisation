import SwiftUI
import UniformTypeIdentifiers

/// Scénario de la bibliothèque : un fichier JSON du dossier Documents de l’app, visible dans Fichiers.
/// Ne conserve que le résumé léger nécessaire à la bibliothèque (pas les textes complets des activités).
struct PadLibraryItem: Identifiable, Hashable, Sendable {
    struct MomentSummary: Hashable, Sendable {
        let title: String
        let duration: Double
        let segments: [TypeSegment]
    }
    let url: URL
    let title: String
    let modified: Date
    let minutes: Double
    let momentSummaries: [MomentSummary]
    let activityCount: Int
    let segments: [TypeSegment]
    /// Lien avec un scénario du compte, s’il existe : il permet de l’associer à la liste du site.
    let identity: SyncDocumentIdentity?
    var id: URL { url }
    var linked: Bool { identity != nil }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.url == rhs.url && lhs.modified == rhs.modified }
    func hash(into hasher: inout Hasher) { hasher.combine(url) }
}

/// Disk reads and decoding stay off the UI executor. Unchanged files reuse their summaries.
private actor PadLibraryIndex {
    private struct Entry {
        let modified: Date
        let size: Int
        let item: PadLibraryItem
    }
    private struct SummaryFile: Decodable {
        struct Meta: Decodable { let name: String? }
        struct Session: Decodable {
            struct ActivitySummary: Decodable {
                let type: String?
                let duration: Double?
            }
            let title: String?
            let activities: [ActivitySummary]
        }
        let meta: Meta
        let sessions: [Session]
        let _scenarisationMac: SyncDocumentIdentity?
    }
    private var cache: [URL: Entry] = [:]

    func load(_ folder: URL) throws -> [PadLibraryItem] {
        let urls = try FileManager.default.contentsOfDirectory(at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey], options: [.skipsHiddenFiles])
        let decoder = JSONDecoder()
        var next: [URL: Entry] = [:]
        for url in urls where url.pathExtension.lowercased() == "json" {
            try Task.checkCancellation()
            guard let info = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]),
                  info.isRegularFile == true, let size = info.fileSize, size <= ScenarioImporter.limit else { continue }
            let modified = info.contentModificationDate ?? .distantPast
            if let entry = cache[url], entry.modified == modified, entry.size == size {
                next[url] = entry; continue
            }
            guard let data = try? Data(contentsOf: url),
                  let file = try? decoder.decode(SummaryFile.self, from: data) else { continue }
            var totalMinutes: Double = 0
            var totalActivities = 0
            var allSegments: [TypeSegment] = []
            var momentSummaries: [PadLibraryItem.MomentSummary] = []
            momentSummaries.reserveCapacity(file.sessions.count)
            for session in file.sessions {
                var momentMinutes: Double = 0
                var momentSegments: [TypeSegment] = []
                momentSegments.reserveCapacity(session.activities.count)
                for activity in session.activities {
                    let duration = activity.duration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 10
                    let segment = TypeSegment(type: activity.type ?? "undefined", duration: duration)
                    momentMinutes += duration
                    momentSegments.append(segment)
                    allSegments.append(segment)
                }
                totalMinutes += momentMinutes
                totalActivities += session.activities.count
                momentSummaries.append(.init(title: session.title ?? "", duration: momentMinutes, segments: momentSegments))
            }
            let name = file.meta.name ?? ""
            let item = PadLibraryItem(url: url, title: name.isEmpty ? L10n.tr("Sans titre") : name,
                modified: modified, minutes: totalMinutes, momentSummaries: momentSummaries,
                activityCount: totalActivities, segments: allSegments, identity: file._scenarisationMac)
            next[url] = Entry(modified: modified, size: size, item: item)
        }
        cache = next
        return next.values.map(\.item).sorted { $0.modified > $1.modified }
    }
}

/// Bibliothèque de l’iPad : l’équivalent du dossier des scénarios du Mac.
/// Les scénarios créés, importés ou tirés d’un modèle y deviennent aussitôt des fichiers JSON enregistrés en continu.
@MainActor
final class PadLibrary: ObservableObject {
    static let shared = PadLibrary()
    @Published private(set) var items: [PadLibraryItem] = []
    /// Scénario ouvert dans l’éditeur.
    @Published private(set) var session: PadSession?
    @Published var message: String?
    private let index = PadLibraryIndex()
    private var reloadTask: Task<Void, Never>?

    var folder: URL? { ScenarioFolder.current }

    func reload() {
        reloadTask?.cancel()
        guard let folder else { items = []; return }
        reloadTask = Task { [weak self, index] in
            do {
                let items = try await index.load(folder)
                try Task.checkCancellation()
                self?.items = items
            } catch {
                guard !Task.isCancelled else { return }
                self?.message = error.localizedDescription
            }
        }
    }

    // MARK: Ouverture

    func open(_ url: URL) {
        do {
            guard session?.saveNow() != false else { return }
            session = try PadSession(url: url)
        } catch { message = error.localizedDescription }
    }

    func close() {
        guard session?.saveNow() != false else { return }
        withAnimation(.snappy) { session = nil }
        reload()
    }

    /// Crée le fichier JSON du scénario dans la bibliothèque, puis l’ouvre.
    @discardableResult
    func create(_ scenario: Scenario, startWithAI: Bool = false) -> URL? {
        guard let folder else { message = L10n.tr("La bibliothèque de l’iPad est indisponible."); return nil }
        do {
            let url = try ScenarioFolder.save(scenario, startWithAI: startWithAI, in: folder)
            reload()
            open(url)
            return url
        } catch { message = error.localizedDescription; return nil }
    }

    /// Un fichier partagé (JSON, Markdown, Excel, CSV, Word, HTML, LDJ) devient un nouveau scénario JSON de la bibliothèque.
    /// Le fichier d’origine n’est pas modifié.
    func importFile(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            // Un JSON déjà rangé dans la bibliothèque s’ouvre tel quel.
            if let folder, url.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL,
               url.pathExtension.lowercased() == "json" {
                open(url); return
            }
            var coordinated: Result<Scenario, Error> = .failure(ScenarioError.invalid(L10n.tr("Impossible de lire ce fichier.")))
            var coordinationError: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
                coordinated = Result { try ScenarioImporter.read(readable) }
            }
            if let coordinationError { throw coordinationError }
            create(try coordinated.get())
        } catch { message = error.localizedDescription }
    }

    func duplicate(_ item: PadLibraryItem) {
        do {
            var scenario = try Scenario.decode(Data(contentsOf: item.url))
            _ = ScenarioDocument.extractIdentity(from: &scenario)
            _ = ScenarioFolder.extractAssistantStart(from: &scenario)
            _ = ScenarioFolder.extractPendingUpload(from: &scenario)
            scenario.meta["name"] = .string((scenario.name.isEmpty ? L10n.tr("Sans titre") : scenario.name) + L10n.tr(" (copie)"))
            guard let folder else { return }
            _ = try ScenarioFolder.save(scenario, in: folder)
            reload()
        } catch { message = error.localizedDescription }
    }

    /// Supprime le fichier de l’iPad. Un scénario lié au compte reste sur le site.
    func delete(_ item: PadLibraryItem) {
        if session?.url == item.url { session = nil }
        do {
            try FileManager.default.removeItem(at: item.url)
            reload()
        } catch { message = error.localizedDescription }
    }

    /// Ferme et met de côté les fichiers d’un scénario supprimé sur le site (voir `SiteDeletionCleanup`).
    func removeForSiteDeletion(_ files: Set<URL>, workingFile: URL?) {
        let working = workingFile?.standardizedFileURL
        if let current = session?.url.standardizedFileURL, current == working || files.contains(current) { session = nil }
        guard let folder else { return }
        let bin = folder.appendingPathComponent(L10n.tr("Supprimés sur le site"), isDirectory: true)
        for url in files where url != working {
            try? FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
            var target = bin.appendingPathComponent(url.lastPathComponent)
            var number = 2
            while FileManager.default.fileExists(atPath: target.path) {
                target = bin.appendingPathComponent(url.deletingPathExtension().lastPathComponent + " \(number).json"); number += 1
            }
            try? FileManager.default.moveItem(at: url, to: target)
        }
        reload()
    }
}

/// Scénario ouvert : chaque modification est enregistrée peu après la dernière saisie, comme l’enregistrement
/// automatique du Mac. Le fichier reste lisible par Fichiers et par les autres apps pendant l’édition.
@MainActor
final class PadSession: ObservableObject, Identifiable {
    let url: URL
    @Published var document: ScenarioDocument {
        didSet { if document.scenario != oldValue.scenario || document.syncIdentity != oldValue.syncIdentity
                    || document.pendingUpload != oldValue.pendingUpload { scheduleSave() } }
    }
    @Published private(set) var saveError: String?
    private var pending: Task<Void, Never>?
    nonisolated var id: URL { url }

    init(url: URL) throws {
        self.url = url
        var data = Data()
        var readError: Error?
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
            do { data = try Data(contentsOf: readable) } catch { readError = error }
        }
        if let error = coordinationError ?? readError { throw error }
        document = try ScenarioDocument(data: data, filename: url.lastPathComponent)
    }

    private func scheduleSave() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    @discardableResult
    func saveNow() -> Bool {
        pending?.cancel(); pending = nil
        do {
            let data = try ScenarioDocument.data(document.scenario, identity: document.syncIdentity,
                                                 pendingUpload: document.pendingUpload && document.syncIdentity == nil)
            var writeError: Error?
            var coordinationError: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinationError) { writable in
                do { try data.write(to: writable, options: .atomic) } catch { writeError = error }
            }
            if let error = coordinationError ?? writeError { throw error }
            saveError = nil
            return true
        } catch { saveError = error.localizedDescription; return false }
    }
}

// MARK: - Compte : ouverture et suppression des scénarios du site

/// Comme sur le Mac, un scénario ouvert depuis le compte rejoint la bibliothèque sous son titre :
/// il figure ensuite parmi les scénarios de l’accueil et dans Fichiers.
@MainActor
enum SiteDocumentOpener {
    static func open(_ id: UUID, workspace: SiteSyncWorkspace) async throws {
        let identity = SyncDocumentIdentity(id: id, accountKey: workspace.account.key)
        let file = try SiteFolderFile.url(for: identity, workspace: workspace) ?? workspace.workingFile(id)
        PadPresenter.dismissAll()
        PadLibrary.shared.open(file)
        PadLibrary.shared.reload()
    }
}

/// Un scénario supprimé sur le site disparaît aussi de l’iPad : son éditeur se ferme et ses fichiers
/// de la bibliothèque rejoignent le dossier « Supprimés sur le site », d’où ils restent récupérables.
@MainActor
enum SiteDeletionCleanup {
    static func apply(_ identity: SyncDocumentIdentity, workingFile: URL?) {
        var files = Set((ScenarioFolder.current.map { ScenarioFolder.files(linkedTo: identity, in: $0) } ?? [])
            .map(\.standardizedFileURL))
        if let open = PadLibrary.shared.session?.url, ScenarioFolder.identity(of: open) == identity {
            files.insert(open.standardizedFileURL)
        }
        PadLibrary.shared.removeForSiteDeletion(files, workingFile: workingFile)
    }
}
