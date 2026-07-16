import Foundation

/// Pure, dependency-free funding math. Kept free of SwiftData / SwiftUI so it is trivially
/// unit-testable and reused by both the views and the model layer.
enum Funding {
    /// The four milestone thresholds the app celebrates.
    static let milestones: [Int] = [25, 50, 75, 100]

    /// Funded fraction of `balance` toward `target`. Open-ended targets (<= 0) return 0.
    static func fraction(balance: Double, target: Double) -> Double {
        guard target > 0 else { return 0 }
        return balance / target
    }

    /// The highest milestone (25/50/75/100) the bucket has reached, or nil if none yet.
    /// A funded/over-funded bucket reports 100.
    static func crossedMilestone(balance: Double, target: Double) -> Int? {
        guard target > 0, balance > 0 else { return nil }
        let pct = (balance / target) * 100
        return milestones.last { Double($0) <= pct + 1e-9 }
    }

    /// The next milestone the bucket is working toward, or nil once fully funded.
    static func nextMilestone(balance: Double, target: Double) -> Int? {
        guard target > 0 else { return nil }
        let pct = (balance / target) * 100
        return milestones.first { Double($0) > pct + 1e-9 }
    }

    /// Detects every NEW milestone crossed by moving from `oldBalance` to `newBalance`.
    /// Used to fire a single celebration (and haptic) for the highest newly-reached milestone.
    static func newlyCrossed(oldBalance: Double, newBalance: Double, target: Double) -> [Int] {
        guard target > 0, newBalance > oldBalance else { return [] }
        let oldPct = (oldBalance / target) * 100
        let newPct = (newBalance / target) * 100
        return milestones.filter { Double($0) > oldPct + 1e-9 && Double($0) <= newPct + 1e-9 }
    }

    /// Remaining to reach the target (never negative). 0 for open-ended/funded buckets.
    static func remaining(balance: Double, target: Double) -> Double {
        guard target > 0 else { return 0 }
        return max(0, target - balance)
    }

    /// Estimated periods (e.g. weeks/months) to reach the target at the given recurring amount.
    /// Returns nil when there is no target, no recurring amount, or the goal is already met.
    static func periodsToTarget(balance: Double, target: Double, recurring: Double) -> Int? {
        guard target > 0, recurring > 0, balance < target else { return nil }
        let left = target - balance
        return Int((left / recurring).rounded(.up))
    }
}

/// How often a bucket's recurring amount is planned / auto-rolled.
enum RollPeriod: String, CaseIterable, Identifiable, Codable {
    case weekly, biweekly, monthly

    var id: String { rawValue }
    var label: String {
        switch self {
        case .weekly: return "Weekly"
        case .biweekly: return "Every 2 weeks"
        case .monthly: return "Monthly"
        }
    }
    var perPeriodNoun: String {
        switch self {
        case .weekly: return "week"
        case .biweekly: return "2 weeks"
        case .monthly: return "month"
        }
    }
    /// Days in one period (approximate for monthly).
    var days: Int {
        switch self {
        case .weekly: return 7
        case .biweekly: return 14
        case .monthly: return 30
        }
    }
}
