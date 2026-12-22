##
## AgentsManagerScreen.Settings.py -- the roots Settings and Configuration: the digest of the settings, one setting as a view of its own, to change one.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself. The part is plain text of the screen, moved whole.
##

## ---- the settings and the configuration: `Settings`, `Configuration` ----

## The fields of a `line` row of `--manager-config-digest --full` after its first; `belongs` names the plugin root it stands in.
DIGEST_FIELDS = ("subject", "group", "key", "state", "value", "label", "description", "change", "kind",
                 "scope", "source", "values", "where", "belongs")
## The subjects of the digest that no root lists as a folder of its own, since a feature of their own shows them.
DIGEST_LEVEL_ONLY = ("scopes",)
## A key of this subject is held by a scope, so it is changed by `--manager-scope-set`, whatever the digest says of the line.
SCOPE_SUBJECT = "scopes"
## What each key takes, by key, from every digest read: the form of a key held by a scope offers it (askScopeLine).
DECLARED_LINES = {}
## What each subject holds, in words, for the head of its pane; one not listed shows by its name.
SUBJECT_WORDS = {
    "workspace": "the paths of this workspace, and the places it knows",
    "cli": "the CLI service the workspace asks for, and each CLI the console knows",
    "systems": "each outside system, by the scopes that hold a setting of it",
    "loop": "the main loop, as it last left its state",
    "scopes": "each scope that holds a key, with its keys",
    "interface": "how this console looks, saved for the user who runs it",
    "console": "how the consoles of this workspace behave",
    "control": "how long a console waits when it asks something of a session",
    "knowledge": "the optional vector store of what the team knows",
}
## What each <source> of a line shows as; one not listed shows as printed.
SOURCE_WORDS = {
    "environment": "named by the environment",
    "user": "saved for this user",
    "workspace": "saved for the workspace",
    "default": "the default",
}
## Whom a change of each <scope> is for, and what OK says it does; one not listed shows as printed.
SCOPE_WORDS = {
    "user": "this user, in this workspace",
    "workspace": "everybody who works in this workspace",
}
SCOPE_SAVES = {
    "user": "OK saves it for the user who runs this console",
    "workspace": "OK saves it for the WORKSPACE: it changes for everybody who works in it",
}
SCOPE_SAVES_OTHER = "OK saves it"
## States that say something is not there, and those of a secret, of which only the state is shown.
STATES_MISSING = ("missing", "secret-missing")
STATES_SECRET = ("secret-set", "secret-missing")
## The <change> word of a line changed from here; any other is `no`, with the reason after a colon.
CHANGE_YES = "yes"
CHANGE_SAYS = "it is not changed from here"
## Kinds of setting: dialog, value control, and what <values> hold (choices or range); an unlisted kind is a short text.
SETTING_KINDS = {
    "choice": {"dialog": "setting", "control": "choice", "values": "choices"},
    "number": {"dialog": "setting-number", "control": "number", "values": "range"},
    "tier": {"dialog": "setting-tier", "control": "preset", "values": "tier"},
}
SETTING_KIND_OTHER = {"dialog": "setting-text", "control": "words", "values": ""}
## The style setting has its own dialog: styles and colours as radio groups, saved as `<style>-<colours>`.
STYLE_DIALOG = "setting-style"


## `--manager-config-digest --full` as levels: each root holds its subjects, each subject its lines; a secret keeps its masked value.
def parseDigestLevels(readKey, text):
    names = dict((name, pluginLevel(name)) for name, base in PLUGIN_BASES.items() if base and (listReadOf(list(base)) or ("",))[0] == readKey)
    levels = dict((level, []) for level in names.values())
    labels = {}
    subjectFields = {}
    held = {}
    usedIds = {}
    ## A `group` row labels a group ahead of its lines; a digest may print none.
    groupLabels = {}
    for printed in text.splitlines():
        fields = printed.split("\t")
        if fields[0] == "group" and len(fields) >= 5:
            groupLabels[(fields[1], fields[2])] = unspaced(absent(fields[4]))
        elif fields[0] == "subject" and len(fields) >= 3:
            labels[fields[1]] = unspaced(fields[-1]) if len(fields) >= 4 else ""
            subjectFields[fields[1]] = fields
        elif fields[0] == "line" and len(fields) > len(DIGEST_FIELDS) and fields[1] in labels:
            setting = dict(zip(DIGEST_FIELDS, fields[1:]))
            root, name = names.get(setting["belongs"]), setting["subject"]
            if root not in levels:
                continue
            if (root, name) not in held:
                row = newRow(name, labels[name] or name, "record", True, subjectFields[name])
                row["subject"] = {"name": name, "label": labels[name], "lines": []}
                held[(root, name)] = row
                if name not in DIGEST_LEVEL_ONLY and not (root == pluginLevel("configuration") and name == "cli"):
                    levels[root].append(row)
                levels[root + "/" + name] = []
            line = {"subject": name, "group": absent(setting["group"]), "key": absent(setting["key"]),
                    "state": setting["state"],
                    "value": absent(setting["value"]),
                    "label": unspaced(setting["label"]), "description": unspaced(setting["description"]).strip(),
                    "change": setting["change"], "kind": absent(setting["kind"]), "scope": absent(setting["scope"]),
                    "source": absent(setting["source"]), "where": absent(setting["where"]), "choices": [], "range": None}
            form = SETTING_KINDS.get(line["kind"], SETTING_KIND_OTHER)["values"]
            values = absent(setting["values"])
            if form == "choices":
                line["choices"] = [(choice.partition("=")[0], unspaced(choice.partition("=")[2]) or choice.partition("=")[0])
                                   for choice in values.split(",") if choice]
            elif form == "range":
                low, dots, high = values.partition("..")
                line["range"] = (low, high) if low.isdigit() and high.isdigit() else None
            if (line["choices"] or line["range"]) and not changeRefusal(line):
                DECLARED_LINES[line["key"]] = line
            ## A line id is group and key; a key held by several scopes gets the scope after it, and the first keeps the plain id.
            lineId = setting["group"] + " " + setting["key"]
            levelIds = usedIds.setdefault((root, name), set())
            while lineId in levelIds:
                lineId += " " + (line["source"] or line["scope"] or "again")
            levelIds.add(lineId)
            lineRow = newRow(lineId, line["label"] or line["key"] or line["group"] or "-", "record")
            lineRow["line"] = line
            levels[root + "/" + name].append(lineRow)
            held[(root, name)]["subject"]["lines"].append(line)
    ## A subject of several groups shows them under headings, unless each holds one line of its own label.
    for (root, name), row in held.items():
        groupMembers = {}
        for lineRow in levels[root + "/" + name]:
            groupMembers.setdefault(lineRow["line"]["group"], []).append(lineRow)
        groups = list(groupMembers.items())
        labels = [member["label"] for group, members in groups for member in members]
        if len(groups) > 1 and (any(len(members) > 1 for group, members in groups) or len(set(labels)) < len(labels)):
            grouped = []
            for word, members in groups:
                said = groupLabels.get((name, word)) or word or "-"
                head = newRow("group " + word, said, "group")
                head["lineGroup"] = {"subject": name, "label": said, "lines": [member["line"] for member in members]}
                for member in members:
                    member["title"] = "%s: %s" % (said, member["label"])
                grouped.append((head, members))
            levels[root + "/" + name] = groupedRows(grouped)
    for row in held.values():
        missing = len([line for line in row["subject"]["lines"] if line["state"] in STATES_MISSING])
        if missing:
            row["tail"] = "%d missing" % missing
    return levels





## Why a line is not changed from here, in the words of its row, or "" for one that is.
def changeRefusal(line):
    answer, colon, reason = line["change"].partition(":")
    if answer == CHANGE_YES:
        return ""
    return unspaced(reason).strip() or CHANGE_SAYS


## What a line reads as: its value, a choice by its label, a secret only in its masked form, a missing one marked.
def valueWords(subjectName, line):
    value = line["value"]
    if line.get("choices"):
        return dict(line["choices"]).get(value, value)
    if line["state"] in STATES_SECRET:
        if line["state"] == "secret-set" and value:
            ## the credential itself is shown, in its one form, and nothing beside it: wherever the masked value is shown, `configured` is not
            return value
        return settingWords(line["state"], "")
    ## A scope line of an outside system has no source and reads set or missing; a key it holds reads as its value.
    if subjectName == "systems" and not line.get("source") and line["state"] == "set":
        return "set" + (", lacks " + value.replace(",", ", ") if value else "")
    if subjectName == "systems" and not line.get("source") and line["state"] == "missing":
        return "missing" + (": " + value.replace(",", ", ") if value else "")
    if line["key"] == "usable":
        return value or line["state"]
    if registryEpoch(value) is not None:
        value = unspaced(value)
    return settingWords(line["state"], value)


## The same, and after it where the value comes from, for a line whose row says so.
def digestWords(subjectName, line):
    return valueWords(subjectName, line) + (", " + SOURCE_WORDS.get(line["source"], line["source"]) if line.get("source") else "")


## Settings show raw values, not descriptions: a choice's description belongs to the detail and the form.

## Paths in place form where the left window takes it; set before layout, so a path is not broken.
def placer(state):
    return (lambda text: placedLine(state, text)[0]) if placedShown(state) else (lambda text: text)


## A choice in the detail: value first, description in brackets, either alone where the other is empty.
def choiceWords(value, label, place):
    shown = place(value)
    return "%s (%s)" % (shown, label) if value and label and label != value else shown or label


## The VALUE column: a choice by its saved value, any other by valueWords, a path in place form.
def tableValue(subjectName, line, place):
    return place(line["value"] if line.get("choices") and line["state"] not in STATES_SECRET else valueWords(subjectName, line))


## Subjects whose table has a group column: group, key and value a row, with no heading rows.
GROUP_COLUMNS = {"scopes": "MEMBER", "cli": "CLI"}


## Digest lines as table rows by group, missing ones first when asked; columns with nothing in them are left out.
def digestTable(subjectName, lines, missingFirst=False, place=lambda text: text):
    ahead = [line for line in lines if line["state"] in STATES_MISSING] if missingFirst else []
    groups = []
    for line in lines:
        if line in ahead:
            continue
        if not groups or groups[-1][0] != line["group"]:
            groups.append((line["group"], []))
        groups[-1][1].append(line)
    if ahead:
        groups.insert(0, (None, ahead))
    if subjectName in GROUP_COLUMNS:
        ordered = [line for group, members in groups for line in members]
        return ([GROUP_COLUMNS[subjectName], "KEY", "VALUE"],
                [[line["group"] or "-", line["key"] or "-", tableValue(subjectName, line, place) or "-"] for line in ordered], ["key", "key", "text"],
                [[None, None, LEVEL_WARN if line["state"] in STATES_MISSING else None] for line in ordered])
    heads = ("SETTING", "VALUE", "SOURCE", "KEY")
    rows = []
    looks = []
    for group, members in groups:
        if len(groups) > 1:
            rows.append("missing, first" if group is None else group or "-")
            looks.append(None)
        for line in members:
            key = line["key"] if line.get("label") and line["key"] and line["label"] != line["key"] else ""
            rows.append([line.get("label") or line["key"] or ("no scope" if subjectName == "systems" else "-"),
                         tableValue(subjectName, line, place), line.get("source") or "",
                         (key + (" in %s" % line["group"] if group is None and line["group"] else "")).strip()])
            looks.append([None, LEVEL_WARN if line["state"] in STATES_MISSING else None, None, None])
    shown = [index for index in range(len(heads)) if index < 2 or any(row[index] for row in rows if not isinstance(row, str))]
    rows = [row if isinstance(row, str) else [row[index] or "-" for index in shown] for row in rows]
    looks = [look if look is None else [look[index] for index in shown] for look in looks]
    return [heads[index] for index in shown], rows, [("key", "text", "enum", "text")[index] for index in shown], looks


## The selected digest subject for the left pane: its lines as a table.
def subjectLines(state, subject, missingFirst=False):
    heads, rows, kinds, looks = digestTable(subject["name"], subject["lines"], missingFirst, placer(state))
    return tableSummaryLines(state, heads, rows, kinds, looks=looks)


## A subject as a folder: its lines in the form its root declares.
def subjectSummary(state, path, row, form):
    return subjectLines(state, row["subject"], form.get("missingFirst", False)) if row and row.get("subject") else None


## A selected group heading for the left pane: its lines as a table, missing ones first.
def groupLines(state, group, place=lambda text: text):
    heads, rows, kinds, looks = digestTable(group["subject"], [line for line in group["lines"] if line["state"] in STATES_MISSING]
                                            + [line for line in group["lines"] if line["state"] not in STATES_MISSING], False, place)
    if group["subject"] in GROUP_COLUMNS:
        ## the title names the group: its column would say it again on every row
        heads, rows, kinds, looks = heads[1:], [row[1:] for row in rows], kinds[1:], [look[1:] for look in looks]
    return tableSummaryLines(state, heads, rows, kinds, looks=looks)


## The selected line for the left pane: value, notes, description, then its fields and whether Enter changes it.
def settingLines(line, width, place=lambda text: text):
    if line["choices"] and line["state"] not in STATES_SECRET:
        value = choiceWords(line["value"], dict(line["choices"]).get(line["value"], line["value"]), place)
    else:
        value = valueWords(line["subject"], line)
    refusal = changeRefusal(line)
    return parameterLines({
        "name": line.get("label") or line["key"] or "-", "value": value,
        "valueLook": stateLook(line["state"]) if line["state"] in STATES_MISSING else None,
        "notes": ["This screen is drawn in %s now." % styleLabel()] if line["key"] == STYLE_VARIABLE and STYLE["value"] != line["value"] else [],
        "description": line["description"],
        "more": [
            ("key", line["key"]),
            ("group", line["group"]),
            ("state", line["state"]),
            ("source", SOURCE_WORDS.get(line["source"], line["source"])),
            ("scope", SCOPE_WORDS.get(line["scope"], line["scope"])),
            ("takes", ", ".join(choiceWords(value, label, place) for value, label in line["choices"]) or ("a whole number from %s to %s" % line["range"] if line["range"] else "")),
            ("saved in", line["where"]),
            ("change", "no: " + refusal if refusal else "yes"),
        ]}, width)


## Whether Enter changes that row: a line whose row says it is changed from here.
def settingFits(state, row):
    return bool(row and row.get("line")) and (not changeRefusal(row["line"]) or scopeLine(row["line"]))


## Why Enter changes nothing on a line that is not changed from here: the words of its row.
def settingRefusal(state, row):
    return changeRefusal(row["line"]) if row and row.get("line") else CHANGE_SAYS


## Enter on a setting opens the dialog of its kind on its current value; no secret is put into a field.
def askSetting(state, row):
    line = row.get("line") if row else None
    if line is not None and scopeLine(line) and changeRefusal(line):
        return askScopeLine(state, row)
    if line is None or changeRefusal(line):
        return ""
    state.answer = None
    kind = SETTING_KINDS.get(line["kind"], SETTING_KIND_OTHER)
    own = line["key"] == STYLE_VARIABLE
    saves = SCOPE_SAVES.get(line["scope"], SCOPE_SAVES_OTHER) + (", and this screen takes it at once" if own else "")
    fill = {"about": {"lines": [("now", digestWords(line["subject"], line)), ("key", line["key"]),
                                saves + (". Space chooses." if kind["values"] == "choices" else ".")]}}
    if own:
        fill["style"] = {"options": [(name, style["label"]) for name, style in STYLES], "value": STYLE["name"]}
        fill["colours"] = {"options": list(COLOURS), "value": COLOURS[colourPlace()][0]}
        kind = {"dialog": STYLE_DIALOG}
    elif kind["values"] == "choices":
        fill[kind["control"]] = {"options": list(line["choices"]), "value": line["value"]}
    elif kind["values"] == "range" and line["range"]:
        fill[kind["control"]] = {"value": line["value"], "label": "A whole number from %s to %s" % line["range"]}
    else:
        fill[kind["control"]] = {"value": line["value"]}
    openDialog(state, kind["dialog"], fill, {"line": line, "viewKey": viewKeyOf(state)}, line.get("label") or line["key"])
    return ""


## OK saves once by the line's key; a number outside its range is refused in the dialog and nothing is called.
def submitSetting(state, dialog, button):
    line = dialog["about"]["line"]
    kind = SETTING_KINDS.get(line["kind"], SETTING_KIND_OTHER)
    if dialog["name"] == STYLE_DIALOG:
        ## the colours by the style's own name of them
        setStyle("%s-%s" % (dialogValue(dialog, "style"), dialogValue(dialog, "colours")))
        value = STYLE["value"]
    elif kind["values"] == "tier":
        ## the preset and its effort, one value: <preset>[:<effort>]
        if not dialogValue(dialog, "preset"):
            ## clearing it: the key goes, and the member inherits again
            scopeBare = dialog["about"]["scopeId"].partition(":")[2] or dialog["about"]["scopeId"]
            askCall(state, "clear", "%s %s" % (scopeBare, line["key"]), callWords("clear", scopeBare) + [line["key"]], None,
                    {"viewKey": dialog["about"]["viewKey"], "says": "cleared %s in %s" % (line["key"], dialog["about"]["scopeLabel"])})
            state.notice = "clear asked of the tooling: %s in %s" % (line["key"], dialog["about"]["scopeLabel"])
            state.noticeOf = None
            return None
        value = dialogValue(dialog, "preset") + (":" + dialogValue(dialog, "effort") if dialogValue(dialog, "effort") else "")
    else:
        value = dialogValue(dialog, kind["control"])
    if kind["values"] == "range" and line["range"] and dialog["name"] != STYLE_DIALOG:
        low, high = line["range"]
        if not (value.isdigit() and str(int(value)) == value and int(low) <= int(value) <= int(high)):
            return "nothing is saved: it takes a whole number from %s to %s, written with its digits alone" % (low, high)
    says = "%s: %s" % (line.get("label") or line["key"], dict(line["choices"]).get(value, value))
    if dialog["about"].get("scopeId"):
        ## a key that a scope holds: saved in that scope, with the value on the standard input alone
        askCall(state, "scope", "%s/%s" % (dialog["about"]["scopeId"], line["key"]), callWords("scope-set", dialog["about"]["scopeId"]) + [line["key"]], value,
                {"viewKey": dialog["about"]["viewKey"], "says": "saved %s in %s" % (line["key"], dialog["about"]["scopeLabel"])})
        state.notice = "save asked of the tooling: %s" % says
        state.noticeOf = None
        return None
    if line["key"] == STYLE_VARIABLE:
        setStyle(value)
    ## The mouse and the spacers are read from the environment, so it is changed here and applies at once.
    if line["key"] in (MOUSE_VARIABLE, SPACERS_VARIABLE):
        if value:
            os.environ[line["key"]] = value
        else:
            os.environ.pop(line["key"], None)
        state.mouseAsk = line["key"] == MOUSE_VARIABLE
    askCall(state, "setting", line["key"], callWords("set", line["key"]) + [value], None,
            {"viewKey": dialog["about"]["viewKey"], "says": says})
    state.notice = "save asked of the tooling: %s" % says
    state.noticeOf = None
    return None


## The save's `saved` row for the left pane, and what the status line says of it.
def settingAnswer(text, says, width):
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "saved" and len(fields) >= 5:
            return fieldLines([("saved", fields[1]), ("value", fields[2]), ("scope", fields[3]), ("in", fields[4])], width), "saved: %s" % says
    return [line for line in text.splitlines() if line.strip()], "the save printed no row of what it saved"


## ---- a key that a scope holds: every setting is editable ----

## Whether a line is a key that a scope holds: the scope is the agent whose name is its group.
def scopeLine(line):
    return line["subject"] == SCOPE_SUBJECT and bool(line["group"]) and bool(line["key"])


## The form of a key of a scope that something declares: the dialog of its kind, on the values it takes, saved in that scope by its operation.
def askScopeDeclared(state, key, valueNow, scopeId, scopeLabel, declared):
    state.answer = None
    line = dict(declared, subject=SCOPE_SUBJECT, key=key, label=key, value=valueNow, state="set", group="", scope="", source="", where="")
    kind = SETTING_KINDS.get(line["kind"], SETTING_KIND_OTHER)
    fill = {"about": {"lines": [("now", valueNow), ("key", key), ("scope", scopeLabel),
                                "OK saves it in that scope" + (". Space chooses." if kind["values"] == "choices" else ".")]}}
    if kind["values"] == "choices":
        fill[kind["control"]] = {"options": list(line["choices"]), "value": valueNow}
    elif kind["values"] == "tier":
        ## two selectors: the preset, and the effort (unset, or one of those offered, with the one the value holds if it is another)
        presetNow, colon, effortNow = valueNow.partition(":")
        efforts = [(effort, effort) for effort in line["efforts"]] + ([(effortNow, effortNow)] if effortNow and effortNow not in line["efforts"] else [])
        ## `unset` first: a member's tier overrides the team's, and must be removable where it was set.
        fill["preset"] = {"options": [("", "unset — inherit the team's")] + list(line["choices"]), "value": presetNow}
        fill["effort"] = {"options": [("", "unset")] + efforts, "value": effortNow}
        fill["about"] = {"lines": [("now", valueNow), ("key", key), ("scope", scopeLabel), "The preset, and how hard it thinks. OK saves them as one value in that scope. Space chooses, Tab goes to the other."]}
    else:
        fill[kind["control"]] = {"value": valueNow, "label": "A whole number from %s to %s" % line["range"]}
    openDialog(state, kind["dialog"], fill, {"line": line, "viewKey": viewKeyOf(state), "scopeId": scopeId, "scopeLabel": scopeLabel}, key)
    return ""


## Enter on a scope key the digest does not change: its declared form, else the `Scope Settings` form.
def askScopeLine(state, row):
    line = row["line"]
    secret = line["state"] in STATES_SECRET
    held = {"name": line["key"], "state": "secret-set" if line["state"] == "secret-set" else "missing" if line["state"] in STATES_MISSING else "set",
            "value": line["value"] or "-", "type": "credential" if secret else "setting", "description": "-", "scope": "agents:" + line["group"],
            "scopeLabel": "Agents: " + line["group"]}
    return askScopeKey(state, held)


ACTION_HANDLERS["setting"] = askSetting
ACTION_FITS["setting"] = settingFits
ACTION_REFUSALS["setting"] = settingRefusal
for dialogName in set(kind["dialog"] for kind in list(SETTING_KINDS.values()) + [SETTING_KIND_OTHER]) | {STYLE_DIALOG}:
    DIALOG_HANDLERS[dialogName] = submitSetting


## ---- a credential: its form ----

## A credential's form shows the masked value; Reveal reads it whole, held in the dialog alone.
readingDialogs(CREDENTIAL_DIALOG)
CREDENTIAL_READ = "full:credential"
CREDENTIAL_SAYS = {
    "form": "Its value is shown in the form of a credential: its first quarter, then * for the rest. Reveal (Ctrl-R) shows it whole until this closes.",
    "reading": "its value is being read",
    "scope": "its scope is not known here, so its value cannot be read",
    "failed": "its value could not be read: %s",
}


## The value whole, under the form's lines and in its field; it goes with the dialog.
def revealedShown(dialog, value):
    control = dialogControl(dialog, "about")
    base = control.setdefault("shownBase", list(control["lines"]))
    control["lines"] = list(base) + ["", "Its value, whole:", value]


def credentialFits(state, row):
    return bool(row and row.get("line")) and row["line"]["state"] in STATES_SECRET


## Enter on a credential: its form; a line not changed from here has Close and Reveal only.
def askCredential(state, row):
    line = row["line"]
    if scopeLine(line) and changeRefusal(line):
        return askScopeLine(state, row)
    ## the scope the setting reader is asked for it, None where the screen does not know it
    scope = (CREDENTIAL_SCOPE[line["subject"]] or line["group"]) if line["subject"] in CREDENTIAL_SCOPE else None
    refusal = changeRefusal(line)
    state.answer = None
    fill = {"about": {"lines": [("key", line["key"]), ("scope", scope or "unknown"), ("change", "no: " + refusal if refusal else "yes"),
                                CREDENTIAL_SAYS["form"]]},
            "words": {"value": line["value"]}}
    about = {"line": line, "target": {"kind": "credential", "id": line["key"], "level": scope or ""},
             "masked": line["value"], "whole": None, "asked": False, "viewKey": viewKeyOf(state)}
    dialog = openDialog(state, CREDENTIAL_DIALOG, fill, about, line.get("label") or line["key"])
    if refusal:
        dialog["buttons"] = [("cancel", "Close"), ("reveal", "Reveal")]
    return ""


## Reveal: reads the credential whole once; fillCredential shows it, and the form stays open.
def revealCredential(state, dialog):
    about = dialog["about"]
    if not about["target"]["level"]:
        return CREDENTIAL_SAYS["scope"]
    state.plans.pop(CREDENTIAL_READ, None)
    state.forced.add(CREDENTIAL_READ)
    about["asked"] = True
    return CREDENTIAL_SAYS["reading"]


## At every turn the form is open: the answered read fills the field, or says why it could not.
def fillCredential(state, dialog):
    about = dialog["about"]
    target = about["target"]
    plan = state.plans.get(CREDENTIAL_READ)
    if not about["asked"] or plan is None or plan["words"] != readWords(READS[CREDENTIAL_READ], state, {"id": target["id"], "level": target["level"]}, False):
        return
    state.plans.pop(CREDENTIAL_READ, None)
    about["asked"] = False
    if plan["error"] or not plan["value"]:
        dialog["says"] = CREDENTIAL_SAYS["failed"] % (plan["error"] or "it holds none")
        return
    about["whole"] = plan["value"]
    dialogControl(dialog, "words")["value"] = plan["value"]
    revealedShown(dialog, plan["value"])
    dialog["says"] = ""


## OK saves only where the line is changed from here and the field holds neither value the form showed.
def submitCredential(state, dialog, button):
    about = dialog["about"]
    if button == "reveal":
        return revealCredential(state, dialog)
    if changeRefusal(about["line"]) or dialogValue(dialog, "words") in (about["masked"], about["whole"]):
        return None
    return submitSetting(state, dialog, button)


ACTION_HANDLERS["credential"] = askCredential
ACTION_FITS["credential"] = credentialFits
DIALOG_HANDLERS[CREDENTIAL_DIALOG] = submitCredential
DIALOG_FILLS[CREDENTIAL_DIALOG] = fillCredential
DIALOG_KEYS[CREDENTIAL_DIALOG] = ("CTRL-r", "Reveal", lambda state, dialog: pressButton(state, "reveal"))


## A root's left pane: its subjects, those with missing lines first, and its fixed folders.
def digestSummary(state, path, row, form):
    root = levelKey(path)
    if root not in state.rows:
        return None
    subjects = [held["subject"] for held in state.rows[root] if held.get("subject")]
    lacks = lambda subject: len([line for line in subject["lines"] if line["state"] in STATES_MISSING])
    ordered = sorted(subjects, key=lambda subject: 0 if lacks(subject) else 1)
    rows = [[subject.get("label") or subject["name"], str(len(subject["lines"])), str(lacks(subject)) if lacks(subject) else "-",
             SUBJECT_WORDS.get(subject["name"], "-")] for subject in ordered]
    looks = [[None, None, LEVEL_WARN if lacks(subject) else None, None] for subject in ordered]
    for folderId, label, kind, dive in FIXED_ROWS.get(root, ()):
        held = state.rows.get(levelKey(path + [folderId]))
        rows.append([label, str(len([one for one in held if one["kind"] != "group"])) if held is not None else "-", "-", FOLDER_WORDS.get(folderId, "-")])
        looks.append(None)
    if not rows:
        return ["No subjects."]
    return tableSummaryLines(state, ("SUBJECT", "LINES", "MISSING", "WHAT"), rows, ("key", "text", "text", "text"), looks=looks)


## What the left pane shows of the row selected in a subject: a line, as a parameter; a group of lines, as its table.
def settingsFocus(state, row):
    if row.get("line"):
        return settingLines(row["line"], state.viewWidth, placer(state))
    if row.get("lineGroup"):
        return groupLines(state, row["lineGroup"], placer(state))
    return None


## ---- the plugin: `Settings` ----

## The `lines` places of the digest changed by these forms wherever listed, also in `Team Members`.
registerPlugin({
    "name": "settings",
    "apps": ("agents", "local", "source", "deploy", "remote"),
    "root": {"id": "settings", "label": "Settings", "go": "S~e~ttings", "group": "setup"},
    "registries": {"lines": "place"},
    "focus": {"settings/*": "settingsFocus"},
    "summaries": {
        "settings": {"lines": "digestSummary"},
        "settings/*": {"lines": "subjectSummary"},
    },
    "reads": {
        ## One read fills both roots and every subject level under them (parseDigestLevels).
        "list:settings": {"operation": ["--manager-config-digest", "--full"], "rows": "digest"},
        "list:settings/*": {"from": "list:settings"},
        ## One credential whole, read only when its form asks, by the setting reader from scope {level}, key {id}.
        "full:credential": {"operation": ["--agents-config-option", "{level}", "--select", "{id}"], "rows": "credential-read", "kind": "plan", "demand": True},
    },
    "commands": (
        {"name": "credential", "keys": ("ENTER",), "menu": ("view", 3), "label": "Open the cr~e~dential", "status": "Open", "window": "list",
         "views": ("settings/*", "@configuration/*"), "for": "a credential", "on": ("settings/*:record", "@configuration/*:record"), "only": True, "tells": True, "enters": True,
         "with": (("settings", "lines"),), "does": ("action", "credential")},
        {"name": "setting", "keys": ("ENTER",), "menu": ("view", 3), "label": "~C~hange the setting", "status": "Change", "window": "list",
         "views": ("settings/*", "@configuration/*"), "for": "a setting", "on": ("settings/*:record", "@configuration/*:record"), "only": True, "enters": True, "says": "change",
         "with": (("settings", "lines"),), "does": ("action", "setting"), "calls": ("set",)},
    ),
})


## The levels of the `digest` read: registered with the list, so the list asks the form rather than naming this parser.
def digestLevels(readKey, level, text):
    return parseDigestLevels(readKey, text)


ROW_FORMS["digest"] = {"parse": digestLevels}
