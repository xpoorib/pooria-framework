#!/usr/bin/env python3
"""Black-box integration proof for POORIA Web/API plus the PooriaDB Store."""
from __future__ import annotations

import json
import os
import re
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
POR = Path(os.environ.get("PF_TEST_POR", ROOT / ".build" / "pooria-language" / "por")).resolve()
SERVER = ROOT / "examples" / "framework-api" / "server.pooria"


def start_server(database: Path, port: int = 0, overrides=None):
    env = os.environ.copy()
    env.update(
        PF_HOST="127.0.0.1",
        PF_PORT=str(port),
        PF_DATABASE=str(database),
        PF_CORS_ORIGIN="https://client.example.invalid",
        POR_GC_STRESS="1",
    )
    if overrides:
        env.update(overrides)
    process = subprocess.Popen(
        [str(POR), "run", str(SERVER)],
        cwd=ROOT,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        bufsize=1,
    )
    deadline = time.monotonic() + 15
    logs = []
    while time.monotonic() < deadline:
        line = process.stdout.readline()
        if line:
            logs.append(line.rstrip())
            match = re.search(r"listening on http://127\.0\.0\.1:(\d+)", line)
            if match:
                return process, int(match.group(1)), logs
        elif process.poll() is not None:
            break
    stop(process)
    raise AssertionError(f"POORIA server failed to start; output: {logs!r}")


def stop(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=5)
    if process.stdout:
        process.stdout.close()


def request(port: int, path: str, method: str = "GET", body=None):
    data = None if body is None else body if isinstance(body, bytes) else json.dumps(body, ensure_ascii=False).encode()
    headers = {"Content-Type": "application/json"} if body is not None else {}
    req = urllib.request.Request(f"http://127.0.0.1:{port}{path}", data=data, headers=headers, method=method)
    try:
        response = urllib.request.urlopen(req, timeout=15)
    except urllib.error.HTTPError as error:
        response = error
    with response:
        raw = response.read()
        try:
            parsed = None if not raw else json.loads(raw)
        except json.JSONDecodeError:
            parsed = None
        return response.status, {key.lower(): value for key, value in response.headers.items()}, parsed, raw


def expect(condition, label):
    if not condition:
        raise AssertionError(label)


def main():
    with tempfile.TemporaryDirectory(prefix="pf-api-test-") as directory:
        database = Path(directory) / "items.pdb"
        process, port, _ = start_server(database, overrides={"PF_MAX_BODY": "4096"})
        try:
            status, headers, payload, _ = request(port, "/health")
            expect(status == 200 and payload == {"ok": True, "data": {"status": "up"}}, "health JSON")
            expect(headers.get("x-content-type-options") == "nosniff", "security headers are attached")
            expect(headers.get("access-control-allow-origin") == "https://client.example.invalid", "configured CORS origin")

            status, _, missing_required, _ = request(
                port, "/api/items", "POST", {"description": "missing name"}
            )
            expect(
                status == 422
                and missing_required["ok"] is False
                and missing_required["error"]["code"] == "validation"
                and missing_required["error"]["message"] == "missing required field 'name'",
                "required-field validation follows the ecosystem 422 envelope",
            )

            status, headers, created, _ = request(
                port, "/api/items", "POST", {"name": "Ada", "description": "first record"}
            )
            expect(status == 201 and created["ok"], "create returns 201 envelope")
            item = created["data"]
            expect(item["id"] == 1 and item["name"] == "Ada", "created item has stable ID")

            status, _, listed, _ = request(port, "/api/items")
            expect(status == 200 and listed["data"] == [item], "list returns created item")
            status, _, note_created, _ = request(
                port, "/api/notes", "POST", {"title": "Typed note", "views": 3, "score": 4.5, "published": True}
            )
            expect(status == 201 and note_created["data"] == {"id": 1, "title": "Typed note", "views": 3, "score": 4.5, "published": True}, "schema-driven typed resource")
            status, _, note_list, _ = request(port, "/api/notes")
            expect(status == 200 and len(note_list["data"]) == 1, "collection namespace isolates resources")
            status, _, minimal_note, _ = request(port, "/api/notes", "POST", {"title": "Minimal", "views": 0})
            expect(status == 201 and "score" not in minimal_note["data"] and "published" not in minimal_note["data"], "optional schema fields may be omitted")
            status, _, invalid_note, _ = request(
                port, "/api/notes", "POST", {"title": "Wrong type", "views": "three"}
            )
            expect(
                status == 422
                and invalid_note["error"]["code"] == "validation"
                and invalid_note["error"]["message"] == "field 'views' must be an integer",
                "schema rejects incorrect scalar types with the ecosystem validation envelope",
            )
            status, _, extra_note, _ = request(
                port, "/api/notes", "POST", {"title": "Overposted", "views": 0, "admin": True}
            )
            expect(status == 422 and extra_note["error"]["code"] == "validation", "schema rejects unknown fields with ecosystem validation status")
            status, _, oversized_record, _ = request(
                port, "/api/items", "POST", {"name": "large", "description": "x" * 3600}
            )
            expect(status == 422 and oversized_record is not None and oversized_record["error"]["code"] == "validation", "encoded record size is bounded by the DB page format and maps to validation")
            status, _, fetched, _ = request(port, "/api/items/1")
            expect(status == 200 and fetched["data"] == item, "read returns item")

            status, _, updated, _ = request(port, "/api/items/1", "PUT", {"name": "Ada Lovelace"})
            expect(status == 200 and updated["data"]["name"] == "Ada Lovelace", "replace updates existing record")
            status, _, missing, _ = request(port, "/api/items/99")
            expect(status == 404 and missing["error"]["code"] == "not_found", "missing item is 404 envelope")
            status, _, invalid_id, _ = request(port, "/api/items/nope")
            expect(status == 400 and invalid_id["error"]["code"] == "bad_request", "invalid ID is 400")
            status, _, invalid_doc, _ = request(port, "/api/items", "POST", {"name": 7})
            expect(status == 422 and invalid_doc["error"]["code"] == "validation", "invalid field type maps to ecosystem validation status")

            req = urllib.request.Request(
                f"http://127.0.0.1:{port}/api/items",
                data=b"{broken",
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            try:
                urllib.request.urlopen(req, timeout=4)
                raise AssertionError("malformed JSON unexpectedly succeeded")
            except urllib.error.HTTPError as error:
                expect(error.code == 400, "malformed JSON is mapped to 400")
                malformed = json.loads(error.read())
                expect(malformed["error"]["code"] == "bad_request", "malformed JSON envelope")

            status, _, _, _ = request(port, "/api/items", "PATCH", {"name": "not supported"})
            expect(status == 405, "unsupported method is rejected")
            oversized = urllib.request.Request(
                f"http://127.0.0.1:{port}/api/items",
                data=b"{\"name\":\"" + b"x" * 5000 + b"\"}",
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            try:
                urllib.request.urlopen(oversized, timeout=4)
                raise AssertionError("oversized request unexpectedly succeeded")
            except urllib.error.HTTPError as error:
                expect(error.code == 413, "configured request-body limit is enforced")
                error.read()
            status, _, _, raw = request(port, "/api/items/1", "DELETE")
            expect(status == 204 and raw == b"", "delete returns empty 204")
            status, _, _, _ = request(port, "/api/items/1")
            expect(status == 404, "deleted item is absent")

            status, _, created_again, _ = request(port, "/api/items", "POST", {"name": "Persistence"})
            expect(status == 201 and created_again["data"]["id"] == 2, "sequence continues after delete")
            for expected_id in range(3, 13):
                status, _, generated, _ = request(port, "/api/items", "POST", {"name": f"item-{expected_id}"})
                expect(status == 201 and generated["data"]["id"] == expected_id, "monotonic collection ID")
            status, _, sorted_records, _ = request(port, "/api/items")
            ids = [record["id"] for record in sorted_records["data"]]
            expect(status == 200 and ids == list(range(2, 13)), "records are sorted numerically by ID")
        finally:
            stop(process)

        process, port, _ = start_server(database)
        try:
            status, _, persisted, _ = request(port, "/api/items/2")
            expect(status == 200 and persisted["data"]["name"] == "Persistence", "record survives process restart")
            expect("description" not in persisted["data"], "absent optional field stays absent")
            status, _, high_id, _ = request(port, "/api/items/12")
            expect(status == 200 and high_id["data"]["name"] == "item-12", "multi-digit ID survives restart")
        finally:
            stop(process)

        for override, label in (
            ({"PF_PORT": "70000"}, "out-of-range port is rejected at startup"),
            ({"PF_CORS_ORIGIN": "https://client.invalid" + "\r\n" + "X-Evil: yes"}, "header-injection origin is rejected"),
            ({"PF_MAX_BODY": "999999999"}, "unbounded body size is rejected"),
        ):
            try:
                start_server(database, overrides=override)
                raise AssertionError(label)
            except AssertionError as error:
                if str(error) == label:
                    raise
                expect("PF configuration:" in str(error), label)
    print("POORIA Framework API integration passed")


if __name__ == "__main__":
    main()
