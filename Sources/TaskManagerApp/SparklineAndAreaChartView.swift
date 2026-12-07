import SwiftUI
import TaskManagerCore

// MARK: - Windows 11 Resource Palette (Semantic macOS Colors)

@MainActor
enum PerformanceResourceTheme {
    static func primaryColor(for resource: PerformanceResource) -> Color {
        switch resource {
        case .cpu:
            return .cyan
        case .memory:
            return .indigo
        case .disk:
            return .green
        case .network:
            return .brown
        case .gpu:
            return .purple
        }
    }

    static func strokeColor(for resource: PerformanceResource) -> Color {
        switch resource {
        case .cpu:
            return .blue
        case .memory:
            return .indigo
        case .disk:
            return .green
        case .network:
            return .brown
        case .gpu:
            return .purple
        }
    }

    static func secondaryStrokeColor(for resource: PerformanceResource) -> Color {
        switch resource {
        case .network:
            return .orange
        default:
            return strokeColor(for: resource)
        }
    }
}

// MARK: - 60-Second Real-Time Canvas Area Chart

@MainActor
struct PerformanceAreaChart: View {
    let samples: [Double]
    var secondarySamples: [Double]? = nil
    var maxValue: Double = 100.0
    let fillColor: Color
    let strokeColor: Color
    var secondaryStrokeColor: Color? = nil
    var showGrid: Bool = true
    var gridColumns: Int = 10
    var gridRows: Int = 10
    var lineWidth: CGFloat = 1.5
    var overlayTitle: String? = nil
    var overlayValue: String? = nil
    var accessibilityChartLabel: String = "Leistungsdiagramm"
    var language: AppLanguage = .german

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var safeCeiling: Double {
        max(1.0, maxValue.isFinite ? maxValue : 100.0)
    }

    private var latestPrimaryValue: Double {
        samples.last ?? 0.0
    }

    var body: some View {
        ZStack(alignment: .top) {
            Canvas(rendersAsynchronously: false) { context, size in
                let rect = CGRect(origin: .zero, size: size)
                context.fill(
                    Path(rect),
                    with: .color(Color(nsColor: .textBackgroundColor))
                )

                if showGrid && size.width > 20 && size.height > 20 {
                    var gridPath = Path()
                    let cols = max(2, gridColumns)
                    let rows = max(2, gridRows)

                    for col in 1..<cols {
                        let x = size.width * CGFloat(col) / CGFloat(cols)
                        gridPath.move(to: CGPoint(x: x, y: 0))
                        gridPath.addLine(to: CGPoint(x: x, y: size.height))
                    }

                    for row in 1..<rows {
                        let y = size.height * CGFloat(row) / CGFloat(rows)
                        gridPath.move(to: CGPoint(x: 0, y: y))
                        gridPath.addLine(to: CGPoint(x: size.width, y: y))
                    }

                    context.stroke(
                        gridPath,
                        with: .color(Color(nsColor: .separatorColor).opacity(0.45)),
                        lineWidth: 0.6
                    )
                }

                drawSeries(
                    in: &context,
                    size: size,
                    values: samples,
                    ceiling: safeCeiling,
                    fill: fillColor.opacity(reduceTransparency ? 0.34 : 0.22),
                    stroke: strokeColor,
                    strokeStyle: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                )

                if let secondarySamples, !secondarySamples.isEmpty {
                    drawSeries(
                        in: &context,
                        size: size,
                        values: secondarySamples,
                        ceiling: safeCeiling,
                        fill: nil,
                        stroke: secondaryStrokeColor ?? strokeColor.opacity(0.8),
                        strokeStyle: StrokeStyle(lineWidth: max(1.1, lineWidth - 0.2), lineCap: .round, lineJoin: .round, dash: [4, 3])
                    )
                }

                let borderRect = rect.insetBy(dx: 0.5, dy: 0.5)
                context.stroke(
                    Path(borderRect),
                    with: .color(strokeColor.opacity(0.82)),
                    lineWidth: 1.0
                )
            }

            if overlayTitle != nil || overlayValue != nil {
                HStack(spacing: 4) {
                    if let overlayTitle {
                        Text(overlayTitle)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    if let overlayValue {
                        Text(overlayValue)
                            .font(.system(size: 10, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.top, 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityChartLabel)
        .accessibilityValue(GermanMetricFormatter.percent(min(100.0, (latestPrimaryValue / safeCeiling) * 100.0), language: language))
    }

    private func drawSeries(
        in context: inout GraphicsContext,
        size: CGSize,
        values: [Double],
        ceiling: Double,
        fill: Color?,
        stroke: Color,
        strokeStyle: StrokeStyle
    ) {
        guard values.count >= 2, size.width > 2, size.height > 2 else { return }

        let count = values.count
        let stepX = size.width / CGFloat(count - 1)

        func point(at index: Int) -> CGPoint {
            let raw = values[index].isFinite ? values[index] : 0.0
            let normalized = min(1.0, max(0.0, raw / ceiling))
            let x = CGFloat(index) * stepX
            let y = size.height - (CGFloat(normalized) * (size.height - 2.0)) - 1.0
            return CGPoint(x: x, y: y)
        }

        var linePath = Path()
        let firstPoint = point(at: 0)
        linePath.move(to: firstPoint)
        for idx in 1..<count {
            linePath.addLine(to: point(at: idx))
        }

        if let fill {
            var areaPath = linePath
            areaPath.addLine(to: CGPoint(x: size.width, y: size.height))
            areaPath.addLine(to: CGPoint(x: 0, y: size.height))
            areaPath.closeSubpath()
            context.fill(areaPath, with: .color(fill))
        }

        context.stroke(linePath, with: .color(stroke), style: strokeStyle)
    }
}

// MARK: - Compact Resource Sidebar Card (Leistung Left Rail)

@MainActor
struct ResourceSidebarCard: View {
    let resource: PerformanceResource
    let title: String
    var subtitle: String? = nil
    let metricSummary: String
    let samples: [Double]
    var secondarySamples: [Double]? = nil
    var maxValue: Double = 100.0
    var language: AppLanguage = .german
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            ResourceSidebarCardContent(
                resource: resource,
                title: title,
                subtitle: subtitle,
                metricSummary: metricSummary,
                samples: samples,
                secondarySamples: secondarySamples,
                maxValue: maxValue,
                language: language,
                isSelected: isSelected,
                isHovered: isHovered
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .accessibilityLabel("\(title), \(metricSummary)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

@MainActor
private struct ResourceSidebarCardContent: View {
    let resource: PerformanceResource
    let title: String
    let subtitle: String?
    let metricSummary: String
    let samples: [Double]
    let secondarySamples: [Double]?
    let maxValue: Double
    let language: AppLanguage
    let isSelected: Bool
    let isHovered: Bool

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(isSelected ? Color.accentColor : Color.clear)
                .frame(width: 3, height: 28)

            PerformanceAreaChart(
                samples: samples,
                secondarySamples: secondarySamples,
                maxValue: maxValue,
                fillColor: PerformanceResourceTheme.primaryColor(for: resource),
                strokeColor: PerformanceResourceTheme.strokeColor(for: resource),
                secondaryStrokeColor: PerformanceResourceTheme.secondaryStrokeColor(for: resource),
                showGrid: false,
                lineWidth: 1.2,
                accessibilityChartLabel: title,
                language: language
            )
            .frame(width: 68, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                Text(metricSummary)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .padding(.trailing, 10)
        .padding(.leading, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(backgroundFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    isSelected ? Color(nsColor: .separatorColor).opacity(0.6) : Color.clear,
                    lineWidth: 0.75
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 6))
    }

    private var backgroundFill: Color {
        if isSelected {
            return Color(nsColor: .controlBackgroundColor)
        } else if isHovered {
            return Color.primary.opacity(0.04)
        } else {
            return Color.clear
        }
    }
}

// MARK: - Previews

#Preview("60s Area Chart & Resource Cards") {
    let demoCurve: [Double] = (0..<60).map { idx in
        let t = Double(idx) / 5.0
        let spike = idx == 20 ? 42.0 : 0.0
        return min(100, max(5, 16 + 9 * sin(t) + spike))
    }

    VStack(alignment: .leading, spacing: 16) {
        PerformanceAreaChart(
            samples: demoCurve,
            maxValue: 100,
            fillColor: .cyan,
            strokeColor: .blue,
            showGrid: true,
            accessibilityChartLabel: "CPU Auslastung"
        )
        .frame(height: 180)

        HStack(spacing: 12) {
            ResourceSidebarCard(
                resource: .cpu,
                title: "CPU",
                metricSummary: "15% 4,05 GHz",
                samples: demoCurve,
                isSelected: true,
                action: {}
            )
            .frame(width: 235)

            ResourceSidebarCard(
                resource: .memory,
                title: "Arbeitsspeicher",
                metricSummary: "8,2/16,0 GB (51%)",
                samples: Array(repeating: 51.0, count: 60),
                isSelected: false,
                action: {}
            )
            .frame(width: 235)
        }
    }
    .padding(20)
    .frame(width: 540)
    .background(Color(nsColor: .windowBackgroundColor))
}
