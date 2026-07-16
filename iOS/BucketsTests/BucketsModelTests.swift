import XCTest
import SwiftData
@testable import Buckets

/// Integration tests for the live model layer against an in-memory SwiftData store.
@MainActor
final class BucketsModelTests: XCTestCase {

    private func memoryModel() -> AppModel {
        let container = try! ModelContainer(
            for: Bucket.self, Deposit.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return AppModel(container: container)
    }

    // MARK: Free bucket limit

    func testFreeUserCappedAtThreeBuckets() {
        let model = memoryModel()
        for i in 0..<AppModel.freeBucketLimit {
            XCTAssertTrue(model.canAddBucket(isPro: false))
            XCTAssertNotNil(model.addBucket(name: "B\(i)", iconName: "banknote",
                                            target: 100, recurringAmount: 10,
                                            autoRoll: false, isPro: false))
        }
        // Fourth add must be refused for a free user.
        XCTAssertFalse(model.canAddBucket(isPro: false))
        XCTAssertNil(model.addBucket(name: "B4", iconName: "banknote",
                                     target: 100, recurringAmount: 10,
                                     autoRoll: false, isPro: false))
        XCTAssertEqual(model.bucketCount, AppModel.freeBucketLimit)

        // A Pro user is unlimited.
        XCTAssertTrue(model.canAddBucket(isPro: true))
        XCTAssertNotNil(model.addBucket(name: "B4", iconName: "banknote",
                                        target: 100, recurringAmount: 10,
                                        autoRoll: false, isPro: true))
        XCTAssertEqual(model.bucketCount, AppModel.freeBucketLimit + 1)
    }

    // MARK: Deposit ledger / balance

    func testDepositsAccumulateBalanceAndProgress() {
        let model = memoryModel()
        let b = model.addBucket(name: "Vacation", iconName: "airplane",
                                target: 1000, recurringAmount: 100,
                                autoRoll: false, isPro: true)!
        XCTAssertEqual(b.balance, 0)
        XCTAssertEqual(b.fraction, 0)

        model.logDeposit(to: b, amount: 250)
        model.logDeposit(to: b, amount: 250)
        XCTAssertEqual(b.balance, 500, accuracy: 1e-9)
        XCTAssertEqual(b.fraction, 0.5, accuracy: 1e-9)
        XCTAssertEqual(b.remaining, 500, accuracy: 1e-9)
        XCTAssertFalse(b.isFunded)
        XCTAssertEqual(b.deposits?.count, 2)

        // A withdrawal lowers the balance.
        model.logDeposit(to: b, amount: -100, note: "Oops")
        XCTAssertEqual(b.balance, 400, accuracy: 1e-9)
        XCTAssertEqual(b.deposits?.count, 3)
    }

    func testLogDepositReturnsNewlyCrossedMilestones() {
        let model = memoryModel()
        let b = model.addBucket(name: "Car", iconName: "car",
                                target: 100, recurringAmount: 0,
                                autoRoll: false, isPro: true)!
        // 0 -> 60 crosses 25 and 50.
        XCTAssertEqual(model.logDeposit(to: b, amount: 60), [25, 50])
        // 60 -> 100 crosses 75 and 100.
        XCTAssertEqual(model.logDeposit(to: b, amount: 40), [75, 100])
        XCTAssertTrue(b.isFunded)
    }

    // MARK: Auto-roll (Pro) gating

    func testAutoRollNeverPersistedForFreeUser() {
        let model = memoryModel()
        let b = model.addBucket(name: "Holidays", iconName: "gift",
                                target: 500, recurringAmount: 50,
                                autoRoll: true, isPro: false)!
        // Requested autoRoll, but free user -> must be forced off.
        XCTAssertFalse(b.autoRoll)
        // And applying the roll does nothing for a free user.
        XCTAssertEqual(model.applyAutoRollIfDue(isPro: false), 0)
        XCTAssertEqual(b.balance, 0)
    }

    func testAutoRollAddsPlannedAmountForProAndIsIdempotentInPeriod() {
        let model = memoryModel()
        model.rollPeriod = .monthly
        let b = model.addBucket(name: "Emergency", iconName: "cross.case",
                                target: 1000, recurringAmount: 100,
                                autoRoll: true, isPro: true)!
        XCTAssertTrue(b.autoRoll)

        let now = Date()
        // First roll deposits the planned amount.
        XCTAssertEqual(model.applyAutoRollIfDue(isPro: true, now: now), 1)
        XCTAssertEqual(b.balance, 100, accuracy: 1e-9)
        // Running again within the same period is a no-op.
        XCTAssertEqual(model.applyAutoRollIfDue(isPro: true, now: now), 0)
        XCTAssertEqual(b.balance, 100, accuracy: 1e-9)

        // A full period later it rolls again.
        let later = Calendar.current.date(byAdding: .day, value: 31, to: now)!
        XCTAssertEqual(model.applyAutoRollIfDue(isPro: true, now: later), 1)
        XCTAssertEqual(b.balance, 200, accuracy: 1e-9)
    }

    // MARK: Delete

    func testDeleteAllDataClearsBucketsAndDeposits() {
        let model = memoryModel()
        let b = model.addBucket(name: "X", iconName: "banknote",
                                target: 100, recurringAmount: 0,
                                autoRoll: false, isPro: true)!
        model.logDeposit(to: b, amount: 50)
        XCTAssertEqual(model.bucketCount, 1)

        model.deleteAllData()
        XCTAssertEqual(model.bucketCount, 0)
        XCTAssertTrue(model.allBuckets().isEmpty)
    }
}
