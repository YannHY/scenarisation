import Foundation

@MainActor
final class AIAccountConnections: ObservableObject {
    static let shared = AIAccountConnections()
    @Published private(set) var busy = false
    @Published private(set) var message: String?
    @Published private(set) var failure = false
    @Published private(set) var claudeAccount: ClaudeCodeAccount?
    @Published private(set) var connectedSubscriptions: Set<AIProvider> = []
    private var task: Task<Void, Never>?
    /// Dernière opération annulée, peut-être encore en train de se refermer.
    private var finishing: Task<Void, Never>?
    private var requestID = UUID()
    private var operationAccount: String?
    private let chatgpt: ChatGPTAuth

    init(chatgpt: ChatGPTAuth = .shared) { self.chatgpt = chatgpt }

    func prepare(_ settings: AISettingsStore) {
        if busy && operationAccount == settings.configuration.credentialAccount { return }
        cancel(); message = nil; failure = false
        let provider = settings.configuration.service
        guard provider.isAccountConnection else { return }
        if provider == .chatgpt, chatgpt.activeAccount?.canUsePlan != true { return }
        if provider == .claude, !settings.claudeEnabled { return }
        if provider.usesACP, !settings.subscriptionServices.contains(provider) { return }
        perform(settings) { try await self.loadModels(settings) }
    }

    func connect(_ settings: AISettingsStore, newChatGPTAccount: Bool = false) {
        perform(settings) {
            switch settings.configuration.service {
            case .chatgpt:
                if newChatGPTAccount || self.chatgpt.activeAccount?.canUsePlan != true {
                    try await self.chatgpt.signIn(useSavedAccount: !newChatGPTAccount,
                        reconsent: !newChatGPTAccount && self.chatgpt.activeAccount?.connected == true)
                    try Task.checkCancellation()
                    settings.resetModels()
                }
                if self.chatgpt.activeAccount?.canUsePlan == true { try await self.loadModels(settings) }
                else { self.message = L10n.tr("Compte connecté. Autorisez l’utilisation de votre abonnement pour activer l’assistant.") }
            case .claude:
                if !settings.claudeEnabled || self.claudeAccount == nil {
                    if let existing = try? await ClaudeCodeClient.account() { self.claudeAccount = existing }
                    else { self.claudeAccount = try await ClaudeCodeClient.signIn() }
                    try Task.checkCancellation()
                    settings.enableClaude(true)
                }
                try await self.loadModels(settings)
            case .antigravity, .grok:
                try await self.loadSubscriptionModels(settings, signIn: !self.connectedSubscriptions.contains(settings.configuration.service))
            default: break
            }
        }
    }

    func selectChatGPTAccount(_ id: String, settings: AISettingsStore) {
        perform(settings) {
            try self.chatgpt.selectAccount(id)
            settings.resetModels()
            if self.chatgpt.activeAccount?.canUsePlan == true { try await self.loadModels(settings) }
        }
    }

    func disconnect(_ settings: AISettingsStore) {
        let source = settings.configuration
        perform(settings) {
            if source.service == .chatgpt {
                self.message = try await self.chatgpt.signOut() ?? L10n.tr("Compte ChatGPT déconnecté.")
                try Task.checkCancellation()
                guard source.credentialAccount == settings.configuration.credentialAccount else { return }
                settings.resetModels()
            } else if source.service == .claude {
                settings.enableClaude(false); self.claudeAccount = nil
                self.message = L10n.tr("Compte retiré de l’application. Votre connexion dans Claude Code est conservée.")
            } else if source.service.usesACP {
                settings.enableSubscription(source.service, enabled: false)
                self.connectedSubscriptions.remove(source.service)
                self.message = L10n.fmt("Compte retiré de l’application. Votre connexion dans %@ est conservée.", source.service.cliName)
            }
        }
    }

    private func loadModels(_ settings: AISettingsStore) async throws {
        let source = settings.configuration
        if source.service.usesACP {
            try await loadSubscriptionModels(settings)
            return
        }
        if source.service == .chatgpt {
            let token = try await chatgpt.bearerToken()
            let models = try await ChatGPTAPI.models(token: token)
            try Task.checkCancellation()
            settings.acceptModels(models, for: source)
            if !models.contains(where: { $0.id == settings.configuration.model }) {
                settings.selectModel(models.first?.id ?? "")
            }
            message = models.isEmpty ? L10n.tr("Aucun modèle disponible pour ce compte ChatGPT.") : L10n.tr("ChatGPT est prêt. Votre abonnement est utilisé.")
        } else if source.service == .claude {
            guard let account = try await ClaudeCodeClient.account() else {
                claudeAccount = nil
                throw ScenarioError.invalid(L10n.tr("Reconnectez votre compte dans Claude Code."))
            }
            try Task.checkCancellation()
            claudeAccount = account
            settings.acceptModels([
                AIModel(id: "sonnet", name: "Sonnet"), AIModel(id: "opus", name: "Opus"), AIModel(id: "haiku", name: "Haiku")
            ], for: source)
            if settings.configuration.model.isEmpty { settings.selectModel("sonnet") }
            message = L10n.tr("Claude est prêt avec votre compte Claude Code.")
        }
    }

    private func loadSubscriptionModels(_ settings: AISettingsStore, signIn: Bool = false) async throws {
        let source = settings.configuration
        connectedSubscriptions.remove(source.service)
        let models = try await SubscriptionCLIClient.models(provider: source.service, signIn: signIn)
        try Task.checkCancellation()
        guard settings.configuration.credentialAccount == source.credentialAccount else { return }
        settings.enableSubscription(source.service, enabled: true)
        settings.acceptModels(models, for: source)
        if !models.contains(where: { $0.id == settings.configuration.model }) { settings.selectModel(models.first?.id ?? "") }
        connectedSubscriptions.insert(source.service)
        message = L10n.fmt("Compte connecté via %@. Les modèles et quotas dépendent de votre abonnement.", source.service.cliName)
    }

    private func perform(_ settings: AISettingsStore, operation: @escaping @MainActor () async throws -> Void) {
        cancel(); failure = false; message = nil; busy = true
        operationAccount = settings.configuration.credentialAccount
        let id = requestID
        let previous = finishing
        task = Task {
            defer { if requestID == id { busy = false; task = nil } }
            // Une opération annulée met quelques instants à se refermer (navigateur, révocation) :
            // la suivante l’attend au lieu d’échouer sur « connexion déjà en cours ».
            await previous?.value
            do { try Task.checkCancellation(); try await operation() }
            catch {
                guard requestID == id, !Task.isCancelled else { return }
                chatgpt.handleAPIError(error)
                failure = true; message = error.localizedDescription
            }
        }
    }

    func cancel() {
        requestID = UUID()
        if let task { task.cancel(); finishing = task }
        task = nil; busy = false
    }
}
