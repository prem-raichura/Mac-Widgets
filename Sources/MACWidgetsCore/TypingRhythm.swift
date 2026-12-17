/// A rolling count in 100 ms buckets. Only system totals and elapsed time reach this type.
public struct TypingRhythm: Sendable {
    public enum Band: Sendable { case calm, attentive, fast, long, stopped }
    private var buckets = [Int](repeating: 0, count: 200)
    private var count = 0, cursor = 0
    private var previous: Double?, previousAge = Double.infinity
    private var previousCount: UInt32?
    public private(set) var isTyping = false
    public private(set) var band: Band = .calm
    public private(set) var steadySeconds = 0.0
    public var keysPerMinute: Double { Double(count) * 3 }
    /// React to a short message before the 20-second speed estimate has filled.
    /// Three resets in two seconds exclude isolated shortcuts. Reuse the aggregate buckets.
    private var burstUntil = -Double.infinity
    public var reactionBand: Band {
        guard isTyping, band != .long, let previous, previous < burstUntil else { return band }
        return .fast
    }

    public init() {}

    public mutating func observe(secondsSinceKey reportedAge: Double, at now: Double, keyCount: UInt32? = nil) {
        let timerAvailable = reportedAge.isFinite && reportedAge >= 0
        guard now.isFinite, timerAvailable || keyCount != nil else {
            if previous != nil { self = Self() }
            return
        }
        if let previous, now < previous { self = Self() }
        let elapsed = now - (previous ?? now)
        // Some sessions report a stale key-down time while their total keeps changing.
        // Establish a new baseline on startup, a gap in polling or a counter reset.
        var added = 0
        if let old = previousCount, let keyCount, elapsed <= 1, keyCount > old {
            added = Int(keyCount - old)
        }
        previousCount = keyCount
        let steps = min(200, (now * 10 + 1e-6).rounded(.down) - ((previous ?? now) * 10 + 1e-6).rounded(.down))
        for _ in 0..<Int(steps) {
            cursor = (cursor + 1) % buckets.count
            count -= buckets[cursor]
            buckets[cursor] = 0
        }
        // An unchanged idle clock advances with us. Allow a little scheduling jitter.
        let timer = timerAvailable ? reportedAge : .infinity
        let timerReset = timer < 6 && (previous == nil ? timer <= 0.1 : timer <= elapsed + 0.005 && timer < previousAge + elapsed - 0.005)
        // A stale timer can also freeze below six seconds. Time a pause from the last detection.
        let age: Double
        if timerReset || previous == nil { age = timer }
        else if added > 0 { age = 0 }
        else { age = previousAge + elapsed }
        let wasTyping = isTyping
        if timerReset || added > 0 {
            let presses = max(1, added)
            count += presses
            buckets[cursor] += presses
            var recent = 0
            for offset in 0..<20 {
                recent += buckets[(cursor + buckets.count - offset) % buckets.count]
                if recent >= 3 {
                    burstUntil = now - age + 1.5
                    break
                }
            }
            if !isTyping || previousAge + elapsed - age >= 6 { steadySeconds = 0 }
            else { steadySeconds += elapsed }
            isTyping = true
        } else if age >= 6 {
            isTyping = false
            steadySeconds = 0
        } else if isTyping { steadySeconds += elapsed }
        previous = now
        previousAge = age
        if !isTyping { band = wasTyping ? .stopped : .calm }
        else if steadySeconds >= 1500 { band = .long }
        else if keysPerMinute > 200 { band = .fast }
        else { band = keysPerMinute >= 40 ? .attentive : .calm }
    }
}
