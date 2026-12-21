"""Exercise upstream nanoMuse locally, with isolated data and a scripted model."""
import os
import secrets
import socket
import subprocess
import tempfile
import threading
import time
from pathlib import Path

import uvicorn
from nanomuse.config import Settings
from nanomuse.llm import MockLLM
from nanomuse.schema import LLMResponse
from nanomuse.server import create_app
from nanomuse.server.service import MuseService

with tempfile.TemporaryDirectory() as temp, socket.socket() as sock:
    s = Settings()
    s.data_dir = Path(temp) / "data"
    s.agent.workspace = Path(temp) / "workspace"
    s.server.token = secrets.token_hex(20)
    s.llm.api_key = "mock"
    s.llm.stream = False
    s.ensure_dirs()
    service = MuseService(s, llm=MockLLM([LLMResponse(content="hello-pacai"), LLMResponse(content="photo"), LLMResponse(content="OK")]))
    sock.bind(("127.0.0.1", 0))
    server = uvicorn.Server(uvicorn.Config(create_app(s, service), log_level="error"))
    thread = threading.Thread(target=server.run, kwargs={"sockets":[sock]}, daemon=True)
    thread.start()
    for _ in range(200):
        if server.started:
            break
        time.sleep(.05)
    try:
        subprocess.run(["dart", str(Path(__file__).with_name("nanomuse_check.dart")), str(sock.getsockname()[1])],
                       env={**os.environ, "TEST_TOKEN": s.server.token}, check=True, timeout=45)
    finally:
        server.should_exit = True
        thread.join(timeout=6)
