##
## AgentsManagerScreen.Tools.py -- the root Tools: the parts that the projects of the workspace bring, each with the answer of its first call, and inside it its described calls. The screen knows no part by its name, and draws what its program answers.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

import json

## ---- the parts, and the calls of each ----

## The frame of `--part-list` as the rows of the root and, under each part, of its described calls. `toolAsks` is what the left window asks for a row: the part and its call, for the call that opens the part and for a read with nothing to fill in.
def toolsLevels(readKey, level, text):
    toolRows = []
    toolLevels = {level: toolRows}
    for toolPart in json.loads(text)["arguments"]["parts"]:
        toolRow = newRow(toolPart["id"], toolPart["name"], "tool", True)
        toolRow["tool"] = toolPart
        toolRow["toolAsks"] = [toolPart["id"], toolPart["start"]] if toolPart["start"] else []
        toolRows.append(toolRow)
        toolLevels[level + "/" + toolPart["id"]] = callRows = []
        for toolCall in toolPart["described"]:
            callRow = newRow(toolCall["call"], toolCall["purpose"], "tool-call")
            callRow["toolCall"] = toolCall
            callRow["toolAsks"] = [toolPart["id"], toolCall["call"]] if toolCall["mode"] == "read" and not any(callField["required"] for callField in toolCall["fields"]) else []
            callRows.append(callRow)
    return toolLevels


ROW_FORMS["tools"] = {"parse": toolsLevels}


def toolsSummary(state, path, row, form):
    toolRows = state.rows.get(levelKey(path))
    if toolRows is None:
        return None
    if not toolRows:
        return [looked("No project of this workspace brings a tool.", BOLD)]
    return tableSummaryLines(state, ("TOOL", "ID", "WHAT IT DOES"),
                             [[toolRow["label"], toolRow["id"], ", ".join(toolCall["purpose"] for toolCall in toolRow["tool"]["described"])] for toolRow in toolRows],
                             ("text", "key", "text"))


## ---- an answer: blocks of the kinds of the library of the Hub ----

## The blocks of the frame of `--part-call`; a program that answered something else is a message in their place.
def parseToolAnswer(text):
    try:
        answerBlocks = json.loads(text)["arguments"]["blocks"]
    except (ValueError, KeyError, TypeError):
        answerBlocks = None
    return answerBlocks if isinstance(answerBlocks, list) else [{"kind": "message", "level": "error", "text": "The tool answered in a form the screen does not know."}]


VIEW_FORMS["tool-answer"] = {"parse": parseToolAnswer, "applies": "always", "fills": "info"}


## A value as the text of a cell or of a fact, by the kind of its field. A value that is a block of its own gives the words of that block.
def toolValueText(state, value, field):
    if value is None:
        return ""
    if isinstance(value, dict) and value.get("kind"):
        return " ".join(" ".join(toolBlockLines(state, value)).split())
    if isinstance(value, list):
        return ", ".join(toolValueText(state, valueItem, field) for valueItem in value)
    valueKind = field.get("kind")
    if valueKind == "password":
        return "******"
    if isinstance(value, bool) or valueKind == "flag":
        return "yes" if value is True else "no"
    if valueKind == "moment" or isinstance(value, dict) and "time" in value:
        valueTime = value["time"] if isinstance(value, dict) else value
        if isinstance(valueTime, str):
            try:
                valueTime = datetime.datetime.fromisoformat(valueTime.replace("Z", "+00:00")).timestamp()
            except ValueError:
                return valueTime
        return time.strftime("%Y-%m-%d %H:%M", time.localtime(valueTime))
    if isinstance(value, dict):
        return "%s (%s)" % (value["name"], value["address"]) if value.get("name") else str(value["address"])
    if valueKind in ("bytes", "period") and isinstance(value, (int, float)):
        return (shortBytes if valueKind == "bytes" else shortSpan)(str(round(value)))
    for fieldOption in field.get("options") or ():
        if isinstance(fieldOption, dict) and str(fieldOption.get("id")) == str(value):
            return str(fieldOption.get("name", value))
    return " ".join(str(value).split())


## The lines of one block. `alone` says that the answer is this block and no other, so its table takes the keys of a table. A kind that is not known gives its text.
def toolBlockLines(state, block, alone=False):
    blockKind = block.get("kind")
    blockLines = [looked(str(block["title"]), BOLD)] if block.get("title") else []
    if blockKind == "table":
        tableColumns = [tableColumn if isinstance(tableColumn, dict) else {"name": tableColumn} for tableColumn in block["columns"]]
        tableRows = []
        for tableRow in block["rows"]:
            tableCells = tableRow.get("cells", tableRow) if isinstance(tableRow, dict) else tableRow
            if isinstance(tableCells, list):
                tableCells = dict(zip((tableColumn["name"] for tableColumn in tableColumns), tableCells))
            tableRows.append([toolValueText(state, tableCells.get(tableColumn["name"]), tableColumn) for tableColumn in tableColumns if not tableColumn.get("hidden")])
        tableHeads = [str(tableColumn.get("label", tableColumn["name"])) for tableColumn in tableColumns if not tableColumn.get("hidden")]
        return blockLines + (tableSummaryLines(state, tableHeads, tableRows) if alone else summaryTable(tableHeads, tableRows, state.viewWidth))
    if blockKind == "record":
        recordFacts = []
        for recordField in block["fields"]:
            if isinstance(recordField, list):
                recordFacts.append((str(recordField[0]), toolValueText(state, recordField[1], {})))
            elif not recordField.get("hidden"):
                recordValue = (block.get("values") or {}).get(recordField["name"])
                recordFacts.append((str(recordField.get("label", recordField["name"])), toolValueText(state, recordField.get("value") if recordValue is None else recordValue, recordField)))
        return blockLines + factLines(recordFacts, state.viewWidth)
    if blockKind == "figures":
        return blockLines + factLines([(str(figureItem["name"]), "%s %s" % (toolValueText(state, figureItem["value"], {}), figureItem.get("note") or ""), stateLook(str(figureItem.get("state")))) for figureItem in block["items"]], state.viewWidth)
    if blockKind == "chart":
        ## the bars go by whole numbers, so an amount below one is counted in thousandths; its label says it as it is
        return blockLines + viewKindLines(state, {"kind": "chart", "names": [chartItem["name"] for chartItem in block["items"]], "values": [chartItem["value"] * 1000 for chartItem in block["items"]],
                                                  "valueLabels": [str(chartItem.get("label", chartItem["value"])) for chartItem in block["items"]]})
    if blockKind == "markdown":
        return blockLines + viewKindLines(state, {"kind": "markdown", "text": block["text"]})
    if blockKind == "select":
        for selectOption in block["options"]:
            blockLines += [looked(str(selectOption["name"]), BOLD)] + toolBlockLines(state, selectOption["block"])
        return blockLines
    if blockKind == "form":
        return blockLines + factLines([("form", str(block.get("name") or block.get("command") or block["call"]))], state.viewWidth)
    if blockKind == "menu":
        return blockLines + factLines([("menu", ", ".join(str(menuItem["name"]) for menuItem in block["items"]))], state.viewWidth)
    blockLook = {"error": LEVEL_BAD, "warn": LEVEL_WARN}.get(block.get("level"))
    for blockText in str(block["text"]).split("\n"):
        blockLines += [looked(blockPiece, blockLook) if blockLook else blockPiece for blockPiece in wrapToCells(blockText, max(10, state.viewWidth - 1))]
    if block.get("detail"):
        blockLines += toolBlockLines(state, block["detail"] if isinstance(block["detail"], dict) else {"text": block["detail"]})
    return blockLines


## What the left window shows of a part and of a call of one: the answer of what it asks, else why none came, else what the call is for and what it takes. A block written wrong says so in its place, and the others stand.
def toolFocus(state, row):
    if row["kind"] == "up":
        return None
    if state.view["info"] is not None:
        shownLines = []
        for focusBlock in state.view["info"]:
            try:
                blockLines = toolBlockLines(state, focusBlock, len(state.view["info"]) == 1)
            except (AttributeError, IndexError, KeyError, TypeError, ValueError):
                blockLines = [looked("This block could not be drawn.", LEVEL_BAD)]
            shownLines += ([""] if shownLines else []) + blockLines
        return shownLines
    if row["toolAsks"]:
        focusFailed = state.failed.get("view:" + viewKeyOf(state))
        return ["%s could not be read: %s" % (row["label"], focusFailed)] if focusFailed else None
    if row["kind"] == "tool":
        return [looked(row["label"], BOLD), ""] + factLines([(toolFeature["title"], ("" if toolFeature["state"] == "open" else "not given: ") + toolFeature["purpose"]) for toolFeature in row["tool"].get("features", ())], state.viewWidth)
    return [looked(row["label"], BOLD), ""] + factLines([(callField["label"], ", ".join([callField["kind"]] + (["required"] if callField["required"] else []) + callField.get("options", []))) for callField in row["toolCall"]["fields"]], state.viewWidth)


## ---- the plugin: `Tools` ----

TOOL_ANSWER_READ = {"operation": ["--part-call"], "extra": "toolAsksWords", "needs": "toolAsks", "rows": "tool-answer", "once": True}


def toolAsksWords(state):
    return selectedRow(state)["toolAsks"]


registerPlugin({
    "name": "tools",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "tools", "label": "Tools", "group": "team"},
    "summaries": {"tools": {"lines": "toolsSummary"}},
    "focus": {"tools": "toolFocus", "tools/*": "toolFocus"},
    "reads": {
        ## Every part with its calls, one read for both levels.
        "list:tools": {"operation": ["--part-list"], "rows": "tools", "once": True},
        "list:tools/*": {"from": "list:tools"},
        ## The answer of one call, read once its row is selected.
        "view:tools:tool": TOOL_ANSWER_READ,
        "view:tools/*:tool-call": TOOL_ANSWER_READ,
    },
})
