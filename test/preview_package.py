"""Validate the unsigned Flutter branch preview."""
from pathlib import Path
from zipfile import ZipFile
import sys
import hashlib
import plistlib

ipa = Path(sys.argv[1])
with ZipFile(ipa) as z:
    assert z.testzip() is None
    root = "Payload/Runner.app/"
    info = plistlib.loads(z.read(root + "Info.plist"))
    assert info["CFBundleShortVersionString"] == "5.0.0"
    assert info["CFBundleVersion"] == "17"
    assert info["CFBundleIdentifier"] == "com.xiaopacai.pocket"
    assert info["CADisableMinimumFrameDurationOnPhone"]
    assert root + "embedded.mobileprovision" not in z.namelist()
    assert root + "_CodeSignature/CodeResources" not in z.namelist()
    for path in ["Runner", "Frameworks/App.framework/App", "Frameworks/Flutter.framework/Flutter"]:
        assert z.getinfo(root + path).file_size > 10000
    runner=z.read(root + "Runner")
    for symbol in [b"PacaiCore", b"NanoMuseGoalDeadline", b"parseReply:", b"sqlite3_open", b"importLegacy:completion:"]:
        assert symbol in runner, symbol
    assert all("PacaiHost" not in name for name in z.namelist())
    print(info["MinimumOSVersion"], ipa.stat().st_size, hashlib.sha256(ipa.read_bytes()).hexdigest())
