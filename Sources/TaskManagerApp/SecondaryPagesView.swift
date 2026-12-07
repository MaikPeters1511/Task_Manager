import AppKit
import SwiftUI
import TaskManagerCore
import UniformTypeIdentifiers

// MARK: - 1. App-Verlauf (AppHistoryPageView)

@MainActor
struct AppHistoryPageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @State private var selectedAppID: AppHistoryItem.ID?

    private var filteredHistory: [AppHistoryItem] {
        let trimmed = viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return viewModel.appHistory }
        return viewModel.appHistory.filter { item in
            item.name.localizedStandardContains(trimmed)
                || item.publisher.localizedStandardContains(trimmed)
        }
    }

    var body: some View {
        let lang = viewModel.language

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: SidebarSection.appHistory.title(in: lang),
                subtitle: viewModel.tr(
                    "Kumulierte Ressourcennutzung für Apps in dieser Sitzung",
                    "Cumulative resource usage for apps in this session"
                )
            ) {
                Button(viewModel.tr("Neuen Task ausführen", "Run new task"), systemImage: "plus.square.on.square") {
                    viewModel.isNewTaskSheetPresented = true
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.04)))
            }

            Divider()

            if filteredHistory.isEmpty {
                ContentUnavailableView(
                    viewModel.tr("Kein App-Verlauf vorhanden", "No app history available"),
                    systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90",
                    description: Text(
                        viewModel.tr(
                            "Sobald Apps ausgeführt werden, erscheint hier deren kumulierte CPU- und Speichernutzung.",
                            "Cumulative CPU and memory usage for running apps will appear here."
                        )
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(filteredHistory, selection: $selectedAppID) {
                    TableColumn("Name") { item in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                            Text(item.publisher == "Drittanbieter" && lang == .english ? "Third-party" : item.publisher)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 2)
                    }
                    .width(min: 220, ideal: 300)

                    TableColumn(viewModel.tr("CPU-Zeit", "CPU time")) { item in
                        Text(GermanMetricFormatter.durationHMS(item.cpuTimeSeconds))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 100, ideal: 120)

                    TableColumn(viewModel.tr("Netzwerk", "Network")) { item in
                        Text(GermanMetricFormatter.memoryMB(item.networkBytes, language: lang))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 100, ideal: 130)

                    TableColumn(viewModel.tr("Spitzen-Arbeitsspeicher", "Peak memory")) { item in
                        Text(GermanMetricFormatter.memoryMB(item.peakMemoryBytes, language: lang))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 140, ideal: 170)
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - 2. Autostart von Apps (StartupAppsPageView)

@MainActor
struct StartupAppsPageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @State private var selectedStartupID: StartupAppItem.ID?

    private var selectedItem: StartupAppItem? {
        guard let selectedStartupID else { return nil }
        return viewModel.filteredStartupItems.first { $0.id == selectedStartupID }
    }

    var body: some View {
        let lang = viewModel.language

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: SidebarSection.startupApps.title(in: lang),
                subtitle: viewModel.tr(
                    "Registrierte macOS LaunchAgents beim Anmelden",
                    "Registered macOS LaunchAgents at login"
                )
            ) {
                Button(viewModel.tr("Im Finder zeigen", "Show in Finder"), systemImage: "folder") {
                    if let item = selectedItem {
                        revealFile(at: item.plistPath)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(selectedItem == nil)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .help(viewModel.tr("Ausgewählte LaunchAgent-Datei im Finder anzeigen", "Reveal selected LaunchAgent file in Finder"))

                Divider()
                    .frame(height: 18)

                Button(viewModel.tr("Neuen Task ausführen", "Run new task"), systemImage: "plus.square.on.square") {
                    viewModel.isNewTaskSheetPresented = true
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.04)))
            }

            Divider()

            if viewModel.filteredStartupItems.isEmpty {
                ContentUnavailableView(
                    viewModel.tr("Keine Autostart-Einträge gefunden", "No startup items found"),
                    systemImage: "gauge.with.needle",
                    description: Text(viewModel.tr("Es wurden keine passenden LaunchAgents gefunden.", "No matching LaunchAgents were found."))
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(viewModel.filteredStartupItems, selection: $selectedStartupID) {
                    TableColumn("Name") { item in
                        HStack(spacing: 8) {
                            Image(systemName: "app.badge.checkmark")
                                .foregroundStyle(Color.accentColor)
                                .accessibilityHidden(true)
                            Text(item.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                    .width(min: 180, ideal: 250)

                    TableColumn(viewModel.tr("Herausgeber", "Publisher")) { item in
                        Text(item.publisher == "Drittanbieter" && lang == .english ? "Third-party" : item.publisher)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 140, ideal: 190)

                    TableColumn("Status") { item in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(item.isEnabled ? Color.green : Color.secondary)
                                .frame(width: 7, height: 7)
                            Text(item.isEnabled ? viewModel.tr("Aktiviert", "Enabled") : viewModel.tr("Deaktiviert", "Disabled"))
                                .foregroundStyle(item.isEnabled ? .primary : .secondary)
                        }
                    }
                    .width(min: 105, ideal: 125)

                    TableColumn(viewModel.tr("Startauswirkung", "Startup impact")) { item in
                        StartupImpactBadge(impact: item.impact, language: lang)
                    }
                    .width(min: 120, ideal: 150)
                }
                .contextMenu(forSelectionType: StartupAppItem.ID.self) { ids in
                    if let firstID = ids.first,
                       let item = viewModel.filteredStartupItems.first(where: { $0.id == firstID }) {
                        Button(viewModel.tr("Im Finder zeigen", "Show in Finder"), systemImage: "folder") {
                            revealFile(at: item.plistPath)
                        }
                        Button(viewModel.tr("Konfigurationspfad kopieren", "Copy configuration path"), systemImage: "doc.on.doc") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(item.plistPath, forType: .string)
                        }
                    }
                } primaryAction: { ids in
                    if let firstID = ids.first,
                       let item = viewModel.filteredStartupItems.first(where: { $0.id == firstID }) {
                        revealFile(at: item.plistPath)
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func revealFile(at path: String) {
        guard !path.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}

@MainActor
private struct StartupImpactBadge: View {
    let impact: StartupImpact
    let language: AppLanguage

    private var badgeColor: Color {
        switch impact {
        case .high: return .orange
        case .medium: return .blue
        case .low: return .teal
        case .none: return .secondary
        }
    }

    var body: some View {
        Text(impact.title(in: language))
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(badgeColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(badgeColor.opacity(0.14))
            )
    }
}

// MARK: - 3. Benutzer (UsersPageView)

@MainActor
struct UsersPageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @State private var expandedUIDs: Set<uid_t> = [getuid()]

    var body: some View {
        let lang = viewModel.language

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: SidebarSection.users.title(in: lang),
                subtitle: viewModel.tr(
                    "Aktive Benutzersitzungen und zugehörige Prozesse",
                    "Active user sessions and associated processes"
                )
            ) {
                Button(viewModel.tr("Task beenden", "End task"), systemImage: "nosign") {
                    Task {
                        await viewModel.endSelectedTask(force: false)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(viewModel.selectedPID == nil)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                Divider()
                    .frame(height: 18)

                Button(viewModel.tr("Neuen Task ausführen", "Run new task"), systemImage: "plus.square.on.square") {
                    viewModel.isNewTaskSheetPresented = true
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.04)))
            }

            Divider()

            // Header Row
            HStack(spacing: 0) {
                Text(viewModel.tr("Benutzer / Prozess", "User / Process"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 14)
                    .frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)

                Text("Status")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 120, alignment: .leading)

                Text("CPU")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 10)
                    .frame(width: 95, alignment: .trailing)

                Text(viewModel.tr("Arbeitsspeicher", "Memory"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 14)
                    .frame(width: 130, alignment: .trailing)
            }
            .frame(height: 36)
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            if viewModel.userSessions.isEmpty {
                ContentUnavailableView(
                    viewModel.tr("Keine Benutzersitzungen", "No user sessions"),
                    systemImage: "person.2",
                    description: Text(viewModel.tr("Benutzerdaten werden erfasst…", "Collecting user sessions…"))
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(viewModel.userSessions) { session in
                            let isExpanded = expandedUIDs.contains(session.uid)
                            UserSessionHeaderRow(
                                session: session,
                                language: lang,
                                isExpanded: isExpanded,
                                onToggle: {
                                    if isExpanded {
                                        expandedUIDs.remove(session.uid)
                                    } else {
                                        expandedUIDs.insert(session.uid)
                                    }
                                }
                            )

                            Divider()

                            if isExpanded {
                                ForEach(session.processes) { proc in
                                    UserProcessChildRow(
                                        process: proc,
                                        language: lang,
                                        isSelected: viewModel.selectedPID == proc.pid,
                                        onSelect: {
                                            viewModel.selectedPID = proc.pid
                                        },
                                        onInspectDetails: {
                                            viewModel.selectedPID = proc.pid
                                            viewModel.selectedSection = .details
                                        }
                                    )
                                }
                                Divider()
                            }
                        }
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

@MainActor
private struct UserSessionHeaderRow: View {
    let session: UserSessionSummary
    let language: AppLanguage
    let isExpanded: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(
                    isExpanded
                        ? language.text("Sitzung reduzieren", "Collapse session")
                        : language.text("Sitzung erweitern", "Expand session"),
                    systemImage: isExpanded ? "chevron.down" : "chevron.right",
                    action: onToggle
                )
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 18)

                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)

                Text("\(session.fullName) (\(session.processCount))")
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 4)
            }
            .padding(.leading, 10)
            .frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Circle()
                    .fill(session.statusDE == "Aktiv" ? Color.green : Color.secondary)
                    .frame(width: 7, height: 7)
                Text(session.status(in: language))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 120, alignment: .leading)

            Text(GermanMetricFormatter.adaptiveCPUPercent(session.cpuPercent, language: language))
                .font(.system(size: 12.5, weight: .medium))
                .monospacedDigit()
                .padding(.trailing, 10)
                .frame(width: 95, alignment: .trailing)

            Text(GermanMetricFormatter.memoryMB(session.memoryBytes, language: language))
                .font(.system(size: 12.5, weight: .medium))
                .monospacedDigit()
                .padding(.trailing, 14)
                .frame(width: 130, alignment: .trailing)
        }
        .frame(height: 36)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.55))
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
    }
}

@MainActor
private struct UserProcessChildRow: View {
    let process: ProcessRow
    let language: AppLanguage
    let isSelected: Bool
    let onSelect: () -> Void
    let onInspectDetails: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Spacer().frame(width: 30)
                ProcessIconView(process: process, size: 15)
                Text(process.name)
                    .font(.system(size: 12))
                    .lineLimit(1)
                Spacer(minLength: 4)
            }
            .padding(.leading, 10)
            .frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 4) {
                if process.status == .efficiencyMode {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.green)
                    Text(language.text("Effizienz", "Efficiency"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } else {
                    Text("PID \(process.pid)")
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 120, alignment: .leading)

            Text(GermanMetricFormatter.adaptiveCPUPercent(process.cpuPercent, language: language))
                .font(.system(size: 12))
                .monospacedDigit()
                .padding(.trailing, 10)
                .frame(width: 95, alignment: .trailing)

            Text(GermanMetricFormatter.memoryMB(process.memoryBytes, language: language))
                .font(.system(size: 12))
                .monospacedDigit()
                .padding(.trailing, 14)
                .frame(width: 130, alignment: .trailing)
        }
        .frame(height: 28)
        .background(
            isSelected
                ? Color.accentColor.opacity(0.16)
                : (isHovered ? Color.primary.opacity(0.04) : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: onInspectDetails)
        .onTapGesture(count: 1, perform: onSelect)
        .onHover { isHovered = $0 }
    }
}

// MARK: - 4. Details (DetailsPageView)

@MainActor
struct DetailsPageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @State private var sortOrder: [KeyPathComparator<ProcessRow>] = [
        .init(\.cpuPercent, order: .reverse)
    ]

    private var sortedDetailsProcesses: [ProcessRow] {
        viewModel.allFlatDetailsProcesses.sorted(using: sortOrder)
    }

    var body: some View {
        @Bindable var bindableVM = viewModel
        let lang = viewModel.language

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: SidebarSection.details.title(in: lang),
                subtitle: viewModel.tr(
                    "Technische Prozessübersicht mit PID, Benutzer, Threads und Abbildpfad",
                    "Technical process overview with PID, user, threads, and executable path"
                )
            ) {
                Button(viewModel.tr("Task beenden", "End task"), systemImage: "nosign") {
                    Task {
                        await viewModel.endSelectedTask(force: false)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(viewModel.selectedPID == nil)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                Button(viewModel.tr("Effizienzmodus", "Efficiency mode"), systemImage: "leaf") {
                    Task {
                        await viewModel.toggleEfficiencyModeForSelectedTask()
                    }
                }
                .buttonStyle(.borderless)
                .disabled(viewModel.selectedPID == nil)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                Divider()
                    .frame(height: 18)

                Button(viewModel.tr("Neuen Task ausführen", "Run new task"), systemImage: "plus.square.on.square") {
                    viewModel.isNewTaskSheetPresented = true
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.04)))
            }

            Divider()

            if sortedDetailsProcesses.isEmpty {
                ContentUnavailableView(
                    viewModel.tr("Keine Prozessdetails gefunden", "No process details found"),
                    systemImage: "list.bullet.rectangle",
                    description: Text(
                        viewModel.tr(
                            "Passen Sie den Suchbegriff an oder warten Sie auf die nächste Aktualisierung.",
                            "Adjust the search query or wait for the next refresh."
                        )
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(
                    sortedDetailsProcesses,
                    selection: $bindableVM.selectedPID,
                    sortOrder: $sortOrder
                ) {
                    TableColumn("Name", value: \.name) { row in
                        HStack(spacing: 6) {
                            ProcessIconView(process: row, size: 15)
                            Text(row.name)
                                .font(.system(size: 12))
                                .lineLimit(1)
                        }
                    }
                    .width(min: 150, ideal: 210)

                    TableColumn("PID", value: \.pid) { row in
                        Text("\(row.pid)")
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 55, ideal: 68)

                    TableColumn("Status") { row in
                        HStack(spacing: 4) {
                            if row.status == .efficiencyMode {
                                Image(systemName: "leaf.fill")
                                    .foregroundStyle(.green)
                                    .font(.system(size: 10))
                                Text(ProcessStatus.efficiencyMode.label(in: lang))
                                    .font(.system(size: 11.5))
                            } else if row.status == .suspended {
                                Text(ProcessStatus.suspended.label(in: lang))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(viewModel.tr("Wird ausgeführt", "Running"))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .width(min: 105, ideal: 125)

                    TableColumn(viewModel.tr("Benutzername", "User name"), value: \.user) { row in
                        Text(row.user)
                            .font(.system(size: 12))
                            .lineLimit(1)
                    }
                    .width(min: 85, ideal: 110)

                    TableColumn("CPU", value: \.cpuPercent) { row in
                        Text(GermanMetricFormatter.adaptiveCPUPercent(row.cpuPercent, language: lang))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 65, ideal: 78)

                    TableColumn(viewModel.tr("Arbeitsspeicher", "Memory"), value: \.memoryBytes) { row in
                        Text(GermanMetricFormatter.memoryMB(row.memoryBytes, language: lang))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 100, ideal: 118)

                    TableColumn("Threads", value: \.threads) { row in
                        Text("\(row.threads)")
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 60, ideal: 72)

                    TableColumn("Handles", value: \.portsOrHandles) { row in
                        Text("\(row.portsOrHandles)")
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 68, ideal: 82)

                    TableColumn(viewModel.tr("Abbildpfad", "Image path"), value: \.executablePath) { row in
                        Text(row.executablePath.isEmpty ? "–" : row.executablePath)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(row.executablePath)
                    }
                    .width(min: 160, ideal: 260)
                }
                .contextMenu(forSelectionType: ProcessRow.ID.self) { pids in
                    if let pid = pids.first {
                        Button(viewModel.tr("Task beenden", "End task"), systemImage: "nosign") {
                            viewModel.selectedPID = pid
                            Task {
                                await viewModel.endSelectedTask(force: false)
                            }
                        }

                        Button(viewModel.tr("Task sofort beenden", "Force quit task"), systemImage: "xmark.octagon") {
                            viewModel.selectedPID = pid
                            Task {
                                await viewModel.endSelectedTask(force: true)
                            }
                        }

                        Button(viewModel.tr("Effizienzmodus umschalten", "Toggle efficiency mode"), systemImage: "leaf") {
                            viewModel.selectedPID = pid
                            Task {
                                await viewModel.toggleEfficiencyModeForSelectedTask()
                            }
                        }

                        if let proc = sortedDetailsProcesses.first(where: { $0.pid == pid }),
                           !proc.executablePath.isEmpty {
                            Divider()
                            Button(viewModel.tr("Im Finder zeigen", "Show in Finder"), systemImage: "folder") {
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: proc.executablePath)])
                            }
                        }
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - 5. Dienste (ServicesPageView)

@MainActor
struct ServicesPageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @State private var selectedServiceID: ServiceItem.ID?

    private var selectedService: ServiceItem? {
        guard let selectedServiceID else { return nil }
        return viewModel.filteredServices.first { $0.id == selectedServiceID }
    }

    var body: some View {
        let lang = viewModel.language

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: SidebarSection.services.title(in: lang),
                subtitle: viewModel.tr(
                    "Hintergrunddienste und Daemons (launchd)",
                    "Background services and daemons (launchd)"
                )
            ) {
                Button(viewModel.tr("Zu Details wechseln", "Go to details"), systemImage: "list.bullet.rectangle") {
                    if let pid = selectedService?.pid {
                        viewModel.selectedPID = pid
                        viewModel.selectedSection = .details
                    }
                }
                .buttonStyle(.borderless)
                .disabled(selectedService?.pid == nil)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                Divider()
                    .frame(height: 18)

                Button(viewModel.tr("Neuen Task ausführen", "Run new task"), systemImage: "plus.square.on.square") {
                    viewModel.isNewTaskSheetPresented = true
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.04)))
            }

            Divider()

            if viewModel.filteredServices.isEmpty {
                ContentUnavailableView(
                    viewModel.tr("Keine Dienste gefunden", "No services found"),
                    systemImage: "puzzlepiece.extension",
                    description: Text(
                        viewModel.tr(
                            "Keine aktiven launchd-Dienste entsprechen dem aktuellen Filter.",
                            "No active launchd services match the current filter."
                        )
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(viewModel.filteredServices, selection: $selectedServiceID) {
                    TableColumn("Name") { service in
                        HStack(spacing: 7) {
                            Image(systemName: "gearshape.2")
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                            Text(service.label)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                    }
                    .width(min: 200, ideal: 280)

                    TableColumn("PID") { service in
                        Text(service.pid.map(String.init) ?? "–")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 55, ideal: 72)

                    TableColumn(viewModel.tr("Beschreibung", "Description")) { service in
                        Text(lang == .english ? service.descriptionDE.replacingOccurrences(of: "Drittanbieter", with: "Third-party") : service.descriptionDE)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 180, ideal: 260)

                    TableColumn("Status") { service in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(service.isRunning ? Color.green : Color.secondary)
                                .frame(width: 7, height: 7)
                            Text(service.isRunning ? viewModel.tr("Wird ausgeführt", "Running") : viewModel.tr("Beendet", "Stopped"))
                                .font(.system(size: 12))
                        }
                    }
                    .width(min: 115, ideal: 135)

                    TableColumn(viewModel.tr("Domäne", "Domain")) { service in
                        Text(service.domain)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 85, ideal: 110)
                }
                .contextMenu(forSelectionType: ServiceItem.ID.self) { ids in
                    if let id = ids.first,
                       let service = viewModel.filteredServices.first(where: { $0.id == id }) {
                        if let pid = service.pid {
                            Button(viewModel.tr("Zu Details wechseln", "Go to details"), systemImage: "list.bullet.rectangle") {
                                viewModel.selectedPID = pid
                                viewModel.selectedSection = .details
                            }
                        }
                        Button(viewModel.tr("Dienst-Label kopieren", "Copy service label"), systemImage: "doc.on.doc") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(service.label, forType: .string)
                        }
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - 6. Einstellungen (SettingsPageView)

private struct DiagnosticExportPayload: Codable, Sendable {
    let exportedAtISO8601: String
    let cpuBrand: String
    let cpuUsagePercent: Double
    let memoryUsedBytes: UInt64
    let memoryTotalBytes: UInt64
    let diskVolume: String
    let diskActivePercent: Double
    let networkInterface: String
    let gpuName: String
    let processCount: Int
}

@MainActor
struct SettingsPageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @State private var exportFeedbackMessage: String?
    @State private var exportIsError: Bool = false

    var body: some View {
        @Bindable var bindableVM = viewModel
        let lang = viewModel.language

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: SidebarSection.settings.title(in: lang),
                subtitle: viewModel.tr(
                    "Sprache, Darstellung, Echtzeit-Abtastung und verschlüsselter Diagnoseexport",
                    "Language, appearance, real-time sampling, and encrypted diagnostic export"
                )
            ) {
                EmptyView()
            }

            Divider()

            Form {
                Section(viewModel.tr("Sprache", "Language")) {
                    Picker(viewModel.tr("App-Sprache", "App language"), selection: $bindableVM.language) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(option.displayName).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .help(viewModel.tr("Sprache zwischen Deutsch und Englisch umschalten", "Switch language between German and English"))
                }

                Section(viewModel.tr("Statusleiste (Menüleiste)", "Status Bar (Menu Bar)")) {
                    Toggle(
                        viewModel.tr(
                            "Statusleistenicon in der macOS-Menüleiste anzeigen",
                            "Show status bar icon in macOS menu bar"
                        ),
                        isOn: $bindableVM.isMenuBarInserted
                    )

                    Picker(
                        viewModel.tr("Datenanzeige im Statusleistenicon", "Data display in status bar icon"),
                        selection: $bindableVM.menuBarDisplayMode
                    ) {
                        ForEach(MenuBarDisplayMode.allCases) { mode in
                            Text(mode.title(in: lang)).tag(mode)
                        }
                    }
                    .disabled(!viewModel.isMenuBarInserted)

                    HStack {
                        Text(viewModel.tr("Live-Vorschau", "Live preview"))
                            .foregroundStyle(.secondary)
                        Spacer()
                        MenuBarStatusLabelView(readout: viewModel.menuBarTelemetry)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 0.75)
                            )
                            .opacity(viewModel.isMenuBarInserted ? 1.0 : 0.45)
                    }
                }

                Section(viewModel.tr("Darstellung & Fenster", "Appearance & Window")) {
                    Picker(viewModel.tr("App-Design", "App theme"), selection: $bindableVM.appearancePreference) {
                        ForEach(AppAppearancePreference.allCases) { pref in
                            Text(pref.title(in: lang)).tag(pref)
                        }
                    }

                    Picker(viewModel.tr("Standard-CPU-Diagrammansicht", "Default CPU graph view"), selection: $bindableVM.cpuGraphMode) {
                        ForEach(CPUGraphMode.allCases) { mode in
                            Text(mode.title(in: lang)).tag(mode)
                        }
                    }

                    Toggle(
                        viewModel.tr(
                            "Navigationsbezeichnungen in der Seitenleiste anzeigen",
                            "Show navigation labels in sidebar"
                        ),
                        isOn: $bindableVM.isSidebarExpanded
                    )
                }

                Section(viewModel.tr("Echtzeit-Aktualisierung", "Real-Time Updates")) {
                    Picker(viewModel.tr("Aktualisierungsgeschwindigkeit", "Update speed"), selection: $bindableVM.updateSpeed) {
                        ForEach(UpdateSpeed.allCases) { speed in
                            Text(speed.title(in: lang)).tag(speed)
                        }
                    }

                    HStack {
                        Text(viewModel.tr("Letzte Messung", "Last sample"))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(
                            viewModel.latestSnapshot.timestamp.formatted(
                                Date.FormatStyle(date: .numeric, time: .standard, locale: lang.locale)
                            )
                        )
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    }
                }

                Section(viewModel.tr("Sicherheit & Verschlüsselte Diagnose", "Security & Encrypted Diagnostics")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(
                            viewModel.tr(
                                "Diagnoseberichte werden mit CryptoKit (AES-256-GCM) authentifiziert verschlüsselt. Der symmetrische Schlüssel wird ausschließlich im macOS Datenschutz-Schlüsselbund verwaltet.",
                                "Diagnostic reports are authenticated and encrypted using CryptoKit (AES-256-GCM). The symmetric key is managed exclusively in the macOS Data Protection Keychain."
                            )
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            Button(
                                viewModel.tr(
                                    "Verschlüsselten Diagnosebericht exportieren…",
                                    "Export encrypted diagnostic report…"
                                ),
                                systemImage: "lock.doc"
                            ) {
                                exportEncryptedDiagnostics()
                            }
                            .controlSize(.regular)

                            if let exportFeedbackMessage {
                                Text(exportFeedbackMessage)
                                    .font(.system(size: 12))
                                    .foregroundStyle(exportIsError ? Color.red : Color.green)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .formStyle(.grouped)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func exportEncryptedDiagnostics() {
        exportFeedbackMessage = nil
        exportIsError = false

        let snap = viewModel.latestSnapshot
        let payload = DiagnosticExportPayload(
            exportedAtISO8601: snap.timestamp.ISO8601Format(),
            cpuBrand: snap.cpu.brandString,
            cpuUsagePercent: snap.cpu.totalUsagePercent,
            memoryUsedBytes: snap.memory.usedBytes,
            memoryTotalBytes: snap.memory.totalBytes,
            diskVolume: snap.disk.volumeName,
            diskActivePercent: snap.disk.activePercent,
            networkInterface: snap.network.interfaceName,
            gpuName: snap.gpu.deviceName,
            processCount: snap.cpu.processCount
        )

        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let plaintext = try encoder.encode(payload)
            let vault = KeychainDiagnosticVault()
            let sealedData = try vault.sealSnapshot(plaintext)

            let savePanel = NSSavePanel()
            savePanel.title = viewModel.tr(
                "Verschlüsselten Diagnosebericht speichern",
                "Save Encrypted Diagnostic Report"
            )
            savePanel.nameFieldStringValue = viewModel.tr(
                "TaskManager-Diagnose.tmvault",
                "TaskManager-Diagnostics.tmvault"
            )
            savePanel.allowedContentTypes = [.data]
            savePanel.canCreateDirectories = true

            guard savePanel.runModal() == .OK, let targetURL = savePanel.url else {
                return
            }

            try sealedData.write(to: targetURL, options: .atomic)
            exportIsError = false
            exportFeedbackMessage = viewModel.tr(
                "Verschlüsselt gespeichert: \(targetURL.lastPathComponent)",
                "Saved encrypted report: \(targetURL.lastPathComponent)"
            )
        } catch {
            exportIsError = true
            exportFeedbackMessage = viewModel.localizedErrorMessage(for: error)
        }
    }
}

// MARK: - 7. Modal Dialog "Neuen Task erstellen" (NewTaskSheetView)

@MainActor
struct NewTaskSheetView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @Environment(\.dismiss) private var dismiss

    @State private var targetInput: String = ""
    @State private var inlineError: String?
    @State private var isSubmitting: Bool = false
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "plus.square.on.square")
                    .font(.system(size: 24))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.tr("Neuen Task erstellen", "Create new task"))
                        .font(.system(size: 16, weight: .semibold))
                    Text(
                        viewModel.tr(
                            "Geben Sie den Namen eines Programms oder eines Anwendungspfads an, um die Ressource sicher zu öffnen.",
                            "Type the name of a program or an application bundle path to open it safely."
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(viewModel.tr("Öffnen:", "Open:"))
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 56, alignment: .leading)

                TextField(
                    viewModel.tr(
                        "z. B. Rechner, Safari oder /Applications/Chess.app",
                        "e.g. Calculator, Safari, or /Applications/Chess.app"
                    ),
                    text: $targetInput
                )
                .textFieldStyle(.roundedBorder)
                .focused($isInputFocused)
                .onSubmit {
                    submitTask()
                }
            }

            if let inlineError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                    Text(inlineError)
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.orange.opacity(0.12))
                )
            }

            Divider()

            HStack(spacing: 10) {
                Button(viewModel.tr("Durchsuchen…", "Browse…"), systemImage: "folder") {
                    browseForApplication()
                }

                Spacer()

                Button(viewModel.tr("Abbrechen", "Cancel")) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("OK") {
                    submitTask()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(isSubmitting || targetInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 470)
        .onAppear {
            isInputFocused = true
        }
    }

    private func browseForApplication() {
        let openPanel = NSOpenPanel()
        openPanel.title = viewModel.tr("Anwendung auswählen", "Select Application")
        openPanel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = false
        openPanel.treatsFilePackagesAsDirectories = false
        openPanel.allowedContentTypes = [.applicationBundle]

        if openPanel.runModal() == .OK, let url = openPanel.url {
            targetInput = url.path
            inlineError = nil
        }
    }

    private func submitTask() {
        guard !isSubmitting else { return }
        inlineError = nil

        do {
            _ = try SafeTaskValidator.validateTargetPath(targetInput)
        } catch {
            inlineError = viewModel.localizedErrorMessage(for: error)
            return
        }

        isSubmitting = true
        Task {
            await viewModel.runNewTask(input: targetInput)
            isSubmitting = false
            if let vmError = viewModel.lastErrorMessage {
                inlineError = vmError
            } else {
                dismiss()
            }
        }
    }
}

// MARK: - Shared Secondary Header Bar

@MainActor
private struct SecondaryPageHeaderBar<TrailingContent: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let trailing: () -> TrailingContent

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                trailing()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - Previews

#Preview("Details – Populated") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .details)
    DetailsPageView()
        .environment(vm)
        .frame(width: 960, height: 560)
}

#Preview("Einstellungen – Deutsch") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .settings)
    SettingsPageView()
        .environment(vm)
        .frame(width: 760, height: 560)
}

#Preview("Settings – English") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .settings)
    vm.language = .english
    return SettingsPageView()
        .environment(vm)
        .frame(width: 760, height: 560)
}

#Preview("Neuen Task erstellen") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel()
    NewTaskSheetView()
        .environment(vm)
}
