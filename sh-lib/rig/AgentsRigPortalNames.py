#!/usr/bin/env python3
## AgentsRigPortalNames.py <words> -- the contacts, team members, products, organisations and sessions whose name or id holds every word, from the model of the rig (AgentsRigPortalModel.sh) on stdin,
## as the frame `names-found`: {query, entries, more}, each entry {kind, id, name, note}. `note` is the tier of a contact for the team. `more` is true where entries were left out for their number.
## The model holds the names of the whole rig, so what it prints is for tier-admin of the team and above. Standard library only.

import json
import sys

ENTRY_LIMIT = 50
queryText = sys.argv[1]
queryWords = queryText.lower().split()
rigModel = json.load(sys.stdin)
foundEntries = {}
for entryKind, entryId, entryName, entryNote in (
        [(memberRow["kind"], memberRow["account"].rpartition(":")[2], memberRow["name"], "" if memberRow["group"].startswith("product:") else memberRow["tier"]) for memberRow in rigModel["members"]]
        + [(groupRow["kind"], groupRow["id"].partition(":")[2] or groupRow["id"], groupRow["name"], "") for groupRow in rigModel["groups"]]
        + [("session", linkRow["device"], linkRow["name"], "") for linkRow in rigModel["links"]]):
    if all(queryWord in ("%s %s" % (entryName, entryId)).lower() for queryWord in queryWords):
        foundEntry = foundEntries.setdefault((entryKind, entryId), {"kind": entryKind, "id": entryId, "name": entryName or entryId, "note": ""})
        foundEntry["note"] = foundEntry["note"] or entryNote
print(json.dumps({"command": "names-found", "arguments": {"query": queryText, "entries": list(foundEntries.values())[:ENTRY_LIMIT], "more": len(foundEntries) > ENTRY_LIMIT}}, ensure_ascii=False, separators=(",", ":")))
