##
## AgentsManagerScreen.PassOn.py -- `p` in Pending Questions: a question is passed on to another person, who then answers it.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself. It stands beside LocalManagerScreen.Pending.py, whose reads say what a question is.
##

CALLS["pass"] = ["--manager-pending-reply-pass", "--id", "{id}"]
CALL_WORDS["pass"] = "--reason"
ASK_ACT_WORDS["pass"] = "the passing on"
ASK_ACT_ROWS["passed"] = (("asked of", "by", "reason"), "passed on, still open: it waits for %(asked of)s now")
## The kinds that go to another person: what they answer is their own word. A verdict that gives access, or judges work, stays with whom it was asked of.
PASS_KINDS = ("-", "question", "decision", "readback")
PASS_NOBODY = ("", "nobody picked yet")
PASS_OWNER = ("human-owner", "the owner of the rig")
DIALOGS["pass"] = {"title": "Pass on", "feeds": "pass", "first": "who", "reads": ("list:contacts",),
                   "controls": ({"name": "about", "kind": "text"},
                                {"name": "who", "kind": "list", "label": "To", "required": "nothing is passed on: nobody is picked"},
                                {"name": "words", "kind": "input", "label": "Reason, or none"}),
                   "buttons": (("ok", "Pass on"), ("cancel", "Cancel"))}


def passFits(state, row):
    acts = askActsOf(state, row)
    return acts is not None and acts["question"]["status"] == "reply-pending" and acts["question"]["kind"] in PASS_KINDS


def passRefusal(state, row):
    acts = askActsOf(state, row)
    if acts is not None and acts["question"]["status"] == "reply-pending":
        return "a %s is granted by the one it was asked of, and is passed to nobody" % acts["question"]["kind"] if acts["question"]["kind"].startswith("permission") \
            else "a %s is the word of the one it was asked of, and is passed to nobody" % acts["question"]["kind"]
    return askRefusal(state, row, "this %(kind)s takes no answer any more: it is %(status)s")


def askPass(state, row):
    if not passFits(state, row):
        return askUnread(state, row) if askActsOf(state, row) is None else ""
    question = askActsOf(state, row)["question"]
    state.answer = None
    openDialog(state, "pass", {"about": {"lines": [
        "PASS ON the %s of %s: it stays open, and only the person you pick can answer it then. It waits for %s now." % ("question" if question["kind"] == "-" else question["kind"], question["asker"], PASS_OWNER[1] if question["addressee"] == PASS_OWNER[0] else question["addressee"]),
        " ", row["ask"]["values"].get("question", "")]},
        "who": {"options": [("", "reading the people the team knows")]}},
        {"id": row["id"], "viewKey": viewKeyOf(state), "addressee": question["addressee"], "filled": False},
        "Pass on the %s of %s" % ("question" if question["kind"] == "-" else question["kind"], question["asker"]))
    return ""


## The people, once they are read: the owner first, and never the one it waits for already.
def fillPass(state, dialog):
    if dialog["about"]["filled"] or pluginLevel("contacts") not in state.rows:
        return
    dialog["about"]["filled"] = True
    passList = [PASS_NOBODY, PASS_OWNER] + [(row["contact"]["id"], row["contact"]["name"]) for row in state.rows[pluginLevel("contacts")] if row.get("contact")]
    dialogControl(dialog, "who").update(options=[passOption for passOption in passList if passOption[0] != dialog["about"]["addressee"]], value="", at=0)


def submitPass(state, dialog, button):
    askId = dialog["about"]["id"]
    passReason = dialogValue(dialog, "words").strip()
    askCall(state, "pass", askId, callWords("pass", askId) + ["--to", dialogValue(dialog, "who")] + ([CALL_WORDS["pass"], passReason] if passReason else []),
            None, {"viewKey": dialog["about"]["viewKey"]})
    state.notice = "pass asked of the tooling"
    state.noticeOf = None
    return None


DIALOG_FILLS["pass"] = fillPass
DIALOG_HANDLERS["pass"] = submitPass
ACTION_HANDLERS["pass"] = askPass
ACTION_FITS["pass"] = passFits
ACTION_REFUSALS["pass"] = passRefusal

registerPlugin({
    "name": "pass-on",
    "apps": ("agents",),
    "commands": (
        {"name": "pass", "keys": ("p",), "menu": ("question", 1), "label": "~P~ass on", "status": "Pass on", "window": "list", "after": "dismiss",
         "views": ("pending",), "for": "a question", "on": ("pending:record",), "does": ("action", "pass"), "calls": ("pass",)},
    ),
})
