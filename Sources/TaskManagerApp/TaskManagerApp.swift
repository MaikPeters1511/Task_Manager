import SwiftUI
import TaskManagerCore

@main
@MainActor
struct TaskManagerApp: App {
    @State private var viewModel: TaskManagerViewModel
    @State private var uiCoordinator = WorkspaceUICoordinator()

    init() {
        let vm = TaskManagerViewModel(
            metricsProvider: LiveMacSystemMetricsProvider(),
            processController: LiveMacProcessController(),
            userDefaults: .standard
        )
        #if SCREENSHOT_EXPORT
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--export-screenshots"), idx + 1 < args.count {
            let outputDirectory = args[idx + 1]
            _viewModel = State(initialValue: vm)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                await ScreenshotExporter.run(outputDirectory: outputDirectory)
                Darwin.exit(0)
            }
            return
        }
        #endif
        vm.startLiveMonitoring()
        _viewModel = State(initialValue: vm)
    }

    var body: some Scene {
        WindowGroup(viewModel.tr("Task-Manager", "Task Manager"), id: "main-workspace") {
            RootWorkspaceView()
                .environment(viewModel)
                .environment(uiCoordinator)
                .environment(\.locale, viewModel.language.locale)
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
                .environment(\.locale, viewModel.language.locale)
                .frame(minWidth: 580, minHeight: 480)
        }

        MenuBarExtra(isInserted: $viewModel.isMenuBarInserted) {
            MenuBarSummaryView()
                .environment(viewModel)
                .environment(\.locale, viewModel.language.locale)
        } label: {
            MenuBarStatusLabelView(readout: viewModel.menuBarTelemetry)
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Native macOS Menu Bar Commands & Keyboard Shortcuts

struct TaskManagerMenuCommands: Commands {
    @Bindable var viewModel: TaskManagerViewModel
    let uiCoordinator: WorkspaceUICoordinator

    var body: some Commands {
        let lang = viewModel.language

        CommandGroup(replacing: .newItem) {
            Button(viewModel.tr("Neuen Task ausführen…", "Run New Task…")) {
                viewModel.isNewTaskSheetPresented = true
            }
            .keyboardShortcut("n", modifiers: .command)
        }

        CommandMenu(viewModel.tr("Task-Manager", "Task Manager")) {
            Button(viewModel.tr("Prozesse & Dienste suchen", "Search Processes & Services")) {
                uiCoordinator.requestSearchFocus()
            }
            .keyboardShortcut("f", modifiers: .command)

            Button(viewModel.tr("Jetzt aktualisieren", "Refresh Now")) {
                Task {
                    await viewModel.refreshOnce()
                }
            }
            .keyboardShortcut("r", modifiers: .command)

            Divider()

            Button(viewModel.tr("Effizienzmodus umschalten", "Toggle Efficiency Mode")) {
                Task {
                    await viewModel.toggleEfficiencyModeForSelectedTask()
                }
            }
            .keyboardShortcut("e", modifiers: .command)
            .disabled(viewModel.selectedPID == nil)

            Button(viewModel.tr("Ausgewählten Task beenden", "End Selected Task")) {
                Task {
                    await viewModel.endSelectedTask(force: false)
                }
            }
            .disabled(viewModel.selectedPID == nil)

            Divider()

            Picker(viewModel.tr("Aktualisierungsgeschwindigkeit", "Update Speed"), selection: $viewModel.updateSpeed) {
                ForEach(UpdateSpeed.allCases) { speed in
                    Text(speed.title(in: lang)).tag(speed)
                }
            }

            Picker(viewModel.tr("Sprache", "Language"), selection: $viewModel.language) {
                ForEach(AppLanguage.allCases) { option in
                    Text(option.displayName).tag(option)
                }
            }
        }

        CommandMenu(viewModel.tr("Navigation", "Navigation")) {
            Button(SidebarSection.processes.title(in: lang)) {
                viewModel.selectedSection = .processes
            }
            .keyboardShortcut("1", modifiers: .command)

            Button(SidebarSection.performance.title(in: lang)) {
                viewModel.selectedSection = .performance
            }
            .keyboardShortcut("2", modifiers: .command)

            Button(SidebarSection.appHistory.title(in: lang)) {
                viewModel.selectedSection = .appHistory
            }
            .keyboardShortcut("3", modifiers: .command)

            Button(SidebarSection.startupApps.title(in: lang)) {
                viewModel.selectedSection = .startupApps
            }
            .keyboardShortcut("4", modifiers: .command)

            Button(SidebarSection.users.title(in: lang)) {
                viewModel.selectedSection = .users
            }
            .keyboardShortcut("5", modifiers: .command)

            Button(SidebarSection.details.title(in: lang)) {
                viewModel.selectedSection = .details
            }
            .keyboardShortcut("6", modifiers: .command)

            Button(SidebarSection.services.title(in: lang)) {
                viewModel.selectedSection = .services
            }
            .keyboardShortcut("7", modifiers: .command)

            Button(SidebarSection.settings.title(in: lang)) {
                viewModel.selectedSection = .settings
            }
            .keyboardShortcut("8", modifiers: .command)

            Divider()

            Button(viewModel.tr("Seitenleiste ein-/ausblenden", "Toggle Sidebar")) {
                viewModel.isSidebarExpanded.toggle()
            }
            .keyboardShortcut("s", modifiers: [.command, .control])
        }
    }
}
