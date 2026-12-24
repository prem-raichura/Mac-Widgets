import Foundation

/// What makes one climb different from the last: the style, the small moments on the way and the way over the top.
/// It follows how Nimbus feels; without a feeling (Reduce Motion, the Minimal character) every climb is the plain one.
extension PetClimb {
    public enum Style: CaseIterable, Sendable { case steady, leaping, sleepy }

    /// One move of a climb. The last three are moments: the climb waits for them.
    public enum Move: CaseIterable, Sendable {
        case reach, leap, doze, wave, slip, breather

        public var isMoment: Bool { [.wave, .slip, .breather].contains(self) }

        /// In seconds.
        public var length: Double {
            switch self {
            case .reach: PetClimb.beat
            case .leap: PetClimb.leapTime
            case .doze: 1.25
            case .wave: 1.8
            case .slip: 1.4
            case .breather: 2.0
            }
        }
    }

    /// The way over the top.
    public enum Finish: CaseIterable, Sendable {
        case swing, flip, flop

        /// In seconds.
        public var length: Double {
            switch self {
            case .swing: 1.05
            case .flip: 1.3
            case .flop: 2.1
            }
        }
    }

    /// Where a climb is: its style, the move it makes and how far through it is.
    public struct Climber: Equatable, Sendable {
        public private(set) var style = Style.steady, finish = Finish.swing, move = Move.reach
        /// How far through the move, 0–1. Exactly 0 between two moves.
        public private(set) var u = 0.0
        /// The right hand reaches next.
        public private(set) var rightNext = true
        /// Moves made.
        public private(set) var count = 0
        private var feeling: PetFeeling?, seed: UInt64 = 0, sinceMoment = 0, moments: [Move] = []

        /// The most moments in one climb, the moves before each, and how likely one is after that.
        private static let mostDozes = 10, mostMoments = 2, movesBetween = 3, chance = 0.1
        /// Not close to the top (body units), where the hands need the edge.
        private static let roomForMoment = 3.2

        public init(feeling: PetFeeling? = nil, after last: Climber? = nil, seed: UInt64 = 0) {
            self.feeling = feeling; self.seed = seed
            guard let feeling else { return }
            var random = SeededRandom(seed: seed)
            // A blank one is no last climb.
            let last = last.flatMap { $0.count > 0 ? $0 : nil }
            style = Self.pick(feeling.climbs, not: last?.style, &random)
            finish = Self.pick(feeling.finishes, not: last?.finish, &random)
            move = style.move
        }

        /// The steady climb at `seconds`, with a wave now and then: for the Nimbus page.
        public init(showing seconds: Double) {
            let moves: [Move] = [.reach, .reach, .wave, .reach, .reach, .slip]
            var left = max(0, seconds).truncatingRemainder(dividingBy: moves.reduce(0) { $0 + $1.length })
            while left >= moves[count].length {
                left -= moves[count].length
                if !moves[count].isMoment { rightNext.toggle() }
                count += 1
            }
            move = moves[count]; u = left / move.length
        }

        /// Goes on for `dt` seconds with `room` body units left to the top; how far the body goes up in that time.
        public mutating func step(_ dt: Double, room: Double) -> Double {
            let before = PetClimb.lift(move, u), now = u + dt / move.length
            guard now >= 1 else {
                u = now
                return PetClimb.lift(move, u) - before
            }
            let rise = PetClimb.lift(move, 1) - before
            if move.isMoment { sinceMoment = 0 } else { sinceMoment += 1; rightNext.toggle() }
            count += 1; u = 0
            move = moment(room: room - rise) ?? usual
            return rise
        }

        /// It stopped partway: the next climb starts with a new move.
        public mutating func stop() { u = 0; if move.isMoment { move = usual } }

        /// The move of its style. A sleepy one wakes up on the way and goes on steadily.
        private var usual: Move { style == .sleepy && count >= Self.mostDozes ? .reach : style.move }

        private mutating func moment(room: Double) -> Move? {
            guard let feeling, moments.count < Self.mostMoments, sinceMoment >= Self.movesBetween, room > Self.roomForMoment else { return nil }
            var random = SeededRandom(seed: seed &+ UInt64(count) &* 0x9E37_79B9)
            guard Double.random(in: 0..<1, using: &random) < Self.chance else { return nil }
            let next = Self.pick(feeling.moments, not: moments.last, &random)
            moments.append(next)
            return next
        }

        /// One at random by weight, never `last` again.
        private static func pick<T: Equatable>(_ choices: [(T, Double)], not last: T?, _ random: inout SeededRandom) -> T {
            let open = choices.filter { $0.0 != last && $0.1 > 0 }
            var at = Double.random(in: 0..<max(open.reduce(0) { $0 + $1.1 }, 1e-9), using: &random)
            for (choice, weight) in open { if at < weight { return choice }; at -= weight }
            return open.last?.0 ?? choices[0].0
        }
    }
}

extension PetClimb.Style {
    var move: PetClimb.Move {
        switch self {
        case .steady: .reach
        case .leaping: .leap
        case .sleepy: .doze
        }
    }
}

/// How each feeling climbs: what is likely, by weight.
extension PetFeeling {
    var climbs: [(PetClimb.Style, Double)] {
        switch self {
        case .happy, .excited, .surprised: [(.steady, 1), (.leaping, 2.5)]
        case .tired: [(.steady, 1), (.sleepy, 4)]
        case .relaxed: [(.steady, 2), (.sleepy, 1), (.leaping, 0.7)]
        case .curious, .confused, .affectionate, .concentrating: [(.steady, 2.5), (.leaping, 1)]
        }
    }

    var finishes: [(PetClimb.Finish, Double)] {
        switch self {
        case .happy, .excited, .surprised: [(.swing, 1), (.flip, 2.5)]
        case .tired: [(.swing, 1), (.flop, 3)]
        case .relaxed: [(.swing, 2), (.flop, 1), (.flip, 0.7)]
        case .curious, .confused, .affectionate, .concentrating: [(.swing, 2.5), (.flip, 1)]
        }
    }

    var moments: [(PetClimb.Move, Double)] {
        switch self {
        case .happy, .affectionate, .excited: [(.wave, 3), (.slip, 1), (.breather, 0.5)]
        case .tired, .relaxed: [(.breather, 3), (.slip, 0.7), (.wave, 0.7)]
        case .curious, .surprised, .confused, .concentrating: [(.wave, 1), (.slip, 1.5), (.breather, 1)]
        }
    }
}
