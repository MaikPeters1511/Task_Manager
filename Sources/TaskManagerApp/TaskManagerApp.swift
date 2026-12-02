import SwiftUI
import TaskManagerCore

@main
@MainActor
struct TaskManagerApp: App {
    @State private var viewModel = TaskManagerViewModel(
        metricsProvider: LiveMacSystemMetricsProvider(),
        processController: LiveMacProcessController()
    )
    @State private var uiCoordinator = WorkspaceUICoordinator()

    init() {
        #if SCREENSHOT_EXPORT
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--export-screenshots"), idx + 1 < args.count {
            let outputDirectory = args[idx + 1]
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                await ScreenshotExporter.run(outputDirectory: outputDirectory)
                NSApplication.shared.terminate(nil)
            }
        }
        #endif
    }

    var body: some Scene {
        WindowGroup("Task-Manager", id: "main-workspace") {
            RootWorkspaceView()
                .environment(viewModel)
                .environment(uiCoordinator)
        }
        .defaultSize(width: 1120, height: 740)
        .windowResizability(.contentMinSize)
        .commands {
            TaskManagerMenuCommands(
                viewModel: viewModel,
                uiCoordinator: uiCoordinator
            )
        }

        Settings {
            SettingsPageView()
                .environment(viewModel)
                .frame(minWidth: 580, minHeight: 460)
        }

        MenuBarExtra("Task-Manager", systemImage: "waveform.path.ecg.rectangle") {
            MenuBarSummaryView()
                .environment(viewModel)
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Native macOS Menu Bar Commands & Keyboard Shortcuts

struct TaskManagerMenuCommands: Commands {
    @Bindable var viewModel: TaskManagerViewModel
    let uiCoordinator: WorkspaceUICoordinator

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Neuen Task ausführen…") {
                viewModel.isNewTaskSheetPresented = true
            }
            .keyboardShortcut("n", modifiers: .command)
        }

        CommandMenu("Task-Manager") {
            Button("Prozesse & Dienste suchen") {
                uiCoordinator.requestSearchFocus()
            }
            .keyboardShortcut("f", modifiers: .command)

            Button("Jetzt aktualisieren") {
                Task {
                    await viewModel.refreshOnce()
                }
            }
            .keyboardShortcut("r", modifiers: .command)

            Divider()

            Button("Effizienzmodus umschalten") {
                Task {
                    await viewModel.toggleEfficiencyModeForSelectedTask()
                }
            }
            .keyboardShortcut("e", modifiers: .command)
            .disabled(viewModel.selectedPID == nil)

            Button("Ausgewählten Task beenden") {
                Task {
                    await viewModel.endSelectedTask(force: false)
                }
            }
            .disabled(viewModel.selectedPID == nil)

            Divider()

            Picker("Aktualisierungsgeschwindigkeit", selection: $viewModel.updateSpeed) {
                ForEach(UpdateSpeed.allCases) { speed in
                    Text(speed.titleDE).tag(speed)
                }
            }
        }

        CommandMenu("Navigation") {
            Button("Prozesse") {
                viewModel.selectedSection = .processes
            }
            .keyboardShortcut("1", modifiers: .command)

            Button("Leistung") {
                viewModel.selectedSection = .performance
            }
            .keyboardShortcut("2", modifiers: .command)

            Button("App-Verlauf") {
                viewModel.selectedSection = .appHistory
            }
            .keyboardShortcut("3", modifiers: .command)

            Button("Autostart von Apps") {
                viewModel.selectedSection = .startupApps
            }
            .keyboardShortcut("4", modifiers: .command)

            Button("Benutzer") {
                viewModel.selectedSection = .users
            }
            .keyboardShortcut("5", modifiers: .command)

            Button("Details") {
                viewModel.selectedSection = .details
            }
            .keyboardShortcut("6", modifiers: .command)

            Button("Dienste") {
                viewModel.selectedSection = .services
            }
            .keyboardShortcut("7", modifiers: .command)

            Button("Einstellungen") {
                viewModel.selectedSection = .settings
            }
            .keyboardShortcut("8", modifiers: .command)

            Divider()

            Button("Seitenleiste ein-/ausblenden") {
                viewModel.isSidebarExpanded.toggle()
            }
            .keyboardShortcut("s", modifiers: [.command, .control])
        }
    }
}
