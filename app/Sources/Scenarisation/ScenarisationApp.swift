import SwiftUI

struct ScenarioCommands: Commands {
    @FocusedValue(\.editorActions) private var actions
    @Environment(\.openWindow) private var openWindow
    var body: some Commands {
        // « Nouveau » ouvre l’accueil, compact et de taille fixe : il enregistre le scénario dans le dossier
        // avant d’ouvrir une seule fenêtre de document. Le « Nouveau » par défaut ouvrait un document vide
        // en grande fenêtre, puis le remplaçait par une autre une fois le scénario enregistré.
        CommandGroup(replacing: .newItem) {
            Button("Nouveau…") { openWindow(id: "welcome") }.keyboardShortcut("n", modifiers: .command)
            Button("Accueil") { openWindow(id: "welcome") }.keyboardShortcut("0", modifiers: [.command, .shift])
        }
        CommandGroup(after: .newItem) {
            Button("Mon compte et mes scénarios…") { openWindow(id: "site-account") }
        }
        CommandGroup(after: .sidebar) {
            Divider()
            Button("Afficher en liste") { actions?.setLayout("list") }.keyboardShortcut("1", modifiers: .command).disabled(actions == nil)
            Button("Afficher en colonnes") { actions?.setLayout("columns") }.keyboardShortcut("2", modifiers: .command).disabled(actions == nil)
            Button("Afficher en grille") { actions?.setLayout("grid") }.keyboardShortcut("3", modifiers: .command).disabled(actions == nil)
            Divider()
            Button("Assistant IA") { actions?.toggleAssistant() }.keyboardShortcut("i", modifiers: [.command, .option]).disabled(actions == nil)
        }
        CommandMenu("Scénario") {
            Button("Ajouter un moment") { actions?.addMoment() }.keyboardShortcut("n", modifiers: [.command, .shift]).disabled(actions == nil)
            Divider()
            Button("Importer un modèle…") { actions?.openModels() }.keyboardShortcut("m", modifiers: [.command, .shift]).disabled(actions == nil)
            Button("Importer un scénario…") { actions?.importFile() }.keyboardShortcut("i", modifiers: [.command, .shift]).disabled(actions == nil)
            Divider()
            Button("Exporter…") { actions?.exportScenario() }.keyboardShortcut("e", modifiers: [.command, .shift]).disabled(actions == nil)
            Divider()
            Button("Rechercher sur le site…") { actions?.searchSite() }.keyboardShortcut("f", modifiers: [.command, .option]).disabled(actions == nil)
        }
    }
}

@main
struct ScenarisationApp: App {
    @NSApplicationDelegateAdaptor(StudioAppDelegate.self) private var appDelegate
    private let forcedDark = ProcessInfo.processInfo.arguments.contains("--dark")
    var body: some Scene {
        Window("Scénarisation", id: "welcome") {
            // Taille fixe : l’accueil est un bloc compact, l’agrandir n’apporte rien.
            // La barre de titre masquée (sans titre ni ligne de séparation) ajoute 32 points :
            // la fenêtre mesure 980 × 660. C’est aussi la fenêtre de Fichier → Nouveau (⌘N).
            LaunchView().frame(width: 980, height: 628)
                .containerBackground(.regularMaterial, for: .window)
                .preferredColorScheme(forcedDark ? .dark : nil)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.presented)
        .commands { AppUpdateCommands() }
        DocumentGroup(newDocument: ScenarioDocument()) { file in
            EditorView(document: file.$document, fileURL: file.fileURL)
                .frame(minWidth: 940, minHeight: 600)
                .preferredColorScheme(forcedDark ? .dark : nil)
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1320, height: 840)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commands { ScenarioCommands(); HelpCommands() }
        Window("Aide de Scénarisation", id: "help") { HelpWindow() }
            .defaultSize(width: 1040, height: 720)
            .restorationBehavior(.disabled)
        Window("Licence et crédits", id: "license") { LicenseWindow() }
            .defaultSize(width: 720, height: 680)
            .windowResizability(.contentMinSize)
            .restorationBehavior(.disabled)
        Window("Mon compte et mes scénarios", id: "site-account") { SiteAccountView() }
            .defaultSize(width: 980, height: 660)
            .restorationBehavior(.disabled)
        Settings { AISettingsView() }
    }
}

@MainActor
final class StudioAppDelegate: NSObject, NSApplicationDelegate {
    // The launcher is the only initial window; documents are opened explicitly.
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }
    func applicationDidFinishLaunching(_ notification: Notification) {
        SiteAccountModel.shared.startAutomaticRefresh()
        AppUpdater.shared.start()
    }
}
