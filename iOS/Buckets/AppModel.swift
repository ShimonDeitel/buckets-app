import Foundation
import SwiftData
import SwiftUI

/// App state: owns the SwiftData store and all bucket/deposit operations. Balances and progress
/// are ALWAYS derived from the deposit ledger — never stored as truth.
@MainActor
final class AppModel: ObservableObject {
    let container: ModelContainer
    weak var store: Store?

    /// Free tier may have at most this many buckets; Pro is unlimited.
    static let freeBucketLimit = 3

    /// Suggested starter buckets, loaded once from the bundled `starters.json`.
    @Published private(set) var starters: [StarterTemplate] = []

    private let kRollPeriod = "buckets.rollPeriod"
    private let kLastRoll = "buckets.lastRollDate"

    init(container: ModelContainer) {
        self.container = container
        loadStarters()
        #if DEBUG
        seedIfRequested()
        #endif
    }

    // MARK: Container (local-only on-device persistence; no CloudKit)

    static func makeContainer() -> ModelContainer {
        let schema = Schema([Bucket.self, Deposit.self])
        let local = ModelConfiguration(schema: schema)
        if let c = try? ModelContainer(for: schema, configurations: local) { return c }
        // Last resort so the app never crashes on launch.
        let mem = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: mem)
    }

    // MARK: Fetching

    func allBuckets() -> [Bucket] {
        let d = FetchDescriptor<Bucket>(sortBy: [
            SortDescriptor(\.sortIndex, order: .forward),
            SortDescriptor(\.createdAt, order: .forward)
        ])
        return (try? container.mainContext.fetch(d)) ?? []
    }

    var bucketCount: Int { allBuckets().count }

    /// Whether the user is allowed to add another bucket given their tier.
    func canAddBucket(isPro: Bool) -> Bool {
        isPro || bucketCount < Self.freeBucketLimit
    }

    // MARK: Bucket CRUD

    @discardableResult
    func addBucket(name: String, iconName: String, target: Double,
                   recurringAmount: Double, autoRoll: Bool, isPro: Bool) -> Bucket? {
        guard canAddBucket(isPro: isPro) else { return nil }
        let ctx = container.mainContext
        let nextIndex = (allBuckets().map(\.sortIndex).max() ?? -1) + 1
        let b = Bucket(name: name.isEmpty ? "Bucket" : name,
                       iconName: iconName,
                       target: max(0, target),
                       recurringAmount: max(0, recurringAmount),
                       sortIndex: nextIndex,
                       // Auto-roll is a Pro feature; never persist it on for a free user.
                       autoRoll: autoRoll && isPro)
        ctx.insert(b)
        try? ctx.save()
        objectWillChange.send()
        return b
    }

    func updateBucket(_ bucket: Bucket, name: String, iconName: String,
                      target: Double, recurringAmount: Double, autoRoll: Bool, isPro: Bool) {
        bucket.name = name.isEmpty ? "Bucket" : name
        bucket.iconName = iconName
        bucket.target = max(0, target)
        bucket.recurringAmount = max(0, recurringAmount)
        bucket.autoRoll = autoRoll && isPro
        try? container.mainContext.save()
        objectWillChange.send()
    }

    func deleteBucket(_ bucket: Bucket) {
        container.mainContext.delete(bucket)
        try? container.mainContext.save()
        objectWillChange.send()
    }

    // MARK: Deposits / ledger

    /// Logs a deposit (positive) or withdrawal (negative) and returns any NEW milestones crossed
    /// so the caller can celebrate. Withdrawals never report milestones.
    @discardableResult
    func logDeposit(to bucket: Bucket, amount: Double, note: String = "",
                    isAutoRoll: Bool = false) -> [Int] {
        guard amount != 0 else { return [] }
        let oldBalance = bucket.balance
        let ctx = container.mainContext
        let d = Deposit(amount: amount, note: note, isAutoRoll: isAutoRoll, bucket: bucket)
        ctx.insert(d)
        if bucket.deposits == nil { bucket.deposits = [d] } else { bucket.deposits?.append(d) }
        try? ctx.save()
        objectWillChange.send()
        return Funding.newlyCrossed(oldBalance: oldBalance,
                                    newBalance: bucket.balance,
                                    target: bucket.target)
    }

    func deleteDeposit(_ deposit: Deposit) {
        container.mainContext.delete(deposit)
        try? container.mainContext.save()
        objectWillChange.send()
    }

    // MARK: Roll-forward (PRO)

    var rollPeriod: RollPeriod {
        get { RollPeriod(rawValue: UserDefaults.standard.string(forKey: kRollPeriod) ?? "") ?? .monthly }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: kRollPeriod) }
    }

    private var lastRollDate: Date? {
        get { UserDefaults.standard.object(forKey: kLastRoll) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: kLastRoll) }
    }

    /// PRO: for every auto-roll bucket, if a full period has elapsed since the last roll, add the
    /// planned recurring amount as an auto-roll deposit. No-op for free users. Idempotent within a
    /// period. Returns the number of buckets that received a roll.
    @discardableResult
    func applyAutoRollIfDue(isPro: Bool, now: Date = .now) -> Int {
        guard isPro else { return 0 }
        let period = rollPeriod
        let calendar = Calendar.current
        if let last = lastRollDate,
           let next = calendar.date(byAdding: .day, value: period.days, to: last),
           now < next {
            return 0  // not due yet
        }
        var rolled = 0
        for b in allBuckets() where b.autoRoll && b.recurringAmount > 0 && !b.isFunded {
            _ = logDeposit(to: b, amount: b.recurringAmount,
                           note: "Auto-roll", isAutoRoll: true)
            rolled += 1
        }
        lastRollDate = now
        return rolled
    }

    // MARK: Starters

    private func loadStarters() {
        guard let url = Bundle.main.url(forResource: "starters", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([StarterTemplate].self, from: data) else {
            starters = StarterTemplate.fallback
            return
        }
        starters = decoded
    }

    // MARK: Account deletion

    /// Erase all on-device data (used by Delete Account).
    func deleteAllData() {
        let ctx = container.mainContext
        try? ctx.delete(model: Deposit.self)
        try? ctx.delete(model: Bucket.self)
        try? ctx.save()
        UserDefaults.standard.removeObject(forKey: kLastRoll)
        objectWillChange.send()
    }

    // MARK: DEBUG seeding (compiled out of Release)

    #if DEBUG
    private func seedIfRequested() {
        let env = ProcessInfo.processInfo.environment
        guard env["BUCKETS_SEED"] == "1" else { return }
        let ctx = container.mainContext
        if ((try? ctx.fetch(FetchDescriptor<Bucket>()))?.isEmpty ?? true) {
            let vacation = Bucket(name: "Vacation", iconName: "airplane",
                                  target: 2000, recurringAmount: 200, sortIndex: 0)
            let car = Bucket(name: "Car repair", iconName: "car",
                             target: 800, recurringAmount: 100, sortIndex: 1)
            ctx.insert(vacation); ctx.insert(car)
            for (b, amounts) in [(vacation, [200.0, 200, 200, 250]), (car, [100.0, 100, 100, 100, 100, 100])] {
                for a in amounts {
                    let d = Deposit(amount: a, bucket: b)
                    ctx.insert(d)
                }
            }
            try? ctx.save()
        }
    }
    #endif
}

/// A suggested starter bucket the user can tap to pre-fill the Add screen. Bundled, original data.
struct StarterTemplate: Codable, Identifiable, Hashable {
    var id: String { name }
    let name: String
    let icon: String
    let target: Double
    let recurring: Double

    static let fallback: [StarterTemplate] = [
        StarterTemplate(name: "Vacation", icon: "airplane", target: 2000, recurring: 200),
        StarterTemplate(name: "Car repair", icon: "car", target: 800, recurring: 75),
        StarterTemplate(name: "Emergency fund", icon: "cross.case", target: 1000, recurring: 100),
        StarterTemplate(name: "Holidays", icon: "gift", target: 600, recurring: 50),
        StarterTemplate(name: "New laptop", icon: "bag", target: 1500, recurring: 150)
    ]
}
