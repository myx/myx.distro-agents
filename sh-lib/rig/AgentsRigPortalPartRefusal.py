#!/usr/bin/env python3
## AgentsRigPortalPartRefusal.py <names, one a line> -- what the program of a part that refused wrote, on stdin: {"refusal": text, "fields": {name: reason}}. Gives that object on stdout, without the fields of these names,
## and on stderr one line for a place with no form: `<name>: <reason>; ...; <refusal>`. Gives nothing at all where the input is no such object or nothing is left of it.

import json
import sys

cutNames = [cutName for cutName in sys.argv[1].split("\n") if cutName]
try:
    givenData = json.load(sys.stdin)
except ValueError:
    givenData = None
if not isinstance(givenData, dict):
    sys.exit(0)

refusalText = " ".join(givenData["refusal"].split()) if isinstance(givenData.get("refusal"), str) else ""
givenFields = givenData["fields"] if isinstance(givenData.get("fields"), dict) else {}
fieldReasons = {fieldName: " ".join(fieldReason.split()) for fieldName, fieldReason in givenFields.items() if fieldName not in cutNames and isinstance(fieldReason, str) and fieldReason.strip()}
if not refusalText and not fieldReasons:
    sys.exit(0)
refusalText = refusalText or "the values were not accepted"

json.dump({"refusal": refusalText, "fields": fieldReasons}, sys.stdout)
## a name is the program's own text too, and the line stays one
print(" ".join("; ".join(["%s: %s" % fieldEntry for fieldEntry in fieldReasons.items()] + [refusalText]).split()), file=sys.stderr)
