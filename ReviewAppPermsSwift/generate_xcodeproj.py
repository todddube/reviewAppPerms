#!/usr/bin/env python3
"""
Generates ReviewAppPerms.xcodeproj alongside the existing Package.swift.
Run once from ReviewAppPermsSwift/:  python3 generate_xcodeproj.py
"""

import os, uuid, textwrap

# ── UUID helpers ──────────────────────────────────────────────────────────────

def uid():
    return uuid.uuid4().hex.upper()[:24]

# All IDs produced once and reused consistently throughout the file.
IDS = {k: uid() for k in [
    "PROJECT",
    "APP_TARGET",
    "SOURCES_PHASE", "RESOURCES_PHASE", "FRAMEWORKS_PHASE",
    "PROJ_CFG_LIST", "TARGET_CFG_LIST",
    "PROJ_DEBUG", "PROJ_RELEASE",
    "TARGET_DEBUG", "TARGET_RELEASE",
    "MAIN_GROUP", "APP_SRC_GROUP", "VIEWS_GROUP",
    "KIT_GROUP", "KIT_MODELS_GROUP", "KIT_SVC_GROUP", "KIT_VM_GROUP",
    "APP_RES_GROUP", "PRODUCTS_GROUP",
    "APP_PRODUCT",
    # Resources
    "REF_INFO_PLIST", "REF_ASSETS", "BF_ASSETS", "REF_ENTITLEMENTS",
    # App source files
    "REF_APP",      "BF_APP",
    "REF_APPINFO",  "BF_APPINFO",
    "REF_STARTUP",  "BF_STARTUP",
    "REF_CONTENT",  "BF_CONTENT",
    "REF_DETAIL",   "BF_DETAIL",
    "REF_TABLE",    "BF_TABLE",
    "REF_CONFIRM",  "BF_CONFIRM",
    "REF_BUNDLE",   "BF_BUNDLE",
    # Kit source files (file refs only — compiled via local Swift package)
    "REF_PERM",
    "REF_SVCDEF",
    "REF_RESOLVER",
    "REF_CACHE",
    "REF_MANAGER",
    "REF_READER",
    "REF_VIEWMODEL",
    # Local Swift package reference + product dependency
    "LOCAL_PKG_REF",
    "PKG_PRODUCT_DEP",
    "PKG_PRODUCT_BF",
]}

I = IDS  # shorthand

# ── Source file manifest ──────────────────────────────────────────────────────
# (path from SOURCE_ROOT, file-ref ID, build-file ID, group-key)

APP_SOURCES = [
    ("Sources/ReviewAppPerms/ReviewAppPermsApp.swift",            "REF_APP",      "BF_APP"),
    ("Sources/ReviewAppPerms/AppInfo.swift",                      "REF_APPINFO",  "BF_APPINFO"),
    ("Sources/ReviewAppPerms/Views/StartupView.swift",            "REF_STARTUP",  "BF_STARTUP"),
    ("Sources/ReviewAppPerms/Views/ContentView.swift",            "REF_CONTENT",  "BF_CONTENT"),
    ("Sources/ReviewAppPerms/Views/DetailPanel.swift",            "REF_DETAIL",   "BF_DETAIL"),
    ("Sources/ReviewAppPerms/Views/PermissionsTableView.swift",   "REF_TABLE",    "BF_TABLE"),
    ("Sources/ReviewAppPerms/Views/ConfirmationSheet.swift",      "REF_CONFIRM",  "BF_CONFIRM"),
    ("Sources/ReviewAppPerms/Views/BundleIDPopover.swift",        "REF_BUNDLE",   "BF_BUNDLE"),
]

KIT_SOURCES = [
    ("Sources/ReviewAppPermsKit/Models/Permission.swift",                       "REF_PERM",     "BF_PERM"),
    ("Sources/ReviewAppPermsKit/Models/ServiceDefinitions.swift",               "REF_SVCDEF",   "BF_SVCDEF"),
    ("Sources/ReviewAppPermsKit/Services/AppResolver.swift",                    "REF_RESOLVER", "BF_RESOLVER"),
    ("Sources/ReviewAppPermsKit/Services/PermissionCache.swift",                "REF_CACHE",    "BF_CACHE"),
    ("Sources/ReviewAppPermsKit/Services/PermissionManager.swift",              "REF_MANAGER",  "BF_MANAGER"),
    ("Sources/ReviewAppPermsKit/Services/TCCReader.swift",                      "REF_READER",   "BF_READER"),
    ("Sources/ReviewAppPermsKit/ViewModels/PermissionsViewModel.swift",         "REF_VIEWMODEL","BF_VIEWMODEL"),
]

ALL_SOURCES = APP_SOURCES + KIT_SOURCES

# ── Template ──────────────────────────────────────────────────────────────────

def pbxproj():
    # PBXBuildFile entries — only app sources + assets + package product
    build_files = ""
    for path, ref_k, bf_k in APP_SOURCES:
        name = os.path.basename(path)
        build_files += f'\t\t{I[bf_k]} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {I[ref_k]} /* {name} */; }};\n'
    build_files += f'\t\t{I["BF_ASSETS"]} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {I["REF_ASSETS"]} /* Assets.xcassets */; }};\n'
    build_files += f'\t\t{I["PKG_PRODUCT_BF"]} /* ReviewAppPermsKit in Frameworks */ = {{isa = PBXBuildFile; productRef = {I["PKG_PRODUCT_DEP"]} /* ReviewAppPermsKit */; }};\n'

    # PBXFileReference entries
    file_refs = f'\t\t{I["APP_PRODUCT"]} /* ReviewAppPerms.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ReviewAppPerms.app; sourceTree = BUILT_PRODUCTS_DIR; }};\n'
    file_refs += f'\t\t{I["REF_INFO_PLIST"]} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};\n'
    file_refs += f'\t\t{I["REF_ASSETS"]} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; }};\n'
    file_refs += f'\t\t{I["REF_ENTITLEMENTS"]} /* ReviewAppPerms.entitlements */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = ReviewAppPerms.entitlements; sourceTree = "<group>"; }};\n'
    for path, ref_k, _ in ALL_SOURCES:
        name = os.path.basename(path)
        file_refs += f'\t\t{I[ref_k]} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};\n'

    # Groups: Views
    views_children = "\n".join(f'\t\t\t\t{I[bf_k.replace("BF_","REF_")]} /* {os.path.basename(p)} */,' for p, _, bf_k in APP_SOURCES if "/Views/" in p)
    views_group = f"""\t\t{I["VIEWS_GROUP"]} /* Views */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{views_children}
\t\t\t);
\t\t\tpath = Views;
\t\t\tsourceTree = "<group>";
\t\t}};\n"""

    # App source group (non-Views files)
    app_non_views = "\n".join(f'\t\t\t\t{I[rf_k]} /* {os.path.basename(p)} */,' for p, rf_k, _ in APP_SOURCES if "/Views/" not in p)
    app_src_group = f"""\t\t{I["APP_SRC_GROUP"]} /* ReviewAppPerms */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{app_non_views}
\t\t\t\t{I["VIEWS_GROUP"]} /* Views */,
\t\t\t);
\t\t\tpath = Sources/ReviewAppPerms;
\t\t\tsourceTree = SOURCE_ROOT;
\t\t}};\n"""

    # Kit sub-groups
    def kit_subgroup(group_key, path_fragment, label):
        children = "\n".join(
            f'\t\t\t\t{I[rf_k]} /* {os.path.basename(p)} */,'
            for p, rf_k, _ in KIT_SOURCES if f"/{path_fragment}/" in p
        )
        return f"""\t\t{I[group_key]} /* {label} */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{children}
\t\t\t);
\t\t\tpath = {label};
\t\t\tsourceTree = "<group>";
\t\t}};\n"""

    kit_models_group  = kit_subgroup("KIT_MODELS_GROUP", "Models",    "Models")
    kit_svc_group     = kit_subgroup("KIT_SVC_GROUP",    "Services",  "Services")
    kit_vm_group      = kit_subgroup("KIT_VM_GROUP",     "ViewModels","ViewModels")

    kit_group = f"""\t\t{I["KIT_GROUP"]} /* ReviewAppPermsKit */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{I["KIT_MODELS_GROUP"]} /* Models */,
\t\t\t\t{I["KIT_SVC_GROUP"]} /* Services */,
\t\t\t\t{I["KIT_VM_GROUP"]} /* ViewModels */,
\t\t\t);
\t\t\tpath = Sources/ReviewAppPermsKit;
\t\t\tsourceTree = SOURCE_ROOT;
\t\t}};\n"""

    app_resources_group = f"""\t\t{I["APP_RES_GROUP"]} /* AppResources */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{I["REF_INFO_PLIST"]} /* Info.plist */,
\t\t\t\t{I["REF_ASSETS"]} /* Assets.xcassets */,
\t\t\t\t{I["REF_ENTITLEMENTS"]} /* ReviewAppPerms.entitlements */,
\t\t\t);
\t\t\tpath = ReviewAppPerms;
\t\t\tsourceTree = SOURCE_ROOT;
\t\t}};\n"""

    products_group = f"""\t\t{I["PRODUCTS_GROUP"]} /* Products */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{I["APP_PRODUCT"]} /* ReviewAppPerms.app */,
\t\t\t);
\t\t\tname = Products;
\t\t\tsourceTree = "<group>";
\t\t}};\n"""

    main_group = f"""\t\t{I["MAIN_GROUP"]} = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{I["APP_SRC_GROUP"]} /* ReviewAppPerms */,
\t\t\t\t{I["KIT_GROUP"]} /* ReviewAppPermsKit */,
\t\t\t\t{I["APP_RES_GROUP"]} /* AppResources */,
\t\t\t\t{I["PRODUCTS_GROUP"]} /* Products */,
\t\t\t);
\t\t\tsourceTree = "<group>";
\t\t}};\n"""

    # Build phases
    sources_list = "\n".join(f'\t\t\t\t{I[bf_k]} /* {os.path.basename(p)} in Sources */,' for p, _, bf_k in APP_SOURCES)
    sources_phase = f"""\t\t{I["SOURCES_PHASE"]} /* Sources */ = {{
\t\t\tisa = PBXSourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{sources_list}
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};\n"""

    resources_phase = f"""\t\t{I["RESOURCES_PHASE"]} /* Resources */ = {{
\t\t\tisa = PBXResourcesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\t{I["BF_ASSETS"]} /* Assets.xcassets in Resources */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};\n"""

    frameworks_phase = f"""\t\t{I["FRAMEWORKS_PHASE"]} /* Frameworks */ = {{
\t\t\tisa = PBXFrameworksBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
\t\t\t\t{I["PKG_PRODUCT_BF"]} /* ReviewAppPermsKit in Frameworks */,
\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};\n"""

    # Native target — includes packageProductDependencies
    native_target = f"""\t\t{I["APP_TARGET"]} /* ReviewAppPerms */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {I["TARGET_CFG_LIST"]} /* Build configuration list for PBXNativeTarget "ReviewAppPerms" */;
\t\t\tbuildPhases = (
\t\t\t\t{I["SOURCES_PHASE"]} /* Sources */,
\t\t\t\t{I["RESOURCES_PHASE"]} /* Resources */,
\t\t\t\t{I["FRAMEWORKS_PHASE"]} /* Frameworks */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = ReviewAppPerms;
\t\t\tpackageProductDependencies = (
\t\t\t\t{I["PKG_PRODUCT_DEP"]} /* ReviewAppPermsKit */,
\t\t\t);
\t\t\tproductName = ReviewAppPerms;
\t\t\tproductReference = {I["APP_PRODUCT"]} /* ReviewAppPerms.app */;
\t\t\tproductType = "com.apple.product-type.application";
\t\t}};\n"""

    # Project — includes packageReferences
    project = f"""\t\t{I["PROJECT"]} /* Project object */ = {{
\t\t\tisa = PBXProject;
\t\t\tattributes = {{
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 1500;
\t\t\t\tLastUpgradeCheck = 1500;
\t\t\t\tTargetAttributes = {{
\t\t\t\t\t{I["APP_TARGET"]} = {{
\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;
\t\t\t\t\t}};
\t\t\t\t}};
\t\t\t}};
\t\t\tbuildConfigurationList = {I["PROJ_CFG_LIST"]} /* Build configuration list for PBXProject "ReviewAppPerms" */;
\t\t\tcompatibilityVersion = "Xcode 14.0";
\t\t\tdevelopmentRegion = en;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (
\t\t\t\ten,
\t\t\t\tBase,
\t\t\t);
\t\t\tmainGroup = {I["MAIN_GROUP"]};
\t\t\tpackageReferences = (
\t\t\t\t{I["LOCAL_PKG_REF"]} /* XCLocalSwiftPackageReference "." */,
\t\t\t);
\t\t\tproductRefGroup = {I["PRODUCTS_GROUP"]} /* Products */;
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (
\t\t\t\t{I["APP_TARGET"]} /* ReviewAppPerms */,
\t\t\t);
\t\t}};\n"""

    # Build configurations — project level
    proj_debug = f"""\t\t{I["PROJ_DEBUG"]} /* Debug */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;
\t\t\t\tCOPY_PHASE_STRIP = NO;
\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;
\t\t\t\tENABLE_TESTABILITY = YES;
\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;
\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;
\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (
\t\t\t\t\t"DEBUG=1",
\t\t\t\t\t"$(inherited)",
\t\t\t\t);
\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;
\t\t\t\tONLY_ACTIVE_ARCH = YES;
\t\t\t\tSDKROOT = macosx;
\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";
\t\t\t}};
\t\t\tname = Debug;
\t\t}};\n"""

    proj_release = f"""\t\t{I["PROJ_RELEASE"]} /* Release */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{
\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;
\t\t\t\tCOPY_PHASE_STRIP = NO;
\t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
\t\t\t\tENABLE_NS_ASSERTIONS = NO;
\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;
\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;
\t\t\t\tSDKROOT = macosx;
\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";
\t\t\t\tVALIDATE_PRODUCT = YES;
\t\t\t}};
\t\t\tname = Release;
\t\t}};\n"""

    # Build configurations — target level
    target_shared = """
\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
\t\t\t\tCODE_SIGN_ENTITLEMENTS = ReviewAppPerms/ReviewAppPerms.entitlements;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCOMBINE_HIDPI_IMAGES = YES;
\t\t\t\tCURRENT_PROJECT_VERSION = 1;
\t\t\t\tENABLE_HARDENED_RUNTIME = YES;
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tINFOPLIST_FILE = ReviewAppPerms/Info.plist;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = "@executable_path/../Frameworks";
\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;
\t\t\t\tMARKETING_VERSION = 1.0.0;
\t\t\t\tOTHER_LDFLAGS = "-lsqlite3";
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = "com.todddube.ReviewAppPerms";
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSDKROOT = macosx;
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
\t\t\t\tSWIFT_VERSION = 5.0;"""

    target_debug = f"""\t\t{I["TARGET_DEBUG"]} /* Debug */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{{target_shared}
\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;
\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";
\t\t\t}};
\t\t\tname = Debug;
\t\t}};\n"""

    target_release = f"""\t\t{I["TARGET_RELEASE"]} /* Release */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbuildSettings = {{{target_shared}
\t\t\t\tDEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-O";
\t\t\t\tVALIDATE_PRODUCT = YES;
\t\t\t}};
\t\t\tname = Release;
\t\t}};\n"""

    # Config lists
    proj_cfg_list = f"""\t\t{I["PROJ_CFG_LIST"]} /* Build configuration list for PBXProject "ReviewAppPerms" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{I["PROJ_DEBUG"]} /* Debug */,
\t\t\t\t{I["PROJ_RELEASE"]} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};\n"""

    target_cfg_list = f"""\t\t{I["TARGET_CFG_LIST"]} /* Build configuration list for PBXNativeTarget "ReviewAppPerms" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
\t\t\t\t{I["TARGET_DEBUG"]} /* Debug */,
\t\t\t\t{I["TARGET_RELEASE"]} /* Release */,
\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};\n"""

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
{main_group}{app_src_group}{views_group}{kit_group}{kit_models_group}{kit_svc_group}{kit_vm_group}{app_resources_group}{products_group}/* End PBXGroup section */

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

/* Begin XCLocalSwiftPackageReference section */
\t\t{I["LOCAL_PKG_REF"]} /* XCLocalSwiftPackageReference "." */ = {{
\t\t\tisa = XCLocalSwiftPackageReference;
\t\t\trelativePath = ".";
\t\t}};
/* End XCLocalSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
\t\t{I["PKG_PRODUCT_DEP"]} /* ReviewAppPermsKit */ = {{
\t\t\tisa = XCSwiftPackageProductDependency;
\t\t\tpackage = {I["LOCAL_PKG_REF"]} /* XCLocalSwiftPackageReference "." */;
\t\t\tproductName = ReviewAppPermsKit;
\t\t}};
/* End XCSwiftPackageProductDependency section */

\t}};
\trootObject = {I["PROJECT"]} /* Project object */;
}}
"""

# ── Supporting files ──────────────────────────────────────────────────────────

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
    <string>13.0</string>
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
         via System Settings → Privacy & Security → Full Disk Access. -->
</dict>
</plist>
"""

ASSETS_CONTENTS = '{\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'

APPICON_CONTENTS = """{
  "images" : [
    { "idiom" : "mac", "scale" : "1x", "size" : "16x16" },
    { "idiom" : "mac", "scale" : "2x", "size" : "16x16" },
    { "idiom" : "mac", "scale" : "1x", "size" : "32x32" },
    { "idiom" : "mac", "scale" : "2x", "size" : "32x32" },
    { "idiom" : "mac", "scale" : "1x", "size" : "128x128" },
    { "idiom" : "mac", "scale" : "2x", "size" : "128x128" },
    { "idiom" : "mac", "scale" : "1x", "size" : "256x256" },
    { "idiom" : "mac", "scale" : "2x", "size" : "256x256" },
    { "idiom" : "mac", "scale" : "1x", "size" : "512x512" },
    { "idiom" : "mac", "scale" : "2x", "size" : "512x512" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""

# ── Write everything ──────────────────────────────────────────────────────────

def write(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(content)
    print(f"  wrote  {path}")

if __name__ == "__main__":
    base = os.path.dirname(os.path.abspath(__file__))
    proj = os.path.join(base, "ReviewAppPerms.xcodeproj")

    write(f"{proj}/project.pbxproj", pbxproj())
    write(f"{proj}/project.xcworkspace/contents.xcworkspacedata", WORKSPACE_CONTENTS)
    write(f"{base}/ReviewAppPerms/Info.plist", INFO_PLIST)
    write(f"{base}/ReviewAppPerms/ReviewAppPerms.entitlements", ENTITLEMENTS)
    write(f"{base}/ReviewAppPerms/Assets.xcassets/Contents.json", ASSETS_CONTENTS)
    write(f"{base}/ReviewAppPerms/Assets.xcassets/AppIcon.appiconset/Contents.json", APPICON_CONTENTS)

    print()
    print("Done. Open ReviewAppPerms.xcodeproj in Xcode.")
    print("Set your Development Team in Signing & Capabilities, then build.")
    print()
    print("Note: AppIcon images are not included — drag your icon PNGs into")
    print("ReviewAppPerms/Assets.xcassets/AppIcon.appiconset/ in Xcode.")
