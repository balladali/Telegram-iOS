import XCTest
@testable import TelegramCore

final class LeangramFeaturesTests: XCTestCase {
    func testOtherClientsIgnoreLocalPreferences() {
        let visible = LeangramFeatures.snapshot(isLeangram: false) { _ in
            XCTFail("Other clients must not consult Leangram preferences")
            return false
        }
        XCTAssertEqual(visible, Set(LeangramFeatures.Key.allCases))
    }

    func testMonetizationSwitchesAreIndependent() {
        let options: [LeangramFeatures.Key] = [.showStars, .showGifts, .showPremiumOffers]
        for mask in 0..<8 {
            let expected = Set(options.indices.filter { mask & (1 << $0) != 0 }.map { options[$0] })
            let stored = Set(expected.map { $0.preference })
            XCTAssertEqual(LeangramFeatures.snapshot(isLeangram: true, read: stored.contains), expected)
        }
    }

    func testChangingPreferencesDoesNotMutateSnapshot() {
        var stored: Set<String> = ["Leangram.showStars"]
        let first = LeangramFeatures.snapshot(isLeangram: true) { stored.contains($0) }
        stored = ["Leangram.showGifts", "Leangram.showPremiumOffers"]
        let next = LeangramFeatures.snapshot(isLeangram: true) { stored.contains($0) }
        XCTAssertEqual(first, [.showStars])
        XCTAssertEqual(next, [.showGifts, .showPremiumOffers])
    }
}
