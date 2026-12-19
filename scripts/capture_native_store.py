#!/usr/bin/env python3
"""Capture real app states from a selected simulator display at XCTest markers.

No image resizing, app-source edits, signing, provisioning, or upload. The
isolated UI test performs normal user actions and pauses for four seconds at
each stage. Use --language en for the actual English-localized interface.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
STAGES = ("store-01-library", "store-02-morning-reader", "store-03-unlimited-tasbih", "store-04-settings")


def workspace_path(value: str) -> Path:
    path = (ROOT / value).resolve()
    path.relative_to(ROOT)
    return path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", required=True)
    parser.add_argument("--display", required=True)
    parser.add_argument("--label", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--result-bundle", required=True)
    parser.add_argument("--log", required=True)
    parser.add_argument("--derived-data", default="build/StoreScreensDerivedData")
    parser.add_argument("--language", choices=("ar", "en"), default="ar")
    parser.add_argument("--scene", choices=("all", "dark-reader"), default="all")
    args = parser.parse_args()
    if args.scene == "dark-reader":
        stages = ("store-05-dark-reader",)
        test_name = ("testCaptureEnglishDarkReaderStoreScreen" if args.language == "en"
                     else "testCaptureArabicDarkReaderStoreScreen")
    else:
        stages = tuple("store-02-quran-reader" if args.language == "en" and stage == "store-02-morning-reader"
                       else stage for stage in STAGES)
        test_name = "testCaptureEnglishStoreScreens" if args.language == "en" else "testCaptureArabicStoreScreens"
    if not re.fullmatch(r"[A-Za-z0-9-]+", args.label):
        parser.error("label must be a filename-safe product/device label")
    output = workspace_path(args.output)
    result = workspace_path(args.result_bundle)
    log = workspace_path(args.log)
    derived = workspace_path(args.derived_data)
    if result.exists() or log.exists() or (output.exists() and any(output.iterdir())):
        parser.error("Use fresh output/log/result paths; reconcile existing outcomes before a retry")
    output.mkdir(parents=True, exist_ok=True)
    log.parent.mkdir(parents=True, exist_ok=True)
    command = ["xcodebuild", "-project", "Baqyat.xcodeproj", "-scheme", "AlBaqyat AlSalehat",
               "-destination", f"platform=iOS Simulator,id={args.device}",
               "-derivedDataPath", str(derived), "-resultBundlePath", str(result),
               "-parallel-testing-enabled", "NO", "-collect-test-diagnostics", "never",
               "CODE_SIGNING_ALLOWED=NO", "test",
               f"-only-testing:BaqyatUITests/BaqyatUITests/{test_name}"]
    record = {"createdUTC": datetime.datetime.now(datetime.timezone.utc).isoformat(),
              "device": args.device, "display": args.display, "language": args.language,
              "scene": args.scene, "command": command,
              "resultBundle": str(result.relative_to(ROOT)), "log": str(log.relative_to(ROOT)),
              "captureWindowSeconds": 4, "settleDelaySeconds": 1.2, "captures": [], "errors": []}
    seen = set()
    with log.open("w") as stream:
        process = subprocess.Popen(command, cwd=ROOT, stdout=subprocess.PIPE,
                                   stderr=subprocess.STDOUT, text=True, bufsize=1)
        assert process.stdout is not None
        for line in process.stdout:
            stream.write(line)
            stream.flush()
            match = re.search(r"BAQYAT_NATIVE_CAPTURE_READY (store-[a-z0-9-]+)", line)
            if not match:
                continue
            stage = match.group(1)
            if stage not in stages or stage in seen:
                record["errors"].append(f"Unexpected or duplicate stage: {stage}")
                continue
            seen.add(stage)
            filename = f"{args.label}-{stage.removeprefix('store-')}.png"
            target = output / filename
            start = time.monotonic()
            capture_command = ["xcrun", "simctl", "io", args.device, "screenshot",
                               "--type=png", f"--display={args.display}", "--mask=ignored", str(target)]
            try:
                # Let transient scroll indicators fade while the test keeps the
                # exact app state still. Capture must finish within its 4s pause.
                time.sleep(1.2)
                capture = subprocess.run(capture_command, capture_output=True, text=True, timeout=2.5)
                elapsed = time.monotonic() - start
                if capture.returncode != 0:
                    raise RuntimeError(f"simctl exit {capture.returncode}: {capture.stderr.strip()}")
                data = target.read_bytes()
                if data[:8] != b"\x89PNG\r\n\x1a\n":
                    raise RuntimeError("Capture is not a PNG")
                width, height = struct.unpack(">II", data[16:24])
                item = {"stage": stage, "path": str(target.relative_to(ROOT)),
                        "width": width, "height": height, "bytes": len(data),
                        "sha256": hashlib.sha256(data).hexdigest(),
                        "captureDurationSeconds": round(elapsed, 3), "command": capture_command}
                record["captures"].append(item)
                print(f"Captured {stage}: {width}x{height} in {elapsed:.2f}s", flush=True)
            except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
                record["errors"].append(f"{stage}: {error}")
                print(f"Capture failed at {stage}: {error}", flush=True)
        record["testExitCode"] = process.wait()
    missing = set(stages) - seen
    if missing:
        record["errors"].append("Missing capture stages: " + ", ".join(sorted(missing)))
    (output / "capture-manifest.json").write_text(json.dumps(record, indent=2) + "\n")
    print(json.dumps({"testExitCode": record["testExitCode"], "captures": len(record["captures"]),
                      "errors": record["errors"], "manifest": str(output / "capture-manifest.json")}), flush=True)
    return 0 if record["testExitCode"] == 0 and len(record["captures"]) == len(stages) and not record["errors"] else 1


if __name__ == "__main__":
    sys.exit(main())
