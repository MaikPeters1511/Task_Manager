import AppKit
import SwiftUI
import TaskManagerCore

// MARK: - Native Retina Template Status Bar Renderer (Icon + Gauges + Live Metrics)

@MainActor
enum MenuBarStatusImageRenderer {
    private static let barHeight: CGFloat = 22.0

    static func render(readout: MenuBarTelemetryReadout) -> NSImage {
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 13.0, weight: .medium)
        let baseSymbol = NSImage(
            systemSymbolName: "waveform.path.ecg.rectangle",
            accessibilityDescription: nil
        )?.withSymbolConfiguration(symbolConfig)
        let iconWidth: CGFloat = 16.0
        let iconHeight: CGFloat = 14.0

        guard readout.showMetrics else {
            let totalWidth: CGFloat = 20.0
            let img = NSImage(size: NSSize(width: totalWidth, height: barHeight), flipped: false) { _ in
                if let baseSymbol {
                    let iconRect = NSRect(
                        x: (totalWidth - iconWidth) / 2.0,
                        y: (barHeight - iconHeight) / 2.0,
                        width: iconWidth,
                        height: iconHeight
                    )
                    baseSymbol.draw(in: iconRect)
                }
                return true
            }
            img.isTemplate = true
            return img
        }

        switch readout.mode {
        case .iconOnly:
            return render(
                readout: MenuBarTelemetryReadout(
                    mode: .iconOnly,
                    showMetrics: false,
                    cpuFraction: readout.cpuFraction,
                    memoryFraction: readout.memoryFraction,
                    primaryLine: nil,
                    secondaryLine: nil,
                    networkDownLine: nil,
                    networkUpLine: nil,
                    accessibilitySummary: readout.accessibilitySummary
                )
            )

        case .cpuOnly:
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor.labelColor
            ]
            let text = readout.primaryLine ?? "0%"
            let minTextWidth = ceil(("100%" as NSString).size(withAttributes: attrs).width)
            let actualSize = (text as NSString).size(withAttributes: attrs)
            let textColWidth = max(minTextWidth, ceil(actualSize.width))

            let leadingPad: CGFloat = 2.0
            let gaugeGap: CGFloat = 4.0
            let gaugeWidth: CGFloat = 3.5
            let textGap: CGFloat = 4.0
            let trailingPad: CGFloat = 2.0
            let totalWidth = leadingPad + iconWidth + gaugeGap + gaugeWidth + textGap + textColWidth + trailingPad

            let img = NSImage(size: NSSize(width: totalWidth, height: barHeight), flipped: false) { _ in
                var cursorX = leadingPad
                if let baseSymbol {
                    baseSymbol.draw(
                        in: NSRect(
                            x: cursorX,
                            y: (barHeight - iconHeight) / 2.0,
                            width: iconWidth,
                            height: iconHeight
                        )
                    )
                }
                cursorX += iconWidth + gaugeGap

                drawVerticalMeter(
                    x: cursorX,
                    y: 4.0,
                    width: gaugeWidth,
                    height: 14.0,
                    fraction: readout.cpuFraction
                )
                cursorX += gaugeWidth + textGap

                let drawX = cursorX + (textColWidth - actualSize.width)
                let drawY = (barHeight - actualSize.height) / 2.0
                (text as NSString).draw(at: NSPoint(x: drawX, y: drawY), withAttributes: attrs)
                return true
            }
            img.isTemplate = true
            return img

        case .cpuAndMemory, .cpuMemoryAndNetwork:
            let labelFont = NSFont.systemFont(ofSize: 8.5, weight: .semibold)
            let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 9.0, weight: .semibold)
            let labelAttrs: [NSAttributedString.Key: Any] = [
                .font: labelFont,
                .foregroundColor: NSColor.labelColor.withAlphaComponent(0.76)
            ]
            let valueAttrs: [NSAttributedString.Key: Any] = [
                .font: valueFont,
                .foregroundColor: NSColor.labelColor
            ]

            let (topLabel, topValue) = splitMetricPair(readout.primaryLine ?? "CPU 0%")
            let (bottomLabel, bottomValue) = splitMetricPair(readout.secondaryLine ?? "RAM 0%")

            let labelColWidth = max(
                ceil(("CPU" as NSString).size(withAttributes: labelAttrs).width),
                ceil(("RAM" as NSString).size(withAttributes: labelAttrs).width)
            )
            let pctColWidth = max(
                ceil(("100%" as NSString).size(withAttributes: valueAttrs).width),
                max(
                    ceil((topValue as NSString).size(withAttributes: valueAttrs).width),
                    ceil((bottomValue as NSString).size(withAttributes: valueAttrs).width)
                )
            )
            let cpuRamBlockWidth = labelColWidth + 3.0 + pctColWidth

            let hasNetwork = (readout.mode == .cpuMemoryAndNetwork)
            let netDown = readout.networkDownLine ?? ""
            let netUp = readout.networkUpLine ?? ""
            let minNetWidth = ceil(("↓ 999 KBit/s" as NSString).size(withAttributes: valueAttrs).width)
            let netBlockWidth: CGFloat = hasNetwork
                ? max(
                    minNetWidth,
                    max(
                        ceil((netDown as NSString).size(withAttributes: valueAttrs).width),
                        ceil((netUp as NSString).size(withAttributes: valueAttrs).width)
                    )
                )
                : 0.0

            let leadingPad: CGFloat = 2.0
            let gaugeGap: CGFloat = 4.0
            let singleBarW: CGFloat = 3.0
            let barPairSpacing: CGFloat = 2.0
            let gaugesWidth = singleBarW * 2.0 + barPairSpacing
            let textGap: CGFloat = 4.5
            let netSectionExtra: CGFloat = hasNetwork ? (5.0 + 1.0 + 5.0 + netBlockWidth) : 0.0
            let trailingPad: CGFloat = 2.0

            let totalWidth = leadingPad + iconWidth + gaugeGap + gaugesWidth + textGap + cpuRamBlockWidth + netSectionExtra + trailingPad

            let img = NSImage(size: NSSize(width: totalWidth, height: barHeight), flipped: false) { _ in
                var cursorX = leadingPad

                if let baseSymbol {
                    baseSymbol.draw(
                        in: NSRect(
                            x: cursorX,
                            y: (barHeight - iconHeight) / 2.0,
                            width: iconWidth,
                            height: iconHeight
                        )
                    )
                }
                cursorX += iconWidth + gaugeGap

                // Dual live bar meters (CPU left, RAM right)
                drawVerticalMeter(
                    x: cursorX,
                    y: 4.0,
                    width: singleBarW,
                    height: 14.0,
                    fraction: readout.cpuFraction
                )
                drawVerticalMeter(
                    x: cursorX + singleBarW + barPairSpacing,
                    y: 4.0,
                    width: singleBarW,
                    height: 14.0,
                    fraction: readout.memoryFraction
                )
                cursorX += gaugesWidth + textGap

                let topY: CGFloat = 11.0
                let bottomY: CGFloat = 1.5

                // CPU + RAM stacked rows with right-aligned monospaced percentages
                (topLabel as NSString).draw(at: NSPoint(x: cursorX, y: topY + 0.5), withAttributes: labelAttrs)
                let topValWidth = (topValue as NSString).size(withAttributes: valueAttrs).width
                (topValue as NSString).draw(
                    at: NSPoint(x: cursorX + cpuRamBlockWidth - topValWidth, y: topY),
                    withAttributes: valueAttrs
                )

                (bottomLabel as NSString).draw(at: NSPoint(x: cursorX, y: bottomY + 0.5), withAttributes: labelAttrs)
                let bottomValWidth = (bottomValue as NSString).size(withAttributes: valueAttrs).width
                (bottomValue as NSString).draw(
                    at: NSPoint(x: cursorX + cpuRamBlockWidth - bottomValWidth, y: bottomY),
                    withAttributes: valueAttrs
                )
                cursorX += cpuRamBlockWidth

                if hasNetwork {
                    cursorX += 5.0
                    NSColor.labelColor.withAlphaComponent(0.24).setFill()
                    NSBezierPath(rect: NSRect(x: cursorX, y: 4.5, width: 1.0, height: 13.0)).fill()
                    cursorX += 1.0 + 5.0

                    let downWidth = (netDown as NSString).size(withAttributes: valueAttrs).width
                    (netDown as NSString).draw(
                        at: NSPoint(x: cursorX + netBlockWidth - downWidth, y: topY),
                        withAttributes: valueAttrs
                    )

                    let upWidth = (netUp as NSString).size(withAttributes: valueAttrs).width
                    (netUp as NSString).draw(
                        at: NSPoint(x: cursorX + netBlockWidth - upWidth, y: bottomY),
                        withAttributes: valueAttrs
                    )
                }

                return true
            }
            img.isTemplate = true
            return img
        }
    }

    private static func drawVerticalMeter(
        x: CGFloat,
        y: CGFloat,
        width: CGFloat,
        height: CGFloat,
        fraction: Double
    ) {
        let trackRect = NSRect(x: x, y: y, width: width, height: height)
        let radius = width / 2.0
        NSColor.labelColor.withAlphaComponent(0.22).setFill()
        NSBezierPath(roundedRect: trackRect, xRadius: radius, yRadius: radius).fill()

        let clamped = CGFloat(min(1.0, max(0.0, fraction)))
        guard clamped > 0.01 else { return }
        let fillHeight = max(width, height * clamped)
        let fillRect = NSRect(x: x, y: y, width: width, height: min(height, fillHeight))
        NSColor.labelColor.setFill()
        NSBezierPath(roundedRect: fillRect, xRadius: radius, yRadius: radius).fill()
    }

    private static func splitMetricPair(_ line: String) -> (String, String) {
        let parts = line.split(separator: " ", maxSplits: 1)
        if parts.count == 2 {
            return (String(parts[0]), String(parts[1]))
        }
        return ("", line)
    }
}

// MARK: - MenuBarExtra Label View

@MainActor
struct MenuBarStatusLabelView: View {
    let readout: MenuBarTelemetryReadout

    var body: some View {
        Image(nsImage: MenuBarStatusImageRenderer.render(readout: readout))
            .accessibilityLabel(readout.accessibilitySummary)
    }
}

// MARK: - Rich MenuBarExtra Popover Dashboard

@MainActor
struct MenuBarSummaryView: View {
    @Environment(TaskManagerViewModel.self) private var viewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var bindableVM = viewModel
        let snap = viewModel.latestSnapshot
        let lang = viewModel.language
        let topProcs = viewModel.topCPUProcesses(limit: 3)

        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg.rectangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)

                Text(viewModel.tr("Task-Manager", "Task Manager"))
                    .font(.system(size: 13.5, weight: .semibold))

                Spacer()

                HStack(spacing: 5) {
                    Circle()
                        .fill(viewModel.updateSpeed == .paused ? Color.orange : Color.green)
                        .frame(width: 6, height: 6)
                    Text(GermanMetricFormatter.uptime(snap.cpu.uptimeSeconds))
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            // Dual Mini Sparkline Cards (CPU & RAM)
            HStack(spacing: 8) {
                MenuBarSparklineTile(
                    title: "CPU",
                    primaryValue: GermanMetricFormatter.percent(snap.cpu.totalUsagePercent, language: lang),
                    subtitle: GermanMetricFormatter.frequencyGHz(snap.cpu.currentFrequencyGHz, language: lang),
                    samples: viewModel.cpuHistory.samples,
                    resource: .cpu,
                    language: lang
                ) {
                    openMainSection(.performance, resource: .cpu)
                }

                MenuBarSparklineTile(
                    title: viewModel.tr("RAM", "Memory"),
                    primaryValue: GermanMetricFormatter.percent(snap.memory.usagePercent, language: lang),
                    subtitle: "\(GermanMetricFormatter.memoryGB(snap.memory.usedBytes, language: lang)) / \(GermanMetricFormatter.memoryGB(snap.memory.totalBytes, fractionDigits: 0, language: lang))",
                    samples: viewModel.memoryHistory.samples,
                    resource: .memory,
                    language: lang
                ) {
                    openMainSection(.performance, resource: .memory)
                }
            }

            // Secondary Live Telemetry Grid (Disk, Network, GPU)
            VStack(spacing: 5) {
                MenuBarTelemetryRow(
                    icon: "internaldrive",
                    iconColor: .green,
                    label: viewModel.tr("Datenträger 0", "Disk 0"),
                    value: "\(GermanMetricFormatter.percent(snap.disk.activePercent, language: lang)) · R \(GermanMetricFormatter.diskThroughput(snap.disk.readBytesPerSec, language: lang))"
                ) {
                    openMainSection(.performance, resource: .disk)
                }

                MenuBarTelemetryRow(
                    icon: "network",
                    iconColor: .orange,
                    label: viewModel.tr("Netzwerk", "Network"),
                    value: "↓ \(GermanMetricFormatter.compactMenuBarNetworkRate(snap.network.receiveBitsPerSec, language: lang))  ↑ \(GermanMetricFormatter.compactMenuBarNetworkRate(snap.network.sendBitsPerSec, language: lang))"
                ) {
                    openMainSection(.performance, resource: .network)
                }

                MenuBarTelemetryRow(
                    icon: "cpu",
                    iconColor: .purple,
                    label: "GPU 0",
                    value: "\(GermanMetricFormatter.percent(snap.gpu.utilizationPercent, language: lang)) (\(GermanMetricFormatter.memoryGB(snap.gpu.allocatedBytes, language: lang)))"
                ) {
                    openMainSection(.performance, resource: .gpu)
                }
            }

            if !topProcs.isEmpty {
                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    Text(viewModel.tr("Top-Prozesse (CPU)", "Top Processes (CPU)"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)

                    ForEach(topProcs) { proc in
                        Button {
                            viewModel.selectedPID = proc.pid
                            openMainSection(.processes)
                        } label: {
                            HStack(spacing: 7) {
                                ProcessIconView(process: proc, size: 14)

                                Text(proc.name)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)

                                Spacer(minLength: 6)

                                Text(GermanMetricFormatter.memoryMB(proc.memoryBytes, language: lang))
                                    .font(.system(size: 11))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)

                                Text(GermanMetricFormatter.adaptiveCPUPercent(proc.cpuPercent, language: lang))
                                    .font(.system(size: 11, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(.primary)
                                    .frame(width: 42, alignment: .trailing)
                            }
                            .padding(.vertical, 3)
                            .padding(.horizontal, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(Color.primary.opacity(0.035))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 5))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            // Status Bar Display Mode Selector
            HStack(spacing: 8) {
                Text(viewModel.tr("Statusleiste:", "Status bar:"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                Picker(viewModel.tr("Statusleiste", "Status bar"), selection: $bindableVM.menuBarDisplayMode) {
                    ForEach(MenuBarDisplayMode.allCases) { mode in
                        Text(mode.title(in: lang)).tag(mode)
                    }
                }
                .labelsHidden()
                .controlSize(.small)
            }

            Divider()

            // Footer Actions
            HStack(spacing: 8) {
                Button(viewModel.tr("Hauptfenster öffnen", "Open Main Window"), systemImage: "macwindow") {
                    openMainSection(viewModel.selectedSection)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Spacer()

                Button(viewModel.tr("Aktualisieren", "Refresh"), systemImage: "arrow.clockwise") {
                    Task {
                        await viewModel.refreshOnce()
                    }
                }
                .labelStyle(.iconOnly)
                .controlSize(.small)
                .help(viewModel.tr("Jetzt aktualisieren", "Refresh now"))
                .accessibilityLabel(viewModel.tr("Jetzt aktualisieren", "Refresh now"))

                Button(viewModel.tr("Einstellungen", "Settings"), systemImage: "gearshape") {
                    openMainSection(.settings)
                }
                .labelStyle(.iconOnly)
                .controlSize(.small)
                .help(viewModel.tr("Einstellungen öffnen", "Open Settings"))
                .accessibilityLabel(viewModel.tr("Einstellungen öffnen", "Open Settings"))

                Button(viewModel.tr("Beenden", "Quit"), systemImage: "power") {
                    NSApplication.shared.terminate(nil)
                }
                .labelStyle(.iconOnly)
                .controlSize(.small)
                .help(viewModel.tr("Task-Manager beenden", "Quit Task Manager"))
                .accessibilityLabel(viewModel.tr("Task-Manager beenden", "Quit Task Manager"))
            }
        }
        .padding(14)
        .frame(width: 340)
    }

    private func openMainSection(_ section: SidebarSection, resource: PerformanceResource? = nil) {
        viewModel.selectedSection = section
        if let resource {
            viewModel.selectedPerformanceResource = resource
        }
        openWindow(id: "main-workspace")
        NSApplication.shared.activate()
    }
}

@MainActor
private struct MenuBarSparklineTile: View {
    let title: String
    let primaryValue: String
    let subtitle: String
    let samples: [Double]
    let resource: PerformanceResource
    let language: AppLanguage
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text(primaryValue)
                        .font(.system(size: 13.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }

                PerformanceAreaChart(
                    samples: samples,
                    maxValue: 100,
                    fillColor: PerformanceResourceTheme.primaryColor(for: resource),
                    strokeColor: PerformanceResourceTheme.strokeColor(for: resource),
                    showGrid: false,
                    lineWidth: 1.3,
                    accessibilityChartLabel: title,
                    language: language
                )
                .frame(height: 32)

                Text(subtitle)
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isHovered ? Color.primary.opacity(0.06) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

@MainActor
private struct MenuBarTelemetryRow: View {
    let icon: String
    let iconColor: Color
    let label: String
    let value: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(iconColor)
                    .frame(width: 16)
                    .accessibilityHidden(true)

                Text(label)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 6)

                Text(value)
                    .font(.system(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? Color.primary.opacity(0.05) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Previews

#Preview("Status Bar Icons – All Display Modes") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel()
    VStack(alignment: .leading, spacing: 14) {
        ForEach(MenuBarDisplayMode.allCases) { mode in
            HStack(spacing: 12) {
                Text(mode.title(in: .german))
                    .font(.system(size: 12))
                    .frame(width: 160, alignment: .leading)

                MenuBarStatusLabelView(readout: vm.menuBarTelemetry(for: mode))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    )
            }
        }
    }
    .padding(20)
}

#Preview("MenuBar Popover – Deutsch") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel()
    MenuBarSummaryView()
        .environment(vm)
}

#Preview("MenuBar Popover – English") {
    let vm = PreviewWorkspaceFactory.makePopulatedViewModel()
    vm.language = .english
    return MenuBarSummaryView()
        .environment(vm)
}
