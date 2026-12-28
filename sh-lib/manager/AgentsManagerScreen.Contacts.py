##
## AgentsManagerScreen.Contacts.py -- the root Contacts: the people and organisations of the team data, who each is and where each stands.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the contacts of the team data ----

## What `--manager-team-data-contacts` printed: a row per organisation (`organisation <id> <name> <domains>`) and per person
## (`contact <id> <name> <organisation> <e-mails> <team tier> <project and product tiers> <keywords>`), `-` where a record gives nothing.
def parseContactRows(text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "organisation" and len(fields) >= 4:
            row = newRow(fields[1], "%s  (organisation)  %s" % (fields[2] or fields[1], fields[3]), "organisation", False, fields)
            row["organisation"] = {"id": fields[1], "name": fields[2] or fields[1], "domains": fields[3] or "-"}
            rows.append(row)
        elif fields[0] == "contact" and len(fields) >= 7:
            person = {"id": fields[1], "name": fields[2], "org": fields[3], "email": fields[4], "tier": fields[5], "scopes": fields[6],
                      "keywords": fields[7].split(", ") if len(fields) > 7 and fields[7] != "-" else []}
            label = "%s  %s%s" % (person["name"], person["tier"], "" if person["scopes"] == "-" else "  " + person["scopes"])
            row = newRow(fields[1], label, "contact", False, fields)
            row["contact"] = person
            rows.append(row)
    return rows


## The levels of the `contacts` read: registered with the list, so the list asks the read's form rather than naming this parser.
def contactsLevels(readKey, level, text):
    return {level: parseContactRows(text)}


ROW_FORMS["contacts"] = {"parse": contactsLevels}


## The project and product tiers of one contact, as (scope, tier) pairs, from the `<scope>=<tier>,...` text of its row; `-` gives none.
def contactScopeTiers(scopesText):
    return [tuple(entry.split("=", 1)) for entry in scopesText.split(",") if "=" in entry]


## The table of Contacts: each person by name, organisation, e-mails, the tier for the whole team, and the project and product
## tiers; then the organisations with their domains. Plainly where the team data holds none.
def contactsSummary(state, path, row, form):
    rows = state.rows.get(levelKey(path))
    if rows is None:
        return None
    people = [held["contact"] for held in rows if held.get("contact")]
    organisations = [held["organisation"] for held in rows if held.get("organisation")]
    if not people and not organisations:
        return [looked("No contact is recorded in this team data.", BOLD)]
    lines = []
    if people:
        lines += tableSummaryLines(state, ("NAME", "ORGANISATION", "E-MAIL", "TEAM TIER", "PROJECT / PRODUCT TIERS"),
                                   [[one["name"], one["org"], one["email"], one["tier"], one["scopes"]] for one in people],
                                   ("key", "text", "text", "enum", "text"))
        scopeRows = sorted((scope, one["name"], tier) for one in people for scope, tier in contactScopeTiers(one["scopes"]))
        if scopeRows:
            lines += [""] + tableSummaryLines(state, ("SCOPE", "CONTACT", "TIER"), [list(scopeRow) for scopeRow in scopeRows], ("key", "text", "enum"))
    if organisations:
        lines += [""] + tableSummaryLines(state, ("ORGANISATION", "ID", "DOMAINS"),
                                          [[one["name"], one["id"], one["domains"]] for one in organisations], ("key", "text", "text"))
    return lines


## The page of the contact selected, from the row already read: its tier for the team and its tier at each project and product it holds one for. An organisation gives none.
def contactFocus(state, row):
    person = row.get("contact")
    if person is None:
        return None
    return [looked(person["name"], BOLD)] + factLines([("organisation", absent(person["org"])), ("e-mail", absent(person["email"])), ("team tier", absent(person["tier"]) or "none")]
                                                      + [("tier at " + scope, tier) for scope, tier in contactScopeTiers(person["scopes"])]
                                                      + [("" if wordAt else "keywords", wordText) for wordAt, wordText in enumerate(person["keywords"])], state.viewWidth)


## ---- the holders of a scope ----

## The levels of the `contactscopes` read, the scopes the holders are asked for: the team, then each scope a contact holds an entry for, by name, from the rows `--manager-team-data-contacts` printed.
def contactScopesLevels(readKey, level, text):
    scopeSet = set()
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "contact" and len(fields) >= 7:
            scopeSet.update(scope for scope, tier in contactScopeTiers(fields[6]))
    return {level: [newRow(scope, scope, "holder-scope", True) for scope in ["team"] + sorted(scopeSet)]}


## The levels of the `holders` read, what `--manager-team-data-holders` printed: `holder <contact id> <tier> <via>`, a row for each contact that holds at least tier-contact at the scope.
def holdersLevels(readKey, level, text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "holder" and len(fields) >= 4:
            row = newRow(fields[1], "%s  %s  %s" % (fields[1], fields[2], fields[3]), "holder", False, fields)
            row["holder"] = {"id": fields[1], "tier": fields[2], "via": fields[3]}
            rows.append(row)
    return {level: rows}


ROW_FORMS["contactscopes"] = {"parse": contactScopesLevels}
ROW_FORMS["holders"] = {"parse": holdersLevels}


## The table of the holders of the scope a level stands for: each contact by its id, its highest tier there, and where that tier comes from, `team` or the scope. Plainly where none holds.
def holdersSummary(state, path, row, form):
    rows = state.rows.get(levelKey(path))
    if rows is None:
        return None
    holders = [held["holder"] for held in rows if held.get("holder")]
    if not holders:
        return [looked("No contact holds a tier at %s." % path[-1], BOLD)]
    return tableSummaryLines(state, ("HOLDER", "TIER", "VIA"), [[one["id"], one["tier"], one["via"]] for one in holders], ("key", "enum", "text"))


## ---- a tier written from the page: the form, its plan, the word ----

## The tier words, lowest first, as the tooling takes them.
CONTACT_TIERS = ("tier-moot", "tier-contact", "tier-client", "tier-admin", "tier-owner")
CONTACT_TIER_PLAN_READ = "full:contact-tier-plan"

CALLS["contact-tier"] = ["--manager-contact-tier", "{id}"]
PLAN_FORMS["contact-tier-plan"] = formRow("contact-tier-plan", lambda planContactTierText: planContactTierText, "reading-dialog")

DIALOGS["contact-tier"] = {"title": "Set a tier", "feeds": "contacttier", "first": "scope",
                           "controls": ({"name": "about", "kind": "text"},
                                        {"name": "scope", "kind": "input", "label": "Scope: a project or a product, none for the whole team"},
                                        {"name": "tier", "kind": "radios", "label": "Tier"}),
                           "buttons": (("plan", "Show the plan"), ("cancel", "Cancel"))}
DIALOGS["contact-tier-plan"] = {"title": "Write the tier", "feeds": "contacttier", "reads": ("full:{kind}",), "first": "word",
                                "controls": ({"name": "about", "kind": "text"},
                                             {"name": "word", "kind": "input", "label": "Type %s to write" % KILL_WORD, "exactly": KILL_WORD,
                                              "required": "nothing is written: the word typed is not %s" % KILL_WORD}),
                                "buttons": (("write", "Write"), ("cancel", "Cancel"))}
readingDialogs("contact-tier-plan")


## `e` on a contact: the form of one tier of it, standing at its tier for the team.
def askContactTier(state, row):
    person = row.get("contact") if row else None
    if person is None:
        return ""
    state.answer = None
    openDialog(state, "contact-tier",
               {"about": {"lines": [("contact", person["name"]), "The plan is shown next: nothing is written before it."]},
                "tier": {"options": [(word, word) for word in CONTACT_TIERS], "value": person["tier"] if person["tier"] in CONTACT_TIERS else "tier-contact"}},
               {"id": person["id"], "name": person["name"], "viewKey": viewKeyOf(state)})
    return ""


## Show the plan: the dialog of the plan opens and asks the operation with `--plan`.
def submitContactTier(state, dialog, button):
    about = dialog["about"]
    scope = dialogValue(dialog, "scope").strip()
    tier = dialogValue(dialog, "tier")
    words = ["--scope-tier", "%s=%s" % (scope, tier)] if scope and scope != "team" else ["--tier", tier]
    state.plans.pop(CONTACT_TIER_PLAN_READ, None)
    state.forced.add(CONTACT_TIER_PLAN_READ)
    closeDialog(state)
    openDialog(state, "contact-tier-plan",
               {"about": {"lines": [("contact", about["name"]), "The plan is being read; nothing is written by reading it."]}},
               {"id": about["id"], "name": about["name"], "words": words, "plan": None, "viewKey": about["viewKey"],
                "target": {"kind": "contact-tier-plan", "id": about["id"], "level": "", "read": ["--manager-contact-tier", about["id"]] + words + ["--plan"]}})
    return None


## At every turn while the dialog of the plan is open: once the plan has answered, its rows stand in it, or why it was refused.
def fillContactTierPlan(state, dialog):
    about = dialog["about"]
    if about["plan"] is not None:
        return
    plan = state.plans.get(CONTACT_TIER_PLAN_READ)
    if plan is None or plan["words"] != readWords(READS[CONTACT_TIER_PLAN_READ], state, {"id": about["id"], "_operation": about["target"]["read"]}, False):
        return
    state.plans.pop(CONTACT_TIER_PLAN_READ, None)
    rows = [line.split("\t") for line in plan["rows"].splitlines() if line.startswith("tier\t")]
    blocked = plan["error"] or ("" if rows else "the operation printed no plan")
    about["plan"] = {"blocked": blocked}
    lines = [("contact", about["name"])]
    if blocked:
        lines.append("Nothing is written: %s" % blocked)
    else:
        lines.extend("%s  %s  ->  %s" % tuple(fields[1:4]) for fields in rows)
        lines.append("The word %s, typed whole, and Write or Enter: that writes. Cancel and Esc write nothing." % KILL_WORD)
    dialogControl(dialog, "about")["lines"] = lines


## Write: only with a plan that was shown and was not refused.
def submitContactTierPlan(state, dialog, button):
    about = dialog["about"]
    if about["plan"] is None:
        return "the plan is being read: Write waits for it"
    if about["plan"]["blocked"]:
        return "nothing is written: the plan was refused"
    askCall(state, "contact-tier", about["id"], callWords("contact-tier", about["id"]) + about["words"], None, {"viewKey": about["viewKey"]})
    state.notice = "asked of the tooling: the tier of %s" % about["name"]
    state.noticeOf = None
    return None


## What the write printed: its rows for the left pane, its `CONTACT:` line for the status line.
def contactTierAnswer(text, about, width):
    rows = [line.split("\t") for line in text.splitlines() if line.startswith("tier\t")]
    said = next((line for line in text.splitlines() if line.startswith("CONTACT: ")), "")
    return "the tier", fieldLines([("tier at " + fields[1], "%s -> %s" % (fields[2], fields[3])) for fields in rows], width), said or "the write printed no contact"


DIALOG_HANDLERS["contact-tier"] = submitContactTier
DIALOG_HANDLERS["contact-tier-plan"] = submitContactTierPlan
DIALOG_FILLS["contact-tier-plan"] = fillContactTierPlan
ACTION_HANDLERS["contacttier"] = askContactTier
ACTION_FITS["contacttier"] = lambda state, row: bool(row and row.get("contact"))
ACTION_REFUSALS["contacttier"] = lambda state, row: "that is no contact"
ACTION_ANSWERS["contact-tier"] = contactTierAnswer


## ---- a keyword given or taken on the page ----

CALLS["contact-keyword"] = ["--manager-contact-keyword", "{id}"]

DIALOGS["contact-keyword"] = {"title": "Keywords of a contact", "feeds": "contactkeyword", "first": "keyword",
                              "controls": ({"name": "about", "kind": "text"},
                                           {"name": "keyword", "kind": "input", "label": "Keyword to give, as login:<account> or role:<role>"},
                                           {"name": "act", "kind": "radios", "label": "What is done"}),
                              "buttons": (("write", "Write"), ("cancel", "Cancel"))}


## `k` on a contact: the form that gives the keyword typed, or takes away one the contact holds.
def askContactKeyword(state, row):
    person = row.get("contact") if row else None
    if person is None:
        return ""
    state.answer = None
    openDialog(state, "contact-keyword",
               {"about": {"lines": [("contact", person["name"]), "A keyword gives what the projects declare for it."]},
                "act": {"options": [("", "Give the keyword typed above")] + [(wordText, "Take away " + wordText) for wordText in person["keywords"]], "value": ""}},
               {"id": person["id"], "name": person["name"], "viewKey": viewKeyOf(state)})
    return ""


def submitContactKeyword(state, dialog, button):
    about = dialog["about"]
    takenWord, typedWord = dialogValue(dialog, "act"), dialogValue(dialog, "keyword").strip()
    if takenWord and typedWord:
        return "nothing is written: a keyword is typed and another is chosen to be taken away"
    actWords = ["take", takenWord] if takenWord else ["give", typedWord]
    if not actWords[1]:
        return "nothing is written: no keyword is typed"
    askCall(state, "contact-keyword", about["id"], callWords("contact-keyword", about["id"]) + actWords, None, {"viewKey": about["viewKey"]})
    state.notice = "asked of the tooling: a keyword of %s" % about["name"]
    state.noticeOf = None
    return None


## What the write printed is its `CONTACT:` line alone, for the status line.
def contactKeywordAnswer(text, about, width):
    saidLine = next((line for line in text.splitlines() if line.startswith("CONTACT: ")), "the write printed no contact")
    return "the keyword", [saidLine], saidLine


DIALOG_HANDLERS["contact-keyword"] = submitContactKeyword
ACTION_HANDLERS["contactkeyword"] = askContactKeyword
ACTION_FITS["contactkeyword"] = lambda state, row: bool(row and row.get("contact"))
ACTION_REFUSALS["contactkeyword"] = lambda state, row: "that is no contact"
ACTION_ANSWERS["contact-keyword"] = contactKeywordAnswer


## ---- the plugin: `Contacts` ----

CONTACTS_READS = {
    ## Every organisation and person of the team data, one read.
    "list:contacts": {"operation": ["--manager-team-data-contacts"], "rows": "contacts"},
    ## One record, whole, read once it is selected.
    "view:contacts:contact": {"operation": ["--manager-team-data-contacts", "{id}"], "once": True},
    "view:contacts:organisation": {"operation": ["--manager-team-data-contacts", "{id}"], "once": True},
    ## The scopes the holders are asked for, and the holders of one scope, read once it is selected.
    "list:contacts/holders": {"operation": ["--manager-team-data-contacts"], "rows": "contactscopes"},
    "list:contacts/holders/*": {"operation": ["--manager-team-data-holders", "{level}"], "rows": "holders"},
    ## The plan of a tier's write, asked while its dialog is open; it writes nothing.
    CONTACT_TIER_PLAN_READ: {"operation": ["--manager-contact-tier"], "rows": "contact-tier-plan", "kind": "plan", "demand": True},
}

registerPlugin({
    "name": "contacts",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "contacts", "label": "Contacts", "go": "Con~t~acts", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "rows": {"contacts": (("holders", "Holders by scope", "holders-section", True),)},
    "focus": {"contacts": "contactFocus"},
    "summaries": {"contacts": {"lines": "contactsSummary"}, "contacts/holders/*": {"lines": "holdersSummary"}},
    "reads": CONTACTS_READS,
    "commands": (
        {"name": "contact-tier", "keys": ("e",), "menu": ("view", 3), "label": "S~e~t a tier", "status": "Tier", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "only": True, "says": "tier",
         "does": ("action", "contacttier"), "calls": ("contact-tier",)},
        {"name": "contact-keyword", "keys": ("k",), "menu": ("view", 3), "label": "~K~eywords", "status": "Keywords", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "only": True, "says": "keywords",
         "does": ("action", "contactkeyword"), "calls": ("contact-keyword",)},
    ),
    "integrates": {
        "markdown": {"on": ("contacts:contact", "contacts:organisation")},
    },
})
