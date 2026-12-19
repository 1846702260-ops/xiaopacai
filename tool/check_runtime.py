"""Exercise the Flutter transport against a disposable nanoMuse server and local model stub."""
import http.server
import json
import os
from pathlib import Path
import secrets
import socket
import subprocess
import tempfile
import threading
import time
import urllib.request


class Model(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.send_response(200)
        stream = payload.get("stream", False)
        self.send_header("Content-Type", "text/event-stream" if stream else "application/json")
        self.end_headers()
        part = "delta" if stream else "message"
        body = json.dumps({"id": "local", "model": "fixture", "created": 1,
                           "object": "chat.completion.chunk" if stream else "chat.completion",
                           "choices": [{"index": 0, part: {"role": "assistant", "content": "小趴菜联调通过"},
                                        "finish_reason": "stop"}]})
        self.wfile.write((f"data: {body}\n\ndata: [DONE]\n\n" if stream else body).encode())


with tempfile.TemporaryDirectory() as home, http.server.HTTPServer(("127.0.0.1", 0), Model) as model:
    threading.Thread(target=model.serve_forever, daemon=True).start()
    with socket.socket() as probe:
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
    token = secrets.token_urlsafe(32)
    config = Path(home) / "config.toml"
    config.write_text(f'[llm]\nmodel="fixture"\napi_key="test"\nbase_url="http://127.0.0.1:{model.server_port}/v1"\n')
    env = dict(PATH=os.environ["PATH"], HOME=home, NANOMUSE_DATA_DIR=home+"/data",
               NANOMUSE_WORKSPACE=home+"/workspace", NANOMUSE_SERVER_TOKEN=token,
               NANOMUSE_CONFIG=str(config), NO_PROXY="127.0.0.1,localhost")
    root = f"http://127.0.0.1:{port}"
    with subprocess.Popen(["nanomuse", "serve", "--no-qr", "--host", "127.0.0.1", "--port", str(port)],
                          cwd=home, env=env, stdout=subprocess.DEVNULL) as server:
        try:
            for _ in range(150):
                if server.poll() is not None:
                    raise RuntimeError("nanoMuse failed to start")
                try:
                    urllib.request.urlopen(root + "/api/health", timeout=1).close()
                    break
                except OSError:
                    time.sleep(.2)
            else:
                raise RuntimeError("nanoMuse startup timed out")
            subprocess.run(["dart", "tool/runtime_check.dart", root], check=True, timeout=70,
                           env={**os.environ, "LOCAL_CHECK_TOKEN": token, "NO_PROXY":"127.0.0.1"})
        finally:
            server.terminate()
            model.shutdown()
