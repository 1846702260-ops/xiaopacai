"""Validate the real unsigned device archive, including runtime, native extensions and Flutter."""
import plistlib
import sys
from zipfile import ZipFile
from pathlib import Path

with ZipFile(sys.argv[1]) as z:
    assert z.testzip() is None
    names=z.namelist()
    base='Payload/Minis.app/'
    def plist(path):
        return plistlib.loads(z.read(base+path+'Info.plist'))
    info=plist('')
    print({k: info.get(k) for k in ['CFBundleIdentifier','CFBundleDisplayName','CFBundleShortVersionString','CFBundleVersion','MinimumOSVersion']})
    assert info['CFBundleIdentifier']=='com.xiaopacai.pocket'
    assert info['CFBundleDisplayName']=='小趴菜'
    assert info['CFBundleShortVersionString']=='4.0.0' and info['CFBundleVersion']=='12'
    assert info['CADisableMinimumFrameDurationOnPhone']
    assert not any('embedded.mobileprovision' in n for n in names)
    exts=[n[len(base):-len('Info.plist')] for n in names if n.startswith(base+'PlugIns/') and n.endswith('.appex/Info.plist')]
    assert len(exts)==3,exts
    for ext in exts:
        spec=plist(ext)
        assert spec['CFBundleIdentifier'].startswith(info['CFBundleIdentifier']+'.')
        assert spec['CFBundleVersion']==info['CFBundleVersion']
        assert z.getinfo(base+ext+spec['CFBundleExecutable']).file_size>0
    for name in ['Minis','alpine-rootfs.zip','Frameworks/App.framework/App','Frameworks/Flutter.framework/Flutter','Frameworks/libavcodec.framework/libavcodec','Frameworks/RealTimeCutVADCXXLibrary.framework/RealTimeCutVADCXXLibrary','OpenSource/LICENSE']:
        print(name,z.getinfo(base+name).file_size)
    assert any(n.endswith('/silero_vad.onnx') for n in names)
    for i in range(3):
        name=f'PacaiPet{i}.png'
        assert z.read(base+name)==Path('full',name).read_bytes()
    assert b'PacaiBridge' in z.read(base+'Minis')
    assert z.read(base+'Frameworks/App.framework/flutter_assets/assets/aurora.png')==Path('assets/aurora.png').read_bytes()
    print('OK',len(names),Path(sys.argv[1]).stat().st_size)
