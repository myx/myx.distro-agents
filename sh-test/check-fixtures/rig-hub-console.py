#!/usr/bin/env python3
## rig-hub-console.py <state folder> <frame file> -- stands in for the service of the Hub at its console socket: answers each command with its frame in that file, a JSON object of a frame for each command.
## Each frame it is asked is a line in `<frame file>.asked`. It serves until it is ended.

import json
import os
import socketserver
import sys

frameFile = os.path.abspath(sys.argv[2])
os.chdir(sys.argv[1])


class ConsoleAnswer(socketserver.StreamRequestHandler):
    def handle(self):
        askedFrame = json.loads(self.rfile.readline())
        with open(frameFile + ".asked", "a", encoding="utf-8") as askedStream:
            askedStream.write("%s %s %s\n" % (askedFrame["account"], askedFrame["command"], json.dumps(askedFrame["arguments"])))
        with open(frameFile, encoding="utf-8") as frameStream:
            self.wfile.write(json.dumps(json.load(frameStream)[askedFrame["command"]]).encode("utf-8") + b"\n")


socketserver.UnixStreamServer("console.sock", ConsoleAnswer).serve_forever()
