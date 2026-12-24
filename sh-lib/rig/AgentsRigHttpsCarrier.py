#!/usr/bin/env python3
##
## AgentsRigHttpsCarrier.py -- the client end of the HTTPS carrier of the rig link, as a command with standard input and output, as `ssh` is: a line on standard input goes to the rig at once, and a frame of the rig is
## one line on standard output. The resident holder starts it as it starts `ssh`, so the proof and every frame are the same. `--url <https://host[:port]/path>` (`http://` on the loopback only); words after `--` are the holder’s.
## One thread posts the lines of standard input, one at a time, and one thread polls: a request that waits up to 20 seconds for the rig’s frames and is asked again at once. The rig opens the link at the first post and says its
## handle. A link the rig no longer knows (410), or one it closed, ends this command, rc 0 then, and rc 255 with one line on standard error where it could not connect. Standard library only.
##

import argparse
import http.client
import sys
import threading
from urllib.parse import urlparse

POLL_SECONDS = 20

argParser = argparse.ArgumentParser()
argParser.add_argument("--url", required=True)
parsedArgs, restArgs = argParser.parse_known_args()
urlParts = urlparse(parsedArgs.url)
if urlParts.scheme not in ("http", "https") or not urlParts.hostname or (urlParts.scheme == "http" and urlParts.hostname not in ("127.0.0.1", "localhost", "::1")):
    sys.stderr.write("https: the URL is https://host[:port]/path, or http:// on the loopback only: %s\n" % parsedArgs.url)
    sys.exit(255)
requestPath = urlParts.path or "/"
handleLock = threading.Condition()
linkHandle = ""
isEnded = threading.Event()


def newConnection(timeoutSeconds):
    connectionClass = http.client.HTTPSConnection if urlParts.scheme == "https" else http.client.HTTPConnection
    return connectionClass(urlParts.hostname, urlParts.port, timeout=timeoutSeconds)


def exchange(connection, bodyBytes, extraHeaders):
    requestHeaders = {"Content-Type": "text/plain; charset=utf-8", "Content-Length": str(len(bodyBytes))}
    requestHeaders.update(extraHeaders)
    with handleLock:
        if linkHandle:
            requestHeaders["X-Rig-Handle"] = linkHandle
    connection.request("POST", requestPath, body=bodyBytes, headers=requestHeaders)
    answer = connection.getresponse()
    answerBytes = answer.read()
    return answer, answerBytes


def postLoop():
    global linkHandle
    connection = newConnection(60)
    try:
        for inputLine in sys.stdin.buffer:
            answer, answerBytes = exchange(connection, inputLine.rstrip(b"\r\n") + b"\n", {})
            if answer.status == 410:
                break
            if answer.status >= 300 and answer.status != 204:
                sys.stderr.write("https: the rig answered %d\n" % answer.status)
                break
            with handleLock:
                if not linkHandle and answer.getheader("X-Rig-Handle"):
                    linkHandle = answer.getheader("X-Rig-Handle")
                    handleLock.notify_all()
        else:
            if linkHandle:
                exchange(connection, b"", {"X-Rig-Close": "1"})
    except (OSError, http.client.HTTPException) as postError:
        sys.stderr.write("https: could not reach the rig: %s\n" % postError)
    isEnded.set()
    with handleLock:
        handleLock.notify_all()


def pollLoop():
    connection = newConnection(POLL_SECONDS + 20)
    with handleLock:
        while not linkHandle and not isEnded.is_set():
            handleLock.wait(1)
    try:
        while not isEnded.is_set():
            answer, answerBytes = exchange(connection, b"", {"X-Rig-Poll": "1", "X-Rig-Wait": str(POLL_SECONDS)})
            if answer.status == 200:
                sys.stdout.write(answerBytes.decode("utf-8", "replace"))
                sys.stdout.flush()
            elif answer.status not in (204,):
                break
            if answer.getheader("X-Rig-Closed") == "1":
                break
    except (OSError, http.client.HTTPException):
        pass
    isEnded.set()


threading.Thread(target=postLoop, daemon=True).start()
pollThread = threading.Thread(target=pollLoop, daemon=True)
pollThread.start()
isEnded.wait()
pollThread.join(timeout=2)
