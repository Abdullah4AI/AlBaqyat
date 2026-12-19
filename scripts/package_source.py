#!/usr/bin/env python3
"""Create a verified source-only handoff ZIP; never build, sign or upload."""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE_FILES = (
    "analysis/image-share-fix/REPORT.md",
    "analysis/image-share-fix/before-hashes.json",
    "analysis/image-share-fix/verification.json",
    "analysis/image-share-fix/native-photos-verification.json",
    "analysis/image-share-fix/pixel-verification.json",
    "analysis/reader-update/REPORT.md",
    "analysis/reader-update/duplicate-review.md",
    "analysis/reader-update/duplicate-review.json",
    "analysis/reader-update/removed-copy.md",
    "analysis/reader-update/before-hashes.json",
    "analysis/reader-update/verification.json",
    "analysis/contrast/REPORT.md",
    "analysis/contrast/before-hashes.json",
    "analysis/contrast/verification.json",
    "analysis/api-audit/REPORT.md",
    "analysis/api-audit/before-hashes.json",
    "analysis/api-audit/verification.json",
    "analysis/api-audit/source-enrollment.json",
    "analysis/dark-mode/README.md",
    "analysis/dark-mode/verification.json",
    "analysis/dark-mode/protected-project-hashes.json",
    "analysis/rea/REPORT.md",
    "analysis/rea/static-inspection-runs.json",
    "analysis/rea/integrity-after-analysis.json",
    "analysis/rea/ui-summary-excluding-konooz.json",
    "analysis/content/README.md",
    "analysis/content/validation.json",
    "analysis/simulator/README.md",
    "analysis/ipad/README.md",
    "analysis/ipad/environment.json",
    "analysis/icon/setup-status.json",
    "analysis/icon/final-archive-verification.json",
    "analysis/store-screenshots/feature-inventory.md",
    "analysis/store-screenshots/apple-specs.md",
    "analysis/store-screenshots/metadata-draft.json",
    "analysis/store-screenshots/metadata-draft.md",
    "analysis/store-screenshots/asset-screenshot-report.md",
    "analysis/store-screenshots/asset-screenshot-audit.json",
    "analysis/store-screenshots/native-capture-notes.md",
    "analysis/store-screenshots/release6-verification.json",
    "analysis/store-screenshots/asc-draft-state.json",
    "analysis/store-screenshots/delivery-notes.md",
    "analysis/store-screenshots/DELIVERY.md",
    "analysis/store-screenshots/final/screenshot-manifest.json",
    "analysis/store-screenshots/final-png-verification.json",
    "analysis/store-screenshots/creative/README.md",
    "analysis/store-screenshots/creative/manifest.json",
    "analysis/store-screenshots/creative/verification.json",
    "analysis/store-screenshots/duo-inner-native-final/capture-manifest.json",
    "analysis/store-screenshots/en-iphone-medium-final/capture-manifest.json",
    "analysis/store-screenshots/en-iphone-large-final/capture-manifest.json",
    "analysis/store-screenshots/en-ipad-final/capture-manifest.json",
    "analysis/store-screenshots/en-duo-inner-final/capture-manifest.json",
    "analysis/store-screenshots/en-duo-outer-final/capture-manifest.json",
    "analysis/store-screenshots/duo-outer-native-final/capture-manifest.json",
)
INCLUDE = (
    "App", "Config", "Design", "Tests", "UITests", "scripts", "script", "Baqyat.xcodeproj",
    "README.md", "BUILDING.md", "NOTICE.md", "verification.md", ".gitignore",
) + EVIDENCE_FILES
SKIP_PARTS = {"xcuserdata", "__pycache__", ".DS_Store"}
FORBIDDEN_PARTS = {".git", ".tools", "build", "analysis"}
FORBIDDEN_SUFFIXES = {".realm", ".ipa", ".dylib", ".a", ".app", ".zip"}
SOURCE_SUFFIXES = {
    ".swift", ".json", ".plist", ".png", ".jpg", ".jpeg", ".svg", ".pdf",
    ".md", ".txt", ".sh", ".py", ".pbxproj", ".xcscheme", ".xcstrings",
    ".strings", ".xctestplan", ".entitlements", ".xcconfig", ".storyboard",
    ".xib", ".xcworkspacedata",
}


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def source_paths() -> list[Path]:
    paths = []
    for name in INCLUDE:
        base = ROOT / name
        if not base.exists():
            raise ValueError(f"Required handoff item is missing: {name}")
        if base.is_symlink():
            raise ValueError(f"Symlinks are not allowed in the source handoff: {name}")
        candidates = sorted(base.rglob("*")) if base.is_dir() else [base]
        for path in candidates:
            relative = path.relative_to(ROOT)
            if any(part in SKIP_PARTS for part in relative.parts):
                continue
            if path.is_symlink():
                raise ValueError(f"Symlinks are not allowed in the source handoff: {relative}")
            if not path.is_file():
                continue
            if any(part in FORBIDDEN_PARTS for part in relative.parts) and str(relative) not in EVIDENCE_FILES:
                raise ValueError(f"Forbidden source-package path: {relative}")
            if path.suffix.lower() in FORBIDDEN_SUFFIXES:
                raise ValueError(f"Binary/archive/database is not a source handoff item: {relative}")
            if path.suffix.lower() not in SOURCE_SUFFIXES and relative != Path(".gitignore"):
                raise ValueError(f"Unrecognized source file type; review before packaging: {relative}")
            paths.append(path)
    return sorted(set(paths))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="Validate and list included paths without writing anything.")
    parser.add_argument("--output-name", default="AlBaqyat AlSalehat-Source.zip", help="ZIP filename within build/; use an explicit version for interim deliveries.")
    args = parser.parse_args()
    if Path(args.output_name).name != args.output_name or not args.output_name.endswith(".zip"):
        parser.error("--output-name must be a ZIP filename, not a path")
    try:
        paths = source_paths()
    except ValueError as error:
        print(error, file=sys.stderr)
        return 2
    names = [str(path.relative_to(ROOT)) for path in paths]
    if args.dry_run:
        print(json.dumps({"files": names, "count": len(paths)}, indent=2))
        return 0

    output_dir = ROOT / "build"
    output_dir.mkdir(exist_ok=True)
    archive = output_dir / args.output_name
    temporary = output_dir / (args.output_name + ".tmp")
    source_hashes: dict[str, str] = {}
    uncompressed_bytes = 0
    try:
        with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as package:
            for path, name in zip(paths, names):
                data = path.read_bytes()
                source_hashes[name] = sha256(data)
                uncompressed_bytes += len(data)
                info = zipfile.ZipInfo.from_file(path, arcname=name)
                info.compress_type = zipfile.ZIP_DEFLATED
                package.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
        with zipfile.ZipFile(temporary) as package:
            if package.testzip() is not None or package.namelist() != names:
                raise ValueError("Archive verification failed; previous package is unchanged.")
            for path, name in zip(paths, names):
                if sha256(package.read(name)) != source_hashes[name]:
                    raise ValueError(f"Archive content mismatch: {name}")
                if sha256(path.read_bytes()) != source_hashes[name]:
                    raise ValueError(f"Source changed during packaging; retry after edits finish: {name}")
        temporary.replace(archive)
    finally:
        if temporary.exists():
            temporary.unlink()

    manifest = {
        "packaged_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "archive": str(archive.relative_to(ROOT)),
        "archive_bytes": archive.stat().st_size,
        "archive_sha256": sha256(archive.read_bytes()),
        "file_count": len(paths),
        "uncompressed_bytes": uncompressed_bytes,
        "includes": names,
        "source_sha256": source_hashes,
        "excluded": [".tools", "build", "analysis except the explicitly allowlisted evidence files",
                     "raw original executable", "raw Realm database", "raw-tables", "original snapshots", "xcuserdata",
                     "store screenshot PNGs", "creative PNG exports", "attached user screenshots",
                     "private signing profiles and credentials", "stale CHECKPOINT.md"],
        "release_verification": "analysis/store-screenshots/release6-verification.json",
        "delivery_notes": "analysis/store-screenshots/delivery-notes.md",
        "signed": False,
        "note": "This unsigned ZIP contains source, editable design and allowlisted reports only. Packaging does not build or certify a binary. The source project preserves version 1.1 (2); the separately verified release archive uses CURRENT_PROJECT_VERSION=6. See delivery notes and release verification for that distinct artifact and pending store requirements.",
    }
    manifest_path = output_dir / "source-package-manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({key: manifest[key] for key in ("archive", "archive_bytes", "archive_sha256", "file_count", "uncompressed_bytes")}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
