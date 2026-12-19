"""Check an unsigned Flutter iPhone release against the working tree."""

import hashlib
import plistlib
import struct
import zipfile
from pathlib import Path

path = Path("小趴菜_v2.5.0.ipa")
assert (
    hashlib.sha256(path.read_bytes()).hexdigest()
    == Path("SHA256SUMS").read_text().split()[0]
)
with zipfile.ZipFile(path) as ipa:
    assert ipa.testzip() is None
    root = "Payload/Runner.app/"
    info = plistlib.loads(ipa.read(root + "Info.plist"))
    assert info["CFBundleIdentifier"] == "com.xiaopacai.pocket"
    assert info["CFBundleShortVersionString"] == "2.5.0"
    assert info["CFBundleVersion"] == "9"
    assert "zh-Hans" in info["CFBundleLocalizations"]
    assert info["CADisableMinimumFrameDurationOnPhone"]
    assert info["CFBundleDisplayName"] == "小趴菜"
    for file in (
        "Runner",
        "Frameworks/App.framework/App",
        "Frameworks/Flutter.framework/Flutter",
    ):
        data = ipa.read(root + file)
        if data[:4] == b"\xca\xfe\xba\xbe":
            n = struct.unpack_from(">I", data, 4)[0]
            cpus = [struct.unpack_from(">I", data, 8 + 20 * i)[0] for i in range(n)]
            assert 0x100000C in cpus
        else:
            assert struct.unpack_from("<II", data) == (0xFEEDFACF, 0x100000C)
        print(file, len(data))
    key = root + "Frameworks/App.framework/flutter_assets/assets/aurora.png"
    assert ipa.read(key) == Path("assets/aurora.png").read_bytes()
    assert not any(f.endswith("embedded.mobileprovision") for f in ipa.namelist())
    print(
        "Flutter iOS",
        info["CFBundleShortVersionString"],
        info["MinimumOSVersion"],
        "OK",
    )
