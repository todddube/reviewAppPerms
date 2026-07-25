#!/usr/bin/env python3
"""
Generates ReviewAppPerms.xcodeproj — a standalone single-target macOS app.

All Swift source files are compiled directly by the Xcode target; no local
Swift Package dependency is used in Xcode (Package.swift remains intact for
`swift build` / `swift test` on the command line).

Run from ReviewAppPermsSwift/:  python3 generate_xcodeproj.py
"""

import os, uuid

def uid():
    return uuid.uuid4().hex.upper()[:24]

# ── Source file manifest ───────────────────────────────────────────────────────
# (SOURCE_ROOT-relative path, ref-id-key, buildfile-id-key)

ALL_SOURCES = [
    ("Sources/ReviewAppPermsApp/ReviewAppPermsApp.swift",          "REF_APP",       "BF_APP"),
    ("Sources/ReviewAppPerms/AppInfo.swift",                       "REF_APPINFO",   "BF_APPINFO"),
    # Views
    ("Sources/ReviewAppPerms/Views/StartupView.swift",             "REF_STARTUP",   "BF_STARTUP"),
    ("Sources/ReviewAppPerms/Views/ContentView.swift",             "REF_CONTENT",   "BF_CONTENT"),
    ("Sources/ReviewAppPerms/Views/DetailPanel.swift",             "REF_DETAIL",    "BF_DETAIL"),
    ("Sources/ReviewAppPerms/Views/PermissionsTableView.swift",    "REF_TABLE",     "BF_TABLE"),
    ("Sources/ReviewAppPerms/Views/ConfirmationSheet.swift",       "REF_CONFIRM",   "BF_CONFIRM"),
    ("Sources/ReviewAppPerms/Views/BundleIDPopover.swift",         "REF_BUNDLE",    "BF_BUNDLE"),
    # Models
    ("Sources/ReviewAppPerms/Models/Permission.swift",             "REF_PERM",      "BF_PERM"),
    ("Sources/ReviewAppPerms/Models/ServiceDefinitions.swift",     "REF_SVCDEF",    "BF_SVCDEF"),
    # Services
    ("Sources/ReviewAppPerms/Services/AppResolver.swift",          "REF_RESOLVER",  "BF_RESOLVER"),
    ("Sources/ReviewAppPerms/Services/PermissionCache.swift",      "REF_CACHE",     "BF_CACHE"),
    ("Sources/ReviewAppPerms/Services/PermissionManager.swift",    "REF_MANAGER",   "BF_MANAGER"),
    ("Sources/ReviewAppPerms/Services/TCCReader.swift",            "REF_READER",    "BF_READER"),
    # ViewModels
    ("Sources/ReviewAppPerms/ViewModels/PermissionsViewModel.swift","REF_VIEWMODEL","BF_VIEWMODEL"),
]

# ── Stable UUIDs ───────────────────────────────────────────────────────────────

ID_KEYS = [
    "PROJECT", "APP_TARGET",
    "SOURCES_PHASE", "RESOURCES_PHASE", "FRAMEWORKS_PHASE",
    "PROJ_CFG_LIST", "TARGET_CFG_LIST",
    "PROJ_DEBUG", "PROJ_RELEASE",
    "TARGET_DEBUG", "TARGET_RELEASE",
    "MAIN_GROUP", "APP_SRC_GROUP", "VIEWS_GROUP",
    "MODELS_GROUP", "SERVICES_GROUP", "VIEWMODELS_GROUP",
    "APP_RES_GROUP", "PRODUCTS_GROUP",
    "APP_PRODUCT",
    "REF_INFO_PLIST", "REF_ASSETS", "BF_ASSETS", "REF_ENTITLEMENTS",
] + [k for _, k, _ in ALL_SOURCES] + [bf for _, _, bf in ALL_SOURCES]

I = {k: uid() for k in ID_KEYS}


# ── Helpers ────────────────────────────────────────────────────────────────────

def group_sources(fragment):
    """Return (ref_key, basename) pairs for sources whose path contains /fragment/."""
    return [(rk, os.path.basename(p)) for p, rk, _ in ALL_SOURCES if f"/{fragment}/" in p]


def pbxproj():
    # PBXBuildFile ─────────────────────────────────────────────────────────────
    build_files = ""
    for path, rk, bk in ALL_SOURCES:
        name = os.path.basename(path)
        build_files += f'\t\t{I[bk]} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {I[rk]} /* {name} */; }};\n'
    build_files += f'\t\t{I["BF_ASSETS"]} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {I["REF_ASSETS"]} /* Assets.xcassets */; }};\n'

    # PBXFileReference ─────────────────────────────────────────────────────────
    file_refs  = f'\t\t{I["APP_PRODUCT"]} /* ReviewAppPerms.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ReviewAppPerms.app; sourceTree = BUILT_PRODUCTS_DIR; }};\n'
    file_refs += f'\t\t{I["REF_INFO_PLIST"]} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};\n'
    file_refs += f'\t\t{I["REF_ASSETS"]} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; }};\n'
    file_refs += f'\t\t{I["REF_ENTITLEMENTS"]} /* ReviewAppPerms.entitlements */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = ReviewAppPerms.entitlements; sourceTree = "<group>"; }};\n'
    for path, rk, _ in ALL_SOURCES:
        name = os.path.basename(path)
        file_refs += f'\t\t{I[rk]} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};\n'

    # PBXGroup ─────────────────────────────────────────────────────────────────
    def make_group(gid, label, path, children_str, source_tree="<group>"):
        path_str = f'path = {path};' if path else 'name = {label};'
        return (
            f'\t\t{I[gid]} /* {label} */ = {{\n'
            f'\t\t\tisa = PBXGroup;\n'
            f'\t\t\tchildren = (\n'
            f'{children_str}'
            f'\t\t\t);\n'
            f'\t\t\t{path_str}\n'
            f'\t\t\tsourceTree = "{source_tree}";\n'
            f'\t\t}};\n'
        )

    def ref_lines(pairs):
        return "".join(f'\t\t\t\t{I[rk]} /* {name} */,\n' for rk, name in pairs)

    # App entry-point group
    app_src_grp = make_group("APP_SRC_GROUP", "ReviewAppPermsApp",
        "Sources/ReviewAppPermsApp",
        ref_lines([(rk, os.path.basename(p)) for p, rk, _ in ALL_SOURCES if "ReviewAppPermsApp" in p]),
        source_tree="SOURCE_ROOT")

    views_grp   = make_group("VIEWS_GROUP",    "Views",    "Views",     ref_lines(group_sources("Views")))
    models_grp  = make_group("MODELS_GROUP",   "Models",   "Models",    ref_lines(group_sources("Models")))
    svc_grp     = make_group("SERVICES_GROUP", "Services", "Services",  ref_lines(group_sources("Services")))
    vm_grp      = make_group("VIEWMODELS_GROUP","ViewModels","ViewModels",ref_lines(group_sources("ViewModels")))

    # Root files in Sources/ReviewAppPerms/ (no sub-folder)
    lib_root = ref_lines([
        (rk, os.path.basename(p))
        for p, rk, _ in ALL_SOURCES
        if p.startswith("Sources/ReviewAppPerms/") and "/" not in p.replace("Sources/ReviewAppPerms/", "", 1)
    ])
    lib_root += (
        f'\t\t\t\t{I["VIEWS_GROUP"]} /* Views */,\n'
        f'\t\t\t\t{I["MODELS_GROUP"]} /* Models */,\n'
        f'\t\t\t\t{I["SERVICES_GROUP"]} /* Services */,\n'
        f'\t\t\t\t{I["VIEWMODELS_GROUP"]} /* ViewModels */,\n'
    )
    kit_grp = make_group("MAIN_GROUP",        "ReviewAppPerms", "Sources/ReviewAppPerms",
        lib_root, source_tree="SOURCE_ROOT")

    # Oops — reuse correct names
    kit_grp_id = uid()  # throw-away; re-build properly below

    # Actually build the library group with a dedicated ID
    KIT_GROUP_ID = uid()
    kit_group_str = (
        f'\t\t{KIT_GROUP_ID} /* ReviewAppPerms */ = {{\n'
        f'\t\t\tisa = PBXGroup;\n'
        f'\t\t\tchildren = (\n'
        f'{lib_root}'
        f'\t\t\t);\n'
        f'\t\t\tpath = Sources/ReviewAppPerms;\n'
        f'\t\t\tsourceTree = SOURCE_ROOT;\n'
        f'\t\t}};\n'
    )

    res_grp     = make_group("APP_RES_GROUP", "AppResources", "ReviewAppPerms",
        f'\t\t\t\t{I["REF_INFO_PLIST"]} /* Info.plist */,\n'
        f'\t\t\t\t{I["REF_ASSETS"]} /* Assets.xcassets */,\n'
        f'\t\t\t\t{I["REF_ENTITLEMENTS"]} /* ReviewAppPerms.entitlements */,\n',
        source_tree="SOURCE_ROOT")

    prod_grp    = (
        f'\t\t{I["PRODUCTS_GROUP"]} /* Products */ = {{\n'
        f'\t\t\tisa = PBXGroup;\n'
        f'\t\t\tchildren = (\n'
        f'\t\t\t\t{I["APP_PRODUCT"]} /* ReviewAppPerms.app */,\n'
        f'\t\t\t);\n'
        f'\t\t\tname = Products;\n'
        f'\t\t\tsourceTree = "<group>";\n'
        f'\t\t}};\n'
    )

    ROOT_GROUP = uid()
    main_grp = (
        f'\t\t{ROOT_GROUP} = {{\n'
        f'\t\t\tisa = PBXGroup;\n'
        f'\t\t\tchildren = (\n'
        f'\t\t\t\t{I["APP_SRC_GROUP"]} /* ReviewAppPermsApp */,\n'
        f'\t\t\t\t{KIT_GROUP_ID} /* ReviewAppPerms */,\n'
        f'\t\t\t\t{I["APP_RES_GROUP"]} /* AppResources */,\n'
        f'\t\t\t\t{I["PRODUCTS_GROUP"]} /* Products */,\n'
        f'\t\t\t);\n'
        f'\t\t\tsourceTree = "<group>";\n'
        f'\t\t}};\n'
    )

    # PBXSourcesBuildPhase — ALL swift files ───────────────────────────────────
    sources_list = "".join(
        f'\t\t\t\t{I[bk]} /* {os.path.basename(p)} in Sources */,\n'
        for p, _, bk in ALL_SOURCES
    )
    sources_phase = (
        f'\t\t{I["SOURCES_PHASE"]} /* Sources */ = {{\n'
        f'\t\t\tisa = PBXSourcesBuildPhase;\n'
        f'\t\t\tbuildActionMask = 2147483647;\n'
        f'\t\t\tfiles = (\n'
        f'{sources_list}'
        f'\t\t\t);\n'
        f'\t\t\trunOnlyForDeploymentPostprocessing = 0;\n'
        f'\t\t}};\n'
    )

    resources_phase = (
        f'\t\t{I["RESOURCES_PHASE"]} /* Resources */ = {{\n'
        f'\t\t\tisa = PBXResourcesBuildPhase;\n'
        f'\t\t\tbuildActionMask = 2147483647;\n'
        f'\t\t\tfiles = (\n'
        f'\t\t\t\t{I["BF_ASSETS"]} /* Assets.xcassets in Resources */,\n'
        f'\t\t\t);\n'
        f'\t\t\trunOnlyForDeploymentPostprocessing = 0;\n'
        f'\t\t}};\n'
    )

    # Empty frameworks phase (sqlite3 linked via OTHER_LDFLAGS)
    frameworks_phase = (
        f'\t\t{I["FRAMEWORKS_PHASE"]} /* Frameworks */ = {{\n'
        f'\t\t\tisa = PBXFrameworksBuildPhase;\n'
        f'\t\t\tbuildActionMask = 2147483647;\n'
        f'\t\t\tfiles = (\n'
        f'\t\t\t);\n'
        f'\t\t\trunOnlyForDeploymentPostprocessing = 0;\n'
        f'\t\t}};\n'
    )

    # PBXNativeTarget ──────────────────────────────────────────────────────────
    native_target = (
        f'\t\t{I["APP_TARGET"]} /* ReviewAppPerms */ = {{\n'
        f'\t\t\tisa = PBXNativeTarget;\n'
        f'\t\t\tbuildConfigurationList = {I["TARGET_CFG_LIST"]} /* Build configuration list for PBXNativeTarget "ReviewAppPerms" */;\n'
        f'\t\t\tbuildPhases = (\n'
        f'\t\t\t\t{I["SOURCES_PHASE"]} /* Sources */,\n'
        f'\t\t\t\t{I["RESOURCES_PHASE"]} /* Resources */,\n'
        f'\t\t\t\t{I["FRAMEWORKS_PHASE"]} /* Frameworks */,\n'
        f'\t\t\t);\n'
        f'\t\t\tbuildRules = (\n'
        f'\t\t\t);\n'
        f'\t\t\tdependencies = (\n'
        f'\t\t\t);\n'
        f'\t\t\tname = ReviewAppPerms;\n'
        f'\t\t\tproductName = ReviewAppPerms;\n'
        f'\t\t\tproductReference = {I["APP_PRODUCT"]} /* ReviewAppPerms.app */;\n'
        f'\t\t\tproductType = "com.apple.product-type.application";\n'
        f'\t\t}};\n'
    )

    # PBXProject ───────────────────────────────────────────────────────────────
    project = (
        f'\t\t{I["PROJECT"]} /* Project object */ = {{\n'
        f'\t\t\tisa = PBXProject;\n'
        f'\t\t\tattributes = {{\n'
        f'\t\t\t\tBuildIndependentTargetsInParallel = 1;\n'
        f'\t\t\t\tLastSwiftUpdateCheck = 1600;\n'
        f'\t\t\t\tLastUpgradeCheck = 1600;\n'
        f'\t\t\t\tTargetAttributes = {{\n'
        f'\t\t\t\t\t{I["APP_TARGET"]} = {{\n'
        f'\t\t\t\t\t\tCreatedOnToolsVersion = 16.0;\n'
        f'\t\t\t\t\t}};\n'
        f'\t\t\t\t}};\n'
        f'\t\t\t}};\n'
        f'\t\t\tbuildConfigurationList = {I["PROJ_CFG_LIST"]} /* Build configuration list for PBXProject "ReviewAppPerms" */;\n'
        f'\t\t\tcompatibilityVersion = "Xcode 14.0";\n'
        f'\t\t\tdevelopmentRegion = en;\n'
        f'\t\t\thasScannedForEncodings = 0;\n'
        f'\t\t\tknownRegions = (\n'
        f'\t\t\t\ten,\n'
        f'\t\t\t\tBase,\n'
        f'\t\t\t);\n'
        f'\t\t\tmainGroup = {ROOT_GROUP};\n'
        f'\t\t\tproductRefGroup = {I["PRODUCTS_GROUP"]} /* Products */;\n'
        f'\t\t\tprojectDirPath = "";\n'
        f'\t\t\tprojectRoot = "";\n'
        f'\t\t\ttargets = (\n'
        f'\t\t\t\t{I["APP_TARGET"]} /* ReviewAppPerms */,\n'
        f'\t\t\t);\n'
        f'\t\t}};\n'
    )

    # Build configurations ─────────────────────────────────────────────────────
    proj_debug = (
        f'\t\t{I["PROJ_DEBUG"]} /* Debug */ = {{\n'
        f'\t\t\tisa = XCBuildConfiguration;\n'
        f'\t\t\tbuildSettings = {{\n'
        f'\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;\n'
        f'\t\t\t\tCLANG_ENABLE_MODULES = YES;\n'
        f'\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;\n'
        f'\t\t\t\tCOPY_PHASE_STRIP = NO;\n'
        f'\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;\n'
        f'\t\t\t\tENABLE_TESTABILITY = YES;\n'
        f'\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;\n'
        f'\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;\n'
        f'\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (\n'
        f'\t\t\t\t\t"DEBUG=1",\n'
        f'\t\t\t\t\t"$(inherited)",\n'
        f'\t\t\t\t);\n'
        f'\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 26.0;\n'
        f'\t\t\t\tONLY_ACTIVE_ARCH = YES;\n'
        f'\t\t\t\tSDKROOT = macosx;\n'
        f'\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;\n'
        f'\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";\n'
        f'\t\t\t}};\n'
        f'\t\t\tname = Debug;\n'
        f'\t\t}};\n'
    )

    proj_release = (
        f'\t\t{I["PROJ_RELEASE"]} /* Release */ = {{\n'
        f'\t\t\tisa = XCBuildConfiguration;\n'
        f'\t\t\tbuildSettings = {{\n'
        f'\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;\n'
        f'\t\t\t\tCLANG_ENABLE_MODULES = YES;\n'
        f'\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;\n'
        f'\t\t\t\tCOPY_PHASE_STRIP = NO;\n'
        f'\t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";\n'
        f'\t\t\t\tENABLE_NS_ASSERTIONS = NO;\n'
        f'\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;\n'
        f'\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 26.0;\n'
        f'\t\t\t\tSDKROOT = macosx;\n'
        f'\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;\n'
        f'\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";\n'
        f'\t\t\t\tVALIDATE_PRODUCT = YES;\n'
        f'\t\t\t}};\n'
        f'\t\t\tname = Release;\n'
        f'\t\t}};\n'
    )

    shared_settings = (
        '\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;\n'
        '\t\t\t\tCODE_SIGN_ENTITLEMENTS = ReviewAppPerms/ReviewAppPerms.entitlements;\n'
        '\t\t\t\tCODE_SIGN_STYLE = Automatic;\n'
        '\t\t\t\tCOMBINE_HIDPI_IMAGES = YES;\n'
        '\t\t\t\tCURRENT_PROJECT_VERSION = 1;\n'
        '\t\t\t\tENABLE_HARDENED_RUNTIME = YES;\n'
        '\t\t\t\tGENERATE_INFOPLIST_FILE = NO;\n'
        '\t\t\t\tINFOPLIST_FILE = ReviewAppPerms/Info.plist;\n'
        '\t\t\t\tLD_RUNPATH_SEARCH_PATHS = "@executable_path/../Frameworks";\n'
        '\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 26.0;\n'
        '\t\t\t\tMARKETING_VERSION = 1.0.0;\n'
        '\t\t\t\tOTHER_LDFLAGS = "-lsqlite3";\n'
        '\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = "com.todddube.ReviewAppPerms";\n'
        '\t\t\t\tPRODUCT_NAME = ReviewAppPerms;\n'
        '\t\t\t\tSDKROOT = macosx;\n'
        '\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;\n'
        '\t\t\t\tSWIFT_VERSION = 6.0;\n'
    )

    target_debug = (
        f'\t\t{I["TARGET_DEBUG"]} /* Debug */ = {{\n'
        f'\t\t\tisa = XCBuildConfiguration;\n'
        f'\t\t\tbuildSettings = {{\n'
        f'{shared_settings}'
        f'\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;\n'
        f'\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;\n'
        f'\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";\n'
        f'\t\t\t}};\n'
        f'\t\t\tname = Debug;\n'
        f'\t\t}};\n'
    )

    target_release = (
        f'\t\t{I["TARGET_RELEASE"]} /* Release */ = {{\n'
        f'\t\t\tisa = XCBuildConfiguration;\n'
        f'\t\t\tbuildSettings = {{\n'
        f'{shared_settings}'
        f'\t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";\n'
        f'\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";\n'
        f'\t\t\t\tVALIDATE_PRODUCT = YES;\n'
        f'\t\t\t}};\n'
        f'\t\t\tname = Release;\n'
        f'\t\t}};\n'
    )

    # Config lists ─────────────────────────────────────────────────────────────
    proj_cfg_list = (
        f'\t\t{I["PROJ_CFG_LIST"]} /* Build configuration list for PBXProject "ReviewAppPerms" */ = {{\n'
        f'\t\t\tisa = XCConfigurationList;\n'
        f'\t\t\tbuildConfigurations = (\n'
        f'\t\t\t\t{I["PROJ_DEBUG"]} /* Debug */,\n'
        f'\t\t\t\t{I["PROJ_RELEASE"]} /* Release */,\n'
        f'\t\t\t);\n'
        f'\t\t\tdefaultConfigurationIsVisible = 0;\n'
        f'\t\t\tdefaultConfigurationName = Release;\n'
        f'\t\t}};\n'
    )

    target_cfg_list = (
        f'\t\t{I["TARGET_CFG_LIST"]} /* Build configuration list for PBXNativeTarget "ReviewAppPerms" */ = {{\n'
        f'\t\t\tisa = XCConfigurationList;\n'
        f'\t\t\tbuildConfigurations = (\n'
        f'\t\t\t\t{I["TARGET_DEBUG"]} /* Debug */,\n'
        f'\t\t\t\t{I["TARGET_RELEASE"]} /* Release */,\n'
        f'\t\t\t);\n'
        f'\t\t\tdefaultConfigurationIsVisible = 0;\n'
        f'\t\t\tdefaultConfigurationName = Release;\n'
        f'\t\t}};\n'
    )

    return f"""// !$*UTF8*$!
{{
\tarchiveVersion = 1;
\tclasses = {{
\t}};
\tobjectVersion = 56;
\tobjects = {{

/* Begin PBXBuildFile section */
{build_files}/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{file_refs}/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
{frameworks_phase}/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
{main_grp}{app_src_grp}{kit_group_str}{views_grp}{models_grp}{svc_grp}{vm_grp}{res_grp}{prod_grp}/* End PBXGroup section */

/* Begin PBXNativeTarget section */
{native_target}/* End PBXNativeTarget section */

/* Begin PBXProject section */
{project}/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
{resources_phase}/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
{sources_phase}/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
{proj_debug}{proj_release}{target_debug}{target_release}/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
{proj_cfg_list}{target_cfg_list}/* End XCConfigurationList section */

\t}};
\trootObject = {I["PROJECT"]} /* Project object */;
}}
"""


# ── Scheme (shared, so Xcode auto-selects it) ─────────────────────────────────

def scheme_xml(target_id, project_name):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.3">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target_id}"
               BuildableName = "ReviewAppPerms.app"
               BlueprintName = "ReviewAppPerms"
               ReferencedContainer = "container:{project_name}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "ReviewAppPerms.app"
            BlueprintName = "ReviewAppPerms"
            ReferencedContainer = "container:{project_name}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "ReviewAppPerms.app"
            BlueprintName = "ReviewAppPerms"
            ReferencedContainer = "container:{project_name}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


# ── Supporting files ───────────────────────────────────────────────────────────

WORKSPACE_CONTENTS = """<?xml version="1.0" encoding="UTF-8"?>
<Workspace version = "1.0">
   <FileRef location = "self:">
   </FileRef>
</Workspace>
"""

INFO_PLIST = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>com.todddube.ReviewAppPerms</string>
    <key>CFBundleName</key>
    <string>ReviewAppPerms</string>
    <key>CFBundleDisplayName</key>
    <string>ReviewAppPerms</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleExecutable</key>
    <string>$(EXECUTABLE_NAME)</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2025 Todd Dube. MIT License.</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
</dict>
</plist>
"""

ENTITLEMENTS = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- No extra entitlements required. Full Disk Access is granted by the user
         via System Settings > Privacy & Security > Full Disk Access. -->
</dict>
</plist>
"""

ASSETS_CONTENTS = '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'

# References the PNGs produced by generate_appicon.swift. Filenames must match that script.
APPICON_CONTENTS = """{
  "images" : [
    { "idiom" : "mac", "scale" : "1x", "size" : "16x16",   "filename" : "icon_16.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "16x16",   "filename" : "icon_16@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "32x32",   "filename" : "icon_32.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "32x32",   "filename" : "icon_32@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "128x128", "filename" : "icon_128.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "128x128", "filename" : "icon_128@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "256x256", "filename" : "icon_256.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "256x256", "filename" : "icon_256@2x.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "512x512", "filename" : "icon_512.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "512x512", "filename" : "icon_512@2x.png" }
  ],
  "info" : { "author" : "reviewAppPerms", "version" : 1 }
}
"""


# ── Write everything ───────────────────────────────────────────────────────────

def write(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(content)
    print(f"  wrote  {path}")


if __name__ == "__main__":
    base = os.path.dirname(os.path.abspath(__file__))
    proj = os.path.join(base, "ReviewAppPerms.xcodeproj")
    proj_name = "ReviewAppPerms"

    pbx = pbxproj()

    write(f"{proj}/project.pbxproj",                                   pbx)
    write(f"{proj}/project.xcworkspace/contents.xcworkspacedata",      WORKSPACE_CONTENTS)
    write(f"{proj}/xcshareddata/xcschemes/ReviewAppPerms.xcscheme",
          scheme_xml(I["APP_TARGET"], proj_name))
    write(f"{base}/ReviewAppPerms/Info.plist",                         INFO_PLIST)
    write(f"{base}/ReviewAppPerms/ReviewAppPerms.entitlements",        ENTITLEMENTS)
    write(f"{base}/ReviewAppPerms/Assets.xcassets/Contents.json",      ASSETS_CONTENTS)
    write(f"{base}/ReviewAppPerms/Assets.xcassets/AppIcon.appiconset/Contents.json",
          APPICON_CONTENTS)

    print()
    print("Done. Open ReviewAppPerms.xcodeproj in Xcode.")
    print("  • Set your Development Team in Signing & Capabilities.")
    print("  • The 'ReviewAppPerms' scheme builds and runs the app directly.")
    print("  • All Swift sources are compiled by the Xcode target (no SPM dependency).")
    print("  • `swift build` / `swift test` still work via Package.swift.")
