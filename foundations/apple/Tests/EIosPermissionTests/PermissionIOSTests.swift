#if os(iOS)
import XCTest
import ESharedKit
import EIOSPermissionCamera
import EIOSPermissionPhotoLibrary
import EIOSPermissionMicrophone
import EIOSPermissionContacts
import EIOSPermissionSpeech
import EIOSPermissionMotion
import EIOSPermissionMediaLibrary
import EIOSPermissionBluetooth
import EIOSPermissionTracking
import EIOSPermissionSiri
import EIOSPermissionCalendar
import EIOSPermissionReminders
@testable import EIosKit
@testable import EIOSPermissionLocation
import CoreLocation
import EIOSPermissionHealth
import EIOSPermissionFaceID

@MainActor
final class PermissionIOSTests: XCTestCase {
    func testExplicitNotificationRequestCanUpgradeProvisional() {
        XCTAssertTrue(notificationRequestableStates(options: [.alert, .badge, .sound]).contains(.provisional))
        XCTAssertFalse(notificationRequestableStates(options: [.provisional]).contains(.provisional))
    }

    func testAlwaysUpgradeDoesNotWaitForUnchangedAuthorization() async throws {
        let manager = UnchangedLocationManager()
        let permission = ELocationPermission(manager: manager, validateUsageDescriptions: { _ in })
        let task = Task { try await permission.request(always: true) }
        await Task.yield()
        task.cancel()
        let state = try await task.value
        XCTAssertEqual(state, .whenInUse)
        XCTAssertEqual(manager.upgrades, 1)
    }
    func testPermissionFactoriesDoNotRequestAuthorization() {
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

@MainActor
private final class UnchangedLocationManager: CLLocationManager {
    var upgrades = 0
    override var authorizationStatus: CLAuthorizationStatus { .authorizedWhenInUse }
    override func requestAlwaysAuthorization() { upgrades += 1 }
}
#endif
