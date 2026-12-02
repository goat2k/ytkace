"""Extract regular Payload files into a fresh staging directory before signing."""

import argparse
import pathlib
import plistlib
import re
import shutil
import stat
import struct
import zipfile

from macho_inject import commands, slices


def extract(source, destination, version=None):
    if any(destination.iterdir()):
        raise ValueError("IPA staging directory must be empty")
    with zipfile.ZipFile(source) as archive:
        entries = archive.infolist()
        if len(entries) > 100_000 or sum(e.file_size for e in entries) > 4 * 1024**3:
            raise ValueError("IPA exceeds extraction limits")
        for entry in entries:
            parts = entry.orig_filename.removesuffix("/").split("/")
            if any(part in {"", ".", ".."} or "\\" in part or not part.isprintable() for part in parts):
                raise ValueError("Invalid archive path")
            if parts[0] != "Payload":
                continue
            mode = entry.external_attr >> 16
            target = destination.joinpath(*parts)
            if entry.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            if stat.S_IFMT(mode) not in (0, stat.S_IFREG):
                raise ValueError("Unsupported archive member")
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(entry) as inp, target.open("xb") as out:
                shutil.copyfileobj(inp, out)
            target.chmod(0o755 if mode & 0o111 else 0o644)

    apps = list((destination / "Payload").glob("*.app"))
    if len(apps) != 1 or not apps[0].is_dir():
        raise ValueError("Expected one main app")
    with (apps[0] / "Info.plist").open("rb") as fp:
        info = plistlib.load(fp)
    executable = info["CFBundleExecutable"]
    if not isinstance(executable, str) or not re.fullmatch(r"[\w .-]+", executable) or executable in {".", ".."}:
        raise ValueError("Invalid executable name")
    binary = apps[0] / executable
    if not binary.is_file():
        raise ValueError("Main executable missing")
    if version:
        if info["CFBundleIdentifier"] != "com.google.ios.youtube" or info["CFBundleShortVersionString"] != version:
            raise ValueError("Unexpected YouTube identity or version")
        minimum = tuple(int(part) for part in info["MinimumOSVersion"].split("."))
        if not minimum or minimum > (17, 0, 0):
            raise ValueError("Base IPA requires a newer iOS version")
        data = binary.read_bytes()
        arm64 = False
        for item in slices(data):
            if struct.unpack_from("<i", data, item.offset + 4)[0] == 0x0100000C:
                arm64 = True
            for cmd in commands(data, item):
                if cmd.command in (0x21, 0x2C) and (cmd.size < 20 or struct.unpack_from("<I", data, cmd.offset + 16)[0]):
                    raise ValueError("Base executable must be decrypted")
        if not arm64:
            raise ValueError("Expected an arm64 executable")
    binary.chmod(0o755)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=pathlib.Path)
    parser.add_argument("destination", type=pathlib.Path)
    parser.add_argument("--version")
    args = parser.parse_args()
    extract(args.source, args.destination, args.version)
