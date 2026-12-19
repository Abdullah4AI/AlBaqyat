#!/usr/bin/env python3
"""Generate the small, dependency-free Baqyat Xcode project deterministically."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "Baqyat.xcodeproj"
APP_PRODUCT_NAME = "AlBaqyat AlSalehat"
objects: dict[str, str] = {}


def ident(name: str) -> str:
    return hashlib.sha1(name.encode()).hexdigest()[:24].upper()


def quote(value: str) -> str:
    return json.dumps(str(value), ensure_ascii=False)


def array(values: list[str]) -> str:
    return "(" + ", ".join(values) + ",)" if values else "()"


def add(name: str, fields: str) -> str:
    key = ident(name)
    objects[key] = "{ " + fields + " };"
    return key


def settings(values: dict[str, str | list[str]]) -> str:
    return "{ " + " ".join(
        f"{quote(key)} = {array([quote(item) for item in value]) if isinstance(value, list) else quote(value)};"
        for key, value in sorted(values.items())
    ) + " }"


def source_files(folder: str) -> list[Path]:
    return sorted((ROOT / folder).rglob("*.swift")) if (ROOT / folder).exists() else []


def resources() -> list[Path]:
    folder = ROOT / "App/Resources"
    if not folder.exists():
        return []
    result = []
    for path in sorted(folder.rglob("*")):
        relative_parts = path.relative_to(folder).parts
        if any(part.startswith(".") or part.endswith((".xcassets", ".icon", ".lproj")) for part in relative_parts[:-1]):
            continue
        if path.name.startswith("."):
            continue
        if path.is_dir() and path.suffix in (".xcassets", ".icon"):
            result.append(path)
        elif path.is_file() and path.suffix not in (".swift", ".md", ".py"):
            result.append(path)
    return result


def file_type(path: Path) -> str:
    return {
        ".swift": "sourcecode.swift", ".json": "text.json", ".plist": "text.plist.xml",
        ".xcassets": "folder.assetcatalog", ".icon": "folder.iconcomposer.icon",
        ".strings": "text.plist.strings",
        ".xcstrings": "text.json.xcstrings", ".png": "image.png", ".jpg": "image.jpeg",
        ".jpeg": "image.jpeg", ".pdf": "image.pdf", ".otf": "file", ".ttf": "file",
    }.get(path.suffix, "file")


def reference(path: Path) -> str:
    relative = str(path.relative_to(ROOT))
    return add("file:" + relative, f"isa = PBXFileReference; lastKnownFileType = {quote(file_type(path))}; path = {quote(relative)}; sourceTree = SOURCE_ROOT;")


def build_file(target: str, path: Path) -> str:
    return add("build:" + target + ":" + str(path.relative_to(ROOT)), f"isa = PBXBuildFile; fileRef = {reference(path)};")


def localized_resources() -> list[str]:
    """Use variant groups so Xcode preserves language directories in the bundle."""
    variants: dict[str, list[Path]] = {}
    for language_dir in sorted((ROOT / "App/Resources").glob("*.lproj")):
        for path in sorted(language_dir.rglob("*")):
            if path.is_file() and not path.name.startswith("."):
                variants.setdefault(str(path.relative_to(language_dir)), []).append(path)
    groups = []
    for name, paths in sorted(variants.items()):
        children = []
        for path in paths:
            language = next(part[:-6] for part in path.parts if part.endswith(".lproj"))
            relative = str(path.relative_to(ROOT))
            children.append(add("file:" + relative,
                f"isa = PBXFileReference; lastKnownFileType = {quote(file_type(path))}; name = {quote(language)}; path = {quote(relative)}; sourceTree = SOURCE_ROOT;"))
        groups.append(add("localized:" + name,
            f"isa = PBXVariantGroup; children = {array(children)}; name = {quote(name)}; sourceTree = \"<group>\";"))
    return groups


def configuration_list(name: str, base: dict[str, str | list[str]]) -> str:
    configs = []
    for mode in ["Debug", "Release"]:
        value = dict(base)
        value.update({
            "SWIFT_OPTIMIZATION_LEVEL": "-Onone" if mode == "Debug" else "-O",
            "DEBUG_INFORMATION_FORMAT": "dwarf" if mode == "Debug" else "dwarf-with-dsym",
            "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)" if mode == "Debug" else "$(inherited)",
        })
        configs.append(add(f"config:{name}:{mode}", f"isa = XCBuildConfiguration; buildSettings = {settings(value)}; name = {mode};"))
    return add(f"configlist:{name}", f"isa = XCConfigurationList; buildConfigurations = {array(configs)}; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")


def target(name: str, folder: str, kind: str, source_group: list[str]) -> str:
    source = source_files(folder)
    source_group.extend(reference(path) for path in source)
    product_name = APP_PRODUCT_NAME if kind == "application" else name
    bundle = product_name + (".app" if kind == "application" else ".xctest")
    product = add("product:" + name, f"isa = PBXFileReference; explicitFileType = {quote('wrapper.application' if kind == 'application' else 'wrapper.cfbundle')}; includeInIndex = 0; path = {quote(bundle)}; sourceTree = BUILT_PRODUCTS_DIR;")
    phases = [add("sources:" + name, f"isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = {array([build_file(name, p) for p in source])}; runOnlyForDeploymentPostprocessing = 0;")]
    phases.append(add("frameworks:" + name, "isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;"))
    res = resources() if kind == "application" else []
    source_group.extend(reference(path) for path in res)
    localized = localized_resources() if kind == "application" else []
    source_group.extend(localized)
    resource_build_files = [build_file(name, p) for p in res]
    resource_build_files.extend(add("build-localized:" + name + ":" + group,
                                    f"isa = PBXBuildFile; fileRef = {group};") for group in localized)
    phases.append(add("resources:" + name, f"isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = {array(resource_build_files)}; runOnlyForDeploymentPostprocessing = 0;"))
    values: dict[str, str | list[str]] = {
        "PRODUCT_NAME": product_name, "PRODUCT_MODULE_NAME": name,
        "PRODUCT_BUNDLE_IDENTIFIER": "ai.abdullah4.baqyat.redevelopment" + ("" if kind == "application" else "." + name.lower()),
        "SWIFT_VERSION": "5.0", "SWIFT_STRICT_CONCURRENCY": "complete",
        "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "TARGETED_DEVICE_FAMILY": "1,2",
        "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator", "SDKROOT": "iphoneos",
        "CODE_SIGN_STYLE": "Automatic", "CODE_SIGNING_ALLOWED[sdk=iphonesimulator*]": "NO",
        "DEVELOPMENT_TEAM": "9QJT6B4JKB",
        "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
        "ENABLE_TESTABILITY": "YES", "GENERATE_INFOPLIST_FILE": "YES",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@loader_path/Frameworks"],
        # No App Intents/Shortcuts are shipped. Re-enable extraction before adding them.
        # This skips the inapplicable task; it does not filter or suppress warnings.
        "LM_SKIP_METADATA_EXTRACTION": "YES",
        "MARKETING_VERSION": "1.3", "CURRENT_PROJECT_VERSION": "8",
    }
    dependencies = []
    if kind == "application":
        values.update({"GENERATE_INFOPLIST_FILE": "NO", "INFOPLIST_FILE": "Config/Info.plist", "SUPPORTS_MACCATALYST": "NO", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon"})
    else:
        proxy = add("proxy:" + name, f"isa = PBXContainerItemProxy; containerPortal = {ident('project')}; proxyType = 1; remoteGlobalIDString = {ident('target:Baqyat')}; remoteInfo = Baqyat;")
        dependencies.append(add("dependency:" + name, f"isa = PBXTargetDependency; target = {ident('target:Baqyat')}; targetProxy = {proxy};"))
        if kind == "bundle.unit-test":
            values.update({"TEST_HOST": f"$(BUILT_PRODUCTS_DIR)/{APP_PRODUCT_NAME}.app/{APP_PRODUCT_NAME}", "BUNDLE_LOADER": "$(TEST_HOST)"})
        else:
            values["TEST_TARGET_NAME"] = "Baqyat"
    return add("target:" + name, f"isa = PBXNativeTarget; buildConfigurationList = {configuration_list(name, values)}; buildPhases = {array(phases)}; buildRules = (); dependencies = {array(dependencies)}; name = {quote(name)}; productName = {quote(product_name)}; productReference = {product}; productType = {quote('com.apple.product-type.' + kind)};")


def buildable(name: str) -> str:
    extension = ".app" if name == "Baqyat" else ".xctest"
    product_name = APP_PRODUCT_NAME if name == "Baqyat" else name
    return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ident("target:" + name)}" BuildableName="{escape(product_name + extension)}" BlueprintName="{name}" ReferencedContainer="container:Baqyat.xcodeproj"/>'


groups = []
targets = []
for name, folder, kind in [("Baqyat", "App", "application"), ("BaqyatTests", "Tests", "bundle.unit-test"), ("BaqyatUITests", "UITests", "bundle.ui-testing")]:
    children: list[str] = []
    targets.append(target(name, folder, kind, children))
    groups.append(add("group:" + folder, f"isa = PBXGroup; children = {array(children)}; name = {quote(folder)}; sourceTree = \"<group>\";"))
products = add("group:Products", f"isa = PBXGroup; children = {array([ident('product:' + name) for name in ['Baqyat', 'BaqyatTests', 'BaqyatUITests']])}; name = Products; sourceTree = \"<group>\";")
main_group = add("group:Root", f"isa = PBXGroup; children = {array(groups + [products])}; sourceTree = \"<group>\";")
project_config = configuration_list("Project", {"CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES", "GCC_C_LANGUAGE_STANDARD": "gnu17", "SDKROOT": "iphoneos"})
add("project", f"isa = PBXProject; attributes = {{ BuildIndependentTargetsInParallel = YES; LastUpgradeCheck = 2710; TargetAttributes = {{ {ident('target:BaqyatTests')} = {{ TestTargetID = {ident('target:Baqyat')}; }}; {ident('target:BaqyatUITests')} = {{ TestTargetID = {ident('target:Baqyat')}; }}; }}; }}; buildConfigurationList = {project_config}; compatibilityVersion = \"Xcode 14.0\"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (ar, en, fr, Base); mainGroup = {main_group}; productRefGroup = {products}; projectDirPath = \"\"; projectRoot = \"\"; targets = {array(targets)};")
PROJECT.mkdir(exist_ok=True)
body = "\n".join(f"\t\t{key} = {value}" for key, value in sorted(objects.items()))
(PROJECT / "project.pbxproj").write_text(f"// !$*UTF8*$!\n{{\n\tarchiveVersion = 1;\n\tclasses = {{}};\n\tobjectVersion = 56;\n\tobjects = {{\n{body}\n\t}};\n\trootObject = {ident('project')};\n}}\n")
scheme_dir = PROJECT / "xcshareddata/xcschemes"
scheme_dir.mkdir(parents=True, exist_ok=True)
build_entries = "".join(f'<BuildActionEntry buildForTesting="YES" buildForRunning="{"YES" if name == "Baqyat" else "NO"}" buildForProfiling="{"YES" if name == "Baqyat" else "NO"}" buildForArchiving="{"YES" if name == "Baqyat" else "NO"}" buildForAnalyzing="YES">{buildable(name)}</BuildActionEntry>' for name in ["Baqyat", "BaqyatTests", "BaqyatUITests"])
testables = "".join(f'<TestableReference skipped="NO" parallelizable="NO">{buildable(name)}</TestableReference>' for name in ["BaqyatTests", "BaqyatUITests"])
scheme_xml = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2710" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>{build_entries}</BuildActionEntries></BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables>{testables}</Testables></TestAction>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{buildable('Baqyat')}</BuildableProductRunnable></LaunchAction>
  <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{buildable('Baqyat')}</BuildableProductRunnable></ProfileAction>
  <AnalyzeAction buildConfiguration="Debug"/>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''
for scheme_name in (APP_PRODUCT_NAME, "Baqyat"):
    (scheme_dir / f"{scheme_name}.xcscheme").write_text(scheme_xml)
print(f"Generated {PROJECT} ({len(source_files('App'))} app sources, {len(resources())} resources, {len(source_files('Tests'))} unit-test sources, {len(source_files('UITests'))} UI-test sources)")
