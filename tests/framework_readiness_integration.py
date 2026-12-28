#!/usr/bin/env python3
"""TCP integration test for the POORIA-only readiness proof application."""
import json
import os
import socket
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROGRAM = ROOT / "examples" / "framework-readiness" / "server.pooria"
BINARY = Path(os.environ.get("PF_POR", ROOT / "bin" / "por-pf"))
HOST, PORT = "127.0.0.1", 18090

env = os.environ.copy()
env.update(PF_READINESS_MODE="integration-test", PF_READINESS_GREETING="Ready")
env["POR_GC_STRESS"] = "1"
proc = subprocess.Popen([str(BINARY), "run", str(PROGRAM)], cwd=ROOT,
                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                        text=True, env=env)


def request(path: str) -> bytes:
    with socket.create_connection((HOST, PORT), timeout=3) as sock:
        sock.settimeout(3)
        sock.sendall((f"GET {path} HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n").encode())
        parts = []
        while True:
            block = sock.recv(4096)
            if not block:
                break
            parts.append(block)
    return b"".join(parts)


try:
    for _ in range(150):
        if proc.poll() is not None:
            raise AssertionError("readiness app exited: " + (proc.stdout.read() or ""))
        try:
            with socket.create_connection((HOST, PORT), timeout=.1):
                break
        except OSError:
            time.sleep(.03)
    else:
        raise AssertionError("readiness application did not listen")

    result = request("/ready/POORIA")
    assert b"200 OK" in result, result
    payload = json.loads(result.split(b"\r\n\r\n", 1)[1])
    assert payload == {
        "ok": True,
        "message": "Ready, /ready/POORIA",
        "mode": "integration-test",
        "middleware": True,
    }, payload

    error = request("/failure")
    assert b"422 Unprocessable Entity" in error, error
    assert b"handled in POORIA: intentional readiness error" in error, error
    print("POORIA framework-readiness integration passed")
finally:
    proc.terminate()
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
