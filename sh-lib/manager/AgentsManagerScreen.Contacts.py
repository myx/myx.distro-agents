##
## AgentsManagerScreen.Contacts.py -- the root Contacts: the people and organisations of the team data, who each is and where each stands.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the contacts of the team data ----

## What `--manager-team-data-contacts` printed: a row per organisation (`organisation <id> <name> <domains>`) and per person
## (`contact <id> <name> <organisation> <e-mails> <team tier> <project and product tiers>`), `-` where a record gives nothing.
def parseContactRows(text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "organisation" and len(fields) >= 4:
            row = newRow(fields[1], "%s  (organisation)  %s" % (fields[2] or fields[1], fields[3]), "organisation", False, fields)
            row["organisation"] = {"id": fields[1], "name": fields[2] or fields[1], "domains": fields[3] or "-"}
            rows.append(row)
        elif fields[0] == "contact" and len(fields) >= 7:
            person = {"id": fields[1], "name": fields[2], "org": fields[3], "email": fields[4], "tier": fields[5], "scopes": fields[6]}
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


## The page of the contact selected, read-only, from the row already read: its tier for the team and its tier at each project and product it holds one for. An organisation gives none.
def contactFocus(state, row):
    person = row.get("contact")
    if person is None:
        return None
    return [looked(person["name"], BOLD)] + factLines([("organisation", absent(person["org"])), ("e-mail", absent(person["email"])), ("team tier", absent(person["tier"]) or "none")]
                                                      + [("tier at " + scope, tier) for scope, tier in contactScopeTiers(person["scopes"])], state.viewWidth)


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
    "integrates": {
        "markdown": {"on": ("contacts:contact", "contacts:organisation")},
    },
})
