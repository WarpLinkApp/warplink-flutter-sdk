import Flutter
import XCTest

@testable import warplink_flutter
@testable import WarpLink

/// The free trial channel method on the iOS plugin.
final class TrialMethodTests: XCTestCase {
    private let rig = PluginRig()

    // WL-S78
    func testWLS78TheTrialForwardsTheUserIdAndRepliesEachWireValue() {
        let answers = [TrialStartedResult.counted, .alreadyCounted, .notCounted].map { answer in
            rig.native.trialResult = .success(answer)
            return rig.call("trialStarted", ["userId": "user-42"]).value as? String
        }

        XCTAssertEqual(answers, ["counted", "already_counted", "not_counted"])
        XCTAssertEqual(rig.native.trialCalls, ["user-42", "user-42", "user-42"])
    }

    // WL-S78
    func testWLS78ARefusalRepliesTheMappedError() {
        rig.native.trialResult = .failure(.notConfigured)

        XCTAssertEqual(rig.call("trialStarted", ["userId": "u"]).error?.code, "E_NOT_CONFIGURED")
    }

    // WL-S78
    func testWLS78AMissingUserIdReachesNativeAsAnEmptyString() {
        _ = rig.call("trialStarted")

        XCTAssertEqual(rig.native.trialCalls, [""])
    }
}
