import XCTest
@testable import ReviewAppPerms

final class ServiceDefinitionsTests: XCTestCase {

    // MARK: - serviceMap

    func testServiceMapContainsExpectedKeys() {
        let expectedKeys = [
            "kTCCServiceCalendar",
            "kTCCServiceReminders",
            "kTCCServiceContacts",
            "kTCCServicePhotos",
            "kTCCServiceCamera",
            "kTCCServiceMicrophone",
            "kTCCServiceScreenCapture",
            "kTCCServiceAccessibility",
            "kTCCServiceFullDiskAccess",
            "kTCCServiceSystemPolicyAllFiles",
            "kTCCServiceBluetoothAlways",
            "kTCCServiceSpeechRecognition",
            "kTCCServiceListenEvent",
            "kTCCServiceDeveloperTool",
            "kTCCServiceFocus",
            "kTCCServiceMediaLibrary",
            "kTCCServiceLocalNetwork",
            "kTCCServiceSiri",
        ]
        for key in expectedKeys {
            XCTAssertNotNil(ServiceDefinitions.serviceMap[key], "Missing key: \(key)")
        }
    }

    func testServiceMapValuesAreNonEmpty() {
        for (key, value) in ServiceDefinitions.serviceMap {
            XCTAssertFalse(value.name.isEmpty, "Empty name for key: \(key)")
            XCTAssertFalse(value.icon.isEmpty, "Empty icon for key: \(key)")
        }
    }

    func testServiceMapCameraEntry() {
        let entry = ServiceDefinitions.serviceMap["kTCCServiceCamera"]
        XCTAssertEqual(entry?.name, "Camera")
        XCTAssertEqual(entry?.icon, "camera.fill")
    }

    func testServiceMapFullDiskAccessEntry() {
        let entry = ServiceDefinitions.serviceMap["kTCCServiceFullDiskAccess"]
        XCTAssertEqual(entry?.name, "Full Disk Access")
        XCTAssertEqual(entry?.icon, "internaldrive.fill")
    }

    func testServiceMapAddressBookMapsToContacts() {
        let entry = ServiceDefinitions.serviceMap["kTCCServiceAddressBook"]
        XCTAssertEqual(entry?.name, "Contacts")
    }

    // MARK: - tccutilMap

    func testTccutilMapCoversMainServices() {
        let mainServices = [
            "kTCCServiceCalendar",
            "kTCCServiceReminders",
            "kTCCServiceContacts",
            "kTCCServicePhotos",
            "kTCCServiceCamera",
            "kTCCServiceMicrophone",
            "kTCCServiceScreenCapture",
            "kTCCServiceAccessibility",
        ]
        for key in mainServices {
            XCTAssertNotNil(ServiceDefinitions.tccutilMap[key], "Missing tccutil mapping for: \(key)")
        }
    }

    func testTccutilMapFullDiskAccess() {
        XCTAssertEqual(ServiceDefinitions.tccutilMap["kTCCServiceFullDiskAccess"], "SystemPolicyAllFiles")
    }

    func testTccutilMapSystemPolicyAllFilesMatchesFullDiskAccess() {
        XCTAssertEqual(
            ServiceDefinitions.tccutilMap["kTCCServiceFullDiskAccess"],
            ServiceDefinitions.tccutilMap["kTCCServiceSystemPolicyAllFiles"]
        )
    }

    func testTccutilMapValuesContainNoSpaces() {
        // tccutil service names should be single-word identifiers
        for (key, value) in ServiceDefinitions.tccutilMap {
            XCTAssertFalse(value.contains(" "), "tccutil name should not contain spaces — key: \(key), value: \(value)")
        }
    }

    func testTccutilMapFocusIsFocusStatus() {
        XCTAssertEqual(ServiceDefinitions.tccutilMap["kTCCServiceFocus"], "FocusStatus")
    }

    // MARK: - settingsPaneMap

    func testSettingsPaneMapReturnsValidURLSafeStrings() {
        // Each pane identifier should be URL-safe (no spaces, starts with Privacy_)
        for (key, value) in ServiceDefinitions.settingsPaneMap {
            XCTAssertFalse(value.contains(" "), "Pane ID should not have spaces — key: \(key)")
            XCTAssertTrue(value.hasPrefix("Privacy_"), "Pane ID should start with Privacy_ — key: \(key), value: \(value)")
        }
    }

    func testSettingsPaneMapCameraEntry() {
        XCTAssertEqual(ServiceDefinitions.settingsPaneMap["kTCCServiceCamera"], "Privacy_Camera")
    }

    func testSettingsPaneMapFullDiskAccess() {
        XCTAssertEqual(ServiceDefinitions.settingsPaneMap["kTCCServiceFullDiskAccess"], "Privacy_AllFiles")
    }

    func testSettingsPaneMapAddressBookSameAsContacts() {
        XCTAssertEqual(
            ServiceDefinitions.settingsPaneMap["kTCCServiceAddressBook"],
            ServiceDefinitions.settingsPaneMap["kTCCServiceContacts"]
        )
    }

    func testSettingsPaneMapProducesValidURLs() {
        for (_, pane) in ServiceDefinitions.settingsPaneMap {
            let urlString = "x-apple.systempreferences:com.apple.preference.security?\(pane)"
            XCTAssertNotNil(URL(string: urlString), "Invalid URL for pane: \(pane)")
        }
    }
}
