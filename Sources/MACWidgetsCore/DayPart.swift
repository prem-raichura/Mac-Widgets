/// The part of the day that a greeting names. The night belongs to the evening until five.
enum DayPart: String {
    case morning, afternoon, evening

    static let eveningHour = 18

    init(hour: Int) {
        self = switch hour {
        case 5..<12: .morning
        case 12..<Self.eveningHour: .afternoon
        default: .evening
        }
    }
}
