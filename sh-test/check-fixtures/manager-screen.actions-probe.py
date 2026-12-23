#!/usr/bin/env python3
##
## manager-screen.actions-probe.py -- the action commands of the loaded manager screen and
## whether every action has a handler. Args: <driver.py> <screen.py>. Prints actions=<count>,
## missing=<names>, and a control that plants no-such-action to show the audit catches one.
##
import importlib.util
import sys

driverFile, screenFile = sys.argv[1:3]
loadSpec = importlib.util.spec_from_file_location("rigdriver", driverFile)
screenDriver = importlib.util.module_from_spec(loadSpec)
loadSpec.loader.exec_module(screenDriver)
screenModule = screenDriver.loadScreen(screenFile)
actionNames = sorted(set(commandItem["does"][1] for commandItem in screenModule.COMMANDS if commandItem.get("does", (None,))[0] == "action"))
missingNames = [actionName for actionName in actionNames if actionName not in screenModule.ACTION_HANDLERS]
controlNames = [actionName for actionName in actionNames + ["no-such-action"] if actionName not in screenModule.ACTION_HANDLERS]
print("actionCount=%d" % len(actionNames))
print("missingHandlers=%s" % ",".join(missingNames))
print("controlHandlers=%s" % ",".join(controlNames))
