##
## AgentsManagerScreen.RigClients.py -- the root Team-Rig Clients: the workspaces that work through this team rig, each with its contact, its state and its key’s fingerprint.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the rig clients of the team data ----

## What `--manager-team-data-rig-clients` printed: after the store’s row, a row a client (`rigclient <client id> <contact id> <state> <fingerprint> <workspace label> <tier> <scope tiers>`), `-` where a record gives nothing.
def parseRigClientRows(text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "rigclient" and len(fields) >= 8:
            client = {"id": fields[1], "contact": fields[2], "state": fields[3], "fingerprint": fields[4], "workspace": fields[5], "tier": fields[6], "scopes": fields[7]}
            row = newRow(fields[1], "%s  %s  %s" % (client["id"], client["state"], client["contact"]), "rigclient", False, fields)
            row["rigclient"] = client
            rows.append(row)
    return rows


## The levels of the `rigclients` read: registered with the list, so the list asks the read’s form rather than naming this parser.
def rigClientsLevels(readKey, level, text):
    return {level: parseRigClientRows(text)}


ROW_FORMS["rigclients"] = {"parse": rigClientsLevels}


## The table of Team-Rig Clients: each client by its id, its contact, its workspace label, its state, its key’s fingerprint, and the tier of its contact for the whole team, and its project and product tiers. Plainly where none is registered.
def rigClientsSummary(state, path, row, form):
    rows = state.rows.get(levelKey(path))
    if rows is None:
        return None
    clients = [held["rigclient"] for held in rows if held.get("rigclient")]
    if not clients:
        return [looked("No rig client is registered in this team data.", BOLD)]
    return tableSummaryLines(state, ("CLIENT", "CONTACT", "WORKSPACE", "STATE", "FINGERPRINT", "CONTACT TIER", "SCOPE TIERS"),
                             [[one["id"], one["contact"], one["workspace"], one["state"], one["fingerprint"], one["tier"], one["scopes"]] for one in clients],
                             ("key", "text", "text", "enum", "text", "enum", "text"))


## ---- the plugin: `Team-Rig Clients` ----

RIGCLIENTS_READS = {
    ## Every client of the team data, one read.
    "list:rigclients": {"operation": ["--manager-team-data-rig-clients"], "rows": "rigclients"},
    ## One record, whole, read once it is selected.
    "view:rigclients:rigclient": {"operation": ["--manager-team-data-rig-clients", "{id}"], "once": True},
}

registerPlugin({
    "name": "rigclients",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "rigclients", "label": "Team-Rig Clients", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "summaries": {"rigclients": {"lines": "rigClientsSummary"}},
    "reads": RIGCLIENTS_READS,
    "integrates": {
        "markdown": {"on": ("rigclients:rigclient",)},
    },
})
