#!/usr/bin/env python3
##
## AgentsRigWebSocketCarrier.py -- the client end of the WebSocket carrier of the rig link, as a command with standard input and output, as `ssh` is: a line on standard input is one text message to the rig, and a message
## of the rig is one line on standard output. The resident holder starts it as it starts `ssh`, so the proof and every frame are the same. `--url <wss://host[:port]/path>`; words after `--` are the holder’s and are ignored.
## A ping goes to the rig every 25 seconds. It ends when standard input ends (the link says bye and closes) or the connection ends, rc 0 then, and rc 255 with one line on standard error where it could not connect.
##

import argparse
import sys
import threading

import AgentsRigWebSocket

PING_SECONDS = 25

argParser = argparse.ArgumentParser()
argParser.add_argument("--url", required=True)
parsedArgs, restArgs = argParser.parse_known_args()
try:
    webSocket = AgentsRigWebSocket.connectClient(parsedArgs.url)
except (OSError, RuntimeError) as connectError:
    sys.stderr.write("websocket: could not connect to %s: %s\n" % (parsedArgs.url, connectError))
    sys.exit(255)
stopEvent = threading.Event()


def pingLoop():
    while not stopEvent.wait(PING_SECONDS):
        try:
            webSocket.sendPing()
        except OSError:
            return


def sendLoop():
    try:
        for inputLine in sys.stdin.buffer:
            webSocket.sendText(inputLine.decode("utf-8", "replace").rstrip("\r\n"))
    except OSError:
        pass
    stopEvent.set()
    webSocket.close()


threading.Thread(target=pingLoop, daemon=True).start()
threading.Thread(target=sendLoop, daemon=True).start()
while True:
    messageText = webSocket.receiveMessage()
    if messageText is None or "\n" in messageText or "\r" in messageText:
        break
    sys.stdout.write(messageText + "\n")
    sys.stdout.flush()
stopEvent.set()
webSocket.close()
