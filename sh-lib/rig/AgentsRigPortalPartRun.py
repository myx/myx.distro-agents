#!/usr/bin/env python3
## AgentsRigPortalPartRun.py <seconds> <part.sh> <call> <tier held> -- runs the program of a part within its limits, for AgentsRigPortalPartCall.exec.include. Its stdin, its answer and its exit status pass through.
## The program gets the settings of KEPT_SETTINGS alone. No end within the seconds, or an answer of more than ANSWER_BYTES, is a fault: exit 2, no answer, and the reason in the last line of stderr.
## Of its error text the last ERROR_BYTES are kept, because its last line is the reason of a refusal.
## It runs in a process group of its own, which ends whole at a fault, and when this program is ended by a signal.

import os
import selectors
import signal
import subprocess
import sys
import time

ANSWER_BYTES = 4194304
ERROR_BYTES = 16384
## the short list, that of KEPT_SETTINGS of myx.distro-source SourceRunner.py
KEPT_SETTINGS = ("PATH", "HOME", "USER", "LOGNAME", "SHELL", "TMPDIR", "LANG", "LC_ALL", "MMDAPP", "MDLT_ORIGIN")

answerBytes = bytearray()
errorBytes = bytearray()


def sayErrors():
    ## the cut may fall inside a character
    sys.stderr.write(errorBytes[-ERROR_BYTES:].decode("utf-8", "replace"))


def endPart(faultText):
    ## once the program was waited for, its number may be that of another one. A group where only the ended program itself is left refuses the signal
    if partRun.returncode is None:
        try:
            os.killpg(partRun.pid, signal.SIGKILL)
        except OSError:
            pass
    sayErrors()
    sys.stderr.write("\n%s\n" % faultText)
    sys.exit(2)


## a signal that comes during the start waits for its end, so no program is left behind. The program itself starts with none held back
endSignals = (signal.SIGTERM, signal.SIGINT, signal.SIGHUP)
signal.pthread_sigmask(signal.SIG_BLOCK, endSignals)
for endSignal in endSignals:
    signal.signal(endSignal, lambda signalNumber, stackFrame: endPart("the call was ended"))
endTime = time.monotonic() + int(sys.argv[1])
partRun = subprocess.Popen(["bash"] + sys.argv[2:], stdout=subprocess.PIPE, stderr=subprocess.PIPE, start_new_session=True,
                           preexec_fn=lambda: signal.pthread_sigmask(signal.SIG_UNBLOCK, endSignals),
                           env={settingName: os.environ[settingName] for settingName in KEPT_SETTINGS if settingName in os.environ})
signal.pthread_sigmask(signal.SIG_UNBLOCK, endSignals)

with selectors.DefaultSelector() as pipeSelector:
    pipeSelector.register(partRun.stdout, selectors.EVENT_READ, answerBytes)
    pipeSelector.register(partRun.stderr, selectors.EVENT_READ, errorBytes)
    while pipeSelector.get_map():
        if time.monotonic() >= endTime:
            endPart("the part gave no answer in %s seconds" % sys.argv[1])
        for readyPipe, readyEvents in pipeSelector.select(endTime - time.monotonic()):
            pipeBytes = os.read(readyPipe.fd, 65536)
            if not pipeBytes:
                pipeSelector.unregister(readyPipe.fileobj)
            readyPipe.data.extend(pipeBytes)
        if len(answerBytes) > ANSWER_BYTES:
            endPart("the part answered more than %d bytes" % ANSWER_BYTES)
        del errorBytes[:-ERROR_BYTES]
try:
    partStatus = partRun.wait(max(0, endTime - time.monotonic()))
except subprocess.TimeoutExpired:
    endPart("the part gave no answer in %s seconds" % sys.argv[1])
sayErrors()
## the shell that takes the answer drops a NUL, and what is around it would run together
sys.stdout.buffer.write(answerBytes.replace(b"\0", b" "))
sys.exit(partStatus if partStatus >= 0 else 2)
