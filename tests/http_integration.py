#!/usr/bin/env python3
"""Exercise the real POORIA app through TCP; Python is test infrastructure only."""
import json
import os
import socket
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROGRAM = ROOT / "examples" / "api.pooria"
BINARY = Path(os.environ.get("PF_POR", ROOT / "bin" / "por-pf"))
PORT = 18089


def request(raw: bytes) -> bytes:
    with socket.create_connection(("127.0.0.1", PORT), timeout=3) as sock:
        sock.settimeout(3)
        sock.sendall(raw)
        chunks = []
        while True:
            try:
                part = sock.recv(4096)
            except socket.timeout:
                break
            if not part:
                break
            chunks.append(part)
    return b"".join(chunks)


env = os.environ.copy()
env["POR_GC_STRESS"] = "1"
proc = subprocess.Popen([str(BINARY), "run", str(PROGRAM)], cwd=ROOT,
                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                        text=True, env=env)
try:
    for _ in range(150):
        if proc.poll() is not None:
            raise AssertionError("POORIA API process exited early: " + (proc.stdout.read() or ""))
        try:
            with socket.create_connection(("127.0.0.1", PORT), timeout=.1):
                break
        except OSError:
            time.sleep(.03)
    else:
        raise AssertionError("POORIA API did not listen")

    hello = request(b"GET /v1/hello/Ada?source=unit+test HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
    assert b"200 OK" in hello, hello
    assert b"application/json" in hello.lower(), hello
    payload = json.loads(hello.split(b"\r\n\r\n", 1)[1])
    assert payload == {"message": "Hello, Ada", "version": "v1", "source": "unit test"}, payload

    body = b'{"ok":true,"count":3}'
    echo = request(b"POST /v1/echo HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: " + str(len(body)).encode() + b"\r\nConnection: close\r\n\r\n" + body)
    assert b"200 OK" in echo, echo
    assert json.loads(echo.split(b"\r\n\r\n", 1)[1]) == {"ok": True, "count": 3}, echo

    missing = request(b"GET /does-not-exist HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
    assert b"404 Not Found" in missing, missing

    # Ambiguous/unsupported framing is rejected and does not terminate the server.
    malformed_requests = [
        b"POST /v1/echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 0\r\nContent-Length: 0\r\n\r\n",
        b"POST /v1/echo HTTP/1.1\r\nHost: localhost\r\nTransfer-Encoding: chunked\r\n\r\n",
        b"POST /v1/echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 1oops\r\n\r\nx",
    ]
    for malformed in malformed_requests:
        try:
            rejected = request(malformed)
            assert not rejected, rejected
        except (ConnectionError, OSError):
            pass
    health = request(b"GET /v1/hello/Grace HTTP/1.1\r\nHost: localhost\r\n\r\n")
    assert b"200 OK" in health, health
    print("PF HTTP integration passed")
finally:
    proc.terminate()
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
