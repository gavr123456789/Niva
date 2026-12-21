#!/usr/bin/env python3

import argparse
import json
import subprocess
import tempfile
import time
from pathlib import Path


def frame(value):
    payload = json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    return b"Content-Length: " + str(len(payload)).encode("ascii") + b"\r\n\r\n" + payload


def parse_frames(raw):
    frames = []
    offset = 0
    while offset < len(raw):
        header_end = raw.find(b"\r\n\r\n", offset)
        assert header_end >= 0, "missing frame header"
        header = raw[offset:header_end].decode("ascii")
        lengths = [line for line in header.split("\r\n") if line.lower().startswith("content-length:")]
        assert len(lengths) == 1, header
        length = int(lengths[0].split(":", 1)[1].strip())
        payload_start = header_end + 4
        payload_end = payload_start + length
        assert payload_end <= len(raw), "truncated stdout frame"
        frames.append(json.loads(raw[payload_start:payload_end].decode("utf-8")))
        offset = payload_end
    return frames


def write_project(root, files):
    root.mkdir(parents=True, exist_ok=True)
    for name, content in files.items():
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")


def run_server(binary, root, messages, chunk_size=None, delay=0.0):
    data = b"".join(frame(message) for message in messages)
    if chunk_size is None:
        return subprocess.run(
            [binary, "lsp", "main.niva", "--backend=go"],
            cwd=root,
            input=data,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=60,
            check=False,
        )
    process = subprocess.Popen(
        [binary, "lsp", "main.niva", "--backend=go"],
        cwd=root,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    try:
        for offset in range(0, len(data), chunk_size):
            process.stdin.write(data[offset:offset + chunk_size])
            process.stdin.flush()
            time.sleep(delay)
        process.stdin.close()
        stdout, stderr = process.communicate(timeout=60)
        return subprocess.CompletedProcess(process.args, process.returncode, stdout, stderr)
    except BaseException:
        process.kill()
        process.wait(timeout=10)
        raise


def check_full_session(binary):
    with tempfile.TemporaryDirectory(prefix="niva-lsp-full-") as temporary:
        root = Path(temporary)
        main_uri = (root / "main.niva").resolve().as_uri()
        model_uri = (root / "model.niva").resolve().as_uri()
        write_project(
            root,
            {
                "main.niva": 'use = Person name: "x"\n',
                "model.niva": "type Person\n  name: String\n",
                "unlisted.bind.niva": 'String unused -> String = Bind imports: #() emit: "$0"\n',
            },
        )
        messages = [
            {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
            {"jsonrpc": "2.0", "method": "initialized", "params": {}},
            {
                "jsonrpc": "2.0",
                "method": "textDocument/didOpen",
                "params": {
                    "textDocument": {"uri": model_uri, "version": 1},
                    "text": "type Person\n  name: String\n",
                },
            },
            {
                "jsonrpc": "2.0",
                "method": "textDocument/didOpen",
                "params": {
                    "textDocument": {"uri": main_uri, "version": 1},
                    "text": 'use = Person name: "x"\n',
                },
            },
            {
                "jsonrpc": "2.0",
                "method": "textDocument/didChange",
                "params": {
                    "textDocument": {"uri": model_uri, "version": 2},
                    "contentChanges": [{"text": "type Person\n  name: Int\n"}],
                },
            },
            {
                "jsonrpc": "2.0",
                "id": 2,
                "method": "textDocument/hover",
                "params": {"textDocument": {"uri": main_uri}, "position": {"line": 0, "character": 6}},
            },
            {
                "jsonrpc": "2.0",
                "id": 3,
                "method": "textDocument/definition",
                "params": {"textDocument": {"uri": main_uri}, "position": {"line": 0, "character": 6}},
            },
            {
                "jsonrpc": "2.0",
                "id": 4,
                "method": "textDocument/completion",
                "params": {"textDocument": {"uri": main_uri}, "position": {"line": 0, "character": 8}},
            },
            {
                "jsonrpc": "2.0",
                "method": "textDocument/didClose",
                "params": {"textDocument": {"uri": main_uri}},
            },
            {"jsonrpc": "2.0", "id": 5, "method": "shutdown", "params": None},
            {"jsonrpc": "2.0", "method": "exit", "params": None},
        ]
        result = run_server(binary, root, messages)
        assert result.returncode == 0, result.stderr.decode("utf-8", errors="replace")
        assert result.stdout.startswith(b"Content-Length: "), result.stdout[:80]
        parsed = parse_frames(result.stdout)
        responses = {
            item["id"]: item
            for item in parsed
            if "id" in item and ("result" in item or "error" in item)
        }
        assert set(responses) == {1, 2, 3, 4, 5}, parsed
        assert all("error" not in responses[item] for item in responses), responses
        notifications = [
            item
            for item in parsed
            if item.get("method") == "textDocument/publishDiagnostics"
        ]
        assert len(notifications) >= 2, notifications
        assert any(notification["params"]["diagnostics"] for notification in notifications)
        assert any(notification["params"]["diagnostics"] == [] for notification in notifications)
        warning = result.stderr.decode("utf-8", errors="replace")
        assert "Skipping binding file without a provider in niva.bindings" in warning, warning
        assert "Content-Length:" not in warning
        return len(result.stdout), len(parsed), len(notifications)


def check_chunked_session(binary):
    with tempfile.TemporaryDirectory(prefix="niva-lsp-chunked-") as temporary:
        root = Path(temporary)
        write_project(root, {"main.niva": "value = 1\n"})
        messages = [
            {
                "jsonrpc": "2.0",
                "id": 1,
                "method": "initialize",
                "params": {"clientInfo": {"name": "😀"}},
            },
            {"jsonrpc": "2.0", "id": 2, "method": "shutdown", "params": None},
            {"jsonrpc": "2.0", "method": "exit", "params": None},
        ]
        result = run_server(binary, root, messages, chunk_size=7, delay=0.002)
        assert result.returncode == 0, result.stderr.decode("utf-8", errors="replace")
        parsed = parse_frames(result.stdout)
        assert [item["id"] for item in parsed if "result" in item] == [1, 2], parsed
        return len(result.stdout), len(parsed)


def check_truncated_body(binary):
    with tempfile.TemporaryDirectory(prefix="niva-lsp-truncated-") as temporary:
        root = Path(temporary)
        write_project(root, {"main.niva": "value = 1\n"})
        result = subprocess.run(
            [binary, "lsp", "main.niva", "--backend=go"],
            cwd=root,
            input=b"Content-Length: 20\r\n\r\nabc",
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=60,
            check=False,
        )
        assert result.returncode == 1, result.returncode
        assert result.stdout == b"", result.stdout


def check_clj_editor(binary):
    with tempfile.TemporaryDirectory(prefix="niva-lsp-clj-editor-") as temporary:
        root = Path(temporary)
        main_uri = (root / "main.niva").resolve().as_uri()
        write_project(
            root,
            {
                "main.niva": "type Person\n  name: String\n",
                "example.bind.niva": 'String hello -> String = Bind imports: #() emit: "\\"hi\\""\n',
                "niva.bindings": "clj|example.bind|example.bind.niva\n",
            },
        )
        messages = [
            {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
            {"jsonrpc": "2.0", "method": "initialized", "params": {}},
            {
                "jsonrpc": "2.0",
                "method": "textDocument/didOpen",
                "params": {
                    "textDocument": {"uri": main_uri, "version": 1},
                    "text": "type Person\n  name: String\n",
                },
            },
            {
                "jsonrpc": "2.0",
                "method": "textDocument/didChange",
                "params": {
                    "textDocument": {"uri": main_uri, "version": 2},
                    "contentChanges": [{"text": "type Person\n  name: String\n  age: Int\n"}],
                },
            },
            {"jsonrpc": "2.0", "id": 2, "method": "shutdown", "params": None},
            {"jsonrpc": "2.0", "method": "exit", "params": None},
        ]
        result = run_server(binary, root, messages)
        assert result.returncode == 0, result.stderr.decode("utf-8", errors="replace")
        assert b"hard restart required" not in result.stdout, result.stdout
        parsed = parse_frames(result.stdout)
        diagnostics = [
            item
            for item in parsed
            if item.get("method") == "textDocument/publishDiagnostics"
        ]
        assert diagnostics, parsed
        assert all(not item["params"]["diagnostics"] for item in diagnostics), diagnostics
        return len(result.stdout), len(parsed), len(diagnostics)


def main():
    repository = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--binary",
        type=Path,
        default=repository / ".niva_go" / "build" / "niva_go",
    )
    arguments = parser.parse_args()
    binary = arguments.binary.resolve()
    assert binary.is_file(), binary

    full = check_full_session(binary)
    chunked = check_chunked_session(binary)
    check_truncated_body(binary)
    editor = check_clj_editor(binary)

    print(f"full stdout {full[0]} bytes frames {full[1]} diagnostics {full[2]}")
    print(f"chunked stdout {chunked[0]} bytes frames {chunked[1]}")
    print(f"clj editor stdout {editor[0]} bytes frames {editor[1]} diagnostics {editor[2]}")
    print("lsp stdio ok")


if __name__ == "__main__":
    main()
