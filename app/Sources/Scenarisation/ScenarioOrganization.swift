import Foundation
import SwiftUI
import Combine

// MARK: - Couleurs, normalisation et filtres

/// Couleurs d’icône proposées pour les dossiers (synchronisées avec `lib/design-organization.php`).
enum FolderColor: String, CaseIterable, Identifiable, Codable, Sendable {
    case slate, teal, green, amber, orange, rose, purple
    var id: String { rawValue }

    var title: String {
        switch self {
        case .slate: L10n.tr("Ardoise")
        case .teal: L10n.tr("Sarcelle")
        case .green: L10n.tr("Vert")
        case .amber: L10n.tr("Ambre")
        case .orange: L10n.tr("Orange")
        case .rose: L10n.tr("Rose")
        case .purple: L10n.tr("Violet")
        }
    }

    var color: Color {
        switch self {
        case .slate: Color(hex: 0x64748b)
        case .teal: Color(hex: 0x0d9488)
        case .green: Color(hex: 0x16a34a)
        case .amber: Color(hex: 0xd97706)
        case .orange: Color(hex: 0xea580c)
        case .rose: Color(hex: 0xe11d48)
        case .purple: Color(hex: 0x7c3aed)
        }
    }

    init(key: String?) {
        let cleaned = (key ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self = Self(rawValue: cleaned) ?? .slate
    }
}

/// Normalisation identique au site PHP (`design-organization.php`) et à Voix (`MeetingOrganization.swift`) :
/// insensible à la casse et aux accents pour les comparaisons et le dédoublonnage.
enum OrganizationText {
    static let maxFolderNameLength = 80
    static let maxTagLength = 30
    static let maxTagsPerScenario = 12

    private static let frLocale = Locale(identifier: "fr_FR")

    static func collapsed(_ value: String) -> String {
        value.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
    }

    static func fold(_ value: String) -> String {
        collapsed(value).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: frLocale)
    }

    static func matches(_ lhs: String, _ rhs: String) -> Bool {
        fold(lhs) == fold(rhs)
    }

    /// Coupe en scalaires Unicode comme `mb_substr` en PHP.
    static func prefix(_ value: String, _ length: Int) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: value.unicodeScalars.prefix(length))
        return String(scalars)
    }

    static func folderName(_ value: String, allowDefault: Bool = true) -> String {
        let name = collapsed(value)
        if name.isEmpty { return allowDefault ? L10n.tr("Nouveau dossier") : "" }
        return prefix(name, maxFolderNameLength)
    }

    static func tags(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in values {
            var slice = Substring(collapsed(raw))
            while slice.first == "#" { slice = slice.dropFirst() }
            let cleaned = collapsed(String(slice))
            guard !cleaned.isEmpty else { continue }
            let tag = prefix(cleaned, maxTagLength)
            let key = fold(tag)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            result.append(tag)
            if result.count >= maxTagsPerScenario { break }
        }
        return result
    }

    static func tags(from text: String) -> [String] {
        tags(text.components(separatedBy: CharacterSet(charactersIn: ",;\r\n")))
    }

    /// Recherche multi-mots insensible à la casse et aux accents (comme Audience).
    static func matchesQuery(_ query: String, in fields: [String]) -> Bool {
        let folded = fold(query)
        guard !folded.isEmpty else { return true }
        let haystack = fold(fields.joined(separator: " "))
        return folded.split(separator: " ").allSatisfy { haystack.contains($0) }
    }
}

enum OrganizationError: LocalizedError, Equatable {
    case emptyFolderName
    case duplicateFolderName
    case folderNotFound

    var errorDescription: String? {
        switch self {
        case .emptyFolderName: L10n.tr("Saisissez un nom de dossier.")
        case .duplicateFolderName: L10n.tr("Un dossier porte déjà ce nom.")
        case .folderNotFound: L10n.tr("Dossier introuvable.")
        }
    }
}

enum LibrarySidebarItem: Hashable, Sendable {
    case all, favorites, shared
    case folder(String)
    case tag(String)

    var symbol: String {
        switch self {
        case .all: "square.stack"
        case .favorites: "star"
        case .shared: "person.2"
        case .folder: "folder.fill"
        case .tag: "number"
        }
    }
}

enum LibraryDateFilter: String, CaseIterable, Identifiable, Sendable {
    case all, today, week, month, year, older
    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: L10n.tr("Toutes les dates")
        case .today: L10n.tr("Modifiés aujourd’hui")
        case .week: L10n.tr("7 derniers jours")
        case .month: L10n.tr("30 derniers jours")
        case .year: L10n.tr("Cette année")
        case .older: L10n.tr("Plus de 30 jours")
        }
    }

    func matches(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> Bool {
        if self == .all { return true }
        guard date > .distantPast else { return false }
        switch self {
        case .all: return true
        case .today: return calendar.isDate(date, inSameDayAs: now)
        case .week:
            guard let cutoff = calendar.date(byAdding: .day, value: -7, to: now) else { return true }
            return date >= cutoff
        case .month:
            guard let cutoff = calendar.date(byAdding: .day, value: -30, to: now) else { return true }
            return date >= cutoff
        case .year:
            guard let start = calendar.dateInterval(of: .year, for: now)?.start else { return true }
            return date >= start
        case .older:
            guard let cutoff = calendar.date(byAdding: .day, value: -30, to: now) else { return true }
            return date < cutoff
        }
    }
}

enum LibrarySortOrder: String, CaseIterable, Identifiable, Sendable {
    case recent, oldest, title
    var id: String { rawValue }

    var label: String {
        switch self {
        case .recent: L10n.tr("Plus récents")
        case .oldest: L10n.tr("Plus anciens")
        case .title: L10n.tr("Titre A → Z")
        }
    }
}

// MARK: - Modèles persistés

struct FolderSyncState: Codable, Equatable, Sendable {
    var name: String
    var color: FolderColor

    init(name: String, color: FolderColor) {
        self.name = OrganizationText.folderName(name)
        self.color = color
    }
}

struct ScenarioOrgFolder: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var name: String
    var color: FolderColor
    var remoteID: Int?
    var accountKey: String?
    var synced: FolderSyncState?
    var pendingDeletion: Bool

    init(id: String = UUID().uuidString, name: String, color: FolderColor = .slate,
         remoteID: Int? = nil, accountKey: String? = nil, synced: FolderSyncState? = nil, pendingDeletion: Bool = false) {
        self.id = id
        self.name = OrganizationText.folderName(name)
        self.color = color
        self.remoteID = remoteID
        self.accountKey = accountKey
        self.synced = synced
        self.pendingDeletion = pendingDeletion
    }

    var state: FolderSyncState { FolderSyncState(name: name, color: color) }
}

struct ItemOrganization: Codable, Equatable, Sendable {
    var folderID: String?
    var isFavorite: Bool
    var tags: [String]

    init(folderID: String? = nil, isFavorite: Bool = false, tags: [String] = []) {
        self.folderID = (folderID?.isEmpty == true) ? nil : folderID
        self.isFavorite = isFavorite
        self.tags = OrganizationText.tags(tags)
    }

    var isEmpty: Bool { folderID == nil && !isFavorite && tags.isEmpty }
}

struct RemoteItemOrganization: Codable, Equatable, Sendable {
    var folderId: Int?
    var isFavorite: Bool
    var tags: [String]

    init(folderId: Int? = nil, isFavorite: Bool = false, tags: [String] = []) {
        self.folderId = (folderId ?? 0) > 0 ? folderId : nil
        self.isFavorite = isFavorite
        self.tags = OrganizationText.tags(tags)
    }

    init(summary: SiteDesignSummary) {
        self.init(folderId: summary.folderId, isFavorite: summary.isFavorite ?? false, tags: summary.tags ?? [])
    }

    var isEmpty: Bool { folderId == nil && !isFavorite && tags.isEmpty }
}

struct OrganizationArchive: Codable, Equatable, Sendable {
    var version: Int = 1
    var folders: [String: ScenarioOrgFolder] = [:]
    var items: [String: ItemOrganization] = [:]
    var syncBases: [String: RemoteItemOrganization] = [:]
}

// MARK: - Décision à trois voies (inspirée d’Audience)

enum OrganizationSyncDecision: Equatable, Sendable {
    case same, pull, push

    static func decide<Value: Equatable>(local: Value, remote: Value, base: Value?,
                                         localIsEmpty: Bool = false, remoteIsEmpty: Bool = false) -> Self {
        if local == remote { return .same }
        guard let base else { return !localIsEmpty && remoteIsEmpty ? .push : .pull }
        return local == base ? .pull : .push
    }
}

// MARK: - Persistance locale et synchronisation avec le compte

@MainActor
final class OrganizationStore: ObservableObject {
    static let shared = OrganizationStore()

    @Published private(set) var archive: OrganizationArchive
    @Published private(set) var syncing = false
    /// Appelé après une modification locale pour programmer une synchronisation si un compte est connecté.
    var onLocalChange: (() -> Void)?

    private let fileURL: URL
    private var cachedVisibleFolders: (accountKey: String?, folders: [ScenarioOrgFolder])?
    private var deferringSyncDiskWrites = false
    private var syncArchiveDirty = false

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let root = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                     appropriateFor: nil, create: true))
                ?? FileManager.default.temporaryDirectory
            self.fileURL = root.appendingPathComponent("Scenarisation/organization.json")
        }
        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode(OrganizationArchive.self, from: data) {
            self.archive = decoded
        } else {
            self.archive = OrganizationArchive()
        }
    }

    // MARK: Clés canoniques des scénarios

    static func remoteKey(accountKey: String, remoteID: Int) -> String {
        "remote:\(accountKey):\(remoteID)"
    }

    static func syncKey(accountKey: String, id: UUID) -> String {
        "sync:\(accountKey):\(id.uuidString.lowercased())"
    }

    static func fileKey(for url: URL, root: URL? = ScenarioFolder.current) -> String {
        let std = url.standardizedFileURL.path
        if let rootPath = root?.standardizedFileURL.path {
            let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
            if std.hasPrefix(prefix) {
                return "file:rel:\(String(std.dropFirst(prefix.count)))"
            }
        }
        return "file:\(std)"
    }

    static func keys(remoteID: Int?, syncIdentity: SyncDocumentIdentity?, fileURL: URL?,
                     accountKey: String?, root: URL? = ScenarioFolder.current) -> (primary: String, fallbacks: [String]) {
        var ordered: [String] = []
        if let remoteID, let accountKey = syncIdentity?.accountKey ?? accountKey {
            ordered.append(remoteKey(accountKey: accountKey, remoteID: remoteID))
        }
        if let syncIdentity {
            ordered.append(syncKey(accountKey: syncIdentity.accountKey, id: syncIdentity.id))
        }
        if let fileURL {
            ordered.append(fileKey(for: fileURL, root: root))
        }
        let primary = ordered.first ?? "file:unknown"
        return (primary, Array(ordered.dropFirst()))
    }

    // MARK: Lecture

    func visibleFolders(for accountKey: String?) -> [ScenarioOrgFolder] {
        if let cached = cachedVisibleFolders, cached.accountKey == accountKey { return cached.folders }
        let sorted = archive.folders.values
            .filter { !$0.pendingDeletion && ($0.accountKey == nil || $0.accountKey == accountKey) }
            .sorted { lhs, rhs in
                let a = OrganizationText.fold(lhs.name)
                let b = OrganizationText.fold(rhs.name)
                if a != b { return a < b }
                return lhs.id < rhs.id
            }
        cachedVisibleFolders = (accountKey, sorted)
        return sorted
    }

    func folder(id: String?) -> ScenarioOrgFolder? {
        guard let id, let folder = archive.folders[id], !folder.pendingDeletion else { return nil }
        return folder
    }

    func folder(remoteID: Int, accountKey: String) -> ScenarioOrgFolder? {
        archive.folders.values.first { $0.remoteID == remoteID && $0.accountKey == accountKey && !$0.pendingDeletion }
    }

    func organization(for key: String, fallbacks: [String] = []) -> ItemOrganization {
        if let direct = archive.items[key] { return sanitized(direct) }
        for fallback in fallbacks {
            if let existing = archive.items[fallback] { return sanitized(existing) }
        }
        return ItemOrganization()
    }

    private func sanitized(_ value: ItemOrganization) -> ItemOrganization {
        var copy = value
        if let fid = copy.folderID, folder(id: fid) == nil { copy.folderID = nil }
        return copy
    }

    func allTags(for items: [(primary: String, fallbacks: [String])]) -> [(tag: String, count: Int)] {
        var byKey: [String: (label: String, count: Int)] = [:]
        for item in items {
            let org = organization(for: item.primary, fallbacks: item.fallbacks)
            for tag in org.tags {
                let folded = OrganizationText.fold(tag)
                guard !folded.isEmpty else { continue }
                if var entry = byKey[folded] {
                    entry.count += 1
                    byKey[folded] = entry
                } else {
                    byKey[folded] = (tag, 1)
                }
            }
        }
        return byKey.values
            .sorted {
                if $0.count != $1.count { return $0.count > $1.count }
                return $0.label.localizedStandardCompare($1.label) == .orderedAscending
            }
            .map { ($0.label, $0.count) }
    }

    // MARK: Promotion de clés (fichier local -> synchronisation -> identifiant distant)

    func promoteKey(from oldKey: String, to newKey: String) {
        guard oldKey != newKey, let existing = archive.items[oldKey] else { return }
        var next = archive
        if let target = next.items[newKey], !target.isEmpty {
            // Fusion douce : conserve le dossier cible ou l’ancien, unit favori et étiquettes.
            next.items[newKey] = ItemOrganization(
                folderID: target.folderID ?? existing.folderID,
                isFavorite: target.isFavorite || existing.isFavorite,
                tags: OrganizationText.tags(target.tags + existing.tags)
            )
        } else {
            next.items[newKey] = existing
        }
        next.items.removeValue(forKey: oldKey)
        commit(next, notify: false)
    }

    // MARK: Dossiers

    @discardableResult
    func createFolder(name rawName: String, color: FolderColor = .slate,
                      accountKey: String? = nil, autoNumber: Bool = false) throws -> ScenarioOrgFolder {
        let baseName = OrganizationText.folderName(rawName, allowDefault: autoNumber)
        guard !baseName.isEmpty else { throw OrganizationError.emptyFolderName }
        let existing = visibleFolders(for: accountKey)
        var finalName = baseName
        if existing.contains(where: { OrganizationText.matches($0.name, finalName) }) {
            guard autoNumber else { throw OrganizationError.duplicateFolderName }
            var index = 2
            while existing.contains(where: { OrganizationText.matches($0.name, finalName) }) {
                finalName = "\(baseName) \(index)"
                index += 1
            }
        }
        let folder = ScenarioOrgFolder(name: finalName, color: color, accountKey: accountKey)
        var next = archive
        next.folders[folder.id] = folder
        commit(next, notify: true)
        return folder
    }

    func renameFolder(_ id: String, to rawName: String, accountKey: String? = nil) throws {
        guard var current = archive.folders[id], !current.pendingDeletion else { throw OrganizationError.folderNotFound }
        let nextName = OrganizationText.folderName(rawName, allowDefault: false)
        guard !nextName.isEmpty else { throw OrganizationError.emptyFolderName }
        let others = visibleFolders(for: accountKey ?? current.accountKey).filter { $0.id != id }
        guard !others.contains(where: { OrganizationText.matches($0.name, nextName) }) else {
            throw OrganizationError.duplicateFolderName
        }
        guard current.name != nextName else { return }
        current.name = nextName
        var next = archive
        next.folders[id] = current
        commit(next, notify: true)
    }

    func setFolderColor(_ id: String, to color: FolderColor) {
        guard var current = archive.folders[id], !current.pendingDeletion, current.color != color else { return }
        current.color = color
        var next = archive
        next.folders[id] = current
        commit(next, notify: true)
    }

    func deleteFolder(_ id: String) {
        guard var current = archive.folders[id] else { return }
        var next = archive
        for (key, item) in next.items where item.folderID == id {
            var updated = item
            updated.folderID = nil
            if updated.isEmpty { next.items.removeValue(forKey: key) } else { next.items[key] = updated }
        }
        if current.remoteID != nil {
            current.pendingDeletion = true
            next.folders[id] = current
        } else {
            next.folders.removeValue(forKey: id)
        }
        commit(next, notify: true)
    }

    // MARK: Favoris, déplacements, étiquettes

    func setOrganization(_ value: ItemOrganization, for key: String, removingFallbacks fallbacks: [String] = []) {
        let cleaned = sanitized(value)
        var next = archive
        for fallback in fallbacks where fallback != key { next.items.removeValue(forKey: fallback) }
        if cleaned.isEmpty { next.items.removeValue(forKey: key) } else { next.items[key] = cleaned }
        guard next != archive else { return }
        commit(next, notify: true)
    }

    func toggleFavorite(for key: String, fallbacks: [String] = []) {
        var current = organization(for: key, fallbacks: fallbacks)
        current.isFavorite.toggle()
        setOrganization(current, for: key, removingFallbacks: fallbacks)
    }

    func setFavorite(_ favorite: Bool, for key: String, fallbacks: [String] = []) {
        var current = organization(for: key, fallbacks: fallbacks)
        current.isFavorite = favorite
        setOrganization(current, for: key, removingFallbacks: fallbacks)
    }

    func move(_ key: String, fallbacks: [String] = [], to folderID: String?) {
        var current = organization(for: key, fallbacks: fallbacks)
        current.folderID = folderID
        setOrganization(current, for: key, removingFallbacks: fallbacks)
    }

    func setTags(_ tags: [String], for key: String, fallbacks: [String] = []) {
        var current = organization(for: key, fallbacks: fallbacks)
        current.tags = OrganizationText.tags(tags)
        setOrganization(current, for: key, removingFallbacks: fallbacks)
    }

    func addTag(_ rawTag: String, to key: String, fallbacks: [String] = []) {
        var current = organization(for: key, fallbacks: fallbacks)
        current.tags = OrganizationText.tags(current.tags + OrganizationText.tags(from: rawTag))
        setOrganization(current, for: key, removingFallbacks: fallbacks)
    }

    func removeTag(_ tag: String, from key: String, fallbacks: [String] = []) {
        var current = organization(for: key, fallbacks: fallbacks)
        current.tags = current.tags.filter { !OrganizationText.matches($0, tag) }
        setOrganization(current, for: key, removingFallbacks: fallbacks)
    }

    // MARK: Synchronisation bidirectionnelle avec scenarisation.eu

    func synchronize(accountKey: String, items: [SiteDesignSummary], remoteFolders: [SiteRemoteFolder],
                     service: any SiteSyncService) async {
        guard !syncing else { return }
        syncing = true
        deferringSyncDiskWrites = true
        syncArchiveDirty = false
        defer {
            deferringSyncDiskWrites = false
            if syncArchiveDirty {
                syncArchiveDirty = false
                saveToDisk(archive)
            }
            syncing = false
        }

        // 1. Dossiers : suppressions locales en attente -> dossiers distants -> nouveaux dossiers locaux.
        let mine = archive.folders.values.filter { $0.accountKey == accountKey || $0.accountKey == nil }
        var deletedRemotely = Set<Int>()

        for local in mine where local.pendingDeletion {
            if let remoteID = local.remoteID, remoteFolders.contains(where: { $0.id == remoteID }) {
                do {
                    _ = try await service.organize(SiteOrganizationRequest(action: "delete_folder", id: remoteID))
                    deletedRemotely.insert(remoteID)
                } catch { continue }
            }
            removeLocalFolder(local.id)
        }

        for remote in remoteFolders where !deletedRemotely.contains(remote.id) {
            let remoteState = FolderSyncState(name: remote.name, color: FolderColor(key: remote.color))
            if let existing = archive.folders.values.first(where: { $0.remoteID == remote.id && $0.accountKey == accountKey }) {
                guard !existing.pendingDeletion else { continue }
                switch OrganizationSyncDecision.decide(local: existing.state, remote: remoteState, base: existing.synced) {
                case .same:
                    if existing.synced != remoteState { updateFolder(existing.id) { $0.synced = remoteState } }
                case .pull:
                    updateFolder(existing.id) { $0.name = remoteState.name; $0.color = remoteState.color; $0.synced = remoteState }
                case .push:
                    do {
                        let response = try await service.organize(SiteOrganizationRequest(
                            action: "update_folder", id: remote.id, name: existing.state.name, color: existing.state.color.rawValue))
                        let applied = response.folder.map { FolderSyncState(name: $0.name, color: FolderColor(key: $0.color)) } ?? existing.state
                        updateFolder(existing.id) { $0.name = applied.name; $0.color = applied.color; $0.synced = applied }
                    } catch {}
                }
            } else if let matchedByName = archive.folders.values.first(where: {
                !$0.pendingDeletion && $0.remoteID == nil && ($0.accountKey == nil || $0.accountKey == accountKey)
                    && OrganizationText.matches($0.name, remote.name)
            }) {
                // Même nom créé des deux côtés avant première synchro : on relie sans créer de doublon.
                updateFolder(matchedByName.id) {
                    $0.remoteID = remote.id; $0.accountKey = accountKey
                    $0.name = remoteState.name; $0.color = remoteState.color; $0.synced = remoteState
                }
            } else {
                let pulled = ScenarioOrgFolder(name: remoteState.name, color: remoteState.color,
                                               remoteID: remote.id, accountKey: accountKey, synced: remoteState)
                var next = archive
                next.folders[pulled.id] = pulled
                commit(next, notify: false)
            }
        }

        let currentMine = archive.folders.values.filter { !$0.pendingDeletion && ($0.accountKey == accountKey || $0.accountKey == nil) }
        for local in currentMine {
            if let remoteID = local.remoteID {
                if local.accountKey == accountKey && !remoteFolders.contains(where: { $0.id == remoteID }) {
                    removeLocalFolder(local.id) // Supprimé sur le site.
                }
                continue
            }
            do {
                let response = try await service.organize(SiteOrganizationRequest(
                    action: "create_folder", name: local.state.name, color: local.state.color.rawValue, autoNumber: true))
                guard let created = response.folder, created.id > 0 else { continue }
                let synced = FolderSyncState(name: created.name, color: FolderColor(key: created.color))
                updateFolder(local.id) {
                    $0.remoteID = created.id; $0.accountKey = accountKey
                    $0.name = synced.name; $0.color = synced.color; $0.synced = synced
                }
            } catch {}
        }

        // 2. Scénarios : dossier, favori et étiquettes (regroupe les mises à jour locales en une seule publication).
        var batch = archive
        var batchDirty = false
        func flushBatch() {
            guard batchDirty else { return }
            batchDirty = false
            commit(batch, notify: false)
        }
        for summary in items {
            try? Task.checkCancellation()
            let key = Self.remoteKey(accountKey: accountKey, remoteID: summary.id)
            let localItem: ItemOrganization = {
                var item = batch.items[key] ?? ItemOrganization()
                if let fid = item.folderID, batch.folders[fid]?.pendingDeletion != false { item.folderID = nil }
                return item
            }()
            var remoteFolderID: Int? = nil
            if let localFolderID = localItem.folderID,
               let folder = batch.folders[localFolderID], !folder.pendingDeletion {
                guard let remoteID = folder.remoteID else { continue }
                remoteFolderID = remoteID
            }
            let localRemote = RemoteItemOrganization(folderId: remoteFolderID, isFavorite: localItem.isFavorite, tags: localItem.tags)
            let remoteValue = RemoteItemOrganization(summary: summary)
            // Ne pas effacer un dossier distant que l’app n’a pas encore réussi à récupérer.
            if let remoteFolderID = remoteValue.folderId,
               !batch.folders.values.contains(where: { $0.remoteID == remoteFolderID && $0.accountKey == accountKey && !$0.pendingDeletion }) {
                continue
            }
            let base = batch.syncBases[key]
            switch OrganizationSyncDecision.decide(local: localRemote, remote: remoteValue, base: base,
                                                   localIsEmpty: localRemote.isEmpty, remoteIsEmpty: remoteValue.isEmpty) {
            case .same:
                if base != remoteValue { batch.syncBases[key] = remoteValue; batchDirty = true }
            case .pull:
                let mappedFolder = remoteValue.folderId.flatMap { rid in
                    batch.folders.values.first { $0.remoteID == rid && $0.accountKey == accountKey && !$0.pendingDeletion }?.id
                }
                let pulled = ItemOrganization(folderID: mappedFolder, isFavorite: remoteValue.isFavorite, tags: remoteValue.tags)
                if pulled.isEmpty { batch.items.removeValue(forKey: key) } else { batch.items[key] = pulled }
                batch.syncBases[key] = remoteValue
                batchDirty = true
            case .push:
                flushBatch()
                do {
                    var req = SiteOrganizationRequest(action: "set_organization", designId: summary.id)
                    req.folderId = localRemote.folderId
                    req.includeFolderId = true
                    req.favorite = localRemote.isFavorite
                    req.tags = localRemote.tags
                    let response = try await service.organize(req)
                    let confirmed = response.organization.map {
                        RemoteItemOrganization(folderId: $0.folderId, isFavorite: $0.isFavorite ?? localRemote.isFavorite,
                                               tags: $0.tags ?? localRemote.tags)
                    } ?? localRemote
                    setSyncBase(confirmed, for: key)
                    batch = archive
                } catch {}
            }
        }
        flushBatch()
    }

    private func updateFolder(_ id: String, _ mutate: (inout ScenarioOrgFolder) -> Void) {
        guard var folder = archive.folders[id] else { return }
        mutate(&folder)
        var next = archive
        next.folders[id] = folder
        commit(next, notify: false)
    }

    private func removeLocalFolder(_ id: String) {
        var next = archive
        next.folders.removeValue(forKey: id)
        for (key, item) in next.items where item.folderID == id {
            var updated = item
            updated.folderID = nil
            if updated.isEmpty { next.items.removeValue(forKey: key) } else { next.items[key] = updated }
        }
        commit(next, notify: false)
    }

    private func setSyncBase(_ value: RemoteItemOrganization, for key: String) {
        var next = archive
        next.syncBases[key] = value
        commit(next, notify: false)
    }

    private func commit(_ next: OrganizationArchive, notify: Bool) {
        archive = next
        cachedVisibleFolders = nil
        if deferringSyncDiskWrites && !notify {
            syncArchiveDirty = true
        } else {
            saveToDisk(next)
        }
        if notify { onLocalChange?() }
    }

    private func saveToDisk(_ archive: OrganizationArchive) {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(archive)
            try data.write(to: fileURL, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        } catch {}
    }
}
