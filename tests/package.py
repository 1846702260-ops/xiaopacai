"""Verify bundle layout, architecture, deployment target and source parity."""

import plistlib
import struct
import sys
import zipfile
from pathlib import Path

with zipfile.ZipFile(sys.argv[1] if len(sys.argv) > 1 else "build/Pacai.ipa") as ipa:
    assert ipa.testzip() is None
    root = "Payload/Pacai.app/"
    info = plistlib.loads(ipa.read(root + "Info.plist"))
    for path in [
        Path("Info.plist"),
        *Path("Web").glob("*"),
        *Path(".").glob("Icon*.png"),
    ]:
        assert ipa.read(root + str(path)) == path.read_bytes(), path
    executable = root + info["CFBundleExecutable"]
    assert (ipa.getinfo(executable).external_attr >> 16) & 0o111 == 0o111
    binary = ipa.read(executable)
    magic, cpu, _, kind, count = struct.unpack_from("<5I", binary)
    assert (magic, cpu, kind) == (0xFEEDFACF, 0x100000C, 2)
    offset = 32
    commands = set()
    for _ in range(count):
        cmd, size = struct.unpack_from("<II", binary, offset)
        commands.add(cmd)
        if cmd == 0x32:
            platform, minos, sdk = struct.unpack_from("<III", binary, offset + 8)
            assert platform == 2 and minos == 16 << 16
            print("iOS arm64, minimum 16.0, SDK", sdk >> 16, (sdk >> 8) & 255)
        assert size >= 8 and offset + size <= len(binary)
        offset += size
    assert {0x32, 0x80000028, 0xC} <= commands
    assert not any(
        "mobileprovision" in f or "_CodeSignature" in f for f in ipa.namelist()
    )
    print(info["CFBundleIdentifier"], "IPA verified")
