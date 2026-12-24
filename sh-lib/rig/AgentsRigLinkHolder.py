#!/usr/bin/env python3
##
## AgentsRigLinkHolder.py -- the resident end of a rig client’s link: one carrier (`ssh`) to the team rig, one key proof, and every request of the workspace as frames on it.
## A caller makes a request folder under <dir>/req with the pipes `in` and `out`, and writes its folder name to the pipe <dir>/control. The holder gives the frame from `in` a requestId, sends it, and writes the frames of the answer to `out`.
## A frame `listen` opens the loopback listener of the model proxy for as long as `in` stays open: its requests go to the rig as `http` frames, with no process and no file for a request.
## After a loss of the carrier it connects again with a growing wait and proves again. A refused or revoked key ends it. Standard library only.
##

import argparse
import http.server
import json
import os
import queue
import random
import re
import signal
import socketserver
import subprocess
import sys
import threading
import time

argParser = argparse.ArgumentParser()
argParser.add_argument("--tools", required=True)
argParser.add_argument("--rig-name", required=True)
argParser.add_argument("--key", required=True)
argParser.add_argument("--dir", required=True)
argParser.add_argument("--idle", type=int, default=900)
argParser.add_argument("--seconds", type=int, default=30)
argParser.add_argument("--stream-seconds", type=int, default=700)
argParser.add_argument("carrierWords", nargs=argparse.REMAINDER)
parsedArgs = argParser.parse_args()
carrierWords = parsedArgs.carrierWords[1:] if parsedArgs.carrierWords[:1] == ["--"] else parsedArgs.carrierWords
CLOSING_OPS = ("end", "result", "denied", "synced")
SKIP_HEADERS = {"connection", "keep-alive", "proxy-authenticate", "proxy-authorization", "te", "trailers", "transfer-encoding", "upgrade", "content-length", "host", "x-api-key", "authorization"}
BODY_LIMIT = 8 * 1024 * 1024
sendLock = threading.Lock()
pendingLock = threading.Lock()
pendingMap = {}
connectedEvent = threading.Event()
timeoutFlag = threading.Event()
carrierProcess = None
requestCount = 0
startStamp = str(int(time.time()))
lastActive = time.time()
listenerCount = 0


class RefusedError(Exception):
    pass


class LostError(Exception):
    pass


def setState(stateText):
    statePath = os.path.join(parsedArgs.dir, "state")
    with open(statePath + ".next", "w") as stateFile:
        stateFile.write(stateText + "\n")
    os.replace(statePath + ".next", statePath)


def endHolder(exitCode):
    if carrierProcess is not None and carrierProcess.poll() is None:
        carrierProcess.kill()
    for removeName in ("holder.pid", "control"):
        try:
            os.unlink(os.path.join(parsedArgs.dir, removeName))
        except OSError:
            pass
    os._exit(exitCode)


def readFrame():
    frameLine = carrierProcess.stdout.readline()
    if not frameLine:
        raise LostError()
    return json.loads(frameLine)


def sendFrame(frameData):
    sendLine(json.dumps(frameData, separators=(",", ":")).encode() + b"\n")


def sendLine(frameBytes):
    with sendLock:
        try:
            carrierProcess.stdin.write(frameBytes)
            carrierProcess.stdin.flush()
        except (OSError, ValueError):
            raise LostError()


def failPending(refuseCode):
    failLine = ('{"frameOp":"denied","refuseCode":"%s"}\n' % refuseCode).encode()
    with pendingLock:
        for pendingQueue in pendingMap.values():
            pendingQueue.put(failLine)


def handshakeTimeout():
    timeoutFlag.set()
    carrierProcess.kill()


def connectCarrier():
    global carrierProcess
    carrierProcess = subprocess.Popen(carrierWords, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(os.path.join(parsedArgs.dir, "carrier.err"), "wb"))
    watchTimer = threading.Timer(parsedArgs.seconds, handshakeTimeout)
    watchTimer.start()
    try:
        fingerprintText = subprocess.run(["ssh-keygen", "-l", "-f", parsedArgs.key + ".pub"], capture_output=True, text=True).stdout.split()[1]
        sendFrame({"frameOp": "hello", "protocolVersion": 1, "keyFingerprint": fingerprintText, "multiplexMode": 1})
        challengeData = readFrame()
        if challengeData.get("frameOp") != "challenge":
            raise RefusedError(str(challengeData.get("refuseCode") or "refused"))
        signText = subprocess.run(["bash", parsedArgs.tools, "--intern-rig-sign", challengeData["sessionId"], challengeData["proofNonce"], parsedArgs.rig_name], capture_output=True, text=True).stdout.rstrip("\n")
        sendFrame({"frameOp": "prove", "proofSignature": signText})
        readyData = readFrame()
    finally:
        watchTimer.cancel()
    if readyData.get("frameOp") != "ready":
        raise RefusedError("revoked" if readyData.get("frameOp") == "revoked" else "refused")
    return readyData


def runConnection():
    attemptCount = 0
    everConnected = False
    while True:
        try:
            readyData = connectCarrier()
            attemptCount = 0
            everConnected = True
            setState("connected %s %d" % (readyData.get("clientId"), carrierProcess.pid))
            connectedEvent.set()
            for frameLine in carrierProcess.stdout:
                try:
                    requestId = json.loads(frameLine).get("requestId")
                except ValueError:
                    continue
                with pendingLock:
                    answerQueue = pendingMap.get(requestId)
                if answerQueue is not None:
                    answerQueue.put(frameLine)
        except RefusedError as refusedError:
            setState("down %s" % refusedError)
            endHolder(1)
        except (LostError, OSError, ValueError, KeyError, IndexError):
            if not everConnected:
                if timeoutFlag.is_set():
                    setState("down timeout %d" % parsedArgs.seconds)
                else:
                    with open(os.path.join(parsedArgs.dir, "carrier.err")) as errFile:
                        errText = (errFile.readline().strip() or "the carrier ended")
                    setState("down unreachable %s" % errText)
                endHolder(1)
        connectedEvent.clear()
        failPending("unreachable")
        setState("connecting")
        if carrierProcess is not None and carrierProcess.poll() is None:
            carrierProcess.kill()
        time.sleep(min(30, 2 ** attemptCount) + random.random())
        attemptCount += 1


def startRequest(frameData):
    global requestCount
    if not connectedEvent.wait(30):
        return None, None
    with pendingLock:
        requestCount += 1
        requestId = "%s-%d" % (startStamp, requestCount)
        answerQueue = queue.Queue()
        pendingMap[requestId] = answerQueue
    frameData["requestId"] = requestId
    try:
        sendFrame(frameData)
    except LostError:
        endRequest(requestId)
        return None, None
    return requestId, answerQueue


def endRequest(requestId):
    with pendingLock:
        pendingMap.pop(requestId, None)


class ProxyHandler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "AgentsRigLinkHolder"

    def log_message(self, formatText, *formatArgs):
        sys.stderr.write("%s\n" % (formatText % formatArgs))

    def sendReply(self, replyCode, replyText):
        replyData = (replyText + "\n").encode("utf-8")
        self.send_response(replyCode)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(replyData)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(replyData)
        self.close_connection = True

    def handleProxy(self):
        global lastActive
        lastActive = time.time()
        hostText = (self.headers.get("Host") or "").lower()
        if hostText not in ("127.0.0.1:%d" % self.server.server_address[1], "localhost:%d" % self.server.server_address[1]):
            return self.sendReply(403, "REFUSED host: this listener answers the loopback only")
        if self.command not in ("GET", "POST"):
            return self.sendReply(405, "REFUSED method: GET or POST")
        givenToken = self.headers.get("x-api-key") or ""
        authText = self.headers.get("authorization") or ""
        if authText.lower().startswith("bearer "):
            givenToken = givenToken or authText[7:].strip()
        if givenToken == "" or givenToken != self.server.token:
            return self.sendReply(401, "REFUSED token: the credential header is the token of this listener, in .local/agents/rig-client/proxy.token")
        pathMatch = re.match(r"^/([a-z0-9-]+)(/.*)$", self.path)
        if not pathMatch:
            return self.sendReply(404, "REFUSED path: /<provider>/<path>")
        bodySize = int(self.headers.get("Content-Length") or 0)
        if bodySize < 0 or bodySize > BODY_LIMIT:
            return self.sendReply(413, "REFUSED size: the body is at most %d bytes" % BODY_LIMIT)
        bodyBytes = self.rfile.read(bodySize) if bodySize else b""
        headerLines = ["%s: %s" % (headerName, headerValue) for headerName, headerValue in self.headers.items()
                       if headerName.lower() not in SKIP_HEADERS and "\n" not in headerValue and "\r" not in headerValue]
        requestId, answerQueue = startRequest({"frameOp": "http", "providerName": pathMatch.group(1), "httpMethod": self.command, "requestPath": pathMatch.group(2),
                                               "headerLines": headerLines, "bodyText": bodyBytes.decode("utf-8", "replace")})
        if requestId is None:
            return self.sendReply(502, "REFUSED unreachable: the team rig could not be reached")
        headSent = False
        try:
            while True:
                answerData = json.loads(answerQueue.get(timeout=parsedArgs.stream_seconds))
                lastActive = time.time()
                answerOp = answerData.get("frameOp")
                if answerOp == "head" and not headSent:
                    self.send_response(int(answerData["httpStatus"]))
                    for headerLine in answerData.get("headerText", "").split("\n"):
                        if ": " in headerLine and headerLine.split(": ", 1)[0].lower() not in ("content-length", "transfer-encoding", "connection"):
                            self.send_header(*headerLine.split(": ", 1))
                    self.send_header("Transfer-Encoding", "chunked")
                    self.send_header("Connection", "close")
                    self.end_headers()
                    headSent = True
                elif answerOp == "chunk" and headSent:
                    chunkBytes = answerData["chunkData"].encode("utf-8")
                    self.wfile.write(b"%x\r\n" % len(chunkBytes) + chunkBytes + b"\r\n")
                    self.wfile.flush()
                elif answerOp == "end":
                    if headSent and answerData.get("returnCode") == 0:
                        self.wfile.write(b"0\r\n\r\n")
                        self.wfile.flush()
                    elif not headSent:
                        self.sendReply(502, "the call ended with %s" % answerData.get("returnCode"))
                    break
                elif answerOp == "denied":
                    if not headSent:
                        refuseCode = answerData.get("refuseCode", "refused")
                        self.sendReply({"limit": 429, "unreachable": 502}.get(refuseCode, 403), "REFUSED %s %s" % (refuseCode, answerData.get("refuseDetail", "")))
                    break
        except (BrokenPipeError, ConnectionResetError, queue.Empty):
            pass
        finally:
            endRequest(requestId)
            self.close_connection = True

    do_GET = handleProxy
    do_POST = handleProxy
    do_DELETE = handleProxy
    do_PUT = handleProxy
    do_PATCH = handleProxy


class ProxyServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True


def handleRequest(requestDir):
    global lastActive, listenerCount
    requestId = None
    try:
        with open(os.path.join(requestDir, "in"), "rb") as inFile:
            with open(os.path.join(requestDir, "out"), "wb") as outFile:
                try:
                    frameLine = inFile.readline()
                    lastActive = time.time()
                    try:
                        frameData = json.loads(frameLine)
                        frameOp = frameData["frameOp"]
                    except (ValueError, KeyError, TypeError):
                        outFile.write(b'{"frameOp":"denied","refuseCode":"not-listed"}\n')
                        return
                    if frameOp == "bye":
                        return
                    if frameOp == "listen":
                        proxyServer = ProxyServer(("127.0.0.1", int(frameData.get("portNumber", 0))), ProxyHandler)
                        proxyServer.token = frameData["token"]
                        outFile.write(('{"frameOp":"listening","portNumber":%d}\n' % proxyServer.server_address[1]).encode())
                        outFile.flush()
                        listenerCount += 1
                        threading.Thread(target=proxyServer.serve_forever, daemon=True).start()
                        inFile.read()
                        proxyServer.shutdown()
                        proxyServer.server_close()
                        listenerCount -= 1
                        return
                    requestId, answerQueue = startRequest(frameData)
                    if requestId is None:
                        outFile.write(b'{"frameOp":"denied","refuseCode":"unreachable"}\n')
                        return
                    while True:
                        answerLine = answerQueue.get()
                        outFile.write(answerLine)
                        outFile.flush()
                        lastActive = time.time()
                        try:
                            if json.loads(answerLine).get("frameOp") in CLOSING_OPS:
                                return
                        except ValueError:
                            return
                finally:
                    outFile.close()
                    inFile.read()
    except (OSError, ValueError):
        pass
    finally:
        if requestId is not None:
            endRequest(requestId)


def watchIdle():
    while True:
        time.sleep(5)
        if not os.path.isdir(parsedArgs.dir):
            os._exit(0)
        with pendingLock:
            busyCount = len(pendingMap)
        if busyCount == 0 and listenerCount == 0 and time.time() - lastActive > parsedArgs.idle:
            setState("stopped idle")
            endHolder(0)


signal.signal(signal.SIGTERM, lambda signalNumber, signalFrame: (setState("stopped"), endHolder(0)))
with open(os.path.join(parsedArgs.dir, "holder.pid"), "w") as pidFile:
    pidFile.write("%d\n" % os.getpid())
setState("connecting")
threading.Thread(target=runConnection, daemon=True).start()
threading.Thread(target=watchIdle, daemon=True).start()
controlFile = os.fdopen(os.open(os.path.join(parsedArgs.dir, "control"), os.O_RDWR), "rb")
for controlLine in controlFile:
    requestDir = controlLine.decode().strip()
    if requestDir.startswith(os.path.join(parsedArgs.dir, "req") + os.sep):
        threading.Thread(target=handleRequest, args=(requestDir,), daemon=True).start()
