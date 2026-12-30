##
## AgentsManagerScreen.Tools.py -- the root Tools: the parts that the projects of the workspace bring, each with the answer of its first call, and inside it its described calls and what it brings to the inbox, the dashboard and the directory. The screen knows no part by its name, and draws what its program answers.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

import fractions
import json

## ---- the parts, and the calls of each ----

## What a part brings by itself: the word of the frame that holds its call, and the name of its row.
TOOL_PLACES = (("inbox", "What waits"), ("dashboard", "Its dashboard"), ("directory", "What it knows"))


## The frame of `--part-list` as the rows of the root and, under each part, of its described calls and of what it brings. `toolAsks` is what the left window asks for a row: the part and its call, for the call that opens the part and for a read with nothing to fill in.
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
            callRow["tool"] = toolPart
            callRow["toolCall"] = toolCall
            callRow["toolAsks"] = [toolPart["id"], toolCall["call"]] if toolCall["mode"] == "read" and not any(callField["required"] for callField in toolCall["fields"]) else []
            callRows.append(callRow)
        for placeWord, placeLabel in TOOL_PLACES:
            if toolPart.get(placeWord):
                placeRow = newRow(placeWord + ":" + toolPart[placeWord], placeLabel, "tool-place")
                placeRow["tool"] = toolPart
                placeRow["toolAsks"] = [toolPart["id"], toolPart[placeWord]]
                callRows.append(placeRow)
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

## What a block that its program wrote wrong raises where it is read.
TOOL_WRONG = (AttributeError, IndexError, KeyError, TypeError, ValueError)


## What a block offers to do, each as its name and its entry: the commands of any block, a form, the entries of a menu, and those of a row by the first cell of that row.
def toolOffersOf(offerBlock):
    offerKind = offerBlock.get("kind")
    offerList = [(str(offerItem["name"]), offerItem) for offerItem in offerBlock.get("commands") or ()]
    if offerKind == "form":
        return [(str(offerBlock.get("name") or offerBlock.get("command") or offerBlock["call"]), offerBlock)] + offerList
    if offerKind == "menu":
        return [(str(offerItem["name"]), offerItem) for offerItem in offerBlock["items"]] + offerList
    if offerKind == "tabs":
        ## a page that is read on its own is offered by its name, as the call that reads it
        return [offerFound for tabPage in offerBlock["pages"] for offerFound in ([(str(tabPage["name"]), {"name": tabPage["name"], "call": tabPage["address"], "values": tabPage.get("values") or {}})] if tabPage.get("address") else toolOffersOf(tabPage["block"]))] + offerList
    if offerKind in ("select", "list", "columns"):
        offerInner = [offerOption["block"] for offerOption in offerBlock["options"]] if offerKind == "select" else [offerItem for offerItem in offerBlock["items" if offerKind == "list" else "blocks"] if isinstance(offerItem, dict)]
        return [offerFound for innerBlock in offerInner for offerFound in toolOffersOf(innerBlock)] + offerList
    for offerNumber, offerRow in enumerate(offerBlock["rows"] if offerKind == "table" else (), 1):
        if isinstance(offerRow, dict) and offerRow.get("menu"):
            offerCells = offerRow.get("cells", offerRow)
            offerCell = offerCells[0] if isinstance(offerCells, list) else next(iter(offerCells.values()))
            offerList += [("%s: %s" % (offerCell if isinstance(offerCell, (str, int, float)) else "row %d" % offerNumber, offerItem["name"]), offerItem) for offerItem in offerRow["menu"]]
    return offerList


## What waits, or what a part knows, as one table: a column no row fills stays out, and a row that names a call opens by it.
def toolPlaceTable(placeItems):
    placeRows = [{"cells": [placeItem["name"], placeItem.get("note"), placeItem.get("since"), placeItem.get("text"),
                            ["%s: %s" % (placeEdge["name"], placeEdge[endKind]) for placeEdge in placeItem.get("edges") or () for endKind in ("person", "session", "group", "node") if endKind in placeEdge]],
                  "menu": [{"name": "Open", "call": placeItem["call"], "values": placeItem.get("values") or {}}] if placeItem.get("call") else []} for placeItem in placeItems]
    return {"kind": "table", "rows": placeRows, "columns": [dict(placeColumn, hidden=not any(placeRow["cells"][columnNumber] for placeRow in placeRows)) for columnNumber, placeColumn in enumerate(
        ({"name": "Name"}, {"name": "Note"}, {"name": "Since", "kind": "moment"}, {"name": "Words"}, {"name": "Leads to"}))]}


## The blocks of the frame of `--part-call`, none where the program brought none, and what they offer to do; a program that answered something else is a message in their place.
def parseToolAnswer(text):
    try:
        answerFrame = json.loads(text)["arguments"]
        answerBlocks = [toolPlaceTable(answerFrame[placeList]) for placeList in ("entries", "nodes") if answerFrame.get(placeList)] or answerFrame.get("blocks", [])
    except TOOL_WRONG:
        answerBlocks = None
    if not isinstance(answerBlocks, list):
        answerBlocks = [{"kind": "message", "level": "error", "text": "The tool answered in a form the screen does not know."}]
    answerOffers = []
    for answerBlock in answerBlocks:
        try:
            answerOffers += toolOffersOf(answerBlock)
        except TOOL_WRONG:
            ## the block says so where it is drawn
            continue
    return {"blocks": answerBlocks, "offers": answerOffers}


VIEW_FORMS["tool-answer"] = {"parse": parseToolAnswer, "applies": "always", "fills": "info"}


## A value as the text of a cell or of a fact, by the kind of its field. A value that is a block of its own gives the words of that block.
def toolValueText(state, valueGiven, valueField):
    if valueGiven is None:
        return ""
    ## before the blocks: a map may hold a name `kind` or `time`
    if valueField.get("kind") == "map" and isinstance(valueGiven, dict):
        return ", ".join("%s: %s" % (mapName, toolValueText(state, mapText, {})) for mapName, mapText in valueGiven.items())
    if isinstance(valueGiven, dict) and valueGiven.get("kind"):
        return " ".join(" ".join(toolBlockLines(state, valueGiven)).split())
    if isinstance(valueGiven, list):
        return ", ".join(toolValueText(state, valueItem, valueField) for valueItem in valueGiven)
    valueKind = valueField.get("kind")
    if valueKind == "password":
        return "******"
    if isinstance(valueGiven, bool) or valueKind == "flag":
        return "yes" if valueGiven is True else "no"
    if valueKind == "moment" or isinstance(valueGiven, dict) and "time" in valueGiven:
        valueTime = valueGiven["time"] if isinstance(valueGiven, dict) else valueGiven
        if isinstance(valueTime, str):
            try:
                valueTime = datetime.datetime.fromisoformat(valueTime.replace("Z", "+00:00")).timestamp()
            except ValueError:
                return valueTime
        return time.strftime("%Y-%m-%d %H:%M", time.localtime(valueTime))
    if isinstance(valueGiven, dict):
        return "%s (%s)" % (valueGiven["name"], valueGiven["address"]) if valueGiven.get("name") else str(valueGiven["address"])
    if valueKind in ("bytes", "period") and isinstance(valueGiven, (int, float)):
        return (shortBytes if valueKind == "bytes" else shortSpan)(str(round(valueGiven)))
    for fieldOption in valueField.get("options") or ():
        if isinstance(fieldOption, dict) and str(fieldOption.get("id")) == str(valueGiven):
            return str(fieldOption.get("name", valueGiven))
    return " ".join(str(valueGiven).split())


## The same, with the address after it where another field of the record or the row holds one.
def toolLinkedText(state, fieldValues, valueGiven, valueField):
    linkAddress = fieldValues.get(valueField.get("addressFrom"))
    return toolValueText(state, valueGiven, valueField) + (" (%s)" % linkAddress if linkAddress else "")


## The lines of one block, for the left window, or for a dialog where its width is given. `blockAlone` says that the window shows this block and no other, so its table takes the keys of a table. A kind that is not known gives its text.
def toolBlockLines(state, blockItem, blockAlone=False, dialogWidth=0):
    blockKind, blockWidth = blockItem.get("kind"), dialogWidth or state.viewWidth
    if blockItem.get("commands"):
        return (toolBlockLines(state, {**blockItem, "commands": None}, False, dialogWidth)
                + factLines([("commands", ", ".join(str(commandItem["name"]) for commandItem in blockItem["commands"]))], blockWidth))
    blockLines = [looked(str(blockItem["title"]), BOLD)] if blockItem.get("title") else []
    if blockKind == "table":
        tableColumns = [tableColumn if isinstance(tableColumn, dict) else {"name": tableColumn} for tableColumn in blockItem["columns"]]
        tableRows = []
        for tableRow in blockItem["rows"]:
            tableCells = tableRow.get("cells", tableRow) if isinstance(tableRow, dict) else tableRow
            if isinstance(tableCells, list):
                tableCells = dict(zip((tableColumn["name"] for tableColumn in tableColumns), tableCells))
            tableRows.append([toolLinkedText(state, tableCells, tableCells.get(tableColumn["name"]), tableColumn) for tableColumn in tableColumns if not tableColumn.get("hidden")])
        tableHeads = [str(tableColumn.get("label", tableColumn["name"])) for tableColumn in tableColumns if not tableColumn.get("hidden")]
        return blockLines + (tableSummaryLines(state, tableHeads, tableRows) if blockAlone else summaryTable(tableHeads, tableRows, blockWidth))
    if blockKind == "record":
        ## a field marked `isExtra` stands after the others; a mark and a hint are said beside the value
        recordFacts, recordValues = [], blockItem.get("values") or {}
        for recordField in sorted(blockItem["fields"], key=lambda oneField: isinstance(oneField, dict) and bool(oneField.get("isExtra"))):
            if isinstance(recordField, list):
                recordFacts.append((str(recordField[0]), toolValueText(state, recordField[1], {})))
            elif not recordField.get("hidden"):
                recordValue = recordValues.get(recordField["name"])
                recordText = toolLinkedText(state, recordValues, recordField.get("value") if recordValue is None else recordValue, recordField)
                recordFacts.append((str(recordField.get("label", recordField["name"])), ", ".join(filter(None, (recordText, recordField.get("hint"))))) + ((BOLD,) if recordField.get("isMarked") else ()))
        return blockLines + factLines(recordFacts, blockWidth)
    if blockKind == "figures":
        return blockLines + factLines([(str(figureItem["name"]), "%s %s" % (toolValueText(state, figureItem["value"], {}), figureItem.get("note") or ""), stateLook(str(figureItem.get("state")))) for figureItem in blockItem["items"]], blockWidth)
    if blockKind == "chart":
        chartNames, chartLabels = [str(chartItem["name"]) for chartItem in blockItem["items"]], [str(chartItem.get("label", chartItem["value"])) for chartItem in blockItem["items"]]
        ## the bars are as wide as the left window; they go by whole numbers, so an amount below one is counted in thousandths, and its label says it as it is
        return blockLines + (factLines(list(zip(chartNames, chartLabels)), blockWidth) if dialogWidth else
                             viewKindLines(state, {"kind": "chart", "names": chartNames, "values": [chartItem["value"] * 1000 for chartItem in blockItem["items"]], "valueLabels": chartLabels}))
    if blockKind == "markdown":
        markdownText, markdownSpans = markdownLines(blockItem["text"], blockWidth)
        return blockLines + [lookedAt(markdownLine, markdownSpans.get(markdownNumber)) for markdownNumber, markdownLine in enumerate(markdownText)]
    if blockKind == "select":
        for selectOption in blockItem["options"]:
            blockLines += [looked(str(selectOption["name"]), BOLD)] + toolBlockLines(state, selectOption["block"], False, dialogWidth)
        return blockLines
    if blockKind == "tabs":
        for tabPage in blockItem["pages"]:
            blockLines += [looked(str(tabPage["name"]), BOLD)] + ([] if tabPage.get("address") else toolBlockLines(state, tabPage["block"], False, dialogWidth))
        return blockLines
    if blockKind == "columns":
        for columnBlock in blockItem["blocks"]:
            blockLines += toolBlockLines(state, columnBlock, False, dialogWidth)
        return blockLines
    if blockKind == "form":
        return blockLines + factLines([("form", str(blockItem.get("name") or blockItem.get("command") or blockItem["call"]))], blockWidth)
    if blockKind == "menu":
        return blockLines + factLines([("menu", ", ".join(str(menuItem["name"]) for menuItem in blockItem["items"]))], blockWidth)
    if blockKind == "link":
        return blockLines + factLines([("link", toolValueText(state, {"address": blockItem["address"], "name": blockItem.get("name")}, {}) + (", %s" % blockItem["hint"] if blockItem.get("hint") else ""))], blockWidth)
    if blockKind == "value":
        return blockLines + wrapToCells(toolValueText(state, blockItem["value"], blockItem.get("field") or {}), max(10, blockWidth - 1))
    if blockKind == "list":
        for itemNumber, listItem in enumerate(blockItem["items"], 1):
            blockLines += wrapToCells(("%d. " % itemNumber if blockItem.get("isNumbered") else "- ") + toolValueText(state, listItem, {}), max(10, blockWidth - 1))
        return blockLines
    if blockItem.get("reason") or blockItem.get("code"):
        blockLines.append(looked(" ".join(str(blockItem[headName]) for headName in ("reason", "code") if blockItem.get(headName)), BOLD))
    blockLook = {"error": LEVEL_BAD, "warn": LEVEL_WARN}.get(blockItem.get("level"))
    for blockText in str(blockItem["text"]).split("\n"):
        blockLines += [looked(blockPiece, blockLook) if blockLook else blockPiece for blockPiece in wrapToCells(blockText, max(10, blockWidth - 1))]
    if blockItem.get("detail"):
        blockLines += toolBlockLines(state, blockItem["detail"] if isinstance(blockItem["detail"], dict) else {"text": blockItem["detail"]}, False, dialogWidth)
    return blockLines


## The lines of the blocks of an answer, an empty line between two. A block written wrong says so in its place, and the others stand.
def toolAnswerLines(state, answerBlocks, dialogWidth=0):
    answerLines = []
    for answerBlock in answerBlocks:
        try:
            blockLines = toolBlockLines(state, answerBlock, len(answerBlocks) == 1 and not dialogWidth, dialogWidth)
        except TOOL_WRONG:
            blockLines = [looked("This block could not be drawn.", LEVEL_BAD)]
        answerLines += ([""] if answerLines else []) + blockLines
    return answerLines or ["There is nothing here."]


## The words of the condition of a field, by the label of the other field and the names of its values. `whenByName` holds the fields of the form by their names.
def toolWhenWords(whenByName, whenField):
    whenRule = whenField["when"]
    whenOther = whenByName.get(whenRule["field"], {})
    whenNames = {str(oneOption["id"]): oneOption.get("name", oneOption["id"]) for oneOption in whenOther.get("options") or () if isinstance(oneOption, dict)}
    return "when %s is %s" % (whenOther.get("label") or whenRule["field"],
                             " or ".join(("set" if ruleValue else "not set") if isinstance(ruleValue, bool) else str(whenNames.get(str(ruleValue), ruleValue)) for ruleValue in whenRule["is"]))


## What the left window shows of a part, of a call of one and of what it brings: the answer of what it asks, else why none came, else what the call is for and what it takes.
def toolFocus(state, row):
    if row["kind"] == "up":
        return None
    if state.view["info"] is not None:
        return toolAnswerLines(state, state.view["info"]["blocks"])
    if row["toolAsks"]:
        focusFailed = state.failed.get("view:" + viewKeyOf(state))
        return ["%s could not be read: %s" % (row["label"], focusFailed)] if focusFailed else None
    if row["kind"] == "tool":
        return [looked(row["label"], BOLD), ""] + factLines([(toolFeature["title"], ("" if toolFeature["state"] == "open" else "not given: ") + toolFeature["purpose"]) for toolFeature in row["tool"].get("features", ())], state.viewWidth)
    focusFields, focusFacts = {focusField["name"]: focusField for focusField in row["toolCall"]["fields"]}, []
    for focusField in focusFields.values():
        focusWords = [focusField["kind"]] + (["required"] if focusField["required"] else []) + (["in %s" % focusField["unit"]] if focusField.get("unit") else [])
        focusWords += ["%s %s" % (boundName, focusField[boundName]) for boundName in ("min", "max") if focusField.get(boundName) is not None]
        for focusOption in focusField.get("options") or ():
            if isinstance(focusOption, dict):
                focusWords.append(str(focusOption.get("name", focusOption["id"])) + (" (%s)" % focusOption["refusal"] if focusOption.get("refusal") else ""))
            else:
                focusWords.append(str(focusOption))
        focusFacts.append((focusField["label"], ", ".join(focusWords + ([toolWhenWords(focusFields, focusField)] if focusField.get("when") else []))))
    return [looked(row["label"], BOLD), ""] + factLines(focusFacts, state.viewWidth)


## ---- a call with its values: a form, a word to type, a plan, and what an answer offers ----

## The control of a dialog for each kind of field: a text where the field is only shown. A kind that is not here is filled in at the Hub.
TOOL_CONTROLS = {"text": "input", "password": "input", "number": "input", "moment": "input", "colour": "input", "long": "area", "choice": "list", "several": "checks", "flag": "checks",
                 "day": "input", "clock": "input", "mail": "input", "phone": "input", "map": "area", "link": "text", "code": "text", "bytes": "text", "period": "text", "list": "text"}
## How a value of a kind is written, after its label.
TOOL_HINTS = {"moment": ", as 2026-12-31 18:00", "colour": ", as #336699", "day": ", as 2026-12-31", "clock": ", as 18:00", "map": ", one name=value a line"}
## The kinds typed on one line: the pattern of what is taken, and what a refused text is said not to be. The patterns are those of the Hub.
TOOL_SHAPES = {"number": (r"-?[0-9]+(\.[0-9]+)?", "number"), "moment": (r"[0-9]{4}-[0-9]{1,2}-[0-9]{1,2}\s+[0-9]{1,2}:[0-9]{1,2}", "date and time"), "colour": ("#[0-9A-Fa-f]{6}", "colour"),
               "day": ("[0-9]{4}-[0-9]{2}-[0-9]{2}", "day"), "clock": ("([01][0-9]|2[0-3]):[0-5][0-9]", "time of day"), "mail": (r"[^\s@]+@[^\s@]+", "mail address"),
               "phone": ("(?=(?:[^0-9]*[0-9]){3})[0-9 +().-]+", "phone number")}


## A call is asked of its tool, once, its values on the standard input. The answer takes the place of what the left window shows of the row the call was asked on.
def askToolCall(state, callEntry, callValues):
    askCall(state, "tool-call", callEntry["part"] + " " + callEntry["call"], ["--part-call", callEntry["part"], callEntry["call"], "--from-stdin"], json.dumps(callValues),
            {"toolName": callEntry["name"], "toolView": state.view})
    state.notice = "asked of the tool: %s" % callEntry["name"]
    state.noticeOf = None


## A call that failed printed nothing here: its reason stands in the box that opens. An answer with no blocks leaves the left window as it is.
def toolCallAnswer(text, about, width):
    callAnswer = parseToolAnswer(text) if text else None
    if callAnswer and callAnswer["blocks"]:
        about["toolView"]["info"] = callAnswer
        return about["toolName"], [], "%s: answered" % about["toolName"]
    return about["toolName"], [], "%s: done" % about["toolName"]


ACTION_ANSWERS["tool-call"] = toolCallAnswer


## The dialog of a call: its text, a control for each field with the value it starts with, and the word to type. With a plan, the word is asked beside the plan.
def openToolForm(state, formEntry):
    formLines = str(formEntry["text"]).split("\n") if formEntry.get("text") else []
    formControls, formFill = [], {}
    ## the fields an option brings stand right after their field, shown while that option is chosen; the list grows under the walk, so any depth is taken
    formFields = list(formEntry["fields"])
    for formNumber, formField in enumerate(formFields):
        formFields[formNumber + 1:formNumber + 1] = [dict({"when": {"field": formField["name"], "is": [formOption["id"]]}}, **formBrought)
                                                    for formOption in formField.get("options") or () if isinstance(formOption, dict) for formBrought in formOption.get("fields") or ()]
    formEntry, formByName = dict(formEntry, fields=formFields), {formField["name"]: formField for formField in formFields}
    for formField in formFields:
        fieldKind, fieldName, fieldLabel = formField.get("kind", "text"), "field " + formField["name"], str(formField.get("label") or formField["name"])
        fieldValue, controlKind = formEntry["values"].get(formField["name"], formField.get("value")), TOOL_CONTROLS.get(fieldKind)
        fieldNote = "; ".join(str(notePart) for notePart in (formField.get("hint"), toolWhenWords(formByName, formField) if formField.get("when") else None) if notePart)
        if controlKind in (None, "text"):
            formLines.append((fieldLabel, toolValueText(state, fieldValue, formField) if controlKind else "filled in at the Hub"))
            if fieldNote:
                formLines.append(fieldNote)
            continue
        controlLabel = fieldLabel + (" (%s)" % formField["unit"] if formField.get("unit") else "") + TOOL_HINTS.get(fieldKind, "")
        ## a label is one line, cut where the dialog ends: a longer note is a text of its own above, which wraps
        if fieldNote and textWidth(controlLabel + " -- " + fieldNote) > DIALOG_COLUMNS - 2 * DIALOG_SIDE:
            formControls.append({"name": "note " + formField["name"], "kind": "text"})
            formFill["note " + formField["name"]] = {"lines": [fieldNote]}
        elif fieldNote:
            controlLabel += " -- " + fieldNote
        formControls.append({"name": fieldName, "kind": controlKind, "label": controlLabel})
        ## a field with a condition may not be shown: the press of the button asks for it
        if formField.get("required") and fieldKind != "flag" and not formField.get("when"):
            formControls[-1]["required"] = "nothing is done: %s is empty" % fieldLabel
        if fieldKind == "flag":
            formFill[fieldName] = {"options": [("yes", "yes")], "value": ["yes"] if fieldValue is True else []}
        elif controlKind in ("list", "checks"):
            fieldOptions = [(str(fieldOption["id"]), str(fieldOption.get("name", fieldOption["id"])) + (" (%s)" % fieldOption["refusal"] if fieldOption.get("refusal") else " -- %s" % fieldOption["hint"] if fieldOption.get("hint") else "")) if isinstance(fieldOption, dict) else (str(fieldOption), str(fieldOption)) for fieldOption in formField.get("options") or ()]
            formFill[fieldName] = {"options": fieldOptions, "value": [str(fieldChosen) for fieldChosen in fieldValue or ()]} if controlKind == "checks" else {
                "options": [SLOT_CHOOSE_FIRST] + fieldOptions, "value": "" if fieldValue is None else str(fieldValue)}
        elif fieldValue is not None:
            formFill[fieldName] = {"value": "\n".join("%s=%s" % mapPair for mapPair in fieldValue.items()) if fieldKind == "map" and isinstance(fieldValue, dict) else
                                            toolValueText(state, fieldValue, formField) if fieldKind == "moment" else str(fieldValue)}
    if formEntry.get("word") and not formEntry.get("plan"):
        formControls.append({"name": "word", "kind": "input", "label": "Type %s" % formEntry["word"], "exactly": formEntry["word"], "required": "nothing is done: the word typed is not %s" % formEntry["word"]})
    formFirst = next((formControl["name"] for formControl in formControls if formControl["kind"] != "text"), "")
    if formLines or not formControls:
        formControls.insert(0, {"name": "about", "kind": "text"})
        formFill["about"] = {"lines": formLines or ["There is nothing to fill in."]}
    DIALOGS["tool-form"] = {"title": formEntry["name"], "feeds": "toolform", "first": formFirst, "level": "bad" if formEntry.get("isDanger") else "", "controls": tuple(formControls),
                            "buttons": (("ok", "Next" if formEntry.get("plan") else str(formEntry.get("command") or "Run")), ("cancel", "Cancel"))}
    openDialog(state, "tool-form", formFill, {"toolEntry": formEntry})


## The button of that dialog: what was typed becomes the values of the call, over those its entry brings; what is written wrong is said, and the dialog stays. A plan is asked with those values first, and stands in the next dialog.
def submitToolForm(state, dialog, button):
    formEntry = dialog["about"]["toolEntry"]
    formValues = dict(formEntry["values"])
    ## the value of each field that is shown, by its name, for the conditions of those after it
    formShown = {}
    for formField in formEntry["fields"]:
        fieldKind, fieldLabel, fieldValue = formField.get("kind", "text"), formField.get("label") or formField["name"], dialogValue(dialog, "field " + formField["name"])
        fieldRule = formField.get("when")
        if fieldRule:
            heldValue = formShown.get(fieldRule["field"])
            if not {str(oneHeld) for oneHeld in (heldValue if isinstance(heldValue, list) else [heldValue]) if oneHeld is not None} & {str(ruleValue) for ruleValue in fieldRule["is"]}:
                formValues.pop(formField["name"], None)
                continue
        if fieldValue is None:
            formShown[formField["name"]] = formValues.get(formField["name"], formField.get("value"))
            continue
        if fieldRule and formField.get("required") and fieldKind != "flag" and not (fieldValue.strip() if isinstance(fieldValue, str) else fieldValue):
            return "nothing is done: %s is empty" % fieldLabel
        if fieldKind == "flag":
            fieldValue = bool(fieldValue)
        elif fieldKind in ("choice", "several"):
            fieldChosen = [fieldOption for fieldOption in formField.get("options") or ()
                           if str(fieldOption["id"] if isinstance(fieldOption, dict) else fieldOption) in (fieldValue if fieldKind == "several" else [fieldValue])]
            for fieldOption in fieldChosen:
                if isinstance(fieldOption, dict) and fieldOption.get("refusal"):
                    return "%s: %s cannot be chosen: %s" % (fieldLabel, fieldOption.get("name", fieldOption["id"]), fieldOption["refusal"])
            fieldChosen = [fieldOption["id"] if isinstance(fieldOption, dict) else fieldOption for fieldOption in fieldChosen]
            fieldValue = fieldChosen if fieldKind == "several" else fieldChosen[0] if fieldChosen else None
        elif fieldKind == "map":
            mapFound = {}
            for mapLine in fieldValue.split("\n"):
                if not mapLine.strip():
                    continue
                mapName, mapSign, mapText = mapLine.partition("=")
                if not mapName or not mapSign:
                    return "%s: %s is no name=value" % (fieldLabel, mapLine)
                if mapName in mapFound:
                    return "%s: %s is given twice" % (fieldLabel, mapName)
                mapFound[mapName] = mapText
            fieldValue = mapFound
        elif fieldKind in TOOL_SHAPES:
            fieldTyped = fieldValue.strip()
            fieldValue = None
            if fieldTyped:
                shapePattern, shapeNoun = TOOL_SHAPES[fieldKind]
                try:
                    if not re.fullmatch(shapePattern, fieldTyped):
                        raise ValueError
                    if fieldKind == "number":
                        fieldValue = float(fieldTyped) if "." in fieldTyped else int(fieldTyped)
                        for boundName, boundSign in (("min", -1), ("max", 1)):
                            if isinstance(formField.get(boundName), (int, float)) and (fieldValue - formField[boundName]) * boundSign > 0:
                                return "%s: %s is %s %s" % (fieldLabel, fieldTyped, "above" if boundSign > 0 else "below", formField[boundName])
                        ## in fractions, so a step such as 0.1 is exact; counted from the min, or from 0
                        if formField.get("step") and (fractions.Fraction(fieldTyped) - fractions.Fraction(str(formField.get("min") or 0))) % fractions.Fraction(str(formField["step"])):
                            return "%s: %s is not in steps of %s" % (fieldLabel, fieldTyped, formField["step"])
                        if formField.get("digits") is not None and len(fieldTyped.partition(".")[2].rstrip("0")) > int(formField["digits"]):
                            return "%s: %s has more digits after the point than %s" % (fieldLabel, fieldTyped, formField["digits"])
                    elif fieldKind == "moment":
                        fieldValue = datetime.datetime.strptime(fieldTyped, "%Y-%m-%d %H:%M").astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:00.000Z")
                    else:
                        if fieldKind == "day":
                            ## refuses a day its month does not have
                            datetime.date.fromisoformat(fieldTyped)
                        fieldValue = fieldTyped.lower() if fieldKind == "colour" else fieldTyped
                except ValueError:
                    return "%s: %s is no %s%s" % (fieldLabel, fieldTyped, shapeNoun, TOOL_HINTS.get(fieldKind, ""))
        ## the max of a text is its length; that of a number is a bound, checked above
        if isinstance(fieldValue, str) and isinstance(formField.get("max"), int) and len(fieldValue) > formField["max"]:
            return "%s: the text is longer than %s" % (fieldLabel, formField["max"])
        formValues[formField["name"]] = formShown[formField["name"]] = fieldValue
    if not formEntry.get("plan"):
        askToolCall(state, formEntry, formValues)
        return None
    DIALOGS["tool-plan"] = {"title": formEntry["name"], "feeds": "toolplan", "level": "bad" if formEntry.get("isDanger") else "", "controls": ({"name": "about", "kind": "text"},) + ((
        {"name": "word", "kind": "input", "label": "Type %s" % formEntry["word"], "exactly": formEntry["word"], "required": "nothing is done: the word typed is not %s" % formEntry["word"]},) if formEntry.get("word") else ()),
                            "buttons": (("ok", str(formEntry.get("command") or "Run")), ("cancel", "Cancel"))}
    planDialog = openDialog(state, "tool-plan", {"about": {"lines": ["What will be done is being read."]}}, {"toolEntry": formEntry, "toolValues": formValues})
    askCall(state, "tool-plan", formEntry["part"] + " " + formEntry["plan"], ["--part-call", formEntry["part"], formEntry["plan"], "--from-stdin"], json.dumps(formValues), {"viewKey": None, "toolPlan": planDialog["about"]})
    return None


DIALOG_HANDLERS["tool-form"] = submitToolForm


## The answer of a plan waits for its dialog.
def toolPlanAnswer(text, about, width):
    about["toolPlan"]["planText"] = text
    return "the plan", [], ""


ACTION_ANSWERS["tool-plan"] = toolPlanAnswer


## Once the plan has come it stands in the dialog, with nothing in it to press; where it failed the dialog closes, and the box with the reason opens.
def fillToolPlan(state, dialog):
    planText = dialog["about"].pop("planText", None)
    if planText:
        dialog["about"]["isPlanned"] = True
        dialogControl(dialog, "about")["lines"] = toolAnswerLines(state, [planBlock for planBlock in parseToolAnswer(planText)["blocks"] if not isinstance(planBlock, dict) or planBlock.get("kind") not in ("form", "menu")], DIALOG_COLUMNS - 2 * DIALOG_SIDE)
    elif planText is not None:
        closeDialog(state)


DIALOG_FILLS["tool-plan"] = fillToolPlan


def submitToolPlan(state, dialog, button):
    if not dialog["about"].get("isPlanned"):
        return "nothing is done yet: the plan is still being read"
    askToolCall(state, dialog["about"]["toolEntry"], dialog["about"]["toolValues"])
    return None


DIALOG_HANDLERS["tool-plan"] = submitToolPlan


## Enter on a call that writes, or that takes values.
def askToolForm(state, row):
    openToolForm(state, {"part": row["tool"]["id"], "name": row["label"], "call": row["id"], "fields": row["toolCall"]["fields"], "values": {}})
    return ""


ACTION_HANDLERS["toolform"] = askToolForm
ACTION_FITS["toolform"] = lambda state, row: bool(row and row["kind"] == "tool-call" and (row["toolCall"]["fields"] or row["toolCall"]["mode"] == "write"))

DIALOGS["tool-offers"] = {"title": "What the answer offers", "feeds": "tooloffers", "first": "offer", "controls": ({"name": "offer", "kind": "list"},), "buttons": (("ok", "OK"), ("cancel", "Cancel"))}


## What the answer shown offers to do, as a list to pick from.
def askToolOffers(state, row):
    offerList = state.view["info"]["offers"]
    openDialog(state, "tool-offers", {"offer": {"options": [(str(offerNumber), offerName) for offerNumber, (offerName, offerEntry) in enumerate(offerList)]}}, {"offers": offerList, "tool": row["tool"]})
    return ""


ACTION_HANDLERS["tooloffers"] = askToolOffers
## the window may still hold the item selected before, of whatever feature
ACTION_FITS["tooloffers"] = lambda state, row: bool(row and row.get("tool") and state.view["key"] == viewKeyOf(state) and state.view["info"] and state.view["info"]["offers"])


## The entry picked: it opens its dialog, or runs at once where it asks for nothing. A form without fields of its own takes those its call is described with.
def submitToolOffer(state, dialog, button):
    offerName, offerItem = dialog["about"]["offers"][int(dialogValue(dialog, "offer"))]
    offerTool = dialog["about"]["tool"]
    try:
        offerFields = offerItem.get("fields")
        if offerFields is None and offerItem.get("kind") == "form":
            offerFields = next((toolCall["fields"] for toolCall in offerTool["described"] if toolCall["call"] == offerItem["call"]), None)
        offerEntry = dict(offerItem, part=offerTool["id"], call=str(offerItem["call"]), name=offerName, fields=offerFields or [], values=dict(offerItem.get("values") or {}))
        if offerEntry["fields"] or offerEntry.get("word") or offerEntry.get("plan") or offerEntry.get("isDanger"):
            openToolForm(state, offerEntry)
        else:
            askToolCall(state, offerEntry, offerEntry["values"])
    except TOOL_WRONG:
        tell(state, offerName, "This entry could not be opened: its tool wrote it wrong.")
    return None


DIALOG_HANDLERS["tool-offers"] = submitToolOffer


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
        "view:tools/*:tool-place": TOOL_ANSWER_READ,
    },
    "commands": (
        {"name": "toolform", "keys": ("ENTER",), "menu": ("view", 3), "label": "~F~ill in and run...", "status": "Fill in", "views": ("tools/*",), "for": "a call that writes or takes values",
         "on": ("tools/*:tool-call",), "only": True, "enters": True, "says": "fill in", "does": ("action", "toolform")},
        {"name": "tooloffers", "keys": ("o",), "menu": ("view", 3), "label": "What the answer ~o~ffers...", "status": "Offers", "views": ("tools", "tools/*", "@pending/from-tools", "@contacts/from-tools"), "for": "an answer with a menu or a form",
         "on": ("tools:tool", "tools/*:tool-call", "tools/*:tool-place", "@pending/from-tools:tool-entry", "@contacts/from-tools:tool-node"), "does": ("action", "tooloffers")},
    ),
})
