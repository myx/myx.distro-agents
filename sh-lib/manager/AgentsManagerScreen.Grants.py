##
## AgentsManagerScreen.Grants.py -- the box of the grants of one contact, one session or one workspace, shown on `G`. Read only: nothing is granted, extended or revoked here.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the grants of one subject ----

GRANTS_SAYS = {
    "reading": "The grants are being read.",
    "failed": "The grants could not be read:",
    "none": "No grant is held.",
    "absent": "This session has no store, so it holds no grant.",
}


## What `--manager-grants-read` printed: `store grants <state> <count> <subject> <id>`, then `grant <kind> <tool> <target> <holder> <granted by> <time>` a grant; a row of another word, or short, is passed over.
def parseGrantsRead(text):
    held = {"state": "present", "grants": []}
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "store" and len(fields) >= 3:
            held["state"] = fields[2]
        elif fields[0] == "grant" and len(fields) >= 7:
            held["grants"].append(dict(zip(("kind", "tool", "target", "holder", "by", "time"), fields[1:7])))
    return held


PLAN_FORMS["grants-read"] = formRow("grants-read", parseGrantsRead, "reading-dialog")


## The subject a row stands for, as (word of the operation, id), or None: a contact, a session, a workspace of the Places.
def grantsSubjectOf(row):
    if row is None:
        return None
    if row.get("contact"):
        return "contact", row["contact"]["id"]
    if row.get("session"):
        return "session", row["session"]["id"]
    if row.get("place") and row["place"]["kind"] == PLACES["workspace"]:
        ## a place key is the name, or `<name>@<workspace>`; the registry rows name the workspace alone
        return "workspace", row["id"].partition("@")[0]
    return None


def grantsFits(state, row):
    return grantsSubjectOf(row) is not None


## `G`: the box of the grants of the selected subject, read anew for the box (fillGrants).
def askGrants(state, row):
    subject = grantsSubjectOf(row)
    if subject is None:
        return ""
    target = {"kind": subject[0], "id": subject[1]}
    state.plans.pop("grants:" + target["kind"], None)
    state.forced.add("grants:" + target["kind"])
    fillGrants(state, openDialog(state, "grants", None, {"target": target}, "Grants of the %s %s" % subject))
    return ""


## The box as it stands now, at every turn while it is open: that the grants are being read, that they could not be, or each grant.
def fillGrants(state, dialog):
    target = dialog["about"]["target"]
    key = "grants:" + target["kind"]
    plan = state.plans.get(key)
    if plan is None or plan["words"] != readWords(READS[key], state, {"id": target["id"]}, False):
        lines = [GRANTS_SAYS["reading"]]
    elif plan["error"]:
        lines = [GRANTS_SAYS["failed"], plan["error"]]
    elif plan["rows"]["state"] == "absent":
        lines = [GRANTS_SAYS["absent"]]
    elif not plan["rows"]["grants"]:
        lines = [GRANTS_SAYS["none"]]
    else:
        lines = []
        for grant in plan["rows"]["grants"]:
            lines.append("%s %s" % (grant["tool"], absent(grant["target"])))
            lines.append("    %s grant, holder %s" % (grant["kind"], grant["holder"]))
            if absent(grant["by"]):
                lines.append("    by %s at %s" % (grant["by"], absent(grant["time"]) or "an unrecorded time"))
    dialogControl(dialog, "text")["lines"] = lines


DIALOGS["grants"] = {"title": "Grants", "reads": ("grants:{kind}",),
                     "controls": ({"name": "text", "kind": "text"},),
                     "buttons": (("ok", "OK"),)}
readingDialogs("grants")
ACTION_HANDLERS["grants"] = askGrants
ACTION_FITS["grants"] = grantsFits
ACTION_REFUSALS["grants"] = lambda state, row: "grants are read of a contact, a session or a workspace"
DIALOG_FILLS["grants"] = fillGrants

## The levels `G` is offered at, and on their rows.
GRANTS_VIEWS = ("@contacts", "@activity/active-sessions", "@activity/closed-sessions", "@activity/top-tokens", "@places")
GRANTS_ON = ("@contacts:contact", "@activity/active-sessions:record", "@activity/closed-sessions:record", "@activity/top-tokens:record", "@places:record")

registerPlugin({
    "name": "grants",
    "apps": ("agents",),
    "reads": dict(("grants:" + subject, {"operation": ["--manager-grants-read", subject, "{id}"], "rows": "grants-read", "kind": "plan", "once": True})
                  for subject in ("contact", "session", "workspace")),
    "commands": (
        {"name": "grants", "keys": ("G",), "menu": ("view", 9), "label": "Show the ~G~rants",
         "views": GRANTS_VIEWS, "for": "a contact, a session or a workspace", "on": GRANTS_ON, "does": ("action", "grants")},
    ),
})
