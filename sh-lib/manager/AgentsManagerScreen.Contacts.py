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
                                                      + [("" if wordAt else "keywords", wordText) for wordAt, wordText in enumerate(person["keywords"])], state.viewWidth) + toolKnownLines(state, "person", row["id"])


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
    return openContactPlan(state, about, "contact-tier", words)


## What each plan of a contact says: `linesOf(rows)` gives its lines, or none where the operation printed no plan.
CONTACT_PLANS = {}
CONTACT_LOCKED = "the account of this console may not change this person"


## The dialog of the plan, `<call>-plan`, in place of the form: it asks the operation of the call with the words and `--plan`.
def openContactPlan(state, about, callName, words, planWords=None):
    planName = callName + "-plan"
    state.plans.pop("full:" + planName, None)
    state.forced.add("full:" + planName)
    closeDialog(state)
    openDialog(state, planName,
               {"about": {"lines": [("contact", about["name"]), "The plan is being read; nothing is written by reading it."]}},
               {"id": about["id"], "name": about["name"], "call": callName, "words": words, "plan": None, "viewKey": about["viewKey"],
                "target": {"kind": planName, "id": about["id"], "level": "", "read": planWords or callWords(callName, about["id"]) + words + ["--plan"]}})
    return None


## What the read of the open dialog answered, once, or None while it has not.
def contactPlanRead(state, dialog):
    planRead = "full:" + dialog["name"]
    plan = state.plans.get(planRead)
    if plan is None or plan["words"] != readWords(READS[planRead], state, {"id": dialog["about"]["id"], "_operation": dialog["about"]["target"]["read"]}, False):
        return None
    ## the reason alone, without the name of the tool and of the operation
    return dict(state.plans.pop(planRead), error=re.sub(r"^.*ERROR: --[a-z-]+: ", "", plan["error"] or ""))


## At every turn while the dialog of a plan is open: once the plan has answered, its rows stand in it, or why it was refused.
def fillContactPlan(state, dialog):
    about = dialog["about"]
    plan = None if about["plan"] is not None else contactPlanRead(state, dialog)
    if plan is None:
        return
    planRows = [line.split("\t") for line in plan["rows"].splitlines()]
    planRefused = plan["error"] or (CONTACT_LOCKED if "what" in CONTACT_PLANS[dialog["name"]] and ["mayChange", "no"] in planRows else "")
    planLines = None if planRefused else CONTACT_PLANS[dialog["name"]]["linesOf"](planRows)
    about["plan"] = {"blocked": planRefused or ("" if planLines else "the operation printed no plan")}
    dialogControl(dialog, "about")["lines"] = [("contact", about["name"])] + (planLines or [CONTACT_PLANS[dialog["name"]].get("refused", "Nothing is written: %s") % about["plan"]["blocked"]])


## Write: only with a plan that was shown and was not refused.
def submitContactPlan(state, dialog, button):
    about = dialog["about"]
    if about["plan"] is None:
        return "the plan is being read: Write waits for it"
    if about["plan"]["blocked"]:
        return "nothing is written: the plan was refused"
    askCall(state, about["call"], about["id"], callWords(about["call"], about["id"]) + about["words"], about.get("input"), {"viewKey": about["viewKey"]})
    state.notice = "asked of the tooling: %s of %s" % (CONTACT_PLANS[dialog["name"]]["what"], about["name"])
    state.noticeOf = None
    return None


def contactTierPlanLines(rows):
    tierLines = ["%s  %s  ->  %s" % tuple(fields[1:4]) for fields in rows if fields[0] == "tier"]
    return tierLines and tierLines + ["The word %s, typed whole, and Write or Enter: that writes. Cancel and Esc write nothing." % KILL_WORD]


CONTACT_PLANS["contact-tier-plan"] = {"what": "the tier", "linesOf": contactTierPlanLines}


## What the write printed: its rows for the left pane, its `CONTACT:` line for the status line.
def contactTierAnswer(text, about, width):
    rows = [line.split("\t") for line in text.splitlines() if line.startswith("tier\t")]
    said = next((line for line in text.splitlines() if line.startswith("CONTACT: ")), "")
    return "the tier", fieldLines([("tier at " + fields[1], "%s -> %s" % (fields[2], fields[3])) for fields in rows], width), said or "the write printed no contact"


DIALOG_HANDLERS["contact-tier"] = submitContactTier
DIALOG_HANDLERS["contact-tier-plan"] = submitContactPlan
DIALOG_FILLS["contact-tier-plan"] = fillContactPlan
ACTION_HANDLERS["contacttier"] = askContactTier
ACTION_FITS["contacttier"] = lambda state, row: bool(row and row.get("contact"))
ACTION_REFUSALS["contacttier"] = lambda state, row: "that is no contact"
ACTION_ANSWERS["contact-tier"] = contactTierAnswer


## ---- a keyword given or taken on the page ----

CALLS["contact-keyword"] = ["--manager-contact-keyword", "{id}"]
PLAN_FORMS["contact-keyword-plan"] = formRow("contact-keyword-plan", lambda planContactKeywordText: planContactKeywordText, "reading-dialog")

DIALOGS["contact-keyword"] = {"title": "Keywords of a contact", "feeds": "contactkeyword", "first": "keyword",
                              "controls": ({"name": "about", "kind": "text"},
                                           {"name": "keyword", "kind": "input", "label": "Keyword to give, as login:<account> or role:<role>"},
                                           {"name": "act", "kind": "radios", "label": "What is done"}),
                              "buttons": (("plan", "Show the plan"), ("cancel", "Cancel"))}
DIALOGS["contact-keyword-plan"] = {"title": "Write the keyword", "feeds": "contactkeyword", "reads": ("full:{kind}",),
                                   "controls": ({"name": "about", "kind": "text"},),
                                   "buttons": (("write", "Write"), ("cancel", "Cancel"))}
readingDialogs("contact-keyword-plan")


## `k` on a contact: the form that gives the keyword typed, or takes away one the contact holds, once its plan was shown.
def askContactKeyword(state, row):
    person = row.get("contact") if row else None
    if person is None:
        return ""
    state.answer = None
    openDialog(state, "contact-keyword",
               {"about": {"lines": [("contact", person["name"]), "A keyword gives what the projects declare for it.", "The plan is shown next: nothing is written before it."]},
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
    return openContactPlan(state, about, "contact-keyword", actWords)


## Every feature whose state changes with its two states and what it is for, and every role or keyword that comes or goes with the one named.
def contactKeywordPlanLines(rows):
    planLines = ["This is what changes:"]
    for _, kind, _, before, after, title, purpose in (fields for fields in rows if fields[0] == "change"):
        planLines.append("%s  %s" % (title, "%s  ->  %s" % (before, after) if kind == "feature" else "comes too" if after == "held" else "goes too"))
        if purpose:
            planLines.append("  " + purpose)
    return (planLines if len(planLines) > 1 else ["Nothing else changes by it."]) + ["Write or Enter writes. Cancel and Esc write nothing."]


CONTACT_PLANS["contact-keyword-plan"] = {"what": "a keyword", "linesOf": contactKeywordPlanLines}


## What the write printed is its `CONTACT:` line alone, for the status line.
def contactKeywordAnswer(text, about, width):
    saidLine = next((line for line in text.splitlines() if line.startswith("CONTACT: ")), "the write printed no contact")
    return "the keyword", [saidLine], saidLine


DIALOG_HANDLERS["contact-keyword"] = submitContactKeyword
DIALOG_HANDLERS["contact-keyword-plan"] = submitContactPlan
DIALOG_FILLS["contact-keyword-plan"] = fillContactPlan
ACTION_HANDLERS["contactkeyword"] = askContactKeyword
ACTION_FITS["contactkeyword"] = lambda state, row: bool(row and row.get("contact"))
ACTION_REFUSALS["contactkeyword"] = lambda state, row: "that is no contact"
ACTION_ANSWERS["contact-keyword"] = contactKeywordAnswer


## ---- the acts on a person, which the service of the Hub does ----

CONTACT_DEFAULTS = {"default:nobody": "closed until it is given", "default:everyone": "everyone has it until it is hidden"}
CONTACT_QUORUM = "The admins decide on this together. It is done once more than half of the admins and owners agree, or as soon as one owner does."


## The way a keyword came, in the words of the Hub: `holders` is the chain it came by, the holder first.
def contactWay(sourceText, holdersText, takenText="no"):
    holderWords = holdersText.split(" ")
    wayText = " -> ".join(holderWords[1:]) or ("by the role itself" if holdersText.startswith("role:") else "given to this person")
    return wayText + {"contact": "", "settings": ", set on this rig"}.get(sourceText, " [%s]" % sourceText) + (", and was taken away" if takenText == "yes" else "")


## What `--manager-contact-access` printed: the tiers, the roles, the features with their state, and each other keyword, with the way each came.
def contactAccessLines(rows):
    accessLines = ["Tier %s: %s" % ("for the team" if fields[1] == "team" else "at " + fields[1], fields[2]) for fields in rows if fields[0] == "tiers"]
    wayTexts, placedWords = {}, set()
    for fields in rows:
        if fields[0] == "way":
            wayTexts.setdefault(fields[1], []).append("    " + contactWay(*fields[3:6]))
    for fields in rows:
        if fields[0] == "roles":
            placedWords.add(fields[1])
            accessLines += ["Role %s (%s)" % (fields[2] or fields[1], fields[1])] + wayTexts.get(fields[1], [])
        elif fields[0] == "features":
            placedWords.add(fields[6])
            accessLines += ["Feature %s: %s" % (fields[2] or fields[1], fields[5]), "    " + CONTACT_DEFAULTS.get(fields[6], "by default it opens from the tier " + fields[6][8:]) if fields[6].startswith("default:") else "    %s: %s" % (fields[6], contactWay("contact", fields[7]))]
    for fields in rows:
        if fields[0] == "words" and fields[1] not in placedWords:
            accessLines += ["Keyword %s%s" % (fields[1], "" if fields[2] == fields[1] else " (%s)" % fields[2])] + wayTexts.get(fields[1], ["    It counts for nothing while the person has no tier."])
    return accessLines + [fields[1] for fields in rows if fields[0] == "meta"] or ["Nothing stands here yet."]


## What `--manager-contact-holders` printed: each person who has the keyword, and each way it came.
def contactHoldersLines(rows):
    holderLines = []
    for fields in rows:
        if fields[0] == "people":
            holderLines.append("%s (%s)" % (fields[2], fields[1]))
        elif fields[0] == "way":
            holderLines.append("    %s: %s" % (fields[2], contactWay(*fields[4:6])))
    return holderLines or ["Nobody has it."]


## What `--manager-contact-look` printed: the tier the person or role has in the Hub, their roles, and by name all that a window of the first one holds.
def contactLookLines(rows):
    lookLines = ["Tier: %s" % fields[3] for fields in rows if fields[0] == "person"]
    for lookState, lookTitle in (("shown", "Role shown"), ("held", "Other roles")):
        lookLines.append("%s: %s" % (lookTitle, ", ".join(roleLabel(*fields[2:4]) for fields in rows if fields[:2] == ["role", lookState]) or "none"))
    for lookKind, lookTitle in (("list", "Lists"), ("offer", "Commands")):
        lookLines.append("%s: %s" % (lookTitle, ", ".join(fields[1] for fields in rows if fields[0] == lookKind) or "none"))
    for lookKind, lookTitle in (("group", "Workspaces"), ("member", "People"), ("session", "Sessions")):
        lookNames = ["    %s (%s)" % (fields[2] or "no name", fields[1]) for fields in rows if fields[0] == lookKind]
        lookLines += [lookTitle + ":"] + lookNames if lookNames else [lookTitle + ": none"]
    return lookLines


## A box that only reads: it opens at once, and its lines come with the answer.
def openContactRead(state, about, readName):
    state.plans.pop("full:" + readName, None)
    state.forced.add("full:" + readName)
    openDialog(state, readName, {"about": {"lines": [("contact", about["name"]), "It is being read."]}},
               dict(about, plan=None, target={"kind": readName, "id": about["id"], "level": "", "read": ["--manager-" + readName, about["id"]]}))


for contactRead, contactReadTitle, contactReadLines in (
        ("contact-access", "What this person has", contactAccessLines),
        ("contact-look", "What they see in the Hub", contactLookLines),
        ("contact-holders", "Who has it", contactHoldersLines)):
    PLAN_FORMS[contactRead] = formRow(contactRead, lambda contactReadText: contactReadText, "reading-dialog")
    DIALOGS[contactRead] = {"title": contactReadTitle, "feeds": "contactaccess", "reads": ("full:{kind}",), "controls": ({"name": "about", "kind": "text"},), "buttons": (("cancel", "Close"),)}
    CONTACT_PLANS[contactRead] = {"linesOf": contactReadLines, "refused": "It is not known: %s"}
    DIALOG_FILLS[contactRead] = fillContactPlan
    readingDialogs(contactRead)

DIALOGS["contact-word"] = {"title": "Who has a keyword", "feeds": "contactholders", "first": "keyword",
                           "controls": ({"name": "keyword", "kind": "input", "label": "Keyword, one that ends in a colon for all that begin so"},
                                        {"name": "held", "kind": "radios", "label": "Or one that this contact has"}),
                           "buttons": (("ok", "Show"), ("cancel", "Cancel"))}


def askContactHolders(state, row):
    openDialog(state, "contact-word", {"held": {"options": [("", "The one typed above")] + [(wordText, wordText) for wordText in row["contact"]["keywords"]], "value": ""}})
    return ""


def submitContactHolders(state, dialog, button):
    holdersWord = dialogValue(dialog, "keyword").strip() or dialogValue(dialog, "held")
    if not holdersWord:
        return "no keyword is typed or chosen"
    closeDialog(state)
    openContactRead(state, {"id": holdersWord, "name": holdersWord}, "contact-holders")
    return None


def askContactAccess(state, row):
    openContactRead(state, row["contact"], "contact-access")
    return ""


DIALOGS["contact-view"] = {"title": "See the Hub their way", "feeds": "contactlook", "first": "viewer",
                           "controls": ({"name": "viewer", "kind": "radios", "label": "As"},), "buttons": (("ok", "Show"), ("cancel", "Cancel"))}


## A contact with roles is asked which to look as; one with none is looked at as the person.
def askContactLook(state, row):
    lookRoles = [(wordText, wordText) for wordText in row["contact"]["keywords"] if wordText.startswith("role:")]
    if lookRoles:
        openDialog(state, "contact-view", {"viewer": {"options": [(row["id"], row["contact"]["name"])] + lookRoles, "value": row["id"]}})
    else:
        openContactRead(state, row["contact"], "contact-look")
    return ""


def submitContactLook(state, dialog, button):
    lookId = dialogValue(dialog, "viewer")
    lookName = dict(dialogControl(dialog, "viewer")["options"])[lookId]
    closeDialog(state)
    openContactRead(state, {"id": lookId, "name": lookName}, "contact-look")
    return None


## The act, its title and button, and what it does, in the words of the Hub.
CONTACT_ACTS = {
    "contact-suspend": ("Suspend", "The person is signed out at once and can no longer sign in. The tiers, the access and the keys stay on the record, and count again once the person is let in."),
    "contact-admit": ("Let in again", "The person can sign in again, with the tiers, the access and the keys on the record."),
    "contact-drop": ("Remove the access", "The person can no longer sign in: the addresses and tiers are removed and the keys are revoked. The contact record stays.")}


def contactActLines(actName, rows):
    return [CONTACT_ACTS[actName][1]] + [CONTACT_QUORUM for fields in rows if fields[:2] == ["asksOthers", "yes"]] + ["", "What this person has now:"] + contactAccessLines(rows)


## An act that waits for the other admins says so, as in Requests.
def contactActAnswer(text, about, width):
    return ("the contact", ["it is done"], "it is done") if text.strip() == "done" else requestAnswered(text, about, width)


for contactAct, (contactActTitle, contactActText) in CONTACT_ACTS.items():
    CALLS[contactAct] = ["--manager-" + contactAct, "{id}"]
    PLAN_FORMS[contactAct + "-plan"] = formRow(contactAct + "-plan", lambda contactActRead: contactActRead, "reading-dialog")
    DIALOGS[contactAct + "-plan"] = {"title": contactActTitle, "feeds": "contactdrop" if contactAct == "contact-drop" else "contactsuspend", "reads": ("full:{kind}",),
                                     "controls": ({"name": "about", "kind": "text"},) + (({"name": "word", "kind": "input", "label": "Type %s to remove it" % KILL_WORD, "exactly": KILL_WORD,
                                                                                          "required": "nothing is done: the word typed is not %s" % KILL_WORD},) if contactAct == "contact-drop" else ()),
                                     "buttons": (("write", contactActTitle), ("cancel", "Cancel"))}
    CONTACT_PLANS[contactAct + "-plan"] = {"what": contactActTitle.lower(), "linesOf": lambda rows, actName=contactAct: contactActLines(actName, rows)}
    DIALOG_HANDLERS[contactAct + "-plan"] = submitContactPlan
    DIALOG_FILLS[contactAct + "-plan"] = fillContactPlan
    ACTION_ANSWERS[contactAct] = contactActAnswer
    readingDialogs(contactAct + "-plan")


def askContactAct(state, row, actName):
    state.answer = None
    openContactPlan(state, dict(row["contact"], viewKey=viewKeyOf(state)), actName, [], ["--manager-contact-access", row["contact"]["id"]])
    return ""


## ---- a contact added, or its details changed ----

CONTACT_FIELDS = (("name", "Name"), ("email", "E-mail addresses to sign in with, by commas"), ("organisation", "Organisation"), ("position", "Position"), ("language", "Language"))
CALLS["contact-add"] = ["--manager-contact-add"]
CALLS["contact-save"] = ["--manager-contact-save", "{id}"]
PLAN_FORMS["contact-save"] = formRow("contact-save", lambda contactSaveText: contactSaveText, "reading-dialog")
for contactForm, contactFormTitle in (("contact-add", "Add a contact"), ("contact-save", "Change the details")):
    DIALOGS[contactForm] = {"title": contactFormTitle, "feeds": contactForm.replace("-", ""), "first": "name",
                            "controls": ({"name": "about", "kind": "text"},) + tuple({"name": fieldName, "kind": "list" if fieldName == "organisation" else "input", "label": fieldLabel} for fieldName, fieldLabel in CONTACT_FIELDS)
                                        + (({"name": "tier", "kind": "radios", "label": "Tier for the team"},) if contactForm == "contact-add" else ()),
                            "buttons": (("plan", "Show the plan"), ("cancel", "Cancel"))}
    DIALOGS[contactForm + "-plan"] = {"title": contactFormTitle, "feeds": contactForm.replace("-", ""), "controls": ({"name": "about", "kind": "text"},), "buttons": (("write", "Write"), ("cancel", "Cancel"))}
    CONTACT_PLANS[contactForm + "-plan"] = {"what": "the details"}
    DIALOG_HANDLERS[contactForm + "-plan"] = submitContactPlan
    ACTION_ANSWERS[contactForm] = contactActAnswer
DIALOGS["contact-save"]["reads"] = ("full:{kind}",)
readingDialogs("contact-save")


## The form, empty for a new contact. That of a contact fills once its details are read.
def askContactForm(state, row, formName):
    organisationOptions = [(held["organisation"]["id"], held["organisation"]["name"]) for held in listedRows(state, state.path) or [] if held.get("organisation")]
    if not organisationOptions:
        return tell(state, DIALOGS[formName]["title"], "A contact belongs to an organisation, and none is recorded yet.")
    state.answer = None
    person = {"id": "", "name": "a new contact"} if formName == "contact-add" else row["contact"]
    state.plans.pop("full:contact-save", None)
    if formName == "contact-save":
        state.forced.add("full:contact-save")
    openDialog(state, formName, {"about": {"lines": [("contact", person["name"]), "The plan is shown next: nothing is written before it."]},
                                 "organisation": {"options": organisationOptions if formName == "contact-add" else [("", "none")] + organisationOptions}, "tier": {"options": [(word, word) for word in CONTACT_TIERS], "value": "tier-contact"}},
               {"id": person["id"], "name": person["name"], "viewKey": viewKeyOf(state), "held": {} if formName == "contact-add" else None, "blocked": "the details are being read",
                "target": {"kind": formName, "id": person["id"], "level": "", "read": ["--manager-contact-read", person["id"]]}})
    return ""


def fillContactForm(state, dialog):
    about = dialog["about"]
    plan = None if about["held"] is not None else contactPlanRead(state, dialog)
    if plan is None:
        return
    held = {fields[0]: fields[1] for fields in (line.split("\t") for line in plan["rows"].splitlines()) if len(fields) > 1}
    about["blocked"] = plan["error"] or ("" if held.get("mayChange") == "yes" else CONTACT_LOCKED)
    if about["blocked"]:
        dialogControl(dialog, "about")["lines"] = [("contact", about["name"]), "Nothing is written: %s" % about["blocked"]]
        return
    about["held"] = held
    for fieldName, fieldLabel in CONTACT_FIELDS:
        fieldControl = dialogControl(dialog, fieldName)
        fieldControl["value"] = held.get(fieldName, "")
        if fieldControl["kind"] == "list":
            fieldIds = [option[0] for option in fieldControl["options"]]
            if fieldControl["value"] not in fieldIds:
                fieldControl["options"].append((fieldControl["value"], fieldControl["value"]))
                fieldIds.append(fieldControl["value"])
            fieldControl["at"] = fieldIds.index(fieldControl["value"])


## Only what changes is sent, with the text on stdin: a name or an address never stands in a list of processes.
def submitContactForm(state, dialog, button):
    about = dialog["about"]
    if about["held"] is None:
        return "nothing is written: " + about["blocked"]
    changedFields = [(fieldName, fieldLabel, dialogValue(dialog, fieldName).strip()) for fieldName, fieldLabel in CONTACT_FIELDS + ((("tier", "Tier for the team"),) if dialog["name"] == "contact-add" else ())
                     if dialogValue(dialog, fieldName).strip() != about["held"].get(fieldName, "")]
    if not changedFields:
        return "nothing is written: nothing is changed"
    planLines = ["%s: %s  ->  %s" % (fieldLabel, about["held"].get(fieldName) or "none", fieldText or "none") for fieldName, fieldLabel, fieldText in changedFields]
    closeDialog(state)
    openDialog(state, dialog["name"] + "-plan", {"about": {"lines": [("contact", about["name"])] + planLines + ([CONTACT_QUORUM] if about["held"].get("asksOthers") == "yes" else []) + ["Write or Enter writes. Cancel and Esc write nothing."]}},
               dict(about, call=dialog["name"], words=[], plan={"blocked": ""}, input="".join("%s=%s\n" % (fieldName, fieldText) for fieldName, fieldLabel, fieldText in changedFields)))
    return None


DIALOG_FILLS["contact-save"] = fillContactForm
DIALOG_HANDLERS["contact-add"] = DIALOG_HANDLERS["contact-save"] = submitContactForm
DIALOG_HANDLERS["contact-word"] = submitContactHolders
DIALOG_HANDLERS["contact-view"] = submitContactLook
ACTION_HANDLERS["contactadd"] = lambda state, row: askContactForm(state, row, "contact-add")
ACTION_HANDLERS["contactsave"] = lambda state, row: askContactForm(state, row, "contact-save")
ACTION_HANDLERS["contactaccess"] = askContactAccess
ACTION_HANDLERS["contactlook"] = askContactLook
ACTION_HANDLERS["contactholders"] = askContactHolders
ACTION_HANDLERS["contactsuspend"] = lambda state, row: askContactAct(state, row, "contact-admit" if row["contact"]["tier"] == "suspended" else "contact-suspend")
ACTION_HANDLERS["contactdrop"] = lambda state, row: askContactAct(state, row, "contact-drop")
for contactAction in ("contactsave", "contactaccess", "contactholders", "contactsuspend", "contactdrop"):
    ACTION_FITS[contactAction] = ACTION_FITS["contacttier"]
    ACTION_REFUSALS[contactAction] = ACTION_REFUSALS["contacttier"]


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
    ## The plan of a tier's write and of a keyword's, asked while its dialog is open; it writes nothing.
    "full:contact-tier-plan": {"operation": ["--manager-contact-tier"], "rows": "contact-tier-plan", "kind": "plan", "demand": True},
    "full:contact-keyword-plan": {"operation": ["--manager-contact-keyword"], "rows": "contact-keyword-plan", "kind": "plan", "demand": True},
    ## What a person has and sees, who has a keyword, and the details for the form, asked while the box is open.
    "full:contact-access": {"operation": ["--manager-contact-access"], "rows": "contact-access", "kind": "plan", "demand": True},
    "full:contact-look": {"operation": ["--manager-contact-look"], "rows": "contact-look", "kind": "plan", "demand": True},
    "full:contact-holders": {"operation": ["--manager-contact-holders"], "rows": "contact-holders", "kind": "plan", "demand": True},
    "full:contact-save": {"operation": ["--manager-contact-read"], "rows": "contact-save", "kind": "plan", "demand": True},
    "full:contact-suspend-plan": {"operation": ["--manager-contact-access"], "rows": "contact-suspend-plan", "kind": "plan", "demand": True},
    "full:contact-admit-plan": {"operation": ["--manager-contact-access"], "rows": "contact-admit-plan", "kind": "plan", "demand": True},
    "full:contact-drop-plan": {"operation": ["--manager-contact-access"], "rows": "contact-drop-plan", "kind": "plan", "demand": True},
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
        {"name": "contact-access", "keys": ("v",), "menu": ("view", 3), "label": "~V~iew the access", "status": "Access", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "only": True, "says": "access", "does": ("action", "contactaccess")},
        {"name": "contact-look", "keys": ("l",), "menu": ("view", 3), "label": "See the Hub ~t~heir way...", "status": "Their view", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "does": ("action", "contactlook")},
        {"name": "contact-holders", "keys": ("h",), "menu": ("view", 3), "label": "W~h~o has a keyword...", "status": "Holders", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "does": ("action", "contactholders")},
        {"name": "contact-add", "keys": ("n",), "menu": ("view", 3), "label": "Add a co~n~tact...", "status": "Add", "window": "list",
         "views": ("contacts",), "does": ("action", "contactadd"), "calls": ("contact-add",)},
        {"name": "contact-save", "keys": ("c",), "menu": ("view", 3), "label": "~C~hange the details...", "status": "Change", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "does": ("action", "contactsave"), "calls": ("contact-save",)},
        {"name": "contact-suspend", "keys": ("s",), "menu": ("view", 3), "label": "~S~uspend, or let in again...", "status": "Suspend", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "does": ("action", "contactsuspend"), "calls": ("contact-suspend", "contact-admit")},
        {"name": "contact-drop", "keys": ("d",), "menu": ("view", 3), "label": "~R~emove the access...", "status": "Remove", "window": "list",
         "views": ("contacts",), "for": "a contact", "on": ("contacts:contact",), "does": ("action", "contactdrop"), "calls": ("contact-drop",)},
    ),
    "integrates": {
        "markdown": {"on": ("contacts:contact", "contacts:organisation")},
    },
})
