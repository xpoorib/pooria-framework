#!/usr/bin/env python3
"""Real HTTP integration from the PF POORIA client to ecosystem api/server.pooria.

Set PF_ECOSYSTEM_POR to a built pooria-ecosystem executable. This is kept
opt-in because the two repositories are independently built distributions.
"""
from __future__ import annotations

import os
import re
import selectors
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ECOSYSTEM_ROOT = Path(os.environ.get("PF_ECOSYSTEM_ROOT", ROOT / ".build" / "pooria-ecosystem-current")).resolve()
ECOSYSTEM_POR = Path(os.environ.get("PF_ECOSYSTEM_POR", ECOSYSTEM_ROOT / "por")).resolve()
PF_POR = Path(os.environ.get("PF_TEST_POR", ROOT / "bin" / "por-pf")).resolve()
CLIENT_PROGRAM = ROOT / "tests" / "framework_ecosystem_api_client.pooria"


def start_service(database: Path):
    if not ECOSYSTEM_POR.is_file():
        raise RuntimeError(f"ecosystem executable not found: {ECOSYSTEM_POR}")
    env = os.environ.copy()
    env.update(
        POR_API_HOST="127.0.0.1",
        POR_API_PORT="0",
        POR_API_DB=str(database),
        POR_API_DISABLE_EXEC="1",
        POR_API_POR=str(ECOSYSTEM_POR),
    )
    process = subprocess.Popen(
        [str(ECOSYSTEM_POR), "run", "api/server.pooria"],
        cwd=ECOSYSTEM_ROOT,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        bufsize=1,
    )
    assert process.stdout is not None
    selector = selectors.DefaultSelector()
    selector.register(process.stdout, selectors.EVENT_READ)
    logs: list[str] = []
    try:
        while selector.select(timeout=15):
            line = process.stdout.readline()
            if not line:
                break
            logs.append(line.rstrip())
            match = re.search(r"pooria-api listening on http://127\.0\.0\.1:(\d+)", line)
            if match:
                return process, int(match.group(1)), logs
            if process.poll() is not None:
                break
    finally:
        selector.close()
    stop_service(process)
    raise RuntimeError(f"ecosystem API server failed to start; output: {logs!r}")


def stop_service(process: subprocess.Popen[str]) -> None:
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=5)
    if process.stdout:
        process.stdout.close()


def main() -> None:
    if not PF_POR.is_file():
        raise RuntimeError(f"POORIA executable not found: {PF_POR}")
    with tempfile.TemporaryDirectory(prefix="pf-ecosystem-api-") as directory:
        process, port, _ = start_service(Path(directory) / "api.sqlite")
        try:
            env = os.environ.copy()
            env["PF_ECOSYSTEM_API_BASE"] = f"http://127.0.0.1:{port}"
            completed = subprocess.run(
                [str(PF_POR), "run", str(CLIENT_PROGRAM)],
                cwd=ROOT,
                env=env,
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                timeout=90,
                check=False,
            )
            if completed.returncode != 0:
                raise AssertionError(f"framework HTTP client failed:\n{completed.stdout}")
            if "POORIA Framework ecosystem API client integration passed" not in completed.stdout:
                raise AssertionError(f"client did not report success:\n{completed.stdout}")
        finally:
            stop_service(process)
    print("POORIA Framework ↔ ecosystem API live HTTP integration passed")


if __name__ == "__main__":
    main()
