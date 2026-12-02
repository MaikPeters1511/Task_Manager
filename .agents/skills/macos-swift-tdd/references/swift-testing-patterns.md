# Swift 6 Testing Patterns & Recipes

## Parameterized Tests (`@Test(arguments:)`)

Use parameterized Swift Testing functions to verify formatting, sorting, and security validators across many inputs without boilerplate:

```swift
import Testing

@Test("Heatmap intensity clamps cleanly to 0...1", arguments: [
    (-10.0, 0.0),
    (0.0, 0.0),
    (50.0, 0.5),
    (140.0, 1.0)
])
func heatmapClamping(rawPercent: Double, expected: Double) {
    #expect(ResourceHeatmap.intensity(forPercent: rawPercent) == expected)
}
```

## Testing Thrown Security Errors

```swift
@Test("Rejects shell metacharacters and non-existent executables in New Task")
func rejectsUnsafeTaskCommand() {
    #expect(throws: TaskLaunchError.self) {
        try SafeTaskLauncher.validate(target: "/bin/sh -c 'whoami'")
    }
}
```

## Testing 60-Second Ring Buffers Deterministically

Feed synthetic samples into time-series stores rather than sleeping in tests:

```swift
@Test("Maintains fixed 60-sample window FIFO order")
func ringBufferCapacity() {
    var buffer = MetricRingBuffer(capacity: 60, initialValue: 0)
    for step in 1...75 {
        buffer.append(Double(step))
    }
    #expect(buffer.samples.count == 60)
    #expect(buffer.samples.first == 16)
    #expect(buffer.samples.last == 75)
}
```
