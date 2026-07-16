import XCTest
@testable import Buckets

/// Pure funding-math tests — no SwiftData, no StoreKit. Deterministic and fast.
final class BucketsTests: XCTestCase {

    // MARK: Fraction

    func testFractionTowardTarget() {
        XCTAssertEqual(Funding.fraction(balance: 50, target: 200), 0.25, accuracy: 1e-9)
        XCTAssertEqual(Funding.fraction(balance: 200, target: 200), 1.0, accuracy: 1e-9)
        XCTAssertEqual(Funding.fraction(balance: 300, target: 200), 1.5, accuracy: 1e-9)
        // Open-ended (no target) always reports 0.
        XCTAssertEqual(Funding.fraction(balance: 100, target: 0), 0)
    }

    // MARK: Crossed / next milestone

    func testCrossedMilestone() {
        XCTAssertNil(Funding.crossedMilestone(balance: 0, target: 100))
        XCTAssertNil(Funding.crossedMilestone(balance: 10, target: 100))   // below 25%
        XCTAssertEqual(Funding.crossedMilestone(balance: 25, target: 100), 25)
        XCTAssertEqual(Funding.crossedMilestone(balance: 60, target: 100), 50)
        XCTAssertEqual(Funding.crossedMilestone(balance: 100, target: 100), 100)
        XCTAssertEqual(Funding.crossedMilestone(balance: 150, target: 100), 100)
    }

    func testNextMilestone() {
        XCTAssertEqual(Funding.nextMilestone(balance: 0, target: 100), 25)
        XCTAssertEqual(Funding.nextMilestone(balance: 25, target: 100), 50)
        XCTAssertEqual(Funding.nextMilestone(balance: 80, target: 100), 100)
        XCTAssertNil(Funding.nextMilestone(balance: 100, target: 100))
        XCTAssertNil(Funding.nextMilestone(balance: 50, target: 0))
    }

    // MARK: Newly crossed (celebration trigger)

    func testNewlyCrossedReturnsOnlyNewMilestones() {
        // 20% -> 55% crosses 25 and 50 (not 75/100).
        XCTAssertEqual(Funding.newlyCrossed(oldBalance: 20, newBalance: 55, target: 100), [25, 50])
        // No movement up -> none.
        XCTAssertEqual(Funding.newlyCrossed(oldBalance: 55, newBalance: 55, target: 100), [])
        // Jump straight past everything to fully funded.
        XCTAssertEqual(Funding.newlyCrossed(oldBalance: 0, newBalance: 120, target: 100), [25, 50, 75, 100])
        // Withdrawal (balance decreases) never reports milestones.
        XCTAssertEqual(Funding.newlyCrossed(oldBalance: 80, newBalance: 40, target: 100), [])
    }

    // MARK: Remaining + periods-to-target

    func testRemainingNeverNegative() {
        XCTAssertEqual(Funding.remaining(balance: 30, target: 100), 70, accuracy: 1e-9)
        XCTAssertEqual(Funding.remaining(balance: 150, target: 100), 0)
        XCTAssertEqual(Funding.remaining(balance: 10, target: 0), 0)
    }

    func testPeriodsToTargetRoundsUp() {
        // 70 left at 20/period -> 4 periods (ceil 3.5).
        XCTAssertEqual(Funding.periodsToTarget(balance: 30, target: 100, recurring: 20), 4)
        // Exact division.
        XCTAssertEqual(Funding.periodsToTarget(balance: 0, target: 100, recurring: 25), 4)
        // Already funded / no recurring / no target -> nil.
        XCTAssertNil(Funding.periodsToTarget(balance: 100, target: 100, recurring: 25))
        XCTAssertNil(Funding.periodsToTarget(balance: 0, target: 100, recurring: 0))
        XCTAssertNil(Funding.periodsToTarget(balance: 0, target: 0, recurring: 25))
    }

    // MARK: Store identity

    @MainActor
    func testStoreProductIDAndPrice() async {
        let store = Store()
        try? await Task.sleep(for: .seconds(0.2))
        XCTAssertEqual(Store.productID, "buckets_pro_unlock")
        XCTAssertEqual(store.displayPrice, "$0.99")
        XCTAssertFalse(store.isPro, "Pro must start locked")
    }
}
