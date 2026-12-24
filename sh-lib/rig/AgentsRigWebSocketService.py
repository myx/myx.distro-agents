#!/usr/bin/env python3
##
## AgentsRigWebSocketService.py -- the rig’s end of the WebSocket carrier: it listens on the loopback or on a unix socket (the rig opens no port of its own: the web server of the host passes the upgrade on, and ends TLS),
## and each connection that upgrades on the path is one link: a child `DistroAgentsTools.fn.sh --intern-rig-gateway --stdio --rig-name <name>`, the same helper the SSH carrier runs, with a message as one line on its
## standard input and a line of its standard output as one message. The proof is in the frames, so this service decides nothing. It pings every 30 seconds. `--listen <host:port|unix:/path> --path <path> --tools <tool> --rig-name <name>`.
## The port is printed as `LISTENING <port>` once it listens. Ends at a signal. Standard library only.
##

import argparse
import os
import signal
import socket
import subprocess
import sys
import threading

import AgentsRigWebSocket

PING_SECONDS = 30
HANDSHAKE_SECONDS = 10
READY_SECONDS = 60
IDLE_SECONDS = 120
MAX_LINKS = 64

argParser = argparse.ArgumentParser()
for optionName in ("--listen", "--path", "--tools", "--rig-name"):
    argParser.add_argument(optionName, required=True)
argParser.add_argument("--allow-origin", action="append", default=[])
parsedArgs = argParser.parse_args()


linkSlots = threading.BoundedSemaphore(MAX_LINKS)


def serveConnection(clientSocket):
    ## a slow handshake, a link that proves nothing and a link that is silent for long are each ended: the proof is in the frames, so an open link is nobody’s yet
    if not linkSlots.acquire(blocking=False):
        clientSocket.close()
        return
    try:
        clientSocket.settimeout(HANDSHAKE_SECONDS)
        webSocket = AgentsRigWebSocket.acceptServer(clientSocket, parsedArgs.path, parsedArgs.allow_origin)
        if webSocket is None:
            clientSocket.close()
            return
        clientSocket.settimeout(IDLE_SECONDS)
        serveLink(webSocket)
    finally:
        linkSlots.release()


def serveLink(webSocket):
    gatewayProcess = subprocess.Popen(["bash", parsedArgs.tools, "--intern-rig-gateway", "--stdio", "--rig-name", parsedArgs.rig_name],
                                      stdin=subprocess.PIPE, stdout=subprocess.PIPE, start_new_session=True, env=dict(os.environ))
    stopEvent = threading.Event()
    readyEvent = threading.Event()

    def readyWatch():
        if not readyEvent.wait(READY_SECONDS):
            webSocket.close()

    def pingLoop():
        while not stopEvent.wait(PING_SECONDS):
            try:
                webSocket.sendPing()
            except OSError:
                return

    def pumpOut():
        try:
            for outLine in gatewayProcess.stdout:
                if b'"frameOp":"ready"' in outLine:
                    readyEvent.set()
                webSocket.sendText(outLine.decode("utf-8", "replace").rstrip("\r\n"))
        except OSError:
            pass
        stopEvent.set()
        webSocket.close()

    threading.Thread(target=pingLoop, daemon=True).start()
    threading.Thread(target=readyWatch, daemon=True).start()
    outThread = threading.Thread(target=pumpOut, daemon=True)
    outThread.start()
    try:
        while True:
            messageText = webSocket.receiveMessage()
            if messageText is None or "\n" in messageText or "\r" in messageText:
                break
            gatewayProcess.stdin.write(messageText.encode("utf-8") + b"\n")
            gatewayProcess.stdin.flush()
    except (OSError, ValueError):
        pass
    try:
        gatewayProcess.stdin.close()
    except OSError:
        pass
    try:
        gatewayProcess.wait(timeout=10)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(gatewayProcess.pid, signal.SIGTERM)
        except OSError:
            pass
        gatewayProcess.wait()
    outThread.join(timeout=5)
    stopEvent.set()
    webSocket.close()


if parsedArgs.listen.startswith("unix:"):
    socketPath = parsedArgs.listen[5:]
    if os.path.exists(socketPath):
        os.unlink(socketPath)
    listenSocket = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    listenSocket.bind(socketPath)
    os.chmod(socketPath, 0o600)
    print("LISTENING unix:%s" % socketPath, flush=True)
else:
    hostName, _, portText = parsedArgs.listen.rpartition(":")
    if hostName not in ("127.0.0.1", "localhost", "::1"):
        sys.stderr.write("websocket service: it listens on the loopback or a unix socket only, and the host of the web server passes the upgrade on\n")
        sys.exit(2)
    listenSocket = socket.socket(socket.AF_INET6 if hostName == "::1" else socket.AF_INET, socket.SOCK_STREAM)
    listenSocket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    listenSocket.bind((hostName, int(portText)))
    print("LISTENING %d" % listenSocket.getsockname()[1], flush=True)
listenSocket.listen(16)
signal.signal(signal.SIGTERM, lambda signalNumber, stackFrame: os._exit(0))
while True:
    acceptedSocket, _ = listenSocket.accept()
    threading.Thread(target=serveConnection, args=(acceptedSocket,), daemon=True).start()
