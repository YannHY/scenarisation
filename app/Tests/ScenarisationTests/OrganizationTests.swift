import Foundation
import Testing
@testable import Scenarisation

@Suite("Classement des scénarios (dossiers, étiquettes, favoris, filtres et synchro)")
struct OrganizationTests {

    @Test func normalizationIsCaseAndAccentInsensitive() {
        #expect(OrganizationText.matches("Évaluation", "evaluation"))
        #expect(OrganizationText.matches("  Histoire  3e ", "histoire 3e"))
        #expect(OrganizationText.tags(["#Histoire", "histoire", "Évaluation", "evaluation", "  3e  "])
                == ["Histoire", "Évaluation", "3e"])
        #expect(OrganizationText.tags(from: "maths, Géométrie; géométrie\nTP")
                == ["maths", "Géométrie", "TP"])
        #expect(OrganizationText.tags((1...20).map { "tag-\($0)" }).count == OrganizationText.maxTagsPerScenario)
        #expect(OrganizationText.matchesQuery("revolution 3e", in: ["La Révolution française", "Classe de 3e"]))
        #expect(!OrganizationText.matchesQuery("revolution physique", in: ["La Révolution française", "Classe de 3e"]))
    }

    @Test func dateFiltersEvaluatePeriodsAccurately() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12))!
        let today = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 8))!
        let threeDaysAgo = calendar.date(byAdding: .day, value: -3, to: now)!
        let twentyDaysAgo = calendar.date(byAdding: .day, value: -20, to: now)!
        let twoMonthsAgo = calendar.date(byAdding: .day, value: -60, to: now)!
        let lastYear = calendar.date(from: DateComponents(year: 2025, month: 11, day: 1))!

        #expect(LibraryDateFilter.today.matches(today, now: now, calendar: calendar))
        #expect(!LibraryDateFilter.today.matches(threeDaysAgo, now: now, calendar: calendar))

        #expect(LibraryDateFilter.week.matches(threeDaysAgo, now: now, calendar: calendar))
        #expect(!LibraryDateFilter.week.matches(twentyDaysAgo, now: now, calendar: calendar))

        #expect(LibraryDateFilter.month.matches(twentyDaysAgo, now: now, calendar: calendar))
        #expect(!LibraryDateFilter.month.matches(twoMonthsAgo, now: now, calendar: calendar))

        #expect(LibraryDateFilter.year.matches(twoMonthsAgo, now: now, calendar: calendar))
        #expect(!LibraryDateFilter.year.matches(lastYear, now: now, calendar: calendar))

        #expect(LibraryDateFilter.older.matches(twoMonthsAgo, now: now, calendar: calendar))
        #expect(!LibraryDateFilter.older.matches(twentyDaysAgo, now: now, calendar: calendar))
    }

    @Test @MainActor func localPersistenceFoldersAndKeyPromotion() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("scenarisation-org-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("organization.json")

        let store = OrganizationStore(fileURL: file)
        let folder = try store.createFolder(name: "Histoire", color: .teal)
        #expect(throws: OrganizationError.duplicateFolderName) {
            try store.createFolder(name: "histoiré")
        }
        try store.renameFolder(folder.id, to: "Histoire-Géo")
        store.setFolderColor(folder.id, to: .amber)

        let fileKey = "file:rel:Cours.json"
        store.move(fileKey, to: folder.id)
        store.setFavorite(true, for: fileKey)
        store.setTags(["#3e", "Évaluation", "evaluation"], for: fileKey)

        // Promotion de la clé lors de la liaison au compte
        let syncKey = OrganizationStore.syncKey(accountKey: "acct", id: UUID())
        store.promoteKey(from: fileKey, to: syncKey)
        #expect(store.organization(for: fileKey).isEmpty)
        let promoted = store.organization(for: syncKey)
        #expect(promoted.folderID == folder.id)
        #expect(promoted.isFavorite == true)
        #expect(promoted.tags == ["3e", "Évaluation"])

        // Relecture depuis le disque
        let reloaded = OrganizationStore(fileURL: file)
        #expect(reloaded.folder(id: folder.id)?.name == "Histoire-Géo")
        #expect(reloaded.folder(id: folder.id)?.color == .amber)
        #expect(reloaded.organization(for: syncKey) == promoted)

        // Supprimer un dossier conserve le favori et les étiquettes
        reloaded.deleteFolder(folder.id)
        #expect(reloaded.folder(id: folder.id) == nil)
        let afterDelete = reloaded.organization(for: syncKey)
        #expect(afterDelete.folderID == nil)
        #expect(afterDelete.isFavorite == true)
        #expect(afterDelete.tags == ["3e", "Évaluation"])
    }

    @Test @MainActor func bidirectionalSyncWithSiteService() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("scenarisation-org-sync-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = OrganizationStore(fileURL: dir.appendingPathComponent("org.json"))
        let server = FakeSiteService()
        await server.enableOrganization()
        let remoteFolder = await server.seedFolder(name: "Français", color: "rose")
        await server.seedOrganization(designID: 1, folderId: remoteFolder.id, isFavorite: true, tags: ["Théâtre", "4e"])

        let account = SiteSyncAccount(key: "acct-test", label: "Test")
        let workspace = try SiteSyncWorkspace(account: account, service: server, disk: nil, organization: store)

        // 1. Premier refresh : récupère dossier, favori et étiquettes du site
        try await workspace.refresh()
        let pulledFolder = try #require(store.folder(remoteID: remoteFolder.id, accountKey: account.key))
        #expect(pulledFolder.name == "Français")
        #expect(pulledFolder.color == .rose)
        let key1 = OrganizationStore.remoteKey(accountKey: account.key, remoteID: 1)
        let org1 = store.organization(for: key1)
        #expect(org1.folderID == pulledFolder.id)
        #expect(org1.isFavorite == true)
        #expect(org1.tags == ["Théâtre", "4e"])

        // 2. Modifications locales (nouveau dossier + classement du scénario 2) poussées au site
        let localFolder = try store.createFolder(name: "Sciences", color: .green, accountKey: account.key)
        let key2 = OrganizationStore.remoteKey(accountKey: account.key, remoteID: 2)
        store.move(key2, to: localFolder.id)
        store.setFavorite(true, for: key2)
        store.setTags(["Expérience"], for: key2)

        try await workspace.refresh()
        let remoteFolders = await server.remoteFolders()
        let pushedFolder = try #require(remoteFolders.first { $0.name == "Sciences" })
        #expect(pushedFolder.color == "green")
        let pushedOrg2 = try #require(await server.remoteOrganization(for: 2))
        #expect(pushedOrg2.folderId == pushedFolder.id)
        #expect(pushedOrg2.isFavorite == true)
        #expect(pushedOrg2.tags == ["Expérience"])

        // 3. Suppression locale d’un dossier synchronisé propagée sur le site
        store.deleteFolder(pulledFolder.id)
        try await workspace.refresh()
        let remainingFolders = await server.remoteFolders()
        #expect(!remainingFolders.contains { $0.id == remoteFolder.id })
        #expect(store.organization(for: key1).folderID == nil)
        #expect(store.organization(for: key1).isFavorite == true)
    }
}
