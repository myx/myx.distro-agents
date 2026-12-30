## manager-registry.py <screen program> -- what the manager console can do, from the registries its plugins build, for the five apps joined: a row a unit, three fields with a TAB between them: kind, name, the apps that have it.
##   read      an operation that fills a list or a page, with its plain words
##   act       an operation that changes something, with its plain words
##   command   a command of a plugin that names no such operation
##   level     a level of the list that has no operation of its own
import importlib.util
import sys

screenPath = sys.argv[1]
unitApps = {}
for appName in ("agents", "local", "source", "deploy", "remote"):
    sys.argv[1:] = ["--app", appName]
    screenSpec = importlib.util.spec_from_file_location("screen_" + appName, screenPath)
    screenModule = importlib.util.module_from_spec(screenSpec)
    screenSpec.loader.exec_module(screenModule)
    appUnits = set()
    ownLevels = set()
    for unitKind, unitRows in (("read", screenModule.READS), ("act", screenModule.CALLS)):
        for keyName, unitSpec in unitRows.items():
            unitWords = unitSpec.get("operation", ()) if isinstance(unitSpec, dict) else unitSpec or ()
            if unitWords:
                appUnits.add((unitKind, " ".join([unitWords[0]] + [wordText for wordText in unitWords[1:] if wordText[:1] not in "-/{" ])))
                if keyName.startswith("list:"):
                    ownLevels.add(keyName[5:])
    for commandSpec in screenModule.COMMANDS:
        if commandSpec["does"][0] == "action" and not commandSpec.get("calls"):
            appUnits.add(("command", commandSpec["name"]))
    allLevels = [rootId for rootId, rootLabel in screenModule.SECTIONS] + list(screenModule.DERIVED) + [keyName[5:] for keyName in screenModule.READS if keyName.startswith("list:")]
    allLevels += ["/".join([levelPath, fixedRow[0]]) if levelPath else fixedRow[0] for levelPath, levelRows in screenModule.FIXED_ROWS.items() for fixedRow in levelRows if fixedRow[3]]
    appUnits.update(("level", levelPath) for levelPath in allLevels if levelPath not in ownLevels)
    for unitName in appUnits:
        unitApps.setdefault(unitName, []).append(appName)
for unitKind, unitText in sorted(unitApps):
    print("\t".join((unitKind, unitText, ",".join(unitApps[(unitKind, unitText)]))))
