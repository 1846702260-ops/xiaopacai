"""Run the Dart transport against the upstream Hermes adapter and a fake agent.

Use the Hermes checkout's virtual environment (including aiohttp), with Flutter on PATH.
Does not run tools or call a model. Uses temporary state and a random local key.
"""

import asyncio
import os
import secrets
import socket
import tempfile
import time
from pathlib import Path
from unittest.mock import MagicMock


def fake_agent(**kwargs):
    agent = MagicMock()
    agent.session_prompt_tokens = 1
    agent.session_completion_tokens = 2
    agent.session_total_tokens = 3
    agent.model = agent.provider = "mock"
    agent.session_id = kwargs["session_id"]

    def respond(**kw):
        from approval import gate, gateway_wait
        from approval.context import get_current_session_key

        text = kw["user_message"]
        if text == "fixture-approval":
            key = get_current_session_key()
            question = {
                "description": "Synthetic question. No operation.",
                "command": "fixture",
                "pattern_keys": ["fixture"],
            }
            result = gateway_wait._await_gateway_decision(
                key, gate._gateway_notify_cb(key), question
            )
            return {"final_response": result["choice"]}
        kwargs["tool_progress_callback"]("tool.started", "clock", "preview", {})
        time.sleep(0.4)
        kwargs["tool_progress_callback"]("tool.completed", "clock", None, {})
        kwargs["stream_delta_callback"]("你好")
        time.sleep(0.15)
        return {"final_response": "你好 " + text}

    agent.run_conversation = respond
    return agent


async def main():
    from gateway.config import PlatformConfig
    from gateway.platforms.api_server import APIServerAdapter

    key = secrets.token_hex(32)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    adapter = APIServerAdapter(
        PlatformConfig(
            enabled=True, extra={"host": "127.0.0.1", "port": port, "key": key}
        )
    )
    adapter._create_agent = fake_agent
    if not await adapter.connect():
        raise RuntimeError("Fixture startup failed")
    try:
        proc = await asyncio.create_subprocess_exec(
            "dart",
            str(Path(__file__).with_name("hermes_check.dart")),
            str(port),
            env={**os.environ, "FIXTURE_KEY": key},
        )
        if await asyncio.wait_for(proc.wait(), 45):
            raise RuntimeError("Dart checks failed")
    finally:
        await adapter.disconnect()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as home:
        os.environ["HERMES_HOME"] = home
        asyncio.run(main())
