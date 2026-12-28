"""Stage CEF runtime binaries and overlay signed copies in the distribution ZIP."""

import argparse
import copy
import os
from pathlib import Path
import posixpath
import shutil
import stat
import struct
import zipfile


def runtime_entries(archive):
    """Require the Release PE layout that the current OBS build installs."""
    expected = {
        f"Release/{name}": name
        for variable in ("CEF_SIGNING_FILES", "CEF_VENDOR_FILES")
        for name in os.environ[variable].split(",")
    }
    entries = set()
    for entry in archive.infolist():
        path = entry.orig_filename
        normalized = posixpath.normpath(path.replace("\\", "/")).casefold()
        if normalized.startswith("release/") and normalized.endswith((".dll", ".exe")):
            if path not in expected or path in entries:
                raise ValueError(f"Unexpected or duplicate runtime entry: {path}")
            if entry.is_dir() or stat.S_ISLNK(entry.external_attr >> 16):
                raise ValueError(f"Expected a regular runtime file: {path}")
            entries.add(path)
    if missing := expected.keys() - entries:
        raise ValueError(f"Missing runtime entries: {', '.join(sorted(missing))}")
    return expected


def stage(archive, entries, destination):
    destination.mkdir()
    for path, name in entries.items():
        binary = destination / name
        with archive.open(path) as source, binary.open("xb") as target:
            shutil.copyfileobj(source, target)
        with binary.open("rb") as source:
            dos_header = source.read(64)
            if len(dos_header) != 64 or not dos_header.startswith(b"MZ"):
                raise ValueError(f"Expected an x64 PE binary: {path}")
            source.seek(struct.unpack_from("<I", dos_header, 60)[0])
            if source.read(6) != b"PE\0\0\x64\x86":
                raise ValueError(f"Expected an x64 PE binary: {path}")


def repack(archive, signed, destination):
    replacements = {
        f"Release/{name}": signed / name
        for name in os.environ["CEF_SIGNING_FILES"].split(",")
    }
    expected = {path.name for path in replacements.values()}
    contents = list(signed.iterdir())
    if {path.name for path in contents} != expected or not all(
        path.is_file() and not path.is_symlink() for path in contents
    ):
        raise ValueError("Unexpected files in the signing output.")

    with zipfile.ZipFile(destination, "x") as output:
        output.comment = archive.comment
        for original in archive.infolist():
            entry = copy.copy(original)
            if replacement := replacements.get(entry.filename):
                entry.file_size = replacement.stat().st_size
                source = replacement.open("rb")
            else:
                source = archive.open(original)
            with source, output.open(entry, "w") as target:
                shutil.copyfileobj(source, target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    commands = parser.add_subparsers(dest="command", required=True)
    staging = commands.add_parser("stage")
    staging.add_argument("destination", type=Path)
    packing = commands.add_parser("repack")
    packing.add_argument("signed", type=Path)
    packing.add_argument("destination", type=Path)
    args = parser.parse_args()

    with zipfile.ZipFile(args.source) as archive:
        entries = runtime_entries(archive)
        if args.command == "stage":
            stage(archive, entries, args.destination)
        else:
            repack(archive, args.signed, args.destination)


if __name__ == "__main__":
    main()
