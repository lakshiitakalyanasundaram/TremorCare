import Foundation

enum ContactRole: String, CaseIterable, Codable, Identifiable {
    case favorite
    case emergency
    case doctor

    var id: String { rawValue }

    var title: String {
        switch self {
        case .favorite: return "Favorites"
        case .emergency: return "Emergency"
        case .doctor: return "Doctor"
        }
    }
}

struct UserProfile: Codable {
    var name: String = ""
    var phone: String = ""
    var email: String = ""
}

struct BuddyContact: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var phone: String
    var email: String
    var role: ContactRole
}

struct TaskItem: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var title: String
    var dueAt: Date
    var notes: String
    var done: Bool
}

struct SymptomEntry: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var date: Date
    var tremor: Double
    var stiffness: Double
    var balance: Double
}

struct TremorSample: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var timestamp: Date
    var rawValue: Double
}

enum TrendWindow: String, CaseIterable, Identifiable {
    case daily
    case weekly
    case monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        case .monthly: return "Monthly"
        }
    }

    var span: TimeInterval {
        switch self {
        case .daily: return 60 * 60 * 24
        case .weekly: return 60 * 60 * 24 * 7
        case .monthly: return 60 * 60 * 24 * 30
        }
    }
}

enum TremorLevel {
    case normal
    case warning
    case critical
}
