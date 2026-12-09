import SwiftUI
import Observation
#if os(macOS)
import AppKit
#endif

struct ChatEntry: Identifiable, Equatable {
    let id = UUID()
    let role: String
    let text: String
    var attachments: [String] = []

    /// Au-delà de ce seuil, la bulle affiche un aperçu replié pour éviter de mesurer des dizaines
    /// de milliers de caractères dans `Text` à chaque mise à jour du fil.
    static let collapseThreshold = 1_500
    static let previewLimit = 900

    var isLong: Bool { text.count > Self.collapseThreshold }

    func preview(limit: Int = Self.previewLimit) -> String {
        guard text.count > limit else { return text }
        let cutoff = text.index(text.startIndex, offsetBy: limit)
        let prefix = text[..<cutoff]
        if let boundary = prefix.lastIndex(where: { $0.isWhitespace || $0.isNewline }),
           text.distance(from: text.startIndex, to: boundary) > limit / 2 {
            return prefix[..<boundary].trimmingCharacters(in: .whitespacesAndNewlines) + "…"
        }
        return prefix.trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

/// Brouillon de saisie isolé de `AssistantView` : la frappe et le collage de longs textes ne
/// déclenchent ainsi aucun recalcul de l’en-tête ni de l’historique de conversation.
@MainActor @Observable
final class AssistantDraft {
    @ObservationIgnored var text = ""
    private(set) var hasText = false
    private(set) var revision = 0
    private(set) var focusRequest = 0

    func replace(_ value: String, focus: Bool = false) {
        text = value
        hasText = Self.containsVisibleText(value)
        revision &+= 1
        if focus { focusRequest &+= 1 }
    }

    func syncFromEditor(_ value: String) {
        text = value
        let nonEmpty = Self.containsVisibleText(value)
        if hasText != nonEmpty { hasText = nonEmpty }
    }

    func requestFocus() { focusRequest &+= 1 }

    var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private static func containsVisibleText(_ value: String) -> Bool {
        value.contains { !$0.isWhitespace && !$0.isNewline }
    }
}

@MainActor
final class AssistantModel: ObservableObject {
    typealias Responder = @MainActor (Scenario, [AssistantTurn], AIConfiguration, String,
                                      @escaping AssistantConversation.Progress) async throws -> AssistantReply
    typealias Credential = @MainActor (AIConfiguration) async throws -> String
    @Published var messages: [ChatEntry] = []
    @Published var proposal: Scenario?
    @Published var baseline: Scenario?
    @Published var busy = false
    /// Moments d’un plan en cours de rédaction, affichés pendant l’attente.
    @Published var progress = AssistantProgress()
    @Published var error: String?
    /// Documents joints au message en cours de rédaction.
    @Published var attachments: [AssistantDocument] = []
    private var task: Task<Void, Never>?
    private var requestID = UUID()
    private var history: [AssistantTurn] = []
    private let respond: Responder
    private let credential: Credential

    init(respond: Responder? = nil, credential: Credential? = nil) {
        self.respond = respond ?? { scenario, history, configuration, key, progress in
            try await AssistantConversation.reply(scenario: scenario, history: history,
                profile: AISettingsStore.shared.teacherProfile, configuration: configuration, key: key, progress: progress)
        }
        self.credential = credential ?? { try await AICredentials.read($0) }
    }

    /// Ajoute des fichiers à la prochaine demande. Les fichiers illisibles sont signalés sans bloquer les autres.
    func attach(_ urls: [URL]) {
        var failures: [String] = []
        var used = (history.flatMap { $0.documents ?? [] } + attachments).reduce(0) { $0 + $1.text.count }
        for url in urls {
            guard attachments.count < AssistantDocumentReader.maximumFiles else {
                failures.append(L10n.fmt("%lld documents au plus par message.", AssistantDocumentReader.maximumFiles)); break
            }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let document = try AssistantDocumentReader.read(url)
                guard used + document.text.count <= AssistantDocumentReader.totalLimit else {
                    failures.append(L10n.fmt("« %@ » dépasse la quantité de texte que l’assistant peut lire dans une conversation.", document.name))
                    continue
                }
                used += document.text.count
                attachments.append(document)
            } catch { failures.append(error.localizedDescription) }
        }
        error = failures.isEmpty ? nil : failures.joined(separator: "\n")
    }
    func removeAttachment(_ document: AssistantDocument) { attachments.removeAll { $0.id == document.id } }

    @discardableResult
    func send(_ prompt: String, scenario: Scenario, configuration: AIConfiguration) -> Task<Void, Never>? {
        var prompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !busy, !prompt.isEmpty || !attachments.isEmpty else { return nil }
        if let baseline, baseline != scenario {
            error = L10n.tr("Le scénario a changé. Écartez la proposition pour repartir de sa version actuelle.")
            return nil
        }
        if prompt.isEmpty { prompt = L10n.tr("Voici mes documents.") }
        let documents = attachments
        attachments = []
        let reference = proposal ?? scenario
        let source = baseline ?? scenario
        let conversation = history + [AssistantTurn(role: .user, content: prompt, documents: documents.isEmpty ? nil : documents)]
        messages.append(ChatEntry(role: "Vous", text: prompt, attachments: documents.map(\.name)))
        error = nil; busy = true; progress = AssistantProgress()
        let id = UUID(); requestID = id
        let chatgptClientID = configuration.service == .chatgpt ? ChatGPTAuth.shared.activeAccount?.id : nil
        task = Task {
            do {
                guard configuration.isReady else { throw ScenarioError.invalid(L10n.tr("Choisissez un modèle dans les réglages de l’assistant.")) }
                let key = try await credential(configuration)
                let result = try await respond(reference, conversation, configuration, key) { state in
                    guard self.requestID == id else { return }
                    self.progress = state
                }
                guard !Task.isCancelled, requestID == id else { return }
                if let proposed = result.proposal { proposal = proposed; baseline = source }
                history = conversation + [AssistantTurn(role: .assistant, content: result.message)]
                messages.append(ChatEntry(role: "Assistant", text: result.message))
                busy = false; task = nil; progress = AssistantProgress()
            } catch {
                guard requestID == id else { return }
                if configuration.service == .chatgpt { ChatGPTAuth.shared.handleAPIError(error, clientID: chatgptClientID) }
                busy = false; task = nil; progress = AssistantProgress()
                // Les documents restent joints pour réessayer sans les choisir de nouveau.
                if attachments.isEmpty { attachments = documents }
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
        return task
    }

    func cancel() {
        requestID = UUID(); task?.cancel(); task = nil; busy = false; progress = AssistantProgress()
        if proposal == nil { baseline = nil }
    }
    func discard() {
        cancel(); proposal = nil; baseline = nil; error = nil
        record(L10n.tr("Proposition écartée. Le scénario ouvert est conservé."))
    }
    func applied() {
        cancel(); proposal = nil; baseline = nil; error = nil
        record(L10n.tr("Proposition appliquée. Vous pouvez annuler avec ⌘Z."))
    }
    func newConversation() {
        cancel(); proposal = nil; baseline = nil; error = nil
        history = []; messages = []; attachments = []
    }
    func beginCreation() {
        guard messages.isEmpty, !busy else { return }
        record(AssistantPlanning.welcome(profile: AISettingsStore.shared.teacherProfile))
    }
    private func record(_ text: String) {
        messages.append(ChatEntry(role: "Assistant", text: text))
        history.append(AssistantTurn(role: .assistant, content: text))
    }
}

struct AssistantView: View {
    @ObservedObject var model: AssistantModel
    @Binding var scenario: Scenario
    var creationMode = false
    var onApplied: () -> Void = {}
    @ObservedObject private var settings = AISettingsStore.shared
    @ObservedObject private var chatgpt = ChatGPTAuth.shared
    @ObservedObject private var accounts = AIAccountConnections.shared
    @State private var draft = AssistantDraft()
    @State private var showSettings = false
    @State private var showReview = false
    @State private var preparedCreation = false
    @State private var showAttach = false

    private static var documentsPrompt: String {
        L10n.tr("Crée un scénario pédagogique complet à partir de mes documents : public, acquis d’apprentissage, moments, activités, durées et évaluations. Pose-moi d’abord les questions indispensables auxquelles mes documents ne répondent pas.")
    }

    private var configuration: AIConfiguration { settings.configuration }
    private var ready: Bool {
        guard configuration.isReady else { return false }
        if configuration.service == .chatgpt { return !chatgpt.signingIn && chatgpt.activeAccount?.canUsePlan == true }
        if configuration.service == .claude { return settings.claudeEnabled && accounts.claudeAccount != nil }
        if configuration.service.usesACP { return settings.subscriptionServices.contains(configuration.service) && accounts.connectedSubscriptions.contains(configuration.service) }
        return true
    }
    private var modelName: String { settings.models.first { $0.id == configuration.model }?.name ?? configuration.model }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().opacity(0.5)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if model.messages.isEmpty { emptyState }
                        ForEach(model.messages) { message in ChatBubble(message: message).id(message.id) }
                        // En création, le message d’accueil remplace l’état vide : la suggestion reste proposée
                        // jusqu’à la première demande.
                        if ready, !model.busy, !model.messages.isEmpty, !model.messages.contains(where: { $0.role == "Vous" }) {
                            documentsSuggestion
                        }
                        if model.busy { waiting.id(Self.waitingID) }
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: model.messages.count) { _, _ in
                    if let id = model.messages.last?.id { withAnimation(.smooth) { proxy.scrollTo(id, anchor: .bottom) } }
                }
                .onChange(of: model.progress.moments) { _, moments in
                    if !moments.isEmpty { withAnimation(.smooth) { proxy.scrollTo(Self.waitingID, anchor: .bottom) } }
                }
            }
            footer
        }
        .fileImporter(isPresented: $showAttach, allowedContentTypes: AssistantDocumentReader.contentTypes,
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): model.attach(urls); draft.requestFocus()
            case .failure(let error): model.error = error.localizedDescription
            }
        }
        .sheet(isPresented: $showSettings) {
            VStack(spacing: 0) {
                AISettingsView()
                HStack { Spacer(); Button(creationMode && ready ? L10n.tr("Commencer") : L10n.tr("Terminé")) { showSettings = false }.studioButtons() }
                    .padding([.horizontal, .bottom], 20)
            }
        }
        .sheet(isPresented: $showReview) {
            if let proposal = model.proposal {
                ProposalReview(current: scenario, proposed: proposal, stale: model.baseline.map { $0 != scenario } ?? false) {
                    if let baseline = model.baseline, baseline != scenario {
                        // Le scénario a changé depuis la demande (chez un collègue, par exemple) : seules les
                        // modifications proposées s’appliquent, sans effacer celles faites entre-temps.
                        scenario = ScenarioMerge.merge(base: baseline, local: proposal, remote: scenario,
                                                       keepLocalViewState: false).scenario
                    } else { scenario = proposal }
                    model.applied(); showReview = false; onApplied()
                }
            }
        }
        .task(id: configuration.service) {
            if configuration.service.isAccountConnection { accounts.prepare(settings) }
        }
        .task {
            guard creationMode, !preparedCreation else { return }
            preparedCreation = true
            // Returning to an existing chat must preserve its service choice.
            guard model.messages.isEmpty else { return }
            let available = settings.restoreForCreation(chatGPTAvailable: chatgpt.activeAccount?.canUsePlan == true)
            if available && ready { model.beginCreation(); draft.requestFocus() }
            if !available { showSettings = true }
        }
        .onChange(of: ready) { _, value in
            if !value && configuration.service.usesACP { model.cancel() }
            if value && creationMode { model.beginCreation(); draft.requestFocus() }
        }
        .onChange(of: configuration) { _, _ in model.cancel() }
        .onChange(of: chatgpt.signingIn) { _, signingIn in
            if signingIn && configuration.service == .chatgpt { model.cancel() }
        }
        .onChange(of: chatgpt.activeAccount) { previous, current in
            if configuration.service == .chatgpt && (previous?.id != current?.id || current?.connected != true) { model.cancel() }
        }
        .onChange(of: settings.claudeEnabled) { _, enabled in
            if !enabled && configuration.service == .claude { model.cancel() }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            FA(name: "wand", size: 14).foregroundStyle(.white).frame(width: 30, height: 30)
                .background(LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.7)], startPoint: .top, endPoint: .bottom),
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text("Assistant").font(.headline)
                Menu {
                    ForEach(settings.models) { item in
                        Button { settings.selectModel(item.id) } label: {
                            if item.id == configuration.model { Label(item.name ?? item.id, systemImage: "checkmark") }
                            else { Text(item.name ?? item.id) }
                        }
                    }
                    if ready && configuration.service.supportsEffort {
                        Divider()
                        Picker(selection: Binding(get: { configuration.effort }, set: { settings.selectEffort($0) })) {
                            ForEach(AIEffort.allCases) { Text($0.label).tag($0) }
                        } label: {
                            Text("Effort de réflexion : \(configuration.effort.shortLabel)")
                        }.pickerStyle(.menu)
                    }
                    let otherServices = settings.savedConfigurations.filter { $0.service != configuration.service }
                    if !otherServices.isEmpty {
                        Divider()
                        ForEach(otherServices, id: \.provider) { saved in
                            Button("\(saved.service.label) · \(saved.model)") { settings.selectProvider(saved.service) }
                        }
                    }
                    if !settings.models.isEmpty { Divider() }
                    Button("Choisir un service…") { showSettings = true }
                } label: {
                    Text(ready ? "\(configuration.service.label) · \(modelName)" : L10n.tr("Choisir un modèle…"))
                        .font(.caption).lineLimit(1)
                }
                .menuStyle(.borderlessButton).fixedSize(horizontal: false, vertical: true)
                .disabled(model.busy)
            }
            Spacer()
            IconButton(title: L10n.tr("Nouvelle conversation"), icon: "plus", size: 13) {
                model.newConversation()
                if creationMode && ready { model.beginCreation() }
                draft.replace("", focus: true)
            }
                .disabled(model.busy || (model.messages.isEmpty && model.attachments.isEmpty))
            IconButton(title: L10n.tr("Réglages de l’assistant"), icon: "settings", size: 13) { showSettings = true }
        }.padding(.horizontal, 16).padding(.vertical, 12)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !ready {
                Text("Choisissez votre assistant.").font(.title3.weight(.semibold))
                Text(creationMode ? L10n.tr("Connectez le service de votre choix pour créer votre scénario.") :
                    AIProvider.allCases.contains { $0.isLocal && $0.availableOnThisDevice }
                        ? L10n.tr("Utilisez un modèle sur votre Mac ou connectez un service en ligne.") : L10n.tr("Connectez un service en ligne."))
                    .foregroundStyle(.secondary)
                if accounts.busy {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Connexion au service…").font(.callout).foregroundStyle(.secondary) }
                }
                Button("Choisir un modèle") { showSettings = true }.studioButtons(prominent: true)
            } else {
                Text("Construisons votre scénario.").font(.title3.weight(.semibold))
                Text("Décrivez le public, les objectifs et le temps disponible. Vous pouvez aussi demander une adaptation du scénario ouvert.")
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 8) {
                    documentsSuggestion
                    suggestion(L10n.tr("Construire une séance de 55 minutes"),
                               L10n.tr("Construis un scénario de 55 minutes pour des élèves de 6e sur [sujet]. Ils devront être capables de [objectif]. Prévois une évaluation formative."))
                    suggestion(L10n.tr("Ajouter une évaluation formative"),
                               L10n.tr("Ajoute une évaluation formative courte à la fin de chaque moment du scénario ouvert."))
                    suggestion(L10n.tr("Clarifier les consignes"),
                               L10n.tr("Reformule les consignes pour les élèves afin qu’elles soient plus claires et plus courtes."))
                }
                profileHint
            }
        }.padding(.top, 8)
    }
    /// Rappelle que le contexte permanent évite de répéter matière, niveau et système scolaire.
    private var profileHint: some View {
        let empty = settings.teacherProfile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return Button { showSettings = true } label: {
            Label(empty ? L10n.tr("Enregistrer mon contexte d’enseignement (matière, niveau, système scolaire…)")
                        : L10n.tr("Contexte d’enseignement enregistré · Modifier"),
                  systemImage: empty ? "person.text.rectangle" : "checkmark.circle")
                .font(.callout)
        }
        .buttonStyle(.plain).foregroundStyle(empty ? Color.accentColor : Color.secondary)
    }
    private static let waitingID = "assistant-waiting"
    /// Pendant la rédaction d’un plan, chaque moment se coche dès qu’il est prêt : l’attente reste lisible.
    @ViewBuilder private var waiting: some View {
        let progress = model.progress
        if progress.moments.isEmpty {
            HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Préparation de la réponse…").foregroundStyle(.secondary) }
                .padding(.leading, 4)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("Plan établi. Rédaction des moments en parallèle : \(progress.finished.count) sur \(progress.moments.count)")
                    .foregroundStyle(.secondary)
                ForEach(Array(progress.moments.enumerated()), id: \.offset) { index, title in
                    HStack(spacing: 8) {
                        if progress.finished.contains(index) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).frame(width: 16)
                        } else {
                            ProgressView().controlSize(.mini).frame(width: 16)
                        }
                        Text(title).lineLimit(1).foregroundStyle(progress.finished.contains(index) ? .primary : .secondary)
                    }
                    .font(.callout)
                }
            }
            .padding(.leading, 4)
            .accessibilityElement(children: .combine)
            .animation(.smooth, value: progress)
        }
    }

    /// Prépare la demande et ouvre le choix des fichiers s’il n’y en a pas encore de joints.
    private var documentsSuggestion: some View {
        suggestion(L10n.tr("Crée un scénario pédagogique complet à partir de mes documents"), Self.documentsPrompt, systemImage: "doc.text") {
            if model.attachments.isEmpty { showAttach = true }
        }
    }
    private func suggestion(_ title: String, _ text: String, systemImage: String? = nil, then: @escaping () -> Void = {}) -> some View {
        Button { draft.replace(text, focus: true); then() } label: {
            HStack {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.accentColor) }
                else { FA(name: "wand", size: 11).foregroundStyle(Color.accentColor) }
                Text(title).multilineTextAlignment(.leading); Spacer(minLength: 0)
            }
                .padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }.buttonStyle(.plain).hoverLift()
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let error = model.error {
                Label { Text(error).textSelection(.enabled) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                    .font(.callout).foregroundStyle(.red)
                Button("Réglages de l’assistant") { showSettings = true }.font(.callout)
            }
            if let proposal = model.proposal {
                VStack(alignment: .leading, spacing: 10) {
                    Label(L10n.fmt("Proposition prête : %@", proposal.name.isEmpty ? L10n.tr("sans titre") : proposal.name), systemImage: "checkmark.circle.fill")
                        .font(.callout.weight(.medium)).foregroundStyle(.green)
                    HStack {
                        Button("Aperçu") { showReview = true }.disabled(model.busy).studioButtons(prominent: true)
                        Button("Écarter") { model.discard() }.studioButtons()
                    }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            AssistantComposer(draft: draft, model: model, ready: ready, showAttach: $showAttach, onSubmit: submit)
            if !ready && !model.messages.isEmpty {
                Button("Connecter un modèle pour envoyer votre demande") { showSettings = true }
                    .buttonStyle(.plain).foregroundStyle(Color.accentColor)
                    .font(.caption).padding(.horizontal, 6)
            }
            if ready {
                if configuration.service == .chatgpt {
                    HStack {
                        Text("Abonnement ChatGPT utilisé").foregroundStyle(.secondary)
                        Spacer()
                        Link("Gérer l’utilisation", destination: ChatGPTProtocol.usageURL)
                    }.font(.caption2).padding(.horizontal, 6)
                }
                let sent = settings.teacherProfile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? L10n.tr("Scénario, échanges et documents joints") : L10n.tr("Contexte, scénario, échanges et documents joints")
                Text(configuration.isOnThisMac ? L10n.fmt("%@ · traités sur ce Mac.", sent) : L10n.fmt("%@ · transmis à %@.", sent, configuration.service.label))
                    .font(.caption2).foregroundStyle(.tertiary).padding(.horizontal, 6)
            }
        }.padding(12)
    }

    private func submit() {
        if model.busy { model.cancel(); return }
        guard ready, draft.hasText || !model.attachments.isEmpty else { return }
        let prompt = draft.trimmedText
        if model.send(prompt, scenario: scenario, configuration: configuration) != nil {
            draft.replace("")
        }
    }
}

private struct ChatBubble: View {
    let message: ChatEntry
    @State private var expanded = false

    private var mine: Bool { message.role == "Vous" }
    private var displayedText: String {
        expanded || !message.isLong ? message.text : message.preview()
    }

    var body: some View {
        HStack {
            if mine { Spacer(minLength: 40) }
            VStack(alignment: mine ? .trailing : .leading, spacing: 6) {
                if !message.attachments.isEmpty {
                    VStack(alignment: .trailing, spacing: 4) {
                        ForEach(Array(message.attachments.enumerated()), id: \.offset) { _, name in
                            Label(name, systemImage: "doc.text").font(.caption).lineLimit(1).truncationMode(.middle)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Color.primary.opacity(0.07), in: Capsule())
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(displayedText).textSelection(.enabled)
                    if message.isLong {
                        Button(expanded ? L10n.tr("Réduire") : L10n.fmt("Afficher tout (%@ caractères)", message.text.count.formatted())) {
                            expanded.toggle()
                        }
                        .buttonStyle(.plain)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(mine ? Color.white.opacity(0.88) : Color.accentColor)
                    }
                }
                .padding(.horizontal, 13).padding(.vertical, 9)
                .foregroundStyle(mine ? Color.white : Color.primary)
                .background(mine ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.primary.opacity(0.07)),
                            in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            if !mine { Spacer(minLength: 40) }
        }
    }
}

/// Zone de saisie isolée : sur Mac, un `NSTextView` défilable évite la lenteur de `TextField(axis: .vertical)`
/// lorsqu’on colle plusieurs milliers de caractères.
private struct AssistantComposer: View {
    let draft: AssistantDraft
    @ObservedObject var model: AssistantModel
    let ready: Bool
    @Binding var showAttach: Bool
    let onSubmit: () -> Void
#if os(macOS)
    @State private var editorHeight: CGFloat = AssistantPromptMetrics.minHeight
#else
    @State private var text = ""
    @FocusState private var focused: Bool
#endif

    private var canSend: Bool { (draft.hasText || !model.attachments.isEmpty) && ready }
    private var placeholder: String {
        model.attachments.isEmpty ? L10n.tr("Décrivez ce que vous souhaitez…") : L10n.tr("Ajoutez une consigne (facultatif)…")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !model.attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) { ForEach(model.attachments) { attachmentChip($0) } }
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                Button { showAttach = true } label: {
                    Image(systemName: "plus").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Color.primary.opacity(0.07), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain).disabled(model.busy)
                .help("Ajouter des fichiers (PDF, Word, PowerPoint, Excel, texte)").accessibilityLabel("Ajouter des fichiers")
#if os(macOS)
                AssistantPromptEditor(draft: draft, placeholder: placeholder, disabled: model.busy,
                                      onSubmit: onSubmit, onHeightChange: { height in
                    if abs(editorHeight - height) >= 1 { editorHeight = height }
                })
                .frame(height: editorHeight)
                .help("Retour pour envoyer\u{00A0}; Maj+Retour pour insérer une nouvelle ligne.")
#else
                TextField(placeholder, text: $text, axis: .vertical)
                    .textFieldStyle(.plain).lineLimit(1...8).focused($focused)
                    .onChange(of: text) { _, value in draft.syncFromEditor(value) }
                    .onChange(of: draft.revision) { _, _ in
                        if text != draft.text { text = draft.text }
                    }
                    .onChange(of: draft.focusRequest) { _, _ in focused = true }
                    .onAppear {
                        if text != draft.text { text = draft.text }
                    }
                    .onKeyPress(.return, phases: .down) { press in
                        guard press.modifiers.isEmpty else { return .ignored }
                        if !model.busy { onSubmit() }
                        return .handled
                    }
                    .help("Retour pour envoyer\u{00A0}; Maj+Retour pour insérer une nouvelle ligne.")
                    .disabled(model.busy).padding(.vertical, 5).padding(.leading, 4)
#endif
                Button(action: onSubmit) {
                    Image(systemName: model.busy ? "stop.fill" : "arrow.up").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(model.busy || canSend ? Color.accentColor : Color.secondary.opacity(0.4), in: Circle())
                }
                .buttonStyle(.plain).keyboardShortcut(.return, modifiers: [.command])
                .disabled(!model.busy && !canSend)
                .help(model.busy ? L10n.tr("Arrêter") : L10n.tr("Envoyer (↩ ou ⌘↩)")).accessibilityLabel(model.busy ? L10n.tr("Arrêter") : L10n.tr("Envoyer"))
            }
        }
        .padding(8).glassSurface(radius: 22)
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            guard !model.busy, !files.isEmpty else { return false }
            model.attach(files); draft.requestFocus()
            return true
        }
    }

    private func attachmentChip(_ document: AssistantDocument) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.text").foregroundStyle(Color.accentColor)
            Text(document.name).lineLimit(1).truncationMode(.middle)
            if document.truncated {
                Image(systemName: "scissors").foregroundStyle(.secondary)
                    .help("Document long\u{00A0}: seul le début de son texte sera transmis.")
            }
            Button { model.removeAttachment(document) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                .buttonStyle(.plain).disabled(model.busy)
                .help("Retirer").accessibilityLabel("Retirer \(document.name)")
        }
        .font(.caption).padding(.leading, 9).padding(.trailing, 6).padding(.vertical, 5)
        .background(Color.primary.opacity(0.07), in: Capsule())
    }
}

#if os(macOS)
private enum AssistantPromptMetrics {
    static let minHeight: CGFloat = 26
    static let maxHeight: CGFloat = 152
    /// Au-delà de ce seuil, la hauteur maximale est atteinte d’office sans mesurer tout le texte.
    static let fastMaxLength = 2_000
    /// Au-delà de ce seuil, la vérification orthographique continue ralentit fortement les collages.
    static let spellCheckLimit = 4_000
}

private final class AssistantPromptScrollView: NSScrollView {
    var onWidthChange: ((CGFloat) -> Void)?
    private var lastWidth: CGFloat = 0

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        guard abs(newSize.width - lastWidth) >= 2 else { return }
        lastWidth = newSize.width
        onWidthChange?(newSize.width)
    }
}

private final class AssistantPromptNSTextView: NSTextView {
    var placeholder = "" { didSet { if placeholder != oldValue { needsDisplay = true } } }

    override func paste(_ sender: Any?) {
        // Collage en texte brut : rapide même depuis Word, Pages ou Safari, sans attributs parasites.
        pasteAsPlainText(sender)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !placeholder.isEmpty else { return }
        let origin = NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0),
                             y: textContainerInset.height)
        let color = isEditable ? NSColor.placeholderTextColor : NSColor.disabledControlTextColor
        (placeholder as NSString).draw(at: origin, withAttributes: [
            .font: font ?? .systemFont(ofSize: NSFont.systemFontSize),
            .foregroundColor: color
        ])
    }

    func updateSpellCheckingForLength() {
        let enable = (string as NSString).length <= AssistantPromptMetrics.spellCheckLimit
        if isContinuousSpellCheckingEnabled != enable { isContinuousSpellCheckingEnabled = enable }
    }

    /// Hauteur entre 1 et ~8 lignes sans toucher au `layoutManager` (préserve TextKit 2)
    /// et en temps constant pour les longs textes collés.
    func preferredHeight(forWidth width: CGFloat) -> CGFloat {
        let ns = string as NSString
        guard ns.length > 0 else { return AssistantPromptMetrics.minHeight }
        if ns.length > AssistantPromptMetrics.fastMaxLength { return AssistantPromptMetrics.maxHeight }
        var newlines = 0
        for unit in string.utf8 where unit == 10 {
            newlines += 1
            if newlines >= 8 { return AssistantPromptMetrics.maxHeight }
        }
        let inset = textContainerInset
        let padding = textContainer?.lineFragmentPadding ?? 5
        let available = max(40, width - inset.width * 2 - padding * 2)
        let font = self.font ?? .systemFont(ofSize: NSFont.systemFontSize)
        let measured = ns.boundingRect(
            with: NSSize(width: available, height: AssistantPromptMetrics.maxHeight + 40),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        ).height
        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        let trailingLine: CGFloat = string.hasSuffix("\n") ? lineHeight : 0
        return min(AssistantPromptMetrics.maxHeight,
                   max(AssistantPromptMetrics.minHeight, ceil(measured + trailingLine + inset.height * 2)))
    }
}

private struct AssistantPromptEditor: NSViewRepresentable {
    let draft: AssistantDraft
    let placeholder: String
    let disabled: Bool
    let onSubmit: () -> Void
    let onHeightChange: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> AssistantPromptScrollView {
        let template = NSTextView.scrollableTextView()
        let old = template.documentView as! NSTextView
        let scroll = AssistantPromptScrollView(frame: .zero)
        let textView = AssistantPromptNSTextView(frame: old.frame, textContainer: old.textContainer)
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: AssistantPromptMetrics.minHeight)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        scroll.documentView = textView
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        textView.drawsBackground = false
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isContinuousSpellCheckingEnabled = true
        textView.font = .systemFont(ofSize: NSFont.systemFontSize)
        textView.textColor = .labelColor
        textView.textContainerInset = NSSize(width: 2, height: 5)
        textView.placeholder = placeholder
        textView.isEditable = !disabled
        textView.string = draft.text
        textView.updateSpellCheckingForLength()
        textView.delegate = context.coordinator
        textView.setAccessibilityLabel(placeholder)
        context.coordinator.appliedRevision = draft.revision
        context.coordinator.appliedFocus = draft.focusRequest
        context.coordinator.textView = textView
        scroll.onWidthChange = { [weak coordinator = context.coordinator] width in
            coordinator?.reportHeight(width: width)
        }
        return scroll
    }

    func updateNSView(_ scroll: AssistantPromptScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scroll.documentView as? AssistantPromptNSTextView else { return }
        if textView.placeholder != placeholder {
            textView.placeholder = placeholder
            textView.setAccessibilityLabel(placeholder)
        }
        if textView.isEditable == disabled {
            textView.isEditable = !disabled
            textView.textColor = disabled ? .secondaryLabelColor : .labelColor
        }
        // Synchronisation uniquement lors d’un changement programmatique (suggestion, envoi, nouvelle conversation),
        // jamais pendant la frappe : évite toute comparaison O(n) sur un long texte collé.
        if context.coordinator.appliedRevision != draft.revision {
            context.coordinator.appliedRevision = draft.revision
            if textView.string != draft.text {
                textView.string = draft.text
                context.coordinator.wasEmpty = draft.text.isEmpty
                textView.updateSpellCheckingForLength()
                textView.setSelectedRange(NSRange(location: (draft.text as NSString).length, length: 0))
                textView.needsDisplay = true
                context.coordinator.reportHeight(width: scroll.bounds.width)
            }
        }
        if context.coordinator.appliedFocus != draft.focusRequest {
            context.coordinator.appliedFocus = draft.focusRequest
            DispatchQueue.main.async { [weak textView] in
                guard let textView, textView.isEditable else { return }
                textView.window?.makeFirstResponder(textView)
            }
        }
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: AssistantPromptEditor
        weak var textView: AssistantPromptNSTextView?
        var appliedRevision = 0
        var appliedFocus = 0
        var wasEmpty = true
        private var lastHeight: CGFloat = AssistantPromptMetrics.minHeight

        init(_ parent: AssistantPromptEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? AssistantPromptNSTextView else { return }
            let empty = (textView.string as NSString).length == 0
            parent.draft.syncFromEditor(textView.string)
            textView.updateSpellCheckingForLength()
            if empty != wasEmpty {
                wasEmpty = empty
                textView.needsDisplay = true
            }
            let width = textView.enclosingScrollView?.bounds.width ?? textView.bounds.width
            reportHeight(width: width)
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.insertNewline(_:)), !textView.hasMarkedText() else { return false }
            let modifiers = (NSApp.currentEvent?.modifierFlags ?? []).intersection([.shift, .option, .control, .command])
            if modifiers.isEmpty || modifiers == .command {
                if !parent.disabled { parent.onSubmit() }
                return true
            }
            return false
        }

        func reportHeight(width: CGFloat) {
            guard let textView, width > 0 else { return }
            let height = textView.preferredHeight(forWidth: width)
            guard abs(height - lastHeight) >= 1 else { return }
            lastHeight = height
            DispatchQueue.main.async { [weak self] in self?.parent.onHeightChange(height) }
        }
    }
}
#endif

struct ProposalReview: View {
    let current: Scenario
    let proposed: Scenario
    let stale: Bool
    let apply: () -> Void
    /// Calculé une fois à la création : basculer le filtre ne recalcule pas la comparaison.
    private let diff: ProposalDiff
    @Environment(\.dismiss) private var dismiss
    /// Par défaut, seuls les moments et activités qui changent sont affichés côte à côte.
    @State private var onlyChanges = true

    init(current: Scenario, proposed: Scenario, stale: Bool, apply: @escaping () -> Void) {
        self.current = current
        self.proposed = proposed
        self.stale = stale
        self.apply = apply
        self.diff = ProposalDiff(current: current, proposed: proposed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Aperçu de la proposition").font(.title.bold())
                Text(diff.isEmpty ? L10n.tr("La proposition est identique au scénario ouvert : il n’y a rien à appliquer.")
                                  : L10n.tr("La proposition remplacera le scénario ouvert. Cette opération pourra être annulée."))
                    .foregroundStyle(.secondary)
            }
            if !diff.isEmpty {
                ProposalChangeList(lines: diff.lines)
                Toggle("Afficher seulement les modifications", isOn: $onlyChanges)
#if os(macOS)
                    .toggleStyle(.checkbox)
#endif
            }
            SplitPair {
                ScenarioSummary(title: L10n.tr("Version actuelle"), scenario: current, changes: diff.current,
                                onlyChanges: onlyChanges && !diff.isEmpty).padding(.trailing, 8)
                ScenarioSummary(title: L10n.tr("Proposition"), scenario: proposed, changes: diff.proposed,
                                onlyChanges: onlyChanges && !diff.isEmpty).padding(.leading, 8)
            }
            if stale {
                Label("Le scénario a été modifié depuis la demande. Seules les modifications proposées seront appliquées\u{00A0}; les changements faits entre-temps sont conservés.",
                      systemImage: "arrow.triangle.merge").foregroundStyle(.orange)
            }
            HStack {
                Spacer()
                Button("Fermer") { dismiss() }.keyboardShortcut(.cancelAction).studioButtons()
                Button("Appliquer", action: apply).keyboardShortcut(.defaultAction).studioButtons(prominent: true)
                    .disabled(diff.isEmpty)
            }
        }
        .padding(24).desktopFrame(minWidth: 860, idealWidth: 1000, minHeight: 650)
    }
}

/// Liste des modifications proposées, en tête de l’aperçu.
private struct ProposalChangeList: View {
    let lines: [ProposalDiff.Line]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.fmt("%lld modification(s) proposée(s)", lines.count)).font(.headline)
            // Une liste courte garde sa hauteur ; au-delà, elle défile.
            if lines.count > 8 {
                ScrollView { list }.frame(height: 180)
            } else {
                list
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(StudioStyle.field.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(lines) { line in
                Label {
                    Text(line.text).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: line.kind.symbol).foregroundStyle(line.kind.color)
                }
                .font(.callout)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }
}

extension ProposalDiff.Kind {
    var color: Color {
        switch self { case .added: .green; case .removed: .red; case .modified: .orange }
    }
    var symbol: String {
        switch self { case .added: "plus.circle.fill"; case .removed: "minus.circle.fill"; case .modified: "pencil.circle.fill" }
    }
    var label: String {
        switch self { case .added: L10n.tr("Ajouté"); case .removed: L10n.tr("Supprimé"); case .modified: L10n.tr("Modifié") }
    }
}

struct ScenarioSummary: View {
    let title: String
    let scenario: Scenario
    /// Repères de l’aperçu d’une proposition : éléments ajoutés, supprimés ou modifiés de ce côté.
    var changes: ProposalDiff.Side? = nil
    var onlyChanges = false
    @State private var showJSON = false
    var body: some View {
        let allMoments = scenario.moments
        let moments = onlyChanges ? allMoments.filter { changes?.showsMoment($0.id) == true } : allMoments
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(title.uppercased()).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(.secondary)
                Text(scenario.name).font(.title2.bold())
                Label(L10n.fmt("%@ min · %lld activités", scenario.duration.formatted(), scenario.activityCount), systemImage: "clock").foregroundStyle(.secondary)
                if let text = scenario.meta["description"]?.string, !text.isEmpty { Text(text) }
                if onlyChanges && moments.isEmpty {
                    Text("Aucun moment ni activité ne change de ce côté.").foregroundStyle(.secondary)
                }
                ForEach(moments) { moment in
                    VStack(alignment: .leading, spacing: 12) {
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(moment["title"]).font(.headline)
                                if let kind = changes?.kind(moment.id) { ChangeTag(kind: kind) }
                            }
                            if !moment["objectives"].isEmpty { Text(moment["objectives"]).foregroundStyle(.secondary) }
                        }
                        .changeHighlight(changes?.kind(moment.id))
                        let momentKind = changes?.kind(moment.id)
                        let allActivities = moment.activities
                        let activities = allActivities.filter {
                            !onlyChanges || momentKind == .added || momentKind == .removed || changes?.kind($0.id) != nil
                        }
                        ForEach(activities) { activity in
                            HStack(alignment: .top, spacing: 10) {
                                TypeBadge(type: activity["type"], size: 22)
                                VStack(alignment: .leading, spacing: 5) {
                                    if let kind = changes?.kind(activity.id) { ChangeTag(kind: kind) }
                                    if !activity["title"].isEmpty { Text(activity["title"]).font(.headline) }
                                    Text("\(activity["description"]) · \(activity.duration.formatted()) min").fontWeight(.medium)
                                    Text(activity["instructions"])
                                    Text([Pedagogy.label(activity["type"], in: Pedagogy.types),
                                        Pedagogy.label(activity["groupMode"], in: Pedagogy.groups),
                                        Pedagogy.label(activity["teachingMode"], in: Pedagogy.teaching),
                                        Pedagogy.label(activity["evaluationMode"], in: Pedagogy.evaluations)].joined(separator: " · "))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .changeHighlight(changes?.kind(activity.id))
                        }
                        let hidden = allActivities.count - activities.count
                        if hidden > 0 {
                            Text(L10n.fmt("%lld activité(s) inchangée(s) masquée(s)", hidden)).font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                }
                DisclosureGroup("Document complet (JSON)", isExpanded: $showJSON) {
                    if showJSON {
                        Text((try? scenario.encoded()).map { String(decoding: $0, as: UTF8.self) } ?? "")
                            .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    }
                }
                // La feuille donne le focus initial à ce triangle : SwiftUI dessine alors un anneau mal placé.
                .focusEffectDisabled()
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
        }.frame(minWidth: 350)
    }
}

private struct ChangeTag: View {
    let kind: ProposalDiff.Kind
    var body: some View {
        Text(kind.label.uppercased()).font(.system(size: 9, weight: .bold)).tracking(0.5)
            .foregroundStyle(kind.color)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(kind.color.opacity(0.14), in: Capsule())
    }
}

private extension View {
    /// Fond teinté et trait vertical pour un élément ajouté, supprimé ou modifié.
    @ViewBuilder func changeHighlight(_ kind: ProposalDiff.Kind?) -> some View {
        if let kind {
            self.padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(kind.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(alignment: .leading) { Capsule().fill(kind.color).frame(width: 3).padding(.vertical, 4) }
        } else { self }
    }
}
