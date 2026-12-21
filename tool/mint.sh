#!/usr/bin/env bash
# nanoMuse for Mint. Run as the intended local account with a local Docker daemon.
set -euo pipefail
umask 077
rev=85b5b789224bc308ec37446fdecffdcc2afab07e
base="$HOME/.local/share/pacai-mint"
name=pacai-mint
image=pacai-runtime:$rev
fail(){ echo "$*" >&2; exit 1; }
check(){
  grep '^PRETTY_NAME=' /etc/os-release || true
  uname -m
  nproc
  free -h
  df -h "$HOME"
  for c in python3 git docker; do command -v "$c" || echo "$c missing"; done
  if command -v docker >/dev/null; then
    docker version --format 'Docker Engine {{.Server.Version}}' 2>/dev/null || echo "Docker daemon unavailable"
  fi
  for s in frpc-ssh ssh docker nginx caddy; do
    printf '%s ' "$s"
    systemctl is-active "$s" 2>/dev/null || true
  done
  if command -v ss >/dev/null; then
    for p in 80 443 8787; do
      if [[ -n $(ss -Hltn "sport = :$p") ]]; then echo "TCP $p in use"; else echo "TCP $p no listener"; fi
    done
  fi
}
verify(){
python3 - "$base/runtime.env" <<'PY'
import sys,urllib.request as u,urllib.error,time
key=open(sys.argv[1]).readline().strip().split('=',1)[1]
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
case ${1:-check} in
 check) check; exit ;;
 install|verify|stop|start) ;;
 *) fail "Usage: bash mint.sh [check|install|verify|stop|start]" ;;
esac
endpoint=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
[[ $endpoint == unix://* && -z ${DOCKER_CONTEXT:-} ]] || fail 'Use a local Docker socket'
docker version --format '{{.Server.Version}}'
owned(){ [[ $(docker inspect --type container -f '{{index .Config.Labels "pacai.owner"}}' "$name") == "$UID-$rev" ]]; }
if [[ $1 != install ]]; then
  owned || fail 'No matching deployment'
  case $1 in
    stop) docker stop "$name"; exit ;;
    start) docker start "$name" ;;
  esac
  verify
  exit
fi
if docker container inspect "$name" >/dev/null 2>&1; then fail 'Container exists. Use verify or start.'; fi
python3 -c 'import socket; socket.socket().bind(("127.0.0.1",8787))'
mkdir -p "$base"
cd "$base"
if [[ ! -d source/.git ]]; then
  git init -q source
fi
if ! git -C source cat-file -e "$rev^{commit}" 2>/dev/null; then
  git -C source fetch --depth=1 https://github.com/nano-muse/nanoMuse.git "$rev"
fi
git -C source cat-file -e "$rev^{commit}"
git -C source archive "$rev" Dockerfile pyproject.toml README.md LICENSE nanomuse config/config.example.toml | docker build -t "$image" -
if [[ ! -e runtime.env ]]; then
  python3 -c 'import secrets;open("runtime.env","x").write("NANOMUSE_SERVER_TOKEN="+secrets.token_hex(32)+"\n")'
fi
grep -Eq '^NANOMUSE_SERVER_TOKEN=[a-f0-9]{64}$' runtime.env || fail "Invalid token file"
docker run -d --name "$name" --label "pacai.owner=$UID-$rev" --restart unless-stopped \
  --cap-drop ALL --security-opt no-new-privileges --pids-limit 256 \
  --env-file runtime.env -p 127.0.0.1:8787:8787 \
  -v pacai-mint-data:/data -v pacai-mint-work:/workspace "$image"
if ! verify; then docker stop "$name"; fail 'Stopped after failed verification'; fi
