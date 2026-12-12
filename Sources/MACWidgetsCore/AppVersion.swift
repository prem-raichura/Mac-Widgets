/// A version such as 2.5.0. Reads exactly three numbers, so that nothing else from outside gets through.
public struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    private let numbers: [Int]

    public init?(_ text: String) {
        let plain = text.hasPrefix("v") ? text.dropFirst() : Substring(text)
        let parts = plain.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.allSatisfy({ (1...6).contains($0.count) && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) })
        else { return nil }
        numbers = parts.compactMap { Int($0) }
        guard numbers.count == 3 else { return nil }
    }

    public var description: String { numbers.map(String.init).joined(separator: ".") }

    public static func < (left: AppVersion, right: AppVersion) -> Bool { left.numbers.lexicographicallyPrecedes(right.numbers) }
}
