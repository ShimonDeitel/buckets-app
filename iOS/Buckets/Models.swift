import Foundation
import SwiftData

/// A named sinking fund the user is saving toward (e.g. "Vacation", "Car repair").
/// All properties have defaults and there are NO unique constraints, so the schema is
/// CloudKit-mirroring compatible. The relationship to `Deposit` is optional for the same reason.
@Model
final class Bucket {
    var id: UUID = UUID()
    var name: String = ""
    /// Symbol from `BucketIcon` (an SF Symbol name). Stored as a plain string for portability.
    var iconName: String = "banknote"
    /// The savings target. 0 means "no target" (an open-ended fund).
    var target: Double = 0
    /// The amount the user plans to set aside each period (informational + roll-forward planning).
    var recurringAmount: Double = 0
    var createdAt: Date = Date.now
    /// User sort order on Home (lower = higher).
    var sortIndex: Int = 0
    /// PRO: when true, the planned recurring amount auto-rolls forward into the balance each period.
    var autoRoll: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \Deposit.bucket)
    var deposits: [Deposit]? = nil

    init(id: UUID = UUID(), name: String = "", iconName: String = "banknote",
         target: Double = 0, recurringAmount: Double = 0,
         createdAt: Date = .now, sortIndex: Int = 0, autoRoll: Bool = false) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.target = target
        self.recurringAmount = recurringAmount
        self.createdAt = createdAt
        self.sortIndex = sortIndex
        self.autoRoll = autoRoll
    }

    /// Total saved in this bucket (sum of all deposits; deposits can be negative for withdrawals).
    var balance: Double { (deposits ?? []).reduce(0) { $0 + $1.amount } }

    /// Funded fraction toward target. Open-ended (target <= 0) buckets report 0 here.
    var fraction: Double {
        guard target > 0 else { return 0 }
        return balance / target
    }

    var isFunded: Bool { target > 0 && balance >= target }

    /// Remaining to reach the target (never negative). 0 for open-ended or funded buckets.
    var remaining: Double {
        guard target > 0 else { return 0 }
        return max(0, target - balance)
    }

    var sortedDeposits: [Deposit] {
        (deposits ?? []).sorted { $0.date > $1.date }
    }
}

/// A single ledger entry against a bucket. Positive = money set aside; negative = money spent
/// (a withdrawal). `note` is optional free text.
@Model
final class Deposit {
    var id: UUID = UUID()
    var amount: Double = 0
    var date: Date = Date.now
    var note: String = ""
    /// True when this entry was created automatically by an auto-roll rule (PRO).
    var isAutoRoll: Bool = false
    var bucket: Bucket?

    init(id: UUID = UUID(), amount: Double = 0, date: Date = .now,
         note: String = "", isAutoRoll: Bool = false, bucket: Bucket? = nil) {
        self.id = id
        self.amount = amount
        self.date = date
        self.note = note
        self.isAutoRoll = isAutoRoll
        self.bucket = bucket
    }

    var isWithdrawal: Bool { amount < 0 }
}

/// The icon choices offered when creating a bucket. SF Symbols only — no emoji.
enum BucketIcon: String, CaseIterable, Identifiable {
    case banknote, airplane, car, house, gift, heart, cart, graduationcap
    case wrench, pawprint, fork = "fork.knife", camera, gamecontroller, cross = "cross.case", bag

    var id: String { rawValue }

    /// The SF Symbol name. Some cases map to multi-word symbol names.
    var symbol: String {
        switch self {
        case .fork: return "fork.knife"
        case .cross: return "cross.case"
        default: return rawValue
        }
    }

    static var symbols: [String] { allCases.map { $0.symbol } }
}
