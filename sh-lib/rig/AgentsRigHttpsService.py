#!/usr/bin/env python3
##
## AgentsRigHttpsService.py -- the rig’s end of the HTTPS carrier: it listens on the loopback (the rig opens no port of its own: the web server of the host passes the requests on, and ends TLS). The carrier is stateless
## between requests, so a link is a gateway child kept by the service under an unguessable handle, and the session itself is the record of the rig (the flow lane and the ledger keep what a restart of this service would lose,
## and the client proves itself again and goes on from its cursors). `POST <path>` takes the frames in its body, one a line, and sends them to the gateway of the link; with no `X-Rig-Handle` it opens a link and answers
## the handle in the header of the same name. `POST <path>` with `X-Rig-Poll: 1` holds up to `X-Rig-Wait` seconds (20 by default, 25 at most) for the gateway’s frames and answers them one a line, or 204 with none.
## An unknown handle is 410. Only one poll at a time is served for a link, so the frames keep their order. `--listen <host:port> --path <path> --tools <tool> --rig-name <name>`; `LISTENING <port>` is printed once it listens.
## A link not asked for in 120 seconds, or not `ready` in 60, is ended, and at most 64 are kept. Standard library only.
##

import argparse
import http.server
import os
import queue
import secrets
import signal
import subprocess
import sys
import threading
import time

POLL_DEFAULT_SECONDS = 20
POLL_MAX_SECONDS = 25
IDLE_SECONDS = 120
READY_SECONDS = 60
MAX_LINKS = 64
MAX_BODY_BYTES = 16 * 1024 * 1024

argParser = argparse.ArgumentParser()
for optionName in ("--listen", "--path", "--tools", "--rig-name"):
    argParser.add_argument(optionName, required=True)
parsedArgs = argParser.parse_args()
linkMap = {}
linkLock = threading.Lock()


class Link:
    def __init__(self):
        self.gatewayProcess = subprocess.Popen(["bash", parsedArgs.tools, "--intern-rig-gateway", "--stdio", "--rig-name", parsedArgs.rig_name],
                                               stdin=subprocess.PIPE, stdout=subprocess.PIPE, start_new_session=True, env=dict(os.environ))
        self.outQueue = queue.Queue()
        self.pollLock = threading.Lock()
        self.writeLock = threading.Lock()
        self.openedAt = time.time()
        self.lastAsked = time.time()
        self.isReady = False
        threading.Thread(target=self.readGateway, daemon=True).start()

    def readGateway(self):
        for outLine in self.gatewayProcess.stdout:
            if b'"frameOp":"ready"' in outLine:
                self.isReady = True
            self.outQueue.put(outLine.decode("utf-8", "replace").rstrip("\r\n"))
        self.outQueue.put(None)

    def end(self):
        try:
            self.gatewayProcess.stdin.close()
        except OSError:
            pass
        try:
            os.killpg(self.gatewayProcess.pid, signal.SIGTERM)
        except OSError:
            pass


def reapLinks():
    while True:
        time.sleep(5)
        nowSeconds = time.time()
        with linkLock:
            staleList = [(linkHandle, linkData) for linkHandle, linkData in linkMap.items()
                         if nowSeconds - linkData.lastAsked > IDLE_SECONDS or (not linkData.isReady and nowSeconds - linkData.openedAt > READY_SECONDS)]
            for linkHandle, linkData in staleList:
                del linkMap[linkHandle]
        for linkHandle, linkData in staleList:
            linkData.end()


class ExchangeHandler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, formatText, *formatArgs):
        pass

    def sendAnswer(self, statusCode, bodyBytes=b"", handle=None, closed=False):
        self.send_response(statusCode)
        self.send_header("Content-Length", str(len(bodyBytes)))
        if bodyBytes:
            self.send_header("Content-Type", "text/plain; charset=utf-8")
        if handle:
            self.send_header("X-Rig-Handle", handle)
        if closed:
            self.send_header("X-Rig-Closed", "1")
        self.end_headers()
        if bodyBytes:
            self.wfile.write(bodyBytes)

    def do_POST(self):
        if self.path.split("?")[0] != parsedArgs.path:
            self.sendAnswer(404)
            return
        try:
            bodyLength = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            bodyLength = -1
        if bodyLength < 0 or bodyLength > MAX_BODY_BYTES:
            self.sendAnswer(413)
            return
        bodyBytes = self.rfile.read(bodyLength) if bodyLength else b""
        handle = self.headers.get("X-Rig-Handle", "")
        if handle:
            with linkLock:
                linkData = linkMap.get(handle)
            if linkData is None:
                self.sendAnswer(410)
                return
        else:
            with linkLock:
                if len(linkMap) >= MAX_LINKS:
                    self.sendAnswer(503)
                    return
                handle = secrets.token_hex(16)
                linkData = Link()
                linkMap[handle] = linkData
        linkData.lastAsked = time.time()
        if bodyBytes:
            with linkData.writeLock:
                try:
                    linkData.gatewayProcess.stdin.write(bodyBytes if bodyBytes.endswith(b"\n") else bodyBytes + b"\n")
                    linkData.gatewayProcess.stdin.flush()
                except (OSError, ValueError):
                    pass
        if self.headers.get("X-Rig-Close", "") == "1":
            with linkLock:
                linkMap.pop(handle, None)
            linkData.end()
            self.sendAnswer(204, closed=True)
            return
        if self.headers.get("X-Rig-Poll", "") != "1":
            self.sendAnswer(204, handle=handle)
            return
        try:
            waitSeconds = min(POLL_MAX_SECONDS, max(0, int(self.headers.get("X-Rig-Wait", str(POLL_DEFAULT_SECONDS)))))
        except ValueError:
            waitSeconds = POLL_DEFAULT_SECONDS
        outLines = []
        isClosed = False
        with linkData.pollLock:
            try:
                nextLine = linkData.outQueue.get(timeout=waitSeconds)
                while True:
                    if nextLine is None:
                        isClosed = True
                        break
                    outLines.append(nextLine)
                    nextLine = linkData.outQueue.get(timeout=0.05)
            except queue.Empty:
                pass
        linkData.lastAsked = time.time()
        if isClosed:
            with linkLock:
                linkMap.pop(handle, None)
            linkData.end()
        if not outLines:
            self.sendAnswer(204, handle=handle, closed=isClosed)
            return
        self.sendAnswer(200, ("\n".join(outLines) + "\n").encode("utf-8"), handle=handle, closed=isClosed)


class LinkServer(http.server.ThreadingHTTPServer):
    daemon_threads = True


hostName, _, portText = parsedArgs.listen.rpartition(":")
if hostName not in ("127.0.0.1", "localhost"):
    sys.stderr.write("https service: it listens on the loopback only, and the host of the web server passes the requests on\n")
    sys.exit(2)
linkServer = LinkServer(("127.0.0.1", int(portText)), ExchangeHandler)
print("LISTENING %d" % linkServer.server_address[1], flush=True)
threading.Thread(target=reapLinks, daemon=True).start()
signal.signal(signal.SIGTERM, lambda signalNumber, stackFrame: os._exit(0))
linkServer.serve_forever()
