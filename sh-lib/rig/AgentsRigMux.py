#!/usr/bin/env python3
##
## AgentsRigMux.py -- the rig’s multiplexer for one live session: request frames on standard input, each with a requestId, run at once, each by a child `DistroAgentsTools.fn.sh --intern-rig-handler`.
## The frames a child writes go to standard output as they come, one line at a time. A frame with no requestId is refused. Every MDAT_RIG_STREAM_CHECK_SECONDS (5) each running `http` request is checked again
## with `--intern-rig-recheck`, and one that may no longer go on is ended with a `denied` frame. Ends at `bye` or at the end of standard input. Standard library only.
##

import argparse
import json
import os
import signal
import subprocess
import sys
import tempfile
import threading
import time

argParser = argparse.ArgumentParser()
for optionName in ("--tools", "--session", "--contact", "--client", "--workspace"):
    argParser.add_argument(optionName, required=True)
parsedArgs = argParser.parse_args()
checkSeconds = max(1, int(os.environ.get("MDAT_RIG_STREAM_CHECK_SECONDS", "5") or "5"))
writeLock = threading.Lock()
liveLock = threading.Lock()
liveMap = {}


def sendLine(lineBytes):
    with writeLock:
        sys.stdout.buffer.write(lineBytes if lineBytes.endswith(b"\n") else lineBytes + b"\n")
        sys.stdout.buffer.flush()


def keepFile(fileBytes, fileEnv, childEnv, tempPaths):
    os.makedirs(os.path.join(os.environ["MMDAPP"], ".local", "temp"), exist_ok=True)
    fileDescriptor, filePath = tempfile.mkstemp(prefix="rig-frame.", dir=os.path.join(os.environ["MMDAPP"], ".local", "temp"))
    with os.fdopen(fileDescriptor, "wb") as keptFile:
        keptFile.write(fileBytes)
    childEnv[fileEnv] = filePath
    tempPaths.append(filePath)


def pumpChild(childProcess, tempPaths):
    for outLine in childProcess.stdout:
        sendLine(outLine)
    childProcess.wait()
    for tempPath in tempPaths:
        try:
            os.unlink(tempPath)
        except OSError:
            pass


def stopChild(childProcess):
    try:
        os.killpg(childProcess.pid, signal.SIGTERM)
    except OSError:
        pass


def watchLive():
    while True:
        time.sleep(checkSeconds)
        with liveLock:
            liveList = list(liveMap.items())
        for requestId, (childProcess, pumpThread, frameData) in liveList:
            if childProcess.poll() is not None:
                with liveLock:
                    liveMap.pop(requestId, None)
                continue
            if frameData["frameOp"] != "http":
                continue
            checkResult = subprocess.run(["bash", parsedArgs.tools, "--intern-rig-recheck", parsedArgs.session, parsedArgs.contact, parsedArgs.workspace, "http", str(frameData.get("providerName", ""))],
                                         capture_output=True, text=True)
            if checkResult.returncode != 0:
                stopChild(childProcess)
                pumpThread.join()
                refuseWords = checkResult.stdout.split()
                sendLine(json.dumps({"frameOp": "denied", "requestId": requestId, "refuseCode": refuseWords[0] if refuseWords else "revoked"}, separators=(",", ":")).encode())
                with liveLock:
                    liveMap.pop(requestId, None)


threading.Thread(target=watchLive, daemon=True).start()
for frameLine in sys.stdin.buffer:
    try:
        frameData = json.loads(frameLine)
        frameOp = frameData["frameOp"]
    except (ValueError, KeyError, TypeError):
        sendLine(b'{"frameOp":"denied","refuseCode":"not-listed"}')
        continue
    if frameOp == "bye":
        break
    if not isinstance(frameData.get("requestId"), str) or frameData["requestId"] == "":
        sendLine(b'{"frameOp":"denied","refuseCode":"not-listed"}')
        continue
    childEnv = dict(os.environ)
    tempPaths = []
    if frameOp == "http" and isinstance(frameData.get("bodyText"), str):
        bodyBytes = frameData.pop("bodyText").encode("utf-8", "replace")
        keepFile(bodyBytes, "MDAT_RIG_BODY_FILE", childEnv, tempPaths)
        childEnv["MDAT_RIG_BODY_BYTES"] = str(len(bodyBytes))
    if frameOp == "run":
        callArgs = frameData.pop("callArgs", [])
        if not isinstance(callArgs, list) or len(callArgs) > 64 or not all(isinstance(callArg, str) and "\0" not in callArg for callArg in callArgs):
            sendLine(json.dumps({"frameOp": "denied", "requestId": frameData["requestId"], "refuseCode": "not-listed"}, separators=(",", ":")).encode())
            continue
        keepFile(b"".join(callArg.encode("utf-8", "replace") + b"\0" for callArg in callArgs), "MDAT_RIG_RUN_ARGS_FILE", childEnv, tempPaths)
        keepFile(str(frameData.pop("inputText", "")).encode("utf-8", "replace"), "MDAT_RIG_RUN_INPUT_FILE", childEnv, tempPaths)
    childProcess = subprocess.Popen(
        ["bash", parsedArgs.tools, "--intern-rig-handler", parsedArgs.session, parsedArgs.contact, parsedArgs.client, parsedArgs.workspace],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, start_new_session=True, env=childEnv)
    childProcess.stdin.write(json.dumps(frameData, separators=(",", ":")).encode() + b"\n")
    childProcess.stdin.close()
    pumpThread = threading.Thread(target=pumpChild, args=(childProcess, tempPaths), daemon=True)
    pumpThread.start()
    with liveLock:
        liveMap[frameData["requestId"]] = (childProcess, pumpThread, frameData)

with liveLock:
    liveList = list(liveMap.values())
for childProcess, pumpThread, frameData in liveList:
    if childProcess.poll() is None:
        stopChild(childProcess)
    pumpThread.join()
