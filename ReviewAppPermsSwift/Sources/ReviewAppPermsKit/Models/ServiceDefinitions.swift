import Foundation

/// Namespace for all TCC service mapping dictionaries.
public enum ServiceDefinitions {

    /// Maps TCC service key → (human-readable name, SF Symbol name)
    public static let serviceMap: [String: (name: String, icon: String)] = [

        // ── Sensors & Media ───────────────────────────────────────────────────
        "kTCCServiceCamera":                       ("Camera",               "camera.fill"),
        "kTCCServiceMicrophone":                   ("Microphone",           "mic.fill"),
        "kTCCServiceScreenCapture":                ("Screen Recording",     "rectangle.inset.filled.and.person.filled"),
        "kTCCServiceListenEvent":                  ("Input Monitoring",     "keyboard.fill"),
        "kTCCServiceSpeechRecognition":            ("Speech Recognition",   "waveform"),
        "kTCCServiceMotion":                       ("Motion & Fitness",     "figure.walk"),

        // ── Personal Data ─────────────────────────────────────────────────────
        "kTCCServiceCalendar":                     ("Calendar",             "calendar"),
        "kTCCServiceReminders":                    ("Reminders",            "checklist"),
        "kTCCServiceContacts":                     ("Contacts",             "person.crop.circle.fill"),
        "kTCCServiceAddressBook":                  ("Contacts",             "person.crop.circle.fill"),
        "kTCCServicePhotos":                       ("Photos",               "photo.fill"),
        "kTCCServicePhotosAdd":                    ("Add to Photos",        "photo.badge.plus"),
        "kTCCServiceMediaLibrary":                 ("Media & Apple Music",  "music.note"),
        "kTCCServiceHealthShare":                  ("Health",               "heart.fill"),
        "kTCCServiceHealthUpdate":                 ("Health Update",        "heart.text.square.fill"),

        // ── Disk & Files ──────────────────────────────────────────────────────
        "kTCCServiceFullDiskAccess":               ("Full Disk Access",     "internaldrive.fill"),
        "kTCCServiceSystemPolicyAllFiles":         ("All Files",            "folder.fill"),
        "kTCCServiceSystemPolicySysAdminFiles":    ("Admin Files",          "lock.shield.fill"),
        "kTCCServiceSystemPolicyDownloadsFolder":  ("Downloads Folder",     "arrow.down.circle.fill"),
        "kTCCServiceSystemPolicyDesktopFolder":    ("Desktop Folder",       "menubar.rectangle"),
        "kTCCServiceSystemPolicyDocumentsFolder":  ("Documents Folder",     "doc.fill"),
        "kTCCServiceSystemPolicyNetworkVolumes":   ("Network Volumes",      "network"),
        "kTCCServiceSystemPolicyRemovableVolumes": ("Removable Volumes",    "externaldrive.fill"),
        "kTCCServiceUbiquity":                     ("iCloud",               "icloud.fill"),
        "kTCCServiceFileProviderPresence":         ("File Provider",        "folder.badge.gearshape"),

        // ── Accessibility & System ────────────────────────────────────────────
        "kTCCServiceAccessibility":                ("Accessibility",        "accessibility"),
        "kTCCServicePostEvent":                    ("Automation",           "gearshape.2.fill"),
        "kTCCServiceAppleEvents":                  ("Automation",           "gearshape.2.fill"),
        "kTCCServiceDeveloperTool":                ("Developer Tools",      "hammer.fill"),
        "kTCCServiceFocus":                        ("Focus",                "moon.fill"),
        "kTCCServiceScreenTimeWebContent":         ("Screen Time",          "hourglass"),
        "kTCCServiceSystemPolicyNetworkExtension": ("Network Extension",    "network.badge.shield.half.filled"),

        // ── Location & Connectivity ───────────────────────────────────────────
        "kTCCServiceLiverpool":                    ("Location Services",    "location.fill"),
        "kTCCServiceUserTracking":                 ("App Tracking",         "eye.fill"),
        "kTCCServiceBluetoothAlways":              ("Bluetooth",            "bluetooth"),
        "kTCCServiceLocalNetwork":                 ("Local Network",        "wifi"),
        "kTCCServiceNearbyInteraction":            ("Nearby Interactions",  "antenna.radiowaves.left.and.right"),

        // ── Siri, Social & Other ──────────────────────────────────────────────
        "kTCCServiceSiri":                         ("Siri & Dictation",     "waveform.and.mic"),
        "kTCCServiceWillow":                       ("Home",                 "house.fill"),
        "kTCCServiceGameCenterFriends":            ("Game Center",          "gamecontroller.fill"),
        "kTCCServiceExposureNotification":         ("Exposure Notification","person.2.wave.2.fill"),
        "kTCCServiceShareKit":                     ("Sharing",              "square.and.arrow.up.fill"),
        "kTCCServiceVideoSubscriberAccount":       ("TV Provider",          "tv.fill"),
    ]

    /// Maps TCC service key → tccutil service name (used when calling `tccutil reset`)
    public static let tccutilMap: [String: String] = [
        "kTCCServiceCalendar":                    "Calendar",
        "kTCCServiceReminders":                   "Reminders",
        "kTCCServiceContacts":                    "Contacts",
        "kTCCServiceAddressBook":                 "AddressBook",
        "kTCCServicePhotos":                      "Photos",
        "kTCCServicePhotosAdd":                   "Photos",
        "kTCCServiceCamera":                      "Camera",
        "kTCCServiceMicrophone":                  "Microphone",
        "kTCCServiceScreenCapture":               "ScreenCapture",
        "kTCCServiceAccessibility":               "Accessibility",
        "kTCCServiceFullDiskAccess":              "SystemPolicyAllFiles",
        "kTCCServiceSystemPolicyAllFiles":        "SystemPolicyAllFiles",
        "kTCCServiceSystemPolicySysAdminFiles":   "SystemPolicySysAdminFiles",
        "kTCCServiceSystemPolicyDownloadsFolder": "SystemPolicyDownloadsFolder",
        "kTCCServiceSystemPolicyDesktopFolder":   "SystemPolicyDesktopFolder",
        "kTCCServiceSystemPolicyDocumentsFolder": "SystemPolicyDocumentsFolder",
        "kTCCServiceListenEvent":                 "ListenEvent",
        "kTCCServicePostEvent":                   "PostEvent",
        "kTCCServiceAppleEvents":                 "AppleEvents",
        "kTCCServiceDeveloperTool":               "DeveloperTool",
        "kTCCServiceMediaLibrary":                "MediaLibrary",
        "kTCCServiceLocalNetwork":                "LocalNetwork",
        "kTCCServiceSiri":                        "Siri",
        "kTCCServiceSpeechRecognition":           "SpeechRecognition",
        "kTCCServiceBluetoothAlways":             "BluetoothAlways",
        "kTCCServiceFocus":                       "FocusStatus",
        "kTCCServiceMotion":                      "Motion",
        "kTCCServiceUserTracking":                "UserTracking",
    ]

    /// Maps TCC service key → System Settings privacy pane identifier
    public static let settingsPaneMap: [String: String] = [
        "kTCCServiceCalendar":                    "Privacy_Calendars",
        "kTCCServiceReminders":                   "Privacy_Reminders",
        "kTCCServiceContacts":                    "Privacy_Contacts",
        "kTCCServiceAddressBook":                 "Privacy_Contacts",
        "kTCCServicePhotos":                      "Privacy_Photos",
        "kTCCServiceCamera":                      "Privacy_Camera",
        "kTCCServiceMicrophone":                  "Privacy_Microphone",
        "kTCCServiceScreenCapture":               "Privacy_ScreenCapture",
        "kTCCServiceAccessibility":               "Privacy_Accessibility",
        "kTCCServiceFullDiskAccess":              "Privacy_AllFiles",
        "kTCCServiceSystemPolicyAllFiles":        "Privacy_AllFiles",
        "kTCCServiceBluetoothAlways":             "Privacy_Bluetooth",
        "kTCCServiceListenEvent":                 "Privacy_ListenEvent",
        "kTCCServiceDeveloperTool":               "Privacy_DeveloperTool",
        "kTCCServiceFocus":                       "Privacy_FocusStatus",
        "kTCCServiceMediaLibrary":                "Privacy_Media",
        "kTCCServiceLocalNetwork":                "Privacy_LocalNetwork",
        "kTCCServiceSiri":                        "Privacy_Siri",
        "kTCCServiceSpeechRecognition":           "Privacy_SpeechRecognition",
        "kTCCServiceUserTracking":                "Privacy_Tracking",
        "kTCCServiceLiverpool":                   "Privacy_LocationServices",
        "kTCCServiceMotion":                      "Privacy_Motion",
        "kTCCServiceHealthShare":                 "Privacy_Health",
        "kTCCServiceHealthUpdate":                "Privacy_Health",
    ]
}
