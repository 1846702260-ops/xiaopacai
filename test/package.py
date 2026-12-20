"""Verify the current release and both repository filenames."""
import hashlib
from pathlib import Path
import subprocess
import sys

path = Path("小趴菜_v3.1.0.ipa")
for line in Path("SHA256SUMS").read_text().splitlines():
    expected, filename = line.split(maxsplit=1)
    assert hashlib.sha256(Path(filename).read_bytes()).hexdigest() == expected
assert path.read_bytes() == Path("Pacai.ipa").read_bytes()
subprocess.run([sys.executable, "full/verify.py", str(path)], check=True)
