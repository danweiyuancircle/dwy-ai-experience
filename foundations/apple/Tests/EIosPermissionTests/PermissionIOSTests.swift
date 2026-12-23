#if os(iOS)
import XCTest
import ESharedKit
@testable import EIOSPermission
import CoreLocation

@MainActor
final class PermissionIOSTests: XCTestCase {
    func testExplicitNotificationRequestCanUpgradeProvisional() {
        XCTAssertTrue(notificationRequestableStates(options: [.alert, .badge, .sound]).contains(.provisional))
        XCTAssertFalse(notificationRequestableStates(options: [.provisional]).contains(.provisional))
    }

    func testAlwaysUpgradeDoesNotWaitForUnchangedAuthorization() async throws {
        let manager = UnchangedLocationManager()
        let permission = EPermissions.Location(manager: manager, validateUsageDescriptions: { _ in })
        let task = Task { try await permission.request(always: true) }
        await Task.yield()
        task.cancel()
        let state = try await task.value
        XCTAssertEqual(state, .whenInUse)
        XCTAssertEqual(manager.upgrades, 1)
    }
    func testPermissionFactoriesDoNotRequestAuthorization() {
        XCTAssertTrue(EPermissions.location === EPermissions.location)
        XCTAssertEqual([EPermissions.microphone, EPermissions.contacts, EPermissions.speech,
                        EPermissions.motion, EPermissions.mediaLibrary, EPermissions.bluetooth,
                        EPermissions.tracking, EPermissions.siri, EPermissions.reminders].map(\.id),
                       ["ios.microphone", "ios.contacts", "ios.speech", "ios.motion", "ios.mediaLibrary",
                        "ios.bluetooth", "ios.tracking", "ios.siri", "ios.reminders"])
        XCTAssertEqual(EPermissions.camera.id, "ios.camera")
        XCTAssertEqual(EPermissions.photoLibrary.id, "ios.photoLibrary")
        XCTAssertEqual(EPermissions.calendar(access: .full).id, "ios.calendar.full")
        XCTAssertNotEqual(EPermissions.calendar(access: .full).id, EPermissions.calendar(access: .writeOnly).id)
    }

    func testMissingUsageDescriptionIsReportedBeforeSystemRequest() {
        XCTAssertThrowsError(try EPermissions.validateUsageDescriptions(["DWYMissingPermissionDescription"])) { error in
            XCTAssertEqual(error as? EPermissionError, .missingUsageDescription("DWYMissingPermissionDescription"))
        }
    }

    func testAuthenticationRequiresMeaningfulReason() async {
        do { _ = try await EPermissions.authenticateWithBiometrics(reason: "  "); XCTFail() }
        catch EPermissionError.emptyAuthenticationReason {}
        catch { XCTFail("\(error)") }
    }
}

private final class UnchangedLocationManager: CLLocationManager {
    var upgrades = 0
    override var authorizationStatus: CLAuthorizationStatus { .authorizedWhenInUse }
    override func requestAlwaysAuthorization() { upgrades += 1 }
}
#endif
