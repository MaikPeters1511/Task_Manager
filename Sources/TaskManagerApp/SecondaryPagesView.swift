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
        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: "App-Verlauf",
                subtitle: "Kumulierte Ressourcennutzung für Apps in dieser Sitzung"
            ) {
                Button("Neuen Task ausführen", systemImage: "plus.square.on.square") {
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
                    "Kein App-Verlauf vorhanden",
                    systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90",
                    description: Text("Sobald Apps ausgeführt werden, erscheint hier deren kumulierte CPU- und Speichernutzung.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(filteredHistory, selection: $selectedAppID) {
                    TableColumn("Name") { item in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .lineLimit(1)
                            Text(item.publisher)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 2)
                    }
                    .width(min: 220, ideal: 300)

                    TableColumn("CPU-Zeit") { item in
                        Text(GermanMetricFormatter.durationHMS(item.cpuTimeSeconds))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 100, ideal: 120)

                    TableColumn("Netzwerk") { item in
                        Text(GermanMetricFormatter.memoryMB(item.networkBytes))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 100, ideal: 130)

                    TableColumn("Spitzen-Arbeitsspeicher") { item in
                        Text(GermanMetricFormatter.memoryMB(item.peakMemoryBytes))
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
        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: "Autostart von Apps",
                subtitle: "Registrierte macOS LaunchAgents beim Anmelden"
            ) {
                Button("Im Finder zeigen", systemImage: "folder") {
                    if let item = selectedItem {
                        revealFile(at: item.plistPath)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(selectedItem == nil)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .help("Ausgewählte LaunchAgent-Datei im Finder anzeigen")

                Divider()
                    .frame(height: 18)

                Button("Neuen Task ausführen", systemImage: "plus.square.on.square") {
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
                    "Keine Autostart-Einträge gefunden",
                    systemImage: "gauge.with.needle",
                    description: Text("Es wurden keine passenden LaunchAgents gefunden.")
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

                    TableColumn("Herausgeber") { item in
                        Text(item.publisher)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .width(min: 140, ideal: 190)

                    TableColumn("Status") { item in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(item.isEnabled ? Color.green : Color.secondary)
                                .frame(width: 7, height: 7)
                            Text(item.isEnabled ? "Aktiviert" : "Deaktiviert")
                                .foregroundStyle(item.isEnabled ? .primary : .secondary)
                        }
                    }
                    .width(min: 105, ideal: 125)

                    TableColumn("Startauswirkung") { item in
                        StartupImpactBadge(impact: item.impact)
                    }
                    .width(min: 120, ideal: 150)
                }
                .contextMenu(forSelectionType: StartupAppItem.ID.self) { ids in
                    if let firstID = ids.first,
                       let item = viewModel.filteredStartupItems.first(where: { $0.id == firstID }) {
                        Button("Im Finder zeigen", systemImage: "folder") {
                            revealFile(at: item.plistPath)
                        }
                        Button(" Konfigurationspfad kopieren", systemImage: "doc.on.doc") {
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

    private var badgeColor: Color {
        switch impact {
        case .high: return .orange
        case .medium: return .blue
        case .low: return .teal
        case .none: return .secondary
        }
    }

    var body: some View {
        Text(impact.rawValue)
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
        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: "Benutzer",
                subtitle: "Aktive Benutzersitzungen und zugehörige Prozesse"
            ) {
                Button("Task beenden", systemImage: "nosign") {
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

                Button("Neuen Task ausführen", systemImage: "plus.square.on.square") {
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
                Text("Benutzer / Prozess")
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

                Text("Arbeitsspeicher")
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
                    "Keine Benutzersitzungen",
                    systemImage: "person.2",
                    description: Text("Benutzerdaten werden erfasst…")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(viewModel.userSessions) { session in
                            let isExpanded = expandedUIDs.contains(session.uid)
                            UserSessionHeaderRow(
                                session: session,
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
    let isExpanded: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(
                    isExpanded ? "Sitzung reduzieren" : "Sitzung erweitern",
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
                Text(session.statusDE)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 120, alignment: .leading)

            Text(GermanMetricFormatter.adaptiveCPUPercent(session.cpuPercent))
                .font(.system(size: 12.5, weight: .medium))
                .monospacedDigit()
                .padding(.trailing, 10)
                .frame(width: 95, alignment: .trailing)

            Text(GermanMetricFormatter.memoryMB(session.memoryBytes))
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
                    Text("Effizienz")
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

            Text(GermanMetricFormatter.adaptiveCPUPercent(process.cpuPercent))
                .font(.system(size: 12))
                .monospacedDigit()
                .padding(.trailing, 10)
                .frame(width: 95, alignment: .trailing)

            Text(GermanMetricFormatter.memoryMB(process.memoryBytes))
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

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: "Details",
                subtitle: "Technische Prozessübersicht mit PID, Benutzer, Threads und Abbildpfad"
            ) {
                Button("Task beenden", systemImage: "nosign") {
                    Task {
                        await viewModel.endSelectedTask(force: false)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(viewModel.selectedPID == nil)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                Button("Effizienzmodus", systemImage: "leaf") {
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

                Button("Neuen Task ausführen", systemImage: "plus.square.on.square") {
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
                    "Keine Prozessdetails gefunden",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Passen Sie den Suchbegriff an oder warten Sie auf die nächste Aktualisierung.")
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
                                Text("Effizienzmodus")
                                    .font(.system(size: 11.5))
                            } else if row.status == .suspended {
                                Text("Angehalten")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Wird ausgeführt")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .width(min: 105, ideal: 125)

                    TableColumn("Benutzername", value: \.user) { row in
                        Text(row.user)
                            .font(.system(size: 12))
                            .lineLimit(1)
                    }
                    .width(min: 85, ideal: 110)

                    TableColumn("CPU", value: \.cpuPercent) { row in
                        Text(GermanMetricFormatter.adaptiveCPUPercent(row.cpuPercent))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 65, ideal: 78)

                    TableColumn("Arbeitsspeicher", value: \.memoryBytes) { row in
                        Text(GermanMetricFormatter.memoryMB(row.memoryBytes))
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

                    TableColumn("Abbildpfad", value: \.executablePath) { row in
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
                        Button("Task beenden", systemImage: "nosign") {
                            viewModel.selectedPID = pid
                            Task {
                                await viewModel.endSelectedTask(force: false)
                            }
                        }

                        Button("Task sofort beenden", systemImage: "xmark.octagon") {
                            viewModel.selectedPID = pid
                            Task {
                                await viewModel.endSelectedTask(force: true)
                            }
                        }

                        Button("Effizienzmodus umschalten", systemImage: "leaf") {
                            viewModel.selectedPID = pid
                            Task {
                                await viewModel.toggleEfficiencyModeForSelectedTask()
                            }
                        }

                        if let proc = sortedDetailsProcesses.first(where: { $0.pid == pid }),
                           !proc.executablePath.isEmpty {
                            Divider()
                            Button("Im Finder zeigen", systemImage: "folder") {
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
        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: "Dienste",
                subtitle: "Hintergrunddienste und Daemons (launchd)"
            ) {
                Button("Zu Details wechseln", systemImage: "list.bullet.rectangle") {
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

                Button("Neuen Task ausführen", systemImage: "plus.square.on.square") {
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
                    "Keine Dienste gefunden",
                    systemImage: "puzzlepiece.extension",
                    description: Text("Keine aktiven launchd-Dienste entsprechen dem aktuellen Filter.")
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

                    TableColumn("Beschreibung") { service in
                        Text(service.descriptionDE)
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
                            Text(service.isRunning ? "Wird ausgeführt" : "Beendet")
                                .font(.system(size: 12))
                        }
                    }
                    .width(min: 115, ideal: 135)

                    TableColumn("Domäne") { service in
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
                            Button("Zu Details wechseln", systemImage: "list.bullet.rectangle") {
                                viewModel.selectedPID = pid
                                viewModel.selectedSection = .details
                            }
                        }
                        Button("Dienst-Label kopieren", systemImage: "doc.on.doc") {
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

        VStack(spacing: 0) {
            SecondaryPageHeaderBar(
                title: "Einstellungen",
                subtitle: "Darstellung, Echtzeit-Abtastung und verschlüsselter Diagnoseexport"
            ) {
                EmptyView()
            }

            Divider()

            Form {
                Section("Darstellung & Fenster") {
                    Picker("App-Design", selection: $bindableVM.appearancePreference) {
                        ForEach(AppAppearancePreference.allCases) { pref in
                            Text(pref.titleDE).tag(pref)
                        }
                    }

                    Picker("Standard-CPU-Diagrammansicht", selection: $bindableVM.cpuGraphMode) {
                        ForEach(CPUGraphMode.allCases) { mode in
                            Text(mode.titleDE).tag(mode)
                        }
                    }

                    Toggle(
                        "Navigationsbezeichnungen in der Seitenleiste anzeigen",
                        isOn: $bindableVM.isSidebarExpanded
                    )
                }

                Section("Echtzeit-Aktualisierung") {
                    Picker("Aktualisierungsgeschwindigkeit", selection: $bindableVM.updateSpeed) {
                        ForEach(UpdateSpeed.allCases) { speed in
                            Text(speed.titleDE).tag(speed)
                        }
                    }

                    HStack {
                        Text("Letzte Messung")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(viewModel.latestSnapshot.timestamp.formatted(date: .numeric, time: .standard))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Sicherheit & Verschlüsselte Diagnose") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Diagnoseberichte werden mit CryptoKit (AES-256-GCM) authentifiziert verschlüsselt. Der symmetrische Schlüssel wird ausschließlich im macOS Datenschutz-Schlüsselbund verwaltet.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            Button("Verschlüsselten Diagnosebericht exportieren…", systemImage: "lock.doc") {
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
            savePanel.title = "Verschlüsselten Diagnosebericht speichern"
            savePanel.nameFieldStringValue = "TaskManager-Diagnose.tmvault"
            savePanel.allowedContentTypes = [.data]
            savePanel.canCreateDirectories = true

            guard savePanel.runModal() == .OK, let targetURL = savePanel.url else {
                return
            }

            try sealedData.write(to: targetURL, options: .atomic)
            exportIsError = false
            exportFeedbackMessage = "Verschlüsselt gespeichert: \(targetURL.lastPathComponent)"
        } catch {
            exportIsError = true
            exportFeedbackMessage = error.localizedDescription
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
                    Text("Neuen Task erstellen")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Geben Sie den Namen eines Programms oder eines Anwendungspfads an, um die Ressource sicher zu öffnen.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Öffnen:")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 56, alignment: .leading)

                TextField("z. B. Rechner, Safari oder /Applications/Chess.app", text: $targetInput)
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
                Button("Durchsuchen…", systemImage: "folder") {
                    browseForApplication()
                }

                Spacer()

                Button("Abbrechen") {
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
        openPanel.title = "Anwendung auswählen"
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
            inlineError = error.localizedDescription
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

#Preview("Einstellungen") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .settings)
    SettingsPageView()
        .environment(vm)
        .frame(width: 760, height: 540)
}

#Preview("Neuen Task erstellen") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel()
    NewTaskSheetView()
        .environment(vm)
}
