#!/usr/bin/env python3
##
## AgentsRigModelProxy.py -- the local listener of the model proxy: HTTP on the loopback only, `http://127.0.0.1:<port>/<provider>/<path>`. A harness points the base URL of its model provider at it. Each request is
## handed to `DistroAgentsTools.fn.sh --rig-model-call`, which sends it through the link to the team rig, and the answer is streamed back as it comes (chunked). The listener knows no model: it carries an HTTP request.
## The credential a harness puts in its own header (`x-api-key`, or `authorization: Bearer`) must be the token of this listener, and is never sent on: the rig puts in its own.
## Started by the operation `--rig-model-proxy` (AgentsTools.OpRigModelProxy.exec.include), which gives the arguments. Standard library only.
##

import argparse
import http.server
import os
import re
import socketserver
import subprocess
import sys
import tempfile

HOP = {"connection", "keep-alive", "proxy-authenticate", "proxy-authorization", "te", "trailers", "transfer-encoding", "upgrade", "content-length", "host", "x-api-key", "authorization"}
LIMIT = 8 * 1024 * 1024


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "AgentsRigModelProxy"

    def log_message(self, form, *rest):
        sys.stderr.write("%s\n" % (form % rest))

    def reply(self, code, text):
        data = (text + "\n").encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(data)
        self.close_connection = True

    def token_ok(self):
        given = self.headers.get("x-api-key") or ""
        auth = self.headers.get("authorization") or ""
        if auth.lower().startswith("bearer "):
            given = given or auth[7:].strip()
        return given != "" and given == self.server.token

    def proxy(self):
        host = (self.headers.get("Host") or "").lower()
        if host not in ("127.0.0.1:%d" % self.server.server_address[1], "localhost:%d" % self.server.server_address[1]):
            return self.reply(403, "REFUSED host: this listener answers the loopback only")
        if self.command not in ("GET", "POST"):
            return self.reply(405, "REFUSED method: GET or POST")
        if not self.token_ok():
            return self.reply(401, "REFUSED token: the credential header is the token of this listener, in .local/agents/rig-client/proxy.token")
        found = re.match(r"^/([a-z0-9-]+)(/.*)$", self.path)
        if not found:
            return self.reply(404, "REFUSED path: /<provider>/<path>")
        provider, rest = found.group(1), found.group(2)
        size = int(self.headers.get("Content-Length") or 0)
        if size < 0 or size > LIMIT:
            return self.reply(413, "REFUSED size: the body is at most %d bytes" % LIMIT)
        body = self.rfile.read(size) if size else b""
        with tempfile.TemporaryDirectory(prefix="rig-proxy.", dir=self.server.scratch) as work:
            heads = os.path.join(work, "headers")
            bodyf = os.path.join(work, "body")
            with open(heads, "w", encoding="utf-8") as out:
                for name, value in self.headers.items():
                    if name.lower() not in HOP and "\n" not in value and "\r" not in value:
                        out.write("%s: %s\n" % (name, value))
            with open(bodyf, "wb") as out:
                out.write(body)
            command = ["bash", self.server.tools, "--rig-model-call", provider, self.command, rest, "--header-file", heads, "--body-file", bodyf]
            process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, stdin=subprocess.DEVNULL)
            try:
                first = process.stdout.readline().decode("utf-8", "replace").strip()
                if not first.startswith("STATUS "):
                    process.wait()
                    said = process.stderr.read().decode("utf-8", "replace").strip() or ("the call ended with %s" % process.returncode)
                    code = 403 if re.search(r"REFUSED (tier|grant|not-listed|unauthenticated|unreadable|revoked|refused)", said) else 502
                    return self.reply(code, said)
                status = int(first.split()[1])
                pairs = []
                while True:
                    line = process.stdout.readline().decode("utf-8", "replace").rstrip("\n")
                    if line == "":
                        break
                    if line.startswith("H ") and ": " in line:
                        pairs.append(line[2:].split(": ", 1))
                self.send_response(status)
                for name, value in pairs:
                    if name.lower() not in ("content-length", "transfer-encoding", "connection"):
                        self.send_header(name, value)
                self.send_header("Transfer-Encoding", "chunked")
                self.send_header("Connection", "close")
                self.end_headers()
                while True:
                    piece = process.stdout.read1(65536)
                    if not piece:
                        break
                    self.wfile.write(b"%x\r\n" % len(piece) + piece + b"\r\n")
                    self.wfile.flush()
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
                self.close_connection = True
            except (BrokenPipeError, ConnectionResetError):
                self.close_connection = True
            finally:
                if process.poll() is None:
                    process.kill()
                process.wait()

    do_GET = proxy
    do_POST = proxy
    do_DELETE = proxy
    do_PUT = proxy
    do_PATCH = proxy


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=0)
    parser.add_argument("--token", required=True)
    parser.add_argument("--tools", required=True)
    parser.add_argument("--scratch", required=True)
    args = parser.parse_args()
    server = Server(("127.0.0.1", args.port), Handler)
    server.token = args.token
    server.tools = args.tools
    server.scratch = args.scratch
    sys.stdout.write("LISTENING %d\n" % server.server_address[1])
    sys.stdout.flush()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


main()
