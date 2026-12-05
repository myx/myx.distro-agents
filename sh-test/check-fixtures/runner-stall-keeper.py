#!/usr/bin/env python3
## runner-stall-keeper.py <run folder> -- what the run folder of sh-test/AgentsRunTests.sh holds now, on one line:
## the time of its newest entry, how many entries it has, how many of them are receipts, and how many tests have
## started and have no receipt yet. The watch compares two of these lines and nothing else. Ends 1 where the folder
## cannot be read.
##
## tests.list IS NOT COUNTED (owner 2026-11-21): the yield touches it as it waits, to keep the watch quiet, so it
## changes whether a run is at work or wedged. Counting it made a run that stood still for 21 h 50 m look alive.
## A test at work moves its own .log, and a test that ends writes its receipt, so both show here without it.
import os
import sys

folder = sys.argv[1] if len(sys.argv) > 1 else ""
try:
    names = os.listdir(folder)
except OSError:
    sys.exit(1)
newest = entries = receipts = started = 0
for name in names:
    if name == "tests.list":
        continue
    try:
        modified = os.stat(os.path.join(folder, name)).st_mtime
    except OSError:
        continue
    entries += 1
    if name.endswith(".receipt"):
        receipts += 1
    newest = max(newest, int(modified))
for name in names:
    if not name.endswith(".log"):
        continue
    if os.path.exists(os.path.join(folder, name[: -len(".log")] + ".receipt")):
        continue
    started += 1
print("%d %d %d %d" % (newest, entries, receipts, started))
