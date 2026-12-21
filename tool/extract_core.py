"""Extract platform-independent sections of our pinned nanoMuse submodule."""
from pathlib import Path
import subprocess
base=Path('runtime/nanoMuse')
pin='85b5b789224bc308ec37446fdecffdcc2afab07e'
assert subprocess.check_output(['git','-C',str(base),'rev-parse','HEAD'],text=True).strip()==pin
folder=base/'android/src/ios/NanoMuse'
def lines(name,start,end):
    return '\n'.join((folder/(name+'.swift')).read_text().splitlines()[start-1:end])+'\n'
core=lines('NanoMuseCore',78,240)
goal=lines('NanoMuseGoals',17,23)+'}\n'+lines('NanoMuseGoals',50,83)+lines('NanoMuseGoals',93,125)+'}\n'
out=Path('ios/Runner/NanoMuseLogic.swift')
out.write_text('// nanoMuse contributors, GPL-3.0-or-later. See NOTICE and tool/extract_core.py.\nimport Foundation\n'+lines('NanoMuseCore',30,59)+'}\n'+core+goal+'\n'+(folder/'NanoMuseGoalDeadline.swift').read_text())
chat=(folder.parent/'Agent/Chat/ChatStore.swift').read_text().splitlines()
with out.open("a") as f:
    f.write("\n// Shared upstream display filters for imported text.\nenum NanoMuseDisplay {\n")
    f.write("\n".join(chat[4976:5001]+chat[5045:5055]).replace('fileprivate static','static')+'\n}\n')
