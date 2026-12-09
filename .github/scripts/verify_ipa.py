"""Verify an unsigned arm64 iPhone device IPA without Apple tooling."""

import json
import plistlib
import struct
import sys
import zipfile
from pathlib import PurePosixPath


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify_executable(data):
    require(len(data) >= 32, "Incomplete Mach-O header")
    magic, cpu, _, file_type, count, size, _, _ = struct.unpack_from("<8I", data)
    require((magic, cpu, file_type) == (0xFEEDFACF, 0x0100000C, 2),
            "Expected a single arm64 Mach-O device executable")
    offset, end = 32, 32 + size
    require(end <= len(data), "Truncated Mach-O load commands")
    device = False
    for _ in range(count):
        require(offset + 8 <= end, "Truncated Mach-O load command")
        command, length = struct.unpack_from("<II", data, offset)
        require(length >= 8 and offset + length <= end, "Invalid Mach-O load command length")
        require(command != 0x1D, "Executable contains an LC_CODE_SIGNATURE command")
        if command == 0x32:
            require(length >= 24, "Invalid LC_BUILD_VERSION command")
            device = struct.unpack_from("<I", data, offset + 8)[0] == 2  # PLATFORM_IOS
        offset += length
    require(offset == end and device, "Expected an iOS device platform, not a simulator build")


def verify(path, version, build=None):
    with zipfile.ZipFile(path) as archive:
        members = archive.namelist()
        require(len(members) == len(set(members)), "Duplicate ZIP paths")
        require(archive.testzip() is None, "ZIP CRC verification failed")
        bundle = "Payload/WorldWallet.app/"
        for name in members:
            require(name == "Payload/" or name.startswith(bundle), "Unexpected IPA path: " + name)
            parts = PurePosixPath(name).parts
            require(".." not in parts and "_CodeSignature" not in parts
                    and "embedded.mobileprovision" not in parts, "Unexpected content: " + name)

        info = plistlib.loads(archive.read(bundle + "Info.plist"))
        for key, value in {
            "CFBundlePackageType": "APPL",
            "CFBundleIdentifier": "app.worldwallet.personal",
            "CFBundleExecutable": "WorldWallet",
            "CFBundleShortVersionString": version,
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
        }.items():
            require(info.get(key) == value, "Unexpected bundle setting: " + key)
        require(str(info.get("CFBundleVersion", "")).isdigit(), "Missing build number")
        if build is not None:
            require(str(info['CFBundleVersion']) == str(build), 'Unexpected build number')
        require(archive.getinfo(bundle + "Assets.car").file_size > 0, "Empty asset catalog")
        if tuple(map(int, version.split("."))) >= (0, 3, 0):
            metadata = bundle + "Metadata.appintents/extract.actionsdata"
            require(metadata in members and archive.getinfo(metadata).file_size > 0,
                    "Missing App Intents metadata in the device package")
            catalog = json.loads(archive.read(metadata))
            for action in ("QuickLedgerIntent", "QuickExpenseIntent"):
                definition = catalog["actions"][action]
                require(definition["isDiscoverable"] and not definition["openAppWhenRun"],
                        "Quick entry must be discoverable and run in the background")
            require({"WalletQuery", "CategoryQuery"} <= catalog["queries"].keys(),
                    "Missing dynamic wallet or category query")
            require(len(catalog["autoShortcuts"]) >= 2, "Missing App Shortcuts")
        executable = archive.getinfo(bundle + "WorldWallet")
        require((executable.external_attr >> 16) & 0o111, "Missing executable permission")
        binary = archive.read(executable)
        require(b"-WorldWalletShowcase" not in binary and b"WW_SHOWCASE_LANGUAGE" not in binary,
                "Simulator fixture entry points are present in the device package")
        verify_executable(binary)


if __name__ == "__main__":
    try:
        verify(*sys.argv[1:])
    except (OSError, ValueError, KeyError, zipfile.BadZipFile) as error:
        raise SystemExit(f"IPA validation failed: {error}")
    print(f"Verified {sys.argv[1]}: unsigned arm64 iPhone app v{sys.argv[2]}")
