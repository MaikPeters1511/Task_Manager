import Foundation
import Testing
@testable import TaskManagerCore

@Suite("Metric Ring Buffer & Resource Heatmap")
struct MetricRingBufferAndHeatmapTests {
    @Test("Initializes 60-sample ring buffer pre-filled with initial value")
    func ringBufferInitialFilling() {
        let buffer = MetricRingBuffer(capacity: 60, initialValue: 4.5)
        #expect(buffer.capacity == 60)
        #expect(buffer.samples.count == 60)
        #expect(buffer.samples.allSatisfy { $0 == 4.5 })
    }

    @Test("Rolls over oldest samples in FIFO order after exceeding 60 appends")
    func ringBufferFIFORollover() {
        var buffer = MetricRingBuffer(capacity: 60, initialValue: 0.0)
        for step in 1...75 {
            buffer.append(Double(step))
        }
        #expect(buffer.samples.count == 60)
        #expect(buffer.samples.first == 16.0)
        #expect(buffer.samples.last == 75.0)
    }

    @Test("Clamps heatmap percent intensity to 0.0...1.0", arguments: [
        (-15.0, 0.0),
        (0.0, 0.0),
        (50.0, 0.5),
        (100.0, 1.0),
        (145.0, 1.0)
    ])
    func heatmapPercentIntensity(percent: Double, expected: Double) {
        let actual = ResourceHeatmap.intensity(forPercent: percent)
        #expect(abs(actual - expected) < 0.000_1)
    }

    @Test("Computes memory heatmap intensity safely including zero-total and overflow bounds")
    func memoryHeatmapIntensity() {
        let total: UInt64 = 16 * 1_073_741_824
        #expect(ResourceHeatmap.memoryIntensity(bytes: 0, totalMemoryBytes: 0) == 0.0)
        #expect(ResourceHeatmap.memoryIntensity(bytes: 0, totalMemoryBytes: total) == 0.0)
        #expect(abs(ResourceHeatmap.memoryIntensity(bytes: total / 2, totalMemoryBytes: total) - 0.5) < 0.000_1)
        #expect(ResourceHeatmap.memoryIntensity(bytes: total * 2, totalMemoryBytes: total) == 1.0)
    }
}

@Suite("German Metric Formatter (de_DE)")
struct GermanMetricFormatterTests {
    @Test("Formats integer and fractional percentages with German comma separator")
    func formatsPercentages() {
        #expect(GermanMetricFormatter.percent(5, fractionDigits: 0) == "5%")
        #expect(GermanMetricFormatter.percent(0.5, fractionDigits: 1) == "0,5%")
    }

    @Test("Formats memory in MiB with German thousands dot and decimal comma")
    func formatsMemoryMB() {
        #expect(GermanMetricFormatter.memoryMB(1_082_548_224) == "1.032,4 MB")
        let fiftySevenPointThreeMiB = UInt64((57.3 * 1_048_576.0).rounded())
        #expect(GermanMetricFormatter.memoryMB(fiftySevenPointThreeMiB) == "57,3 MB")
    }

    @Test("Formats GiB memory summary with usage percentage")
    func formatsMemorySummaryGB() {
        let used = UInt64(6.6 * 1_073_741_824.0)
        let total = UInt64(15.8 * 1_073_741_824.0)
        #expect(GermanMetricFormatter.memorySummaryGB(usedBytes: used, totalBytes: total) == "6,6/15,8 GB (42%)")
    }

    @Test("Formats disk throughput in MB/s")
    func formatsDiskThroughput() {
        #expect(GermanMetricFormatter.diskThroughput(0) == "0 MB/s")
        #expect(GermanMetricFormatter.diskThroughput(12.5 * 1_048_576.0) == "12,5 MB/s")
    }

    @Test("Formats network throughput in MBit/s")
    func formatsNetworkThroughput() {
        #expect(GermanMetricFormatter.networkThroughput(0) == "0 MBit/s")
        #expect(GermanMetricFormatter.networkThroughput(100_000) == "0,1 MBit/s")
    }

    @Test("Formats processor frequency in GHz with two decimal places")
    func formatsFrequencyGHz() {
        #expect(GermanMetricFormatter.frequencyGHz(4.14) == "4,14 GHz")
        #expect(GermanMetricFormatter.frequencyGHz(3.00) == "3,00 GHz")
    }

    @Test("Formats system uptime as D:HH:MM:SS")
    func formatsUptime() {
        #expect(GermanMetricFormatter.uptime(1447) == "0:00:24:07")
        let twoDaysTwelveHours = TimeInterval(2 * 86_400 + 12 * 3_600 + 46 * 60 + 35)
        #expect(GermanMetricFormatter.uptime(twoDaysTwelveHours) == "2:12:46:35")
    }

    @Test("Formats CPU cache sizes in KB and MB")
    func formatsCacheSize() {
        #expect(GermanMetricFormatter.cacheSize(384 * 1024) == "384 KB")
        #expect(GermanMetricFormatter.cacheSize(UInt64(1.5 * 1_048_576.0)) == "1,5 MB")
        #expect(GermanMetricFormatter.cacheSize(9 * 1_048_576) == "9,0 MB")
    }
}
