import Foundation
import os

// The native API contract is documented in docs/site-sync-api.md.
struct SiteUser: Codable, Equatable, Sendable {
    let id: Int
    let username: String
    let email: String
}

struct SiteDesignSummary: Codable, Equatable, Identifiable, Sendable {
    let id: Int
    let title: String
    let revision: Int
    let updatedAt: String
    var createdAt: String? = nil
    /// Collaboration : « owner », « editor » ou « viewer », nom du propriétaire et partage actif.
    /// Absents des réponses d’un site antérieur au partage.
    var role: String? = nil
    var owner: String? = nil
    var shared: Bool? = nil
    /// Classement personnel du compte (dossiers, favoris, étiquettes). Absents d’un site antérieur.
    var folderId: Int? = nil
    var isFavorite: Bool? = nil
    var tags: [String]? = nil
    /// Scénario d’un autre enseignant, partagé avec ce compte.
    var sharedWithMe: Bool { SiteShareRole(rawValue: role ?? "") != nil }
    /// Partagé en consultation seule.
    var readOnly: Bool { role == SiteShareRole.viewer.rawValue }
}

/// Dossier personnel renvoyé par le site.
struct SiteRemoteFolder: Codable, Equatable, Identifiable, Sendable {
    let id: Int
    let name: String
    let color: String
}

/// Liste des scénarios et dossiers renvoyée par `list_designs.php`.
struct SiteListPayload: Equatable, Sendable {
    let items: [SiteDesignSummary]
    /// `nil` lorsque le serveur ne prend pas encore en charge le classement.
    let folders: [SiteRemoteFolder]?
}

struct SiteRemoteOrganization: Codable, Equatable, Sendable {
    let designId: Int?
    let folderId: Int?
    let isFavorite: Bool?
    let tags: [String]?
}

struct SiteOrganizationRequest: Encodable, Sendable {
    let action: String
    var id: Int? = nil
    var name: String? = nil
    var color: String? = nil
    var autoNumber: Bool? = nil
    var designId: Int? = nil
    var designIds: [Int]? = nil
    var folderId: Int? = nil
    var includeFolderId: Bool = false
    var favorite: Bool? = nil
    var tags: [String]? = nil
    var tag: String? = nil

    enum CodingKeys: String, CodingKey {
        case action, id, name, color, autoNumber, designId, designIds, folderId, favorite, tags, tag
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action, forKey: .action)
        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(color, forKey: .color)
        try container.encodeIfPresent(autoNumber, forKey: .autoNumber)
        try container.encodeIfPresent(designId, forKey: .designId)
        try container.encodeIfPresent(designIds, forKey: .designIds)
        if includeFolderId {
            if let folderId { try container.encode(folderId, forKey: .folderId) }
            else { try container.encodeNil(forKey: .folderId) }
        }
        try container.encodeIfPresent(favorite, forKey: .favorite)
        try container.encodeIfPresent(tags, forKey: .tags)
        try container.encodeIfPresent(tag, forKey: .tag)
    }
}

struct SiteOrganizationResponse: Decodable, Equatable, Sendable {
    let success: Bool
    var folder: SiteRemoteFolder? = nil
    var id: Int? = nil
    var organization: SiteRemoteOrganization? = nil
}

/// Droits d’un enseignant invité sur un scénario partagé.
enum SiteShareRole: String, Codable, CaseIterable, Identifiable, Sendable {
    case editor, viewer
    var id: String { rawValue }
    var label: String {
        switch self {
        case .editor: L10n.tr("Peut modifier")
        case .viewer: L10n.tr("Peut consulter")
        }
    }
}

// MARK: Collaboration

/// Autre fenêtre ouverte sur le même scénario, d’un collègue ou du même compte sur un autre appareil.
struct SiteParticipant: Codable, Equatable, Identifiable, Sendable {
    let userId: Int
    let username: String
    let clientId: String
    /// `activity:<id>:<champ>`, `moment:<id>:<champ>` ou `scenario::<champ>`.
    let focus: String?
    var id: String { clientId }
    /// Élément (activité ou moment) sur lequel travaille ce participant.
    var item: String? {
        guard let focus else { return nil }
        let parts = focus.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count >= 2, parts[0] == "activity" || parts[0] == "moment", !parts[1].isEmpty else { return nil }
        return String(parts[1])
    }
}

struct SitePresence: Codable, Equatable, Sendable {
    let revision: Int
    let shared: Bool
    let participants: [SiteParticipant]
}

struct SitePresenceRequest: Codable, Equatable, Sendable {
    let design_id: Int
    let client_id: String
    let focus: String?
    var leave: Bool? = nil
}

struct SiteMember: Codable, Equatable, Identifiable, Sendable {
    let id: Int
    let username: String
    let role: String
    let email: String?
    var isOwner: Bool { role == "owner" }
    /// Droits d’un enseignant invité ; un rôle inconnu ne donne que la consultation.
    var shareRole: SiteShareRole { SiteShareRole(rawValue: role) ?? .viewer }
}

struct SiteSharing: Codable, Equatable, Sendable {
    let designId: Int
    let canManage: Bool
    let members: [SiteMember]
}

struct SiteDesign: Codable, Equatable, Sendable {
    let id: Int
    let title: String
    let revision: Int
    let updatedAt: String
    let document: Scenario
    /// « viewer » lorsque ce compte peut seulement consulter le scénario.
    var role: String? = nil
}

struct SiteSaveRequest: Codable, Sendable {
    let client_uuid: UUID
    let design_id: Int?
    let expected_revision: Int?
    let title: String
    let document: Scenario

    init(client_uuid: UUID, design_id: Int?, expected_revision: Int?, title: String, document: Scenario) {
        self.client_uuid = client_uuid; self.design_id = design_id
        self.expected_revision = expected_revision; self.title = title
        var payload = document
        payload.fields.removeValue(forKey: "_scenarisationMac")
        self.document = payload
    }
}

protocol SiteSyncService: Sendable {
    func list() async throws -> [SiteDesignSummary]
    /// Liste des scénarios et des dossiers personnels du compte.
    func listWithFolders() async throws -> SiteListPayload
    func download(_ id: Int) async throws -> SiteDesign
    func save(_ request: SiteSaveRequest) async throws -> SiteDesignSummary
    /// Supprime le scénario du compte s’il est encore à cette révision.
    func delete(_ id: Int, expectedRevision: Int) async throws
    /// Signale cette fenêtre aux autres participants et renvoie leur présence et la révision du site.
    func presence(_ request: SitePresenceRequest) async throws -> SitePresence
    func sharing(_ id: Int) async throws -> SiteSharing
    func share(_ id: Int, email: String, role: SiteShareRole) async throws -> SiteSharing
    /// Change les droits d’un enseignant déjà invité (propriétaire seulement).
    func setRole(_ id: Int, userID: Int, role: SiteShareRole) async throws -> SiteSharing
    /// Retire un enseignant du partage ; `nil` lorsque ce compte vient de quitter le partage.
    func unshare(_ id: Int, userID: Int) async throws -> SiteSharing?
    /// Synchronise un dossier, un favori ou les étiquettes avec le site.
    func organize(_ request: SiteOrganizationRequest) async throws -> SiteOrganizationResponse
}

extension SiteSyncService {
    func listWithFolders() async throws -> SiteListPayload { SiteListPayload(items: try await list(), folders: nil) }
    func delete(_ id: Int, expectedRevision: Int) async throws { throw SiteSyncError.deletionUnavailable }
    func presence(_ request: SitePresenceRequest) async throws -> SitePresence { throw SiteSyncError.collaborationUnavailable }
    func sharing(_ id: Int) async throws -> SiteSharing { throw SiteSyncError.collaborationUnavailable }
    func share(_ id: Int, email: String, role: SiteShareRole) async throws -> SiteSharing { throw SiteSyncError.collaborationUnavailable }
    func setRole(_ id: Int, userID: Int, role: SiteShareRole) async throws -> SiteSharing { throw SiteSyncError.collaborationUnavailable }
    func unshare(_ id: Int, userID: Int) async throws -> SiteSharing? { throw SiteSyncError.collaborationUnavailable }
    func organize(_ request: SiteOrganizationRequest) async throws -> SiteOrganizationResponse { throw SiteSyncError.organizationUnavailable }
}

enum SiteSyncError: LocalizedError, Equatable {
    case unavailable, unauthorized, forbidden, conflict, missing, invalidResponse, wrongAccount, busy, localChanged
    case changedBeforeDeletion, deletionUnavailable, collaborationUnavailable, organizationUnavailable
    /// Refus expliqué par le site (adresse inconnue, invitation impossible…).
    case rejected(String)
    var errorDescription: String? {
        switch self {
        case .collaborationUnavailable: L10n.tr("Le partage n’est pas encore disponible sur le site. Réessayez après sa mise à jour.")
        case .organizationUnavailable: L10n.tr("La synchronisation du classement n’est pas encore disponible sur le site.")
        case .rejected(let message): message
        case .unavailable: L10n.tr("La connexion au site est temporairement indisponible. Réessayez.")
        case .unauthorized: L10n.tr("Votre session a expiré. Reconnectez votre compte avant de synchroniser.")
        case .forbidden: L10n.fmt("Votre compte n’autorise pas cette opération. Vos changements restent sur %@.", Platform.thisDevice)
        case .conflict: L10n.tr("Le scénario a aussi été modifié sur le site. Vos changements sont conservés.")
        case .missing: L10n.tr("Ce scénario n’est plus disponible sur le site. Votre copie locale est conservée.")
        case .invalidResponse: L10n.tr("Le site a renvoyé une réponse inattendue. Votre copie locale est conservée.")
        case .wrongAccount: L10n.tr("Ce document est associé à un autre compte. Ouvrez ce compte pour le synchroniser.")
        case .busy: L10n.tr("Une synchronisation est déjà en cours.")
        case .localChanged: L10n.tr("Une autre fenêtre a modifié la copie locale. Enregistrez votre document avant de poursuivre.")
        case .changedBeforeDeletion: L10n.tr("Ce scénario a été modifié sur le site depuis la dernière synchronisation. Il n’a pas été supprimé : synchronisez-le pour voir ces changements, puis supprimez-le si vous le souhaitez.")
        case .deletionUnavailable: L10n.tr("Le site ne permet pas encore de supprimer un scénario depuis l’app. Rien n’a été supprimé.")
        }
    }
}

/// All state belongs to one server/account pair; its key is never an authorization credential.
struct SiteSyncAccount: Codable, Equatable, Sendable {
    let key: String
    let label: String
    static func live(server: URL, user: SiteUser) -> SiteSyncAccount {
        SiteSyncAccount(key: SiteSyncAPI.accountKey(server.absoluteString + "#user:" + String(user.id)),
                        label: user.username)
    }
}

struct SyncDocumentIdentity: Codable, Equatable, Sendable {
    let id: UUID
    let accountKey: String
}

enum SiteSyncStatus: String, Codable, Sendable {
    case local, pending, synced, conflict, missing
    var label: String {
        switch self {
        case .local: L10n.fmt("Sur %@", Platform.thisDevice)
        case .pending: L10n.tr("Modifications en attente")
        case .synced: L10n.tr("Synchronisé")
        case .conflict: L10n.tr("Conflit à examiner")
        case .missing: L10n.tr("Supprimé sur le site")
        }
    }
    var symbol: String {
        switch self {
        case .local: "internaldrive"
        case .pending: "arrow.triangle.2.circlepath"
        case .synced: "checkmark.icloud"
        case .conflict: "exclamationmark.arrow.triangle.2.circlepath"
        case .missing: "icloud.slash"
        }
    }
}

struct SiteSyncRecord: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var remoteID: Int?
    var revision: Int?
    var local: Scenario
    var base: Scenario?
    var remoteConflict: SiteDesign?
    var remoteMissing = false
    var lastSyncedAt: Date?
    /// Scénario partagé en consultation : rien n’est envoyé, la copie suit le site.
    var readOnly: Bool? = nil
    var isReadOnly: Bool { readOnly == true }

    var status: SiteSyncStatus {
        if remoteMissing { return .missing }
        if remoteConflict != nil { return .conflict }
        if base == nil || local != base { return .pending }
        return .synced
    }
}

/// Persistent checkpoints are independent of Finder files and never contain tokens.
struct SiteSyncArchive: Codable {
    let version: Int
    let account: SiteSyncAccount
    var records: [SiteSyncRecord]
    var generation: UUID? = nil
}

/// Sérialise les écritures de points de sauvegarde hors du thread principal, dans l’ordre exact des appels.
private final class CheckpointQueue: Sendable {
    private struct State: Sendable {
        var nextTicket: UInt64 = 0
        var tickets: [URL: UInt64] = [:]
        var generations: [String: UUID] = [:]
    }
    private let queue = DispatchQueue(label: "eu.scenarisation.sitesync.checkpoint", qos: .utility)
    private let state = OSAllocatedUnfairLock(initialState: State())

    func setGeneration(_ generation: UUID?, for accountKey: String) {
        state.withLock { $0.generations[accountKey] = generation }
    }

    private func reserve(for url: URL) -> UInt64 {
        state.withLock { s in
            s.nextTicket &+= 1
            s.tickets[url] = s.nextTicket
            return s.nextTicket
        }
    }

    func writeSync(_ record: SiteSyncRecord, generation: UUID, accountKey: String, to url: URL) throws {
        let ticket = reserve(for: url)
        try queue.sync {
            guard state.withLock({ $0.tickets[url] == ticket && $0.generations[accountKey] == generation }) else { return }
            try SiteSyncDisk.writeCheckpointFile(record, generation: generation, to: url)
        }
    }

    func writeAsync(_ record: SiteSyncRecord, generation: UUID, accountKey: String, to url: URL) {
        let ticket = reserve(for: url)
        queue.async { [state] in
            guard state.withLock({ $0.tickets[url] == ticket && $0.generations[accountKey] == generation }) else { return }
            guard let data = try? JSONEncoder().encode(SiteSyncDisk.Checkpoint(generation: generation, record: record)) else { return }
            guard state.withLock({ $0.tickets[url] == ticket && $0.generations[accountKey] == generation }) else { return }
            try? SiteSyncDisk.writeCheckpointData(data, to: url)
        }
    }

    func barrier(_ body: () throws -> Void) rethrows {
        try queue.sync(execute: body)
    }
}

@MainActor
final class SiteSyncDisk {
    let directory: URL
    private var generations: [String: UUID] = [:]
    private let checkpointQueue = CheckpointQueue()
    init(directory: URL) { self.directory = directory }

    fileprivate struct Checkpoint: Codable, Sendable {
        let generation: UUID
        let record: SiteSyncRecord
    }

    private func checkpointURL(_ id: UUID, account: SiteSyncAccount) -> URL {
        folder(account).appendingPathComponent("Checkpoints", isDirectory: true).appendingPathComponent(id.uuidString + ".json")
    }

    nonisolated fileprivate static func writeCheckpointData(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try data.write(to: url, options: .atomic)
    }

    nonisolated fileprivate static func writeCheckpointFile(_ record: SiteSyncRecord, generation: UUID, to url: URL) throws {
        let data = try JSONEncoder().encode(Checkpoint(generation: generation, record: record))
        try writeCheckpointData(data, to: url)
    }

    /// Frequent edits only encode the changed document. A new archive generation
    /// invalidates all older checkpoints atomically, even if cleanup is interrupted.
    func checkpoint(_ record: SiteSyncRecord, account: SiteSyncAccount) throws -> Bool {
        guard let generation = generations[account.key] else { return false }
        let url = checkpointURL(record.id, account: account)
        try checkpointQueue.writeSync(record, generation: generation, accountKey: account.key, to: url)
        return true
    }

    /// Encodage et écriture du point de sauvegarde hors du thread principal pendant l’édition.
    func checkpointInBackground(_ record: SiteSyncRecord, account: SiteSyncAccount) -> Bool {
        guard let generation = generations[account.key] else { return false }
        let url = checkpointURL(record.id, account: account)
        checkpointQueue.writeAsync(record, generation: generation, accountKey: account.key, to: url)
        return true
    }

    /// Attend la fin des écritures de points de sauvegarde en attente (utile dans les tests).
    func flushPendingCheckpoints() {
        checkpointQueue.barrier {}
    }

    static func applicationSupport() throws -> SiteSyncDisk {
        let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        let directory = "Scenarisation/SiteSync"
        return SiteSyncDisk(directory: root.appendingPathComponent(directory, isDirectory: true))
    }

    private func folder(_ account: SiteSyncAccount) -> URL {
        // Hash rather than interpolate server/account strings into a filesystem path.
        directory.appendingPathComponent(SiteSyncAPI.accountKey(account.key), isDirectory: true)
    }

    func read(_ account: SiteSyncAccount) throws -> [SiteSyncRecord] {
        checkpointQueue.barrier {}
        let url = folder(account).appendingPathComponent("state.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let archive = try JSONDecoder().decode(SiteSyncArchive.self, from: Data(contentsOf: url))
        guard [1, 2].contains(archive.version), (archive.version == 1 || archive.generation != nil), archive.account.key == account.key,
              Set(archive.records.map(\.id)).count == archive.records.count else { throw SiteSyncError.invalidResponse }
        if let generation = archive.generation {
            generations[account.key] = generation
            checkpointQueue.setGeneration(generation, for: account.key)
            return try archive.records.map { record in
                let checkpointURL = checkpointURL(record.id, account: account)
                guard FileManager.default.fileExists(atPath: checkpointURL.path) else { return record }
                let checkpoint = try JSONDecoder().decode(Checkpoint.self, from: Data(contentsOf: checkpointURL))
                guard checkpoint.generation == generation else { return record }
                guard checkpoint.record.id == record.id else { throw SiteSyncError.invalidResponse }
                return checkpoint.record
            }
        }
        generations.removeValue(forKey: account.key)
        checkpointQueue.setGeneration(nil, for: account.key)
        return archive.records
    }

    func write(_ records: [SiteSyncRecord], account: SiteSyncAccount) throws {
        let folder = folder(account)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let url = folder.appendingPathComponent("state.json")
        let generation = UUID()
        let data = try JSONEncoder().encode(SiteSyncArchive(version: 2, account: account, records: records, generation: generation))
        try data.write(to: url, options: [.atomic])
        generations[account.key] = generation
        checkpointQueue.setGeneration(generation, for: account.key)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        let checkpointsDir = folder.appendingPathComponent("Checkpoints", isDirectory: true)
        checkpointQueue.barrier {
            try? FileManager.default.removeItem(at: checkpointsDir)
        }
    }

    func workingFileURL(_ id: UUID, account: SiteSyncAccount) -> URL {
        folder(account).appendingPathComponent("Documents", isDirectory: true).appendingPathComponent(id.uuidString + ".json")
    }

    func removeWorkingFile(_ id: UUID, account: SiteSyncAccount) throws {
        let url = workingFileURL(id, account: account)
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }

    /// Stable paths let NSDocumentController reuse an already-open document window.
    func workingFile(_ record: SiteSyncRecord, account: SiteSyncAccount) throws -> URL {
        let url = workingFileURL(record.id, account: account)
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let identity = SyncDocumentIdentity(id: record.id, accountKey: account.key)
        try ScenarioDocument.data(record.local, identity: identity).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        return url
    }
}
