import AppKit
import SwiftUI
import TaskManagerCore

// MARK: - Shared Column Metrics (Prozesse Table)

private enum ProcessColumnLayout {
    static let statusWidth: CGFloat = 94
    static let cpuWidth: CGFloat = 86
    static let memoryWidth: CGFloat = 112
    static let diskWidth: CGFloat = 96
    static let networkWidth: CGFloat = 98
    static let rowHeight: CGFloat = 29
}

// MARK: - Prozesse Main Page (Screenshot 1)

@MainActor
struct ProcessesPageView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var bindableVM = viewModel
        let lang = viewModel.language

        VStack(spacing: 0) {
            ProcessesSubheaderBar()

            Divider()

            ProcessesColumnHeaderBar()

            Divider()

            if viewModel.appProcesses.isEmpty && viewModel.backgroundProcesses.isEmpty {
                emptyProcessesState
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if !viewModel.appProcesses.isEmpty {
                            ProcessSectionHeaderRow(
                                title: "\(ProcessCategory.app.sectionTitle(in: lang)) (\(viewModel.appProcesses.count))"
                            )

                            ForEach(viewModel.appProcesses) { row in
                                ProcessTableRowView(
                                    row: row,
                                    language: lang,
                                    isChild: false,
                                    isExpanded: viewModel.expandedGroupPIDs.contains(row.pid),
                                    isSelected: viewModel.selectedPID == row.pid,
                                    totalMemoryBytes: viewModel.latestSnapshot.memory.totalBytes,
                                    onSelect: {
                                        viewModel.selectedPID = row.pid
                                    },
                                    onDoubleAction: {
                                        if !row.children.isEmpty {
                                            viewModel.toggleGroupExpansion(pid: row.pid)
                                        } else {
                                            viewModel.selectedPID = row.pid
                                            viewModel.selectedSection = .details
                                        }
                                    },
                                    onToggleExpand: {
                                        viewModel.toggleGroupExpansion(pid: row.pid)
                                    }
                                )
                                .contextMenu {
                                    processContextMenu(for: row)
                                }

                                if !row.children.isEmpty && viewModel.expandedGroupPIDs.contains(row.pid) {
                                    ForEach(row.children) { child in
                                        ProcessTableRowView(
                                            row: child,
                                            language: lang,
                                            isChild: true,
                                            isExpanded: false,
                                            isSelected: viewModel.selectedPID == child.pid,
                                            totalMemoryBytes: viewModel.latestSnapshot.memory.totalBytes,
                                            onSelect: {
                                                viewModel.selectedPID = child.pid
                                            },
                                            onDoubleAction: {
                                                viewModel.selectedPID = child.pid
                                                viewModel.selectedSection = .details
                                            },
                                            onToggleExpand: {}
                                        )
                                        .contextMenu {
                                            processContextMenu(for: child)
                                        }
                                    }
                                }
                            }
                        }

                        if !viewModel.backgroundProcesses.isEmpty {
                            ProcessSectionHeaderRow(
                                title: "\(ProcessCategory.background.sectionTitle(in: lang)) (\(viewModel.backgroundProcesses.count))"
                            )

                            ForEach(viewModel.backgroundProcesses) { row in
                                ProcessTableRowView(
                                    row: row,
                                    language: lang,
                                    isChild: false,
                                    isExpanded: viewModel.expandedGroupPIDs.contains(row.pid),
                                    isSelected: viewModel.selectedPID == row.pid,
                                    totalMemoryBytes: viewModel.latestSnapshot.memory.totalBytes,
                                    onSelect: {
                                        viewModel.selectedPID = row.pid
                                    },
                                    onDoubleAction: {
                                        viewModel.selectedPID = row.pid
                                        viewModel.selectedSection = .details
                                    },
                                    onToggleExpand: {}
                                )
                                .contextMenu {
                                    processContextMenu(for: row)
                                }
                            }
                        }
                    }
                    .padding(.bottom, 12)
                }
                .background(Color(nsColor: .textBackgroundColor))
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .onDeleteCommand {
            guard viewModel.selectedPID != nil else { return }
            Task {
                await viewModel.endSelectedTask(force: false)
            }
        }
        .onChange(of: bindableVM.searchQuery) { _, newValue in
            // Auto-expand matching parent groups during search
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                for app in viewModel.appProcesses where !app.children.isEmpty {
                    viewModel.expandedGroupPIDs.insert(app.pid)
                }
            }
        }
    }

    @ViewBuilder
    private var emptyProcessesState: some View {
        let trimmed = viewModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            ContentUnavailableView(
                viewModel.tr("Keine Prozesse gefunden", "No processes found"),
                systemImage: "magnifyingglass",
                description: Text(
                    viewModel.tr(
                        "Keine laufenden Apps oder Hintergrundprozesse entsprechen „\(trimmed)“.",
                        "No running apps or background processes match \"\(trimmed)\"."
                    )
                )
            )
        } else {
            ContentUnavailableView(
                viewModel.tr("Prozesse werden geladen", "Loading processes"),
                systemImage: "square.grid.2x2",
                description: Text(viewModel.tr("Systemmetriken werden erfasst…", "Collecting system metrics…"))
            )
        }
    }

    @ViewBuilder
    private func processContextMenu(for row: ProcessRow) -> some View {
        Button(viewModel.tr("Task beenden", "End task"), systemImage: "nosign") {
            viewModel.selectedPID = row.pid
            Task {
                await viewModel.endSelectedTask(force: false)
            }
        }

        Button(viewModel.tr("Task sofort beenden", "Force quit task"), systemImage: "xmark.octagon") {
            viewModel.selectedPID = row.pid
            Task {
                await viewModel.endSelectedTask(force: true)
            }
        }

        Button(
            row.status == .efficiencyMode
                ? viewModel.tr("Effizienzmodus deaktivieren", "Disable efficiency mode")
                : viewModel.tr("Effizienzmodus", "Efficiency mode"),
            systemImage: "leaf"
        ) {
            viewModel.selectedPID = row.pid
            Task {
                await viewModel.toggleEfficiencyModeForSelectedTask()
            }
        }

        Divider()

        Button(viewModel.tr("Im Finder zeigen", "Show in Finder"), systemImage: "folder") {
            revealInFinder(path: row.executablePath)
        }
        .disabled(row.executablePath.isEmpty)

        Button(viewModel.tr("Zu Details wechseln", "Go to details"), systemImage: "list.bullet.rectangle") {
            viewModel.selectedPID = row.pid
            viewModel.selectedSection = .details
        }
    }

    private func revealInFinder(path: String) {
        guard !path.isEmpty else { return }
        let url = URL(fileURLWithPath: path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

// MARK: - Prozesse Action Toolbar

@MainActor
private struct ProcessesSubheaderBar: View {
    @Environment(TaskManagerViewModel.self) private var viewModel

    var body: some View {
        @Bindable var bindableVM = viewModel
        let lang = viewModel.language
        let selectedProc = viewModel.selectedProcess
        let isEfficiencyActive = (selectedProc?.status == .efficiencyMode)
        let moreOptionsTitle = viewModel.tr("Weitere Optionen", "More options")

        HStack(spacing: 10) {
            Text(SidebarSection.processes.title(in: lang))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer(minLength: 12)

            Button(viewModel.tr("Neuen Task ausführen", "Run new task"), systemImage: "plus.square.on.square") {
                viewModel.isNewTaskSheetPresented = true
            }
            .buttonStyle(.borderless)
            .controlSize(.regular)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primary.opacity(0.04))
            )
            .help(viewModel.tr("Neuen Task ausführen (⌘N)", "Run new task (⌘N)"))

            Divider()
                .frame(height: 18)

            Button(viewModel.tr("Task beenden", "End task"), systemImage: "nosign") {
                Task {
                    await viewModel.endSelectedTask(force: false)
                }
            }
            .buttonStyle(.borderless)
            .disabled(viewModel.selectedPID == nil)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .help(viewModel.tr("Ausgewählten Prozess beenden", "End selected process"))

            Button(viewModel.tr("Effizienzmodus", "Efficiency mode"), systemImage: "leaf") {
                Task {
                    await viewModel.toggleEfficiencyModeForSelectedTask()
                }
            }
            .buttonStyle(.borderless)
            .disabled(viewModel.selectedPID == nil)
            .foregroundStyle(isEfficiencyActive ? Color.green : Color.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isEfficiencyActive ? Color.green.opacity(0.12) : Color.clear)
            )
            .help(viewModel.tr("Effizienzmodus für ausgewählten Prozess umschalten (⌘E)", "Toggle efficiency mode for selected process (⌘E)"))

            Menu(moreOptionsTitle, systemImage: "ellipsis") {
                Button(viewModel.tr("Jetzt aktualisieren", "Refresh now"), systemImage: "arrow.clockwise") {
                    Task {
                        await viewModel.refreshOnce()
                    }
                }

                Divider()

                Button(viewModel.tr("Alle Gruppen erweitern", "Expand all groups"), systemImage: "arrow.up.left.and.arrow.down.right") {
                    for app in viewModel.appProcesses where !app.children.isEmpty {
                        viewModel.expandedGroupPIDs.insert(app.pid)
                    }
                }

                Button(viewModel.tr("Alle Gruppen reduzieren", "Collapse all groups"), systemImage: "arrow.down.right.and.arrow.up.left") {
                    viewModel.expandedGroupPIDs.removeAll()
                }

                Divider()

                Picker(viewModel.tr("Aktualisierungsgeschwindigkeit", "Update speed"), selection: $bindableVM.updateSpeed) {
                    ForEach(UpdateSpeed.allCases) { speed in
                        Text(speed.title(in: lang)).tag(speed)
                    }
                }
            }
            .labelStyle(.iconOnly)
            .menuIndicator(.hidden)
            .buttonStyle(.borderless)
            .frame(width: 28, height: 28)
            .help(moreOptionsTitle)
            .accessibilityLabel(moreOptionsTitle)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - Sticky Windows 11 Summary Column Header Bar

@MainActor
private struct ProcessesColumnHeaderBar: View {
    @Environment(TaskManagerViewModel.self) private var viewModel

    var body: some View {
        let snapshot = viewModel.latestSnapshot
        let lang = viewModel.language

        HStack(spacing: 0) {
            SortableTextHeaderCell(
                title: "Name",
                language: lang,
                column: .name,
                activeColumn: viewModel.sortColumn,
                ascending: viewModel.sortAscending,
                action: { viewModel.toggleSort(column: .name) }
            )
            .frame(minWidth: 200, maxWidth: .infinity)

            headerVerticalDivider

            SortableTextHeaderCell(
                title: "Status",
                language: lang,
                column: .status,
                activeColumn: viewModel.sortColumn,
                ascending: viewModel.sortAscending,
                action: { viewModel.toggleSort(column: .status) }
            )
            .frame(width: ProcessColumnLayout.statusWidth)

            headerVerticalDivider

            SortableMetricHeaderCell(
                summaryText: GermanMetricFormatter.percent(snapshot.cpu.totalUsagePercent, language: lang),
                title: "CPU",
                language: lang,
                column: .cpu,
                activeColumn: viewModel.sortColumn,
                ascending: viewModel.sortAscending,
                action: { viewModel.toggleSort(column: .cpu) }
            )
            .frame(width: ProcessColumnLayout.cpuWidth)

            headerVerticalDivider

            SortableMetricHeaderCell(
                summaryText: GermanMetricFormatter.percent(snapshot.memory.usagePercent, language: lang),
                title: viewModel.tr("Arbeitsspeicher", "Memory"),
                language: lang,
                column: .memory,
                activeColumn: viewModel.sortColumn,
                ascending: viewModel.sortAscending,
                action: { viewModel.toggleSort(column: .memory) }
            )
            .frame(width: ProcessColumnLayout.memoryWidth)

            headerVerticalDivider

            SortableMetricHeaderCell(
                summaryText: GermanMetricFormatter.percent(snapshot.disk.activePercent, language: lang),
                title: viewModel.tr("Datenträger", "Disk"),
                language: lang,
                column: .disk,
                activeColumn: viewModel.sortColumn,
                ascending: viewModel.sortAscending,
                action: { viewModel.toggleSort(column: .disk) }
            )
            .frame(width: ProcessColumnLayout.diskWidth)

            headerVerticalDivider

            SortableMetricHeaderCell(
                summaryText: GermanMetricFormatter.percent(snapshot.network.utilizationPercent, language: lang),
                title: viewModel.tr("Netzwerk", "Network"),
                language: lang,
                column: .network,
                activeColumn: viewModel.sortColumn,
                ascending: viewModel.sortAscending,
                action: { viewModel.toggleSort(column: .network) }
            )
            .frame(width: ProcessColumnLayout.networkWidth)
        }
        .frame(height: 52)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var headerVerticalDivider: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor).opacity(0.65))
            .frame(width: 0.75)
    }
}

@MainActor
private struct SortableTextHeaderCell: View {
    let title: String
    let language: AppLanguage
    let column: ProcessSortColumn
    let activeColumn: ProcessSortColumn
    let ascending: Bool
    let action: () -> Void

    @State private var isHovered = false

    private var isActive: Bool {
        column == activeColumn
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                if isActive {
                    Image(systemName: ascending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, 5)
                } else {
                    Spacer(minLength: 14)
                }

                Spacer(minLength: 0)

                HStack {
                    Text(title)
                        .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                        .foregroundStyle(isActive ? .primary : .secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(cellBackground)
            .overlay(alignment: .top) {
                if isActive {
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(height: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(language.text("\(title), sortieren", "\(title), sort"))
    }

    private var cellBackground: Color {
        if isActive {
            return Color.cyan.opacity(0.08)
        } else if isHovered {
            return Color.primary.opacity(0.04)
        } else {
            return Color.clear
        }
    }
}

@MainActor
private struct SortableMetricHeaderCell: View {
    let summaryText: String
    let title: String
    let language: AppLanguage
    let column: ProcessSortColumn
    let activeColumn: ProcessSortColumn
    let ascending: Bool
    let action: () -> Void

    @State private var isHovered = false

    private var isActive: Bool {
        column == activeColumn
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 3) {
                    Spacer(minLength: 0)
                    if isActive {
                        Image(systemName: ascending ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    Text(summaryText)
                        .font(.system(size: 15, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }
                .padding(.top, 6)

                Text(title)
                    .font(.system(size: 11))
                    .foregroundStyle(isActive ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.bottom, 5)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            .background(cellBackground)
            .overlay(alignment: .top) {
                if isActive {
                    Rectangle()
                        .fill(Color.accentColor)
                        .frame(height: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(language.text("\(title): \(summaryText) — Klicken zum Sortieren", "\(title): \(summaryText) — Click to sort"))
        .accessibilityLabel(language.text("\(title), \(summaryText), sortieren", "\(title), \(summaryText), sort"))
    }

    private var cellBackground: Color {
        if isActive {
            return Color.cyan.opacity(0.11)
        } else if isHovered {
            return Color.primary.opacity(0.04)
        } else {
            return Color.clear
        }
    }
}

// MARK: - Section Group Banner Row ("Apps (2)" / "Hintergrundprozesse (56)")

@MainActor
private struct ProcessSectionHeaderRow: View {
    let title: String

    var body: some View {
        HStack(spacing: 0) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.leading, 12)
                .frame(minWidth: 200, maxWidth: .infinity, alignment: .leading)

            columnDivider
            Color.clear.frame(width: ProcessColumnLayout.statusWidth)
            columnDivider
            Color.clear.frame(width: ProcessColumnLayout.cpuWidth)
            columnDivider
            Color.clear.frame(width: ProcessColumnLayout.memoryWidth)
            columnDivider
            Color.clear.frame(width: ProcessColumnLayout.diskWidth)
            columnDivider
            Color.clear.frame(width: ProcessColumnLayout.networkWidth)
        }
        .frame(height: 34)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var columnDivider: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor).opacity(0.35))
            .frame(width: 0.75)
    }
}

// MARK: - Individual Process Row with Sky-Blue Heatmap Cells

@MainActor
private struct ProcessTableRowView: View {
    let row: ProcessRow
    let language: AppLanguage
    let isChild: Bool
    let isExpanded: Bool
    let isSelected: Bool
    let totalMemoryBytes: UInt64
    let onSelect: () -> Void
    let onDoubleAction: () -> Void
    let onToggleExpand: () -> Void

    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme

    private var displayTitle: String {
        if !isChild && !row.children.isEmpty {
            return "\(row.name) (\(row.totalGroupProcessCount))"
        }
        return row.name
    }

    private var cpuHeatIntensity: Double {
        let base = ResourceHeatmap.intensity(forPercent: row.cpuPercent)
        return min(1.0, base * 2.2)
    }

    private var memoryHeatIntensity: Double {
        let raw = ResourceHeatmap.memoryIntensity(bytes: row.memoryBytes, totalMemoryBytes: totalMemoryBytes)
        return min(1.0, raw * 3.2)
    }

    private var diskHeatIntensity: Double {
        min(1.0, max(0.0, row.diskBytesPerSec / (40.0 * 1_048_576.0)))
    }

    private var networkHeatIntensity: Double {
        min(1.0, max(0.0, row.networkBitsPerSec / 40_000_000.0))
    }

    var body: some View {
        HStack(spacing: 0) {
            // 1. Name + Disclosure + App Icon
            HStack(spacing: 6) {
                if isChild {
                    Spacer()
                        .frame(width: 24)
                } else if !row.children.isEmpty {
                    let expandLabel = isExpanded
                        ? language.text("Gruppe reduzieren", "Collapse group")
                        : language.text("Gruppe erweitern", "Expand group")
                    Button(
                        expandLabel,
                        systemImage: isExpanded ? "chevron.down" : "chevron.right",
                        action: onToggleExpand
                    )
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .help(
                        isExpanded
                            ? language.text("Unterprozesse ausblenden", "Hide child processes")
                            : language.text("Unterprozesse einblenden", "Show child processes")
                    )
                    .accessibilityLabel(expandLabel)
                } else {
                    Spacer()
                        .frame(width: 18)
                }

                ProcessIconView(process: row, size: 16)

                Text(displayTitle)
                    .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)
            }
            .padding(.leading, 10)
            .padding(.trailing, 6)
            .frame(minWidth: 200, maxWidth: .infinity, maxHeight: .infinity)
            .background(leadingCellBackground)

            cellVerticalDivider

            // 2. Status (Green Efficiency Leaf / Suspended)
            HStack(spacing: 4) {
                Spacer(minLength: 0)
                if row.status == .efficiencyMode {
                    let effActive = language.text("Effizienzmodus aktiv", "Efficiency mode active")
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.green)
                        .help(effActive)
                        .accessibilityLabel(effActive)
                } else if row.status == .suspended {
                    Text(ProcessStatus.suspended.label(in: language))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 8)
            .frame(width: ProcessColumnLayout.statusWidth, height: ProcessColumnLayout.rowHeight)
            .background(leadingCellBackground)

            cellVerticalDivider

            // 3. CPU Heatmap Cell
            metricHeatmapCell(
                text: GermanMetricFormatter.adaptiveCPUPercent(row.cpuPercent, language: language),
                intensity: cpuHeatIntensity,
                width: ProcessColumnLayout.cpuWidth
            )

            cellVerticalDivider

            // 4. Memory Heatmap Cell
            metricHeatmapCell(
                text: GermanMetricFormatter.memoryMB(row.memoryBytes, language: language),
                intensity: memoryHeatIntensity,
                width: ProcessColumnLayout.memoryWidth
            )

            cellVerticalDivider

            // 5. Disk Heatmap Cell
            metricHeatmapCell(
                text: GermanMetricFormatter.diskThroughput(row.diskBytesPerSec, language: language),
                intensity: diskHeatIntensity,
                width: ProcessColumnLayout.diskWidth
            )

            cellVerticalDivider

            // 6. Network Heatmap Cell
            metricHeatmapCell(
                text: GermanMetricFormatter.networkThroughput(row.networkBitsPerSec, language: language),
                intensity: networkHeatIntensity,
                width: ProcessColumnLayout.networkWidth
            )
        }
        .frame(height: ProcessColumnLayout.rowHeight)
        .overlay {
            if isSelected {
                Rectangle()
                    .strokeBorder(Color.accentColor.opacity(0.75), lineWidth: 1.0)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: onDoubleAction)
        .onTapGesture(count: 1, perform: onSelect)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var leadingCellBackground: Color {
        if isSelected {
            return Color.accentColor.opacity(0.14)
        } else if isHovered {
            return Color.primary.opacity(0.045)
        } else {
            return Color.clear
        }
    }

    private func heatmapFill(intensity: Double) -> Color {
        let clamped = min(1.0, max(0.0, intensity))
        let baseOpacity = (colorScheme == .dark) ? 0.11 : 0.14
        let scaleOpacity = (colorScheme == .dark) ? 0.36 : 0.44
        let hoverBoost = isHovered ? 0.05 : 0.0
        let selectedBoost = isSelected ? 0.08 : 0.0
        return Color.cyan.opacity(min(0.72, baseOpacity + scaleOpacity * clamped + hoverBoost + selectedBoost))
    }

    private func metricHeatmapCell(text: String, intensity: Double, width: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 12))
            .monospacedDigit()
            .foregroundStyle(.primary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(width: width, height: ProcessColumnLayout.rowHeight, alignment: .trailing)
            .background(heatmapFill(intensity: intensity))
    }

    private var cellVerticalDivider: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor).opacity(0.35))
            .frame(width: 0.75)
    }
}

// MARK: - Previews

#Preview("Prozesse – Populated") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .processes)
    ProcessesPageView()
        .environment(vm)
        .frame(width: 960, height: 620)
}

#Preview("Prozesse – Empty Search") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel(section: .processes)
    vm.searchQuery = "unbekannter_prozess_xyz"
    return ProcessesPageView()
        .environment(vm)
        .frame(width: 960, height: 500)
}
