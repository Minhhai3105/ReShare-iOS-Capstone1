import Foundation
import XCTest
@testable import ReShareCore

final class AccountOnboardingTests: XCTestCase {
    private let suite = "AccountOnboardingTests." + UUID().uuidString
    private lazy var defaults = UserDefaults(suiteName: suite)!

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func open(_ uid: String) -> AccountOnboarding {
        AccountOnboarding(userID: uid, defaults: defaults)
    }

    func testExistingAccountWithoutRecordGoesHome() {
        for legacyFlag in [false, true] {
            defaults.set(legacyFlag, forKey: "hasSeenOnboarding")
            XCTAssertNil(open("existing").page)
        }
    }

    func testNewAccountAfterAnotherAccountSkippedOnTheSameInstallation() {
        defaults.set(true, forKey: "hasSeenOnboarding")
        AccountOnboarding.recordCreation(for: "A", defaults: defaults)
        let first = open("A")
        XCTAssertEqual(first.page, 0)
        first.finish()
        AccountOnboarding.recordCreation(for: "B", defaults: defaults)
        XCTAssertEqual(open("B").page, 0)
        XCTAssertNil(open("A").page)
    }

    func testInterruptedAccountResumesOwnPageAfterRelaunchAndCanFinish() {
        AccountOnboarding.recordCreation(for: "A", defaults: defaults)
        open("A").show(1)
        AccountOnboarding.recordCreation(for: "B", defaults: defaults)
        let resumed = open("A")
        XCTAssertEqual(resumed.page, 1)
        XCTAssertEqual(open("B").page, 0)
        resumed.show(0)
        XCTAssertEqual(open("A").page, 0)
        resumed.show(1)
        resumed.show(2)
        XCTAssertEqual(open("A").page, 2)
        resumed.finish()
        XCTAssertNil(open("A").page)
    }

    func testRetryPreservesProgressAndNeverReopensCompletedIntro() {
        AccountOnboarding.recordCreation(for: "new", defaults: defaults)
        let intro = open("new")
        intro.show(1)
        // Duplicate recordCreation (e.g. AuthService + FirestoreService or network retry) keeps progress
        AccountOnboarding.recordCreation(for: "new", defaults: defaults)
        XCTAssertEqual(open("new").page, 1)
        intro.finish()
        intro.show(2)
        AccountOnboarding.recordCreation(for: "new", defaults: defaults)
        XCTAssertNil(open("new").page)
    }

    func testOutOfBoundsPagesAndEmptyUserIDAreIgnoredSafely() {
        AccountOnboarding.recordCreation(for: "   ", defaults: defaults)
        XCTAssertNil(open("   ").page)

        AccountOnboarding.recordCreation(for: "valid-uid", defaults: defaults)
        let intro = open("valid-uid")
        XCTAssertEqual(intro.page, 0)
        intro.show(-1)
        XCTAssertEqual(intro.page, 0)
        intro.show(3)
        XCTAssertEqual(intro.page, 0)
    }

    func testClearRemovesAccountRecordOnDeletion() {
        AccountOnboarding.recordCreation(for: "deleted-uid", defaults: defaults)
        let intro = open("deleted-uid")
        intro.finish()
        XCTAssertNil(open("deleted-uid").page)

        AccountOnboarding.clear(for: "deleted-uid", defaults: defaults)
        XCTAssertNil(open("deleted-uid").page)

        AccountOnboarding.recordCreation(for: "deleted-uid", defaults: defaults)
        XCTAssertEqual(open("deleted-uid").page, 0)
    }
}
