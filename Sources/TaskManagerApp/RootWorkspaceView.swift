import AppKit
import Observation
import SwiftUI
import TaskManagerCore

// MARK: - Focus & Keyboard Coordinator

@MainActor
@Observable
final class WorkspaceUICoordinator {
    var searchFocusRequestToken: Int = 0

    func requestSearchFocus() {
        searchFocusRequestToken &+= 1
    }
}

// MARK: - Root Windows 11 / macOS Hybrid Workspace View

@MainActor
struct RootWorkspaceView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @Environment(WorkspaceUICoordinator.self) private var uiCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @FocusState private var isSearchFieldFocused: Bool
    @State private var isSplashVisible: Bool = true

    private var preferredScheme: ColorScheme? {
        switch viewModel.appearancePreference {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some View {
        @Bindable var bindableVM = viewModel

        VStack(spacing: 0) {
            WorkspaceTopBar(isSearchFieldFocused: $isSearchFieldFocused)

            HStack(spacing: 0) {
                WorkspaceNavigationRail()

                // Layered Windows 11 Mica/Surface Card
                VStack(spacing: 0) {
                    if let errorMessage = viewModel.lastErrorMessage {
                        WorkspaceErrorBanner(
                            message: errorMessage,
                            onDismiss: { viewModel.lastErrorMessage = nil }
                        )
                        Divider()
                    }

                    activePageContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 8,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 0
                    )
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 8,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 0
                    )
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.65), lineWidth: 0.8)
                )
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
        .frame(minWidth: 900, minHeight: 580)
        .preferredColorScheme(preferredScheme)
        .overlay {
            if isSplashVisible {
                SplashView()
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
                isSplashVisible = false
            }
        }
        .sheet(isPresented: $bindableVM.isNewTaskSheetPresented) {
            NewTaskSheetView()
                .environment(viewModel)
        }
        .onChange(of: uiCoordinator.searchFocusRequestToken) { _, _ in
            isSearchFieldFocused = true
        }
        .onExitCommand {
            if isSearchFieldFocused && !viewModel.searchQuery.isEmpty {
                viewModel.searchQuery = ""
            } else if viewModel.lastErrorMessage != nil {
                viewModel.lastErrorMessage = nil
            }
        }
        .task(id: viewModel.updateSpeed) {
            await viewModel.refreshOnce()
            guard let intervalSeconds = viewModel.updateSpeed.intervalSeconds else {
                return
            }
            let sleepNanoseconds = UInt64(max(0.2, intervalSeconds) * 1_000_000_000)
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: sleepNanoseconds)
                    try Task.checkCancellation()
                    await viewModel.refreshOnce()
                } catch {
                    break
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: viewModel.isSidebarExpanded)
    }

    @ViewBuilder
    private var activePageContent: some View {
        switch viewModel.selectedSection {
        case .processes:
            ProcessesPageView()
        case .performance:
            PerformancePageView()
        case .appHistory:
            AppHistoryPageView()
        case .startupApps:
            StartupAppsPageView()
        case .users:
            UsersPageView()
        case .details:
            DetailsPageView()
        case .services:
            ServicesPageView()
        case .settings:
            SettingsPageView()
        }
    }
}

// MARK: - Top Title, Centered Search Field & Live Status Pill

@MainActor
private struct WorkspaceTopBar: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    var isSearchFieldFocused: FocusState<Bool>.Binding

    var body: some View {
        @Bindable var bindableVM = viewModel

        HStack(spacing: 16) {
            // App Badge + Title
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.cyan.opacity(0.22))
                    .frame(width: 20, height: 20)
                    .overlay {
                        Image(systemName: "waveform.path.ecg.rectangle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    .accessibilityHidden(true)

                Text("Task-Manager")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }

            Spacer(minLength: 16)

            // Centered Win11 Search Box
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                TextField(
                    "Nach Namen, Herausgeber oder PID suchen",
                    text: $bindableVM.searchQuery
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .focused(isSearchFieldFocused)
                .accessibilityLabel("Nach Namen, Herausgeber oder PID suchen")

                if !viewModel.searchQuery.isEmpty {
                    Button("Suche löschen", systemImage: "xmark.circle.fill") {
                        viewModel.searchQuery = ""
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .help("Suchfeld leeren")
                    .accessibilityLabel("Suche löschen")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(minWidth: 260, idealWidth: 360, maxWidth: 420)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.75), lineWidth: 0.8)
            )

            Spacer(minLength: 16)

            // Live Update Status Pill
            Menu {
                Section("Aktualisierungsgeschwindigkeit") {
                    Picker("Geschwindigkeit", selection: $bindableVM.updateSpeed) {
                        ForEach(UpdateSpeed.allCases) { speed in
                            Text(speed.titleDE).tag(speed)
                        }
                    }
                }
                Divider()
                Button("Jetzt aktualisieren", systemImage: "arrow.clockwise") {
                    Task {
                        await viewModel.refreshOnce()
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(viewModel.updateSpeed == .paused ? Color.orange : Color.green)
                        .frame(width: 7, height: 7)
                    Text(viewModel.updateSpeed == .paused ? "Angehalten" : viewModel.updateSpeed.titleDE)
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 0.7)
                )
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Aktualisierungsgeschwindigkeit anpassen")
            .accessibilityLabel("Aktualisierungsstatus: \(viewModel.updateSpeed.titleDE)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color(nsColor: .underPageBackgroundColor))
    }
}

// MARK: - Left Collapsible Navigation Rail

@MainActor
private struct WorkspaceNavigationRail: View {
    @Environment(TaskManagerViewModel.self) private var viewModel

    private var railWidth: CGFloat {
        viewModel.isSidebarExpanded ? 210 : 48
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Hamburger Toggle
            Button("Navigation ein-/ausblenden", systemImage: "line.3.horizontal") {
                viewModel.isSidebarExpanded.toggle()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.primary)
            .frame(width: 38, height: 34)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.clear)
            )
            .padding(.leading, 5)
            .padding(.bottom, 4)
            .help("Navigation ein-/ausblenden")
            .accessibilityLabel("Navigation ein-/ausblenden")

            ForEach(SidebarSection.mainNavigationSections) { section in
                SidebarRailButton(
                    section: section,
                    isSelected: viewModel.selectedSection == section,
                    isExpanded: viewModel.isSidebarExpanded,
                    action: {
                        viewModel.selectedSection = section
                    }
                )
            }

            Spacer(minLength: 12)

            SidebarRailButton(
                section: .settings,
                isSelected: viewModel.selectedSection == .settings,
                isExpanded: viewModel.isSidebarExpanded,
                action: {
                    viewModel.selectedSection = .settings
                }
            )
        }
        .padding(.vertical, 8)
        .frame(width: railWidth)
        .background(Color(nsColor: .underPageBackgroundColor))
    }
}

@MainActor
private struct SidebarRailButton: View {
    let section: SidebarSection
    let isSelected: Bool
    let isExpanded: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            SidebarRailButtonLabel(
                section: section,
                isSelected: isSelected,
                isExpanded: isExpanded,
                isHovered: isHovered
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 5)
        .onHover { isHovered = $0 }
        .help(section.titleDE)
        .accessibilityLabel(section.titleDE)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

@MainActor
private struct SidebarRailButtonLabel: View {
    let section: SidebarSection
    let isSelected: Bool
    let isExpanded: Bool
    let isHovered: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(isSelected ? Color.accentColor : Color.clear)
                    .frame(width: 3, height: 16)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: section.systemImage)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                    .frame(width: 34, height: 34)
            }
            .frame(width: 38, height: 34)

            if isExpanded {
                Text(section.titleDE)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(backgroundColor)
        )
        .contentShape(RoundedRectangle(cornerRadius: 6))
    }

    private var backgroundColor: Color {
        if isSelected {
            return Color(nsColor: .controlBackgroundColor)
        } else if isHovered {
            return Color.primary.opacity(0.05)
        } else {
            return Color.clear
        }
    }
}

// MARK: - Dismissible Inline Security / Process Error Banner

@MainActor
private struct WorkspaceErrorBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 14))
                .foregroundStyle(.orange)
                .accessibilityHidden(true)

            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(2)

            Spacer(minLength: 8)

            Button("Fehlermeldung schließen", systemImage: "xmark") {
                onDismiss()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .help("Hinweis ausblenden")
            .accessibilityLabel("Fehlermeldung schließen")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
    }
}

// MARK: - MenuBarExtra Quick Popover View

@MainActor
struct MenuBarSummaryView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let snap = viewModel.latestSnapshot

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Task-Manager", systemImage: "waveform.path.ecg.rectangle")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(GermanMetricFormatter.uptime(snap.cpu.uptimeSeconds))
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Divider()

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Text("CPU:")
                        .foregroundStyle(.secondary)
                    Text("\(GermanMetricFormatter.percent(snap.cpu.totalUsagePercent)) (\(GermanMetricFormatter.frequencyGHz(snap.cpu.currentFrequencyGHz)))")
                        .monospacedDigit()
                        .fontWeight(.medium)
                }
                GridRow {
                    Text("Arbeitsspeicher:")
                        .foregroundStyle(.secondary)
                    Text(GermanMetricFormatter.memorySummaryGB(usedBytes: snap.memory.usedBytes, totalBytes: snap.memory.totalBytes))
                        .monospacedDigit()
                        .fontWeight(.medium)
                }
                GridRow {
                    Text("Datenträger 0:")
                        .foregroundStyle(.secondary)
                    Text(GermanMetricFormatter.percent(snap.disk.activePercent))
                        .monospacedDigit()
                        .fontWeight(.medium)
                }
                GridRow {
                    Text("Netzwerk:")
                        .foregroundStyle(.secondary)
                    Text(GermanMetricFormatter.networkSidebarSummary(sendBitsPerSec: snap.network.sendBitsPerSec, receiveBitsPerSec: snap.network.receiveBitsPerSec))
                        .monospacedDigit()
                        .fontWeight(.medium)
                }
            }
            .font(.system(size: 12))

            Divider()

            HStack(spacing: 8) {
                Button("Hauptfenster öffnen", systemImage: "macwindow") {
                    openWindow(id: "main-workspace")
                    NSApplication.shared.activate()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Spacer()

                Button("Aktualisieren", systemImage: "arrow.clockwise") {
                    Task {
                        await viewModel.refreshOnce()
                    }
                }
                .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 310)
    }
}

// MARK: - Previews

#Preview("Workspace – Collapsed Rail") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .processes)
    let coord = WorkspaceUICoordinator()
    RootWorkspaceView()
        .environment(vm)
        .environment(coord)
        .frame(width: 1120, height: 740)
}

#Preview("Workspace – Expanded Rail & Error Banner") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .performance)
    vm.isSidebarExpanded = true
    vm.lastErrorMessage = TaskSecurityError.protectedSystemProcess(pid: 1).errorDescription
    let coord = WorkspaceUICoordinator()
    return RootWorkspaceView()
        .environment(vm)
        .environment(coord)
        .frame(width: 1120, height: 740)
}
