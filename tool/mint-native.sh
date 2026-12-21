#!/usr/bin/env bash
# Linux Mint. Run as the normal user. Only system installation and service control use sudo.
set -euo pipefail
umask 077
rev=85b5b789224bc308ec37446fdecffdcc2afab07e
base=/opt/pacai-mint
unit=pacai-mint.service
target=/etc/systemd/system/$unit
secret=/etc/pacai-mint.env
die(){ echo "$*" >&2; exit 1; }
service(){
cat <<'UNIT'
[Unit]
Description=Pacai nanoMuse runtime
After=network.target

[Service]
DynamicUser=yes
StateDirectory=pacai-mint
StateDirectoryMode=0700
WorkingDirectory=/var/lib/pacai-mint
Environment=HOME=/var/lib/pacai-mint
Environment=NANOMUSE_DATA_DIR=/var/lib/pacai-mint/data
Environment=NANOMUSE_WORKSPACE=/var/lib/pacai-mint/workspace
Environment=NANOMUSE_SENTINEL_MODE=strict
Environment=PYTHONDONTWRITEBYTECODE=1
EnvironmentFile=/etc/pacai-mint.env
ExecStart=/opt/pacai-mint/bin/python -I -m nanomuse serve --host 127.0.0.1 --port 8787 --no-qr
Restart=on-failure
RestartSec=10
UMask=0077
NoNewPrivileges=yes
ProtectHome=yes
ProtectSystem=strict
PrivateTmp=yes
PrivateDevices=yes
RestrictSUIDSGID=yes
ProtectKernelTunables=yes
ProtectControlGroups=yes
TasksMax=256
MemoryMax=3G
CPUQuota=200%
StandardOutput=null
StandardError=null

[Install]
WantedBy=multi-user.target
UNIT
}
verify(){
  sudo /usr/bin/python3 -I - "$secret" <<'PY'
import sys,urllib.request as u,urllib.error,time
key=next(line.strip().split('=',1)[1] for line in open(sys.argv[1]) if line.startswith('NANOMUSE_SERVER_TOKEN='))
if len(key)!=64: sys.exit('Invalid service token format')
opener=u.build_opener(u.ProxyHandler({}))
def status(path,secret=''):
    req=u.Request('http://127.0.0.1:8787/api/'+path)
    if secret: req.add_unredirected_header('Authorization','Bearer '+secret)
    try:
        with opener.open(req,timeout=3) as r: return r.status
    except urllib.error.HTTPError as e: return e.code
    except OSError: return 0
for _ in range(45):
    if status('health')==200: break
    time.sleep(1)
else: sys.exit('Health check failed')
if status('goals') not in (401,403) or status('goals',key)!=200:
    sys.exit('Authorization check failed')
print('OK: health, anonymous rejection, authenticated goals')
PY
}
ready(){
  /usr/bin/python3 -I - <<'PY'
import sys,socket
print('System Python:',sys.version.split()[0])
if sys.version_info < (3,11): sys.exit('Need /usr/bin/python3 >=3.11')
import venv
with socket.socket() as s: s.bind(('127.0.0.1',8787))
PY
  command -v git
  command -v sudo
  test -d /run/systemd/system || die 'Requires systemd'
  if ! /usr/bin/python3 -I -c 'import ensurepip' 2>/dev/null; then
    python3 -m pip --help 2>/dev/null | grep -- '--python' || die 'Install python3-venv or supply modern pip'
  fi
  for x in "$target" "$base" "$secret"; do
    [[ ! -e $x && ! -L $x ]] || die "Already present: $x. No overwrite."
  done
  echo 'Preflight OK'
}
check_start(){
  if ! verify; then
    sudo systemctl disable --now "$unit"
    die 'Check failed. Service stopped.'
  fi
}
case ${1:-check} in
 check) ready; exit ;;
 unit) service; exit ;;
 install) ready ;;
 verify) verify; exit ;;
 stop) sudo systemctl disable --now "$unit"; exit ;;
 restart) sudo systemctl restart "$unit"; check_start; sudo systemctl enable "$unit"; exit ;;
 *) die 'Usage: check | install | verify | restart | stop' ;;
esac
[[ $UID != 0 ]] || die 'Run as normal user'
stage=$(mktemp -d)
trap 'python3 -c "import shutil,sys;shutil.rmtree(sys.argv[1])" "$stage"' EXIT
git init -q "$stage/src"
git -C "$stage/src" fetch -q --depth=1 https://github.com/nano-muse/nanoMuse.git "$rev"
git -C "$stage/src" checkout -q --detach "$rev"
envdir=$stage/venv
if /usr/bin/python3 -I -c 'import ensurepip' 2>/dev/null; then
  /usr/bin/python3 -I -m venv "$envdir"
  "$envdir/bin/python" -m pip install --no-cache-dir "$stage/src"
else
  /usr/bin/python3 -I -m venv --without-pip "$envdir"
  python3 -m pip --python "$envdir/bin/python" install --no-cache-dir "$stage/src"
fi
"$envdir/bin/python" -I -m nanomuse --version
service > "$stage/$unit"
python3 -I -c 'import secrets;print("NANOMUSE_SERVER_TOKEN="+secrets.token_hex(32))' > "$stage/token"
sudo mkdir -m 755 "$base"
sudo cp -a --no-preserve=ownership "$envdir/." "$base/"
sudo chmod -R a+rX,go-w "$base"
sudo install -o root -g root -m 600 "$stage/token" "$secret"
sudo install -o root -g root -m 644 "$stage/$unit" "$target"
sudo systemd-analyze verify "$target"
sudo systemctl daemon-reload
sudo systemctl start "$unit"
check_start
sudo systemctl enable "$unit"
sudo systemctl is-enabled "$unit"
sudo systemctl is-active "$unit"
echo 'Service installed locally. Configure model separately.'
