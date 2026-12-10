## Takes the screen's file. Gives, for a settings line that offers a path as its choices, the lines `cells=`, `title=`, `titleUnset=`,
## `takes=` and `formChoices=` as the screen's functions write them, with one location registered for the path.
import importlib.util, sys
screenSpec = importlib.util.spec_from_file_location("LocalManagerScreen", sys.argv[1])
screenModule = importlib.util.module_from_spec(screenSpec) ; screenSpec.loader.exec_module(screenModule)
screenState = screenModule.ManagerState("")
screenState.rows["places"] = [{"place": {"path": "/rig/ws-myx-devops", "key": "ws-myx-devops"}}]
screenState.placed = None
placeText = lambda pathText: screenModule.placedLine(screenState, pathText)[0]
originChoices = [("", "<default> (own .local)"), ("/rig/ws-myx-devops/source", "ws-myx-devops (source)"), ("/rig/elsewhere/source", "elsewhere (source)")]
originLine = {"subject": "console", "group": "origin", "key": "MDLT_CONSOLE_ORIGIN", "state": "set", "value": "/rig/ws-myx-devops/source", "label": "Console Tooling Origin",
              "description": "", "change": "yes", "kind": "choice", "scope": "workspace", "source": "workspace", "where": "", "choices": originChoices, "range": None}
unsetLine = dict(originLine, key="MDLT_CONSOLE_DETAIL", label="Console Verbosity", value="", choices=[("", "<default> (none)"), ("true", "true (track)")])
tableHeads, tableRows, tableKinds, tableLooks = screenModule.digestTable("console", [originLine, unsetLine], False, placeText)
print("cells=%s" % "|".join(tableRow[1] for tableRow in tableRows))
print("title=%s" % screenModule.settingLines(originLine, 100, placeText)[0])
print("titleUnset=%s" % screenModule.settingLines(unsetLine, 100, placeText)[0])
takesLines = [paneText for paneText in screenModule.settingLines(originLine, 200, placeText) if "takes" in paneText]
print("takes=%s" % " ".join(takesLines[0].split()))
print("formChoices=%s" % ",".join(choiceLabel for choiceValue, choiceLabel in originLine["choices"]))
