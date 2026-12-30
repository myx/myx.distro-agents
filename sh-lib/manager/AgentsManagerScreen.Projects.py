##
## AgentsManagerScreen.Projects.py -- the folder Foreign projects: the limited projects that declare access rows or tools, what each declares, and the approval of one by the human-owner.
## It stands in Contacts always, and in Pending Questions, with its number, while a project waits for an approval. Its reads and acts are `--manager-access-project*`.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the order of its PARTS, and it is never run by itself.
##

## Each state of a project in words.
PROJECT_STATES = {"waiting": "Waits for your approval", "changed": "Changed since its approval", "approved": "Approved"}

## Each kind of row a project declares: its heading, and the heads of its table.
PROJECT_SECTIONS = (
    ("feature", "Access it declares", ("ID", "TIER", "GIVEN BY", "TITLE", "PURPOSE")),
    ("role", "Roles", ("ROLE", "WHAT", "VALUE")),
    ("keyword", "Words", ("WORD", "KIND", "COUNT", "GIVEN BY", "TITLE")),
    ("part", "Tools", ("TOOL", "NAME", "TIER")),
    ("call", "What the tools do", ("TOOL", "CALL", "DOES", "NEEDS", "TITLE")),
)

CALLS["project-approve"] = ["--manager-access-project-approve", "{id}"]
CALLS["project-drop"] = ["--manager-access-project-drop", "{id}"]
for projectAct, projectTitle, projectButton in (("project-approve", "Approve", "Approve"), ("project-drop", "Take the approval back", "Take back")):
    DIALOGS[projectAct] = {"title": projectTitle, "feeds": projectAct, "controls": ({"name": "about", "kind": "text"},), "buttons": (("ok", projectButton), ("cancel", "Cancel"))}


## The levels of the read `projects`: a row for each limited project, what waits first.
def projectsLevels(readKey, level, text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if len(fields) >= 3 and fields[1] in PROJECT_STATES:
            row = newRow(fields[0], "%s  %s" % (fields[0], fields[1]), "project", False, fields)
            row["project"] = dict(zip(("id", "state", "digest", "who", "when"), fields + ["", ""]))
            rows.append(row)
    return {level: sorted(rows, key=lambda row: row["project"]["state"] == "approved")}


## What one project declares: its own row, then each row with its mark, the kind and the fields.
def parseProjectDeclares(text):
    declares = {"id": "", "rows": []}
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "project" and len(fields) >= 4:
            declares.update(zip(("id", "state", "digest", "who", "when"), fields[1:] + ["", ""]))
        elif len(fields) >= 3:
            declares["rows"].append({"mark": fields[0], "kind": fields[1], "cells": fields[2:]})
    return declares


ROW_FORMS["projects"] = {"parse": projectsLevels}
VIEW_FORMS["project-declares"] = dict(formRow("project-declares", parseProjectDeclares, "always"), fills="info")


## The read of the project selected, or None while it has not come.
def projectRead(state, row):
    declares = state.view["info"]
    return declares if row is not None and row.get("project") and declares and declares["id"] == row["id"] else None


## The left window of a project: its state, who approved it, and a table for each kind of what it declares. What is new or gone is marked only where the project was approved before.
def projectFocus(state, row):
    if not row.get("project"):
        return None
    declares = projectRead(state, row)
    if declares is None:
        readFailed = state.failed.get("view:" + viewKeyOf(state))
        return ["%s could not be read: %s" % (row["id"], readFailed)] if readFailed else None
    focusLines = [looked(row["id"], BOLD), PROJECT_STATES[declares["state"]]] + factLines([("approved by", absent(declares["who"])), ("approved at", absent(declares["when"]))], state.viewWidth)
    if declares["digest"].startswith("no digest: "):
        return focusLines + [""] + wrapToCells("It cannot be approved: " + declares["digest"][len("no digest: "):], max(10, state.viewWidth - 1))
    if declares["state"] == "changed" and all(held["mark"] == "kept" for held in declares["rows"]):
        focusLines += ["", "What it declares is as approved. Its programs changed."]
    for sectionKind, sectionTitle, sectionHeads in PROJECT_SECTIONS:
        sectionRows = [(["" if held["mark"] == "kept" else held["mark"]] if declares["state"] == "changed" else []) + (held["cells"] + [""] * len(sectionHeads))[:len(sectionHeads)]
                       for held in declares["rows"] if held["kind"] == sectionKind]
        if sectionRows:
            focusLines += ["", looked(sectionTitle, BOLD)] + summaryTable((("CHANGE",) if declares["state"] == "changed" else ()) + sectionHeads, sectionRows, state.viewWidth)
    return focusLines + [""] + wrapToCells("Files outside its access files and the folders of its tools are not covered by the approval.", max(10, state.viewWidth - 1))


## The table of the folder, or that there is no such project.
def projectsSummary(state, path, row, form):
    rows = listedRows(state, path)
    if rows is None:
        return None
    if not rows:
        return [looked("No foreign project declares access rows or tools.", BOLD)]
    return tableSummaryLines(state, ("PROJECT", "STATE", "APPROVED BY", "APPROVED AT"), [[held["id"], held["project"]["state"], absent(held["project"]["who"]), absent(held["project"]["when"])] for held in rows],
                             ("key", "enum", "text", "text"))


## How many projects wait, None before that is known; and whether the folder stands in Pending Questions.
def projectsWaiting(state):
    return int(state.counters["projects"]) if "projects" in state.counters else None


def projectNeeds(state):
    return None if projectsWaiting(state) is None else [{"id": "projects", "label": "Projects To Approve", "count": projectsWaiting(state), "place": "@pending/foreign-projects"}]


def projectsWaitHere(state, path):
    return bool(projectsWaiting(state))


## Why the approval of that project is not asked for, or nothing where it can be.
def projectApproveRefusal(state, row):
    declares = projectRead(state, row)
    if declares is None:
        return "that project has not been read yet" if row is not None and row.get("project") else "that is no project"
    if declares["digest"].startswith("no digest: "):
        return "it cannot be approved: " + declares["digest"][len("no digest: "):]
    return "it is approved" if declares["state"] == "approved" else ""


def projectDropRefusal(state, row):
    return "" if row is not None and row.get("project") and row["project"]["state"] != "waiting" else "there is no approval to take back"


## Asks before the approval of what the left window shows: the digest that goes with it is that of the read shown.
def askProjectApprove(state, row):
    declares = projectRead(state, row)
    writeCalls = [held["cells"] for held in declares["rows"] if held["kind"] == "call" and held["mark"] != "gone" and held["cells"][2] == "write"]
    openDialog(state, "project-approve", {"about": {"lines": [
        "Its access rows count from then on, and its programs run on this rig, with the rights of the account the rig runs as.",
        "What writes: " + ", ".join((held + [""])[4] or held[1] for held in writeCalls) if writeCalls else "None of its tools writes.",
        "A later change of these files needs a new approval.",
    ]}}, {"id": row["id"], "words": [declares["digest"]], "viewKey": viewKeyOf(state)}, "Approve: " + row["id"])
    return ""


def askProjectDrop(state, row):
    openDialog(state, "project-drop", {"about": {"lines": ["Its access rows count no more, and its tools are gone, until it is approved again."]}},
               {"id": row["id"], "words": [], "viewKey": viewKeyOf(state)}, "Take the approval back: " + row["id"])
    return ""


def submitProjectSet(state, dialog, button):
    about = dialog["about"]
    askCall(state, dialog["name"], about["id"], callWords(dialog["name"], about["id"]) + about["words"], None, {"viewKey": about["viewKey"], "id": about["id"]})
    return None


ACTION_HANDLERS["project-approve"] = askProjectApprove
ACTION_HANDLERS["project-drop"] = askProjectDrop
ACTION_FITS["project-approve"] = lambda state, row: not projectApproveRefusal(state, row)
ACTION_FITS["project-drop"] = lambda state, row: not projectDropRefusal(state, row)
ACTION_REFUSALS["project-approve"] = projectApproveRefusal
ACTION_REFUSALS["project-drop"] = projectDropRefusal
DIALOG_HANDLERS["project-approve"] = DIALOG_HANDLERS["project-drop"] = submitProjectSet
ACTION_ANSWERS["project-approve"] = lambda text, about, width: ("the approval", [], "approved: " + about["id"])
ACTION_ANSWERS["project-drop"] = lambda text, about, width: ("taking the approval back", [], "no longer approved: " + about["id"])


## ---- the plugin: `Foreign projects` ----

PROJECT_LEVELS = ("@contacts/foreign-projects", "@pending/foreign-projects")
PROJECT_PLACES = tuple(projectLevel + ":project" for projectLevel in PROJECT_LEVELS)

registerPlugin({
    "name": "projects",
    "apps": ("agents",),
    "rows": {
        "@contacts": (("foreign-projects", "Foreign projects", "projects-folder", True),),
        "@pending": (("foreign-projects", "Foreign projects", "projects-folder", True, "projectsWaitHere"),),
    },
    "counted": dict((projectLevel, "projectsWaiting") for projectLevel in PROJECT_LEVELS),
    "integrates": {"dashboard": {"needs": ({"ids": ("projects",), "from": "projectNeeds"},)}},
    "summaries": dict((projectLevel, {"lines": "projectsSummary"}) for projectLevel in PROJECT_LEVELS),
    "focus": dict((projectLevel, "projectFocus") for projectLevel in PROJECT_LEVELS),
    "reads": dict([
        ("list:" + PROJECT_LEVELS[0], {"operation": ["--manager-access-projects"], "rows": "projects", "count": "projects"}),
        ("list:" + PROJECT_LEVELS[1], {"operation": ["--manager-access-projects"], "rows": "projects"}),
    ] + [("view:" + projectPlace, {"operation": ["--manager-access-project-read", "{id}"], "rows": "project-declares", "needs": "project"}) for projectPlace in PROJECT_PLACES]),
    "commands": (
        {"name": "projectapprove", "keys": ("ENTER", "y"), "menu": ("view", 3), "label": "~A~pprove the project...", "status": "Approve", "window": "list", "views": PROJECT_LEVELS,
         "for": "a foreign project", "on": PROJECT_PLACES, "only": True, "says": "approve", "does": ("action", "project-approve"), "calls": ("project-approve",)},
        {"name": "projectdrop", "keys": ("d",), "menu": ("view", 3), "label": "Take the approval ~b~ack...", "status": "Take back", "window": "list", "views": PROJECT_LEVELS,
         "for": "a foreign project", "on": PROJECT_PLACES, "does": ("action", "project-drop"), "calls": ("project-drop",)},
    ),
})
