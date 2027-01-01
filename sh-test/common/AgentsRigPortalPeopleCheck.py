#!/usr/bin/env python3
## AgentsRigPortalPeopleCheck.py <package> <scratch folder> -- the cases of AgentsRigPortalPeopleCheck.test.sh, which makes the scratch rig. One line a case, and exit 1 with any failed.

import glob
import json
import os
import subprocess
import sys

packageFolder, scratchFolder = sys.argv[1:3]
caseCounts = {"PASS": 0, "FAIL": 0}
TEAM_TIERS = {"boss": "tier-owner", "olga": "tier-owner", "ivy": "tier-admin", "ian": "tier-admin", "kim": "tier-contact", "hal": "tier-client"}
NOT_YOURS = "only the owner of the rig may do that"
DONE = (0, "", "")


def check(caseText, gotValue, wantValue):
    caseWord = "PASS" if gotValue == wantValue else "FAIL"
    caseCounts[caseWord] += 1
    print("  %s  %s" % (caseWord, caseText) + ("" if caseWord == "PASS" else "\n        got:  %r\n        want: %r" % (gotValue, wantValue)), flush=True)


def contacts(*operationWords, callerWords={}):
    return subprocess.run(["bash", os.path.join(packageFolder, "sh-scripts/DistroAgentsContacts.fn.sh"), *operationWords], capture_output=True, text=True, env={**os.environ, **callerWords})


def recordOf(contactId):
    ## the fields of a record, and the lines of its log
    recordText = contacts("--contact-record", contactId).stdout
    if not recordText:
        return {}
    return {**dict(recordLine.split(": ", 1) for recordLine in recordText.split("---\n")[1].splitlines()), "log": recordText.split("## Log")[1].strip().splitlines()}


def fieldsOf(contactId, *fieldNames):
    return [recordOf(contactId).get(fieldName, "") for fieldName in fieldNames]


def act(commandName, accountName, requestFields={}, **commandArguments):
    ## the arguments of a frame, or the exit status, the output and the reason. `requestFields` are what the API adds for a request: `answers` and `stamp`
    runResult = subprocess.run(["bash", os.path.join(packageFolder, "sh-lib/rig/AgentsRigPortalTool.sh"), commandName], capture_output=True, text=True,
                               input=json.dumps({"person": {"account": accountName, "tier": TEAM_TIERS.get(accountName, "tier-admin")}, "role": "", "arguments": commandArguments, **requestFields}))
    if runResult.returncode == 0 and runResult.stdout:
        return json.loads(runResult.stdout)["arguments"]
    return runResult.returncode, runResult.stdout, (runResult.stderr.strip().splitlines() or [""])[-1] if runResult.returncode else ""


def stateOf(actAnswer):
    ## what a request waits for, or the answer as it came
    return actAnswer.get("state") if isinstance(actAnswer, dict) else actAnswer


def mayChange(accountName, *contactIds):
    ## the answer as it came where the command is refused, so a red run counts its failures
    readAnswers = [act("person-read", accountName, id=contactId) for contactId in contactIds]
    return [readAnswer["mayChange"] if isinstance(readAnswer, dict) else readAnswer for readAnswer in readAnswers]


def makeKey(keyName):
    subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", "", "-f", os.path.join(scratchFolder, keyName)], check=True)
    with open(os.path.join(scratchFolder, keyName + ".pub"), encoding="ascii") as publicStream:
        return publicStream.read().strip()


def keysOf(accountName):
    return sorted((keyData["id"], keyData["state"]) for keyData in act("account-keys", accountName)["keys"])


NEW_PERSON = {"id": "", "name": "Nina Novak", "organisation": "acme", "position": "", "language": "", "email": "Nina@Example.org", "tier": "tier-client", "scopes": ""}
HAL = {"id": "hal", "name": "Hal Client", "organisation": "acme", "position": "Buyer", "language": "", "email": "hal@example.org, hal.two@example.org", "tier": "tier-client", "scopes": "rmm2=tier-client"}

print("-- 1. a person read --")
check("an admin reads a person as the box needs it", act("person-read", "ivy", id="hal"), {**HAL, "mayChange": True, "asksOthers": False})
check("and is told of whom it may change nothing: an owner", mayChange("ivy", "boss", "olga"), [False, False])
check("and whom only together with the others: an admin of the team or of a project", (mayChange("ivy", "ian", "kim"), [act("person-read", accountName, id=contactId).get("asksOthers") for accountName, contactId in (("ivy", "ian"), ("ivy", "kim"), ("olga", "ian"))]), ([True, True], [True, True, False]))
check("an owner may change them, and not the human-owner, who changes the own record", mayChange("olga", "boss", "ian", "kim") + mayChange("boss", "boss"), [False, True, True, True])
check("one who is not recorded, and a path, are refused", [act("person-read", "ivy", id=contactId) for contactId in ("nobody", "../persons/hal", "")], [(1, "", "no such person")] * 3)

print("-- 2. a person added --")
check("an admin adds a person", act("person-save", "ivy", **NEW_PERSON), DONE)
check("with the ID out of the name, the address in small letters, and held by the coordinator", fieldsOf("nina-novak", "display-name", "organisation", "tier", "email", "reached-by"), ["Nina Novak", "acme", "tier-client", "nina@example.org", "magic-coordinator"])
check("and the record says who did it", any("ivy" in logLine and "in the Hub" in logLine for logLine in recordOf("nina-novak").get("log", [])), True)
check("a name with no Latin letter takes the ID from the address", (act("person-save", "ivy", **{**NEW_PERSON, "name": "Олег", "email": "oleg.l@example.org"}), fieldsOf("oleg-l", "display-name")), (DONE, ["Олег"]))
check("the same name again is refused, and the first record stays", (act("person-save", "ivy", **{**NEW_PERSON, "email": "other@example.org"}), fieldsOf("nina-novak", "email")), ((1, "", "a person with the ID nina-novak is recorded already"), ["nina@example.org"]))
check("an address that another person holds is refused, in any case of letters", (act("person-save", "ivy", **{**NEW_PERSON, "name": "Bad One", "email": "BOSS@example.org"}), recordOf("bad-one")), ((1, "", "another person holds the address boss@example.org"), {}))
check("no name, no organisation, one not recorded, and a wrong address leave nothing", [act("person-save", "ivy", **{**NEW_PERSON, "name": "Bad Two", "email": "two@example.org", **wrongValues})[0] for wrongValues in ({"name": " "}, {"organisation": ""}, {"organisation": "nowhere"}, {"email": "no-address"}, {"email": "a@b@c"})] + [recordOf("bad-two")], [1] * 5 + [{}])
check("an admin alone gives no tier of its own height, for the team or a project: it waits for the others", [stateOf(act("person-save", "ivy", **{**NEW_PERSON, "name": "Bad Three", "email": "three@example.org", **wrongValues})) for wrongValues in ({"tier": "tier-admin"}, {"scopes": "rmm2=tier-admin"})] + [recordOf("bad-three")], ["open"] * 2 + [{}])
check("and the tier of an owner not even with them", [act("person-save", "ivy", {"answers": "ivy=yes ian=yes olga=yes"}, **{**NEW_PERSON, "name": "Bad Three", "email": "three@example.org", **wrongValues}) for wrongValues in ({"tier": "tier-owner"}, {"scopes": "rmm2=tier-client,rmm2=tier-owner"})] + [recordOf("bad-three")], [(1, "", NOT_YOURS)] * 2 + [{}])
check("an owner makes an admin", (act("person-save", "olga", **{**NEW_PERSON, "name": "Ada New", "email": "ada@example.org", "tier": "tier-admin"}), fieldsOf("ada-new", "tier")), (DONE, ["tier-admin"]))

print("-- 3. a person changed --")
check("an admin changes what is known, and takes an address away", (act("person-save", "ivy", **{**HAL, "name": "Hal New", "organisation": "lamps", "position": "Seller", "language": "ru", "email": "hal.two@example.org\nhal.three@example.org", "tier": "tier-contact", "scopes": "rmm2=tier-contact"}), fieldsOf("hal", "display-name", "organisation", "role", "language", "email", "tier", "scope-tiers")),
      (DONE, ["Hal New", "lamps", "Seller", "ru", "hal.two@example.org, hal.three@example.org", "tier-contact", "rmm2=tier-contact"]))
check("a known role is not emptied, and nothing else is written either", (act("person-save", "ivy", **{**HAL, "position": "", "name": "Hal Last"}), fieldsOf("hal", "role", "display-name")), ((1, "", "the role can be changed here, and not emptied"), ["Seller", "Hal New"]))
check("an admin changes no owner, and alone no other admin", [stateOf(act("person-save", "ivy", **{**NEW_PERSON, "id": contactId, "name": "Taken", "email": "taken@example.org", "tier": "", "scopes": scopeText})) for contactId, scopeText in (("boss", ""), ("olga", ""), ("ian", ""), ("kim", "rmm2=tier-admin"))] + fieldsOf("ian", "display-name", "email"), [(1, "", NOT_YOURS)] * 2 + ["open"] * 2 + ["Ian Admin", "ian@example.org"])
check("nobody raises or lowers the own tier", [act("person-save", accountName, **{**NEW_PERSON, "id": accountName, "name": "Same", "email": accountName + "@example.org", "tier": tierName}) for accountName, tierName in (("ivy", "tier-owner"), ("ivy", "tier-client"), ("olga", "tier-client"))] + fieldsOf("ivy", "tier") + fieldsOf("olga", "tier"), [(1, "", "your own tier is changed by another person")] * 3 + ["tier-admin", "tier-owner"])
check("what the tier says in the frame counts for nothing: the record does", [act(commandName, "hal", **commandArguments) for commandName, commandArguments in (("person-save", {**NEW_PERSON, "name": "Bad Four", "email": "four@example.org"}), ("person-save", {**NEW_PERSON, "id": "oleg-l"}), ("person-drop", {"id": "oleg-l"}))], [(1, "", NOT_YOURS)] * 3)

check("nobody else writes the record of the human-owner", (act("person-save", "olga", **{**NEW_PERSON, "id": "boss", "name": "Taken", "email": "olga.two@example.org", "tier": ""}), fieldsOf("boss", "display-name", "email")), ((1, "", NOT_YOURS), ["The Owner", "boss@example.org"]))
check("a tier for a project is not lost by leaving it out", (act("person-save", "ivy", **{**HAL, "scopes": ""}), fieldsOf("hal", "scope-tiers", "display-name")), ((1, "", "the tier for rmm2 can be lowered here, and not taken out"), ["rmm2=tier-contact", "Hal New"]))

print("-- 4. the guard outside of the Hub --")
check("a call from a shell gives no tier, whatever variable it carries", [(contacts("--collect-contact", "--id", "hal", "--tier", "tier-owner", "--reached-by", "keeper-x", callerWords={"contactsTiersGiver": "boss", "managerPortalAccount": "boss"}).returncode, fieldsOf("hal", "tier"))], [(1, ["tier-contact"])])

print("-- 5. the own account --")
ninaKey, ninaOther = makeKey("nina"), makeKey("other")
check("a person writes the own name and language, and nothing else", (act("account-save", "nina-novak", name="Nina N.", language="en", tier="tier-owner", email="x@example.org", id="hal"), fieldsOf("nina-novak", "display-name", "language", "tier", "email"), fieldsOf("hal", "display-name")), (DONE, ["Nina N.", "en", "tier-client", "nina@example.org"], ["Hal New"]))
check("an own key is added", (act("account-key-add", "nina-novak", name="Phone", key=ninaKey), keysOf("nina-novak")), (DONE, [("nina-novak-phone", "active")]))
check("under the name of the person", "added-by: user-portal-nina-novak" in contacts("--rig-client-record", "nina-novak-phone").stdout, True)
check("the same key again, a text that is no key, and no name are refused", [act("account-key-add", "nina-novak", name=keyName, key=keyLine)[0] for keyName, keyLine in (("Second", ninaKey), ("Second", "words"), ("", ninaOther))] + keysOf("nina-novak"), [1, 1, 1, ("nina-novak-phone", "active")])
check("nobody ends the key of another, not even an admin", [act("account-key-drop", accountName, key="nina-novak-phone") for accountName in ("hal", "ivy")] + keysOf("nina-novak"), [(1, "", "no such key")] * 2 + [("nina-novak-phone", "active")])
check("an own key is ended", (act("account-key-add", "nina-novak", name="Desk", key=ninaOther), act("account-key-drop", "nina-novak", key="nina-novak-phone"), keysOf("nina-novak")), (DONE, DONE, [("nina-novak-desk", "active"), ("nina-novak-phone", "revoked")]))

print("-- 6. a keyword given and taken away --")
AGREED = {"answers": "ivy=yes ian=yes ada-new=yes"}
KEYWORD_FORM = "a keyword is letters, digits and : . _ @ / -, and one of features may end with *"


def keyword(accountName, contactId, keywordText, actWord="give", requestFields={}):
    return stateOf(act("person-keyword", accountName, requestFields, id=contactId, keyword=keywordText, act=actWord))


check("an admin gives what an admin may give, and it stands on the record", (keyword("ivy", "hal", "feature:lamp-dim"), fieldsOf("hal", "keywords")), (DONE, ["feature:lamp-dim"]))
check("the record says who did it", any("feature:lamp-dim given by ivy in the Hub" in logLine for logLine in recordOf("hal").get("log", [])), True)
check("given again it stands once, and another one beside it", (keyword("ivy", "hal", "feature:lamp-dim"), keyword("ivy", "hal", "role:lighting"), fieldsOf("hal", "keywords")), (DONE, DONE, ["feature:lamp-dim, role:lighting"]))
check("it is taken away, and what does not stand there is not", (keyword("ivy", "hal", "feature:lamp-dim", "take"), keyword("ivy", "hal", "feature:lamp-dim", "take"), fieldsOf("hal", "keywords")), (DONE, (1, "", "this keyword does not stand on the record of the person"), ["role:lighting"]))
check("what the owner alone may give waits for the others: a feature, a role that brings it, and a word no project declares", [keyword("ivy", "hal", keywordText) for keywordText in ("feature:lamp-power", "role:power", "x:none")] + fieldsOf("hal", "keywords"), ["open"] * 3 + ["role:lighting"])
check("an owner gives it alone", (keyword("olga", "hal", "feature:lamp-power"), fieldsOf("hal", "keywords")), (DONE, ["role:lighting, feature:lamp-power"]))
check("and the admins do together", (keyword("ivy", "hal", "role:power", "give", AGREED), fieldsOf("hal", "keywords")), (DONE, ["role:lighting, feature:lamp-power, role:power"]))
check("to change another admin takes the others too, and no admin changes an owner", [keyword("ivy", contactId, "feature:lamp-dim") for contactId in ("ian", "olga", "boss")] + [keyword("olga", "boss", "feature:lamp-dim")], ["open"] + [(1, "", NOT_YOURS)] * 3)
check("nobody changes the own access, but the human-owner", [keyword(accountName, accountName, "feature:lamp-dim") for accountName in ("ivy", "olga", "boss")] + fieldsOf("boss", "keywords"), [(1, "", "your own access is given by another person")] * 2 + [DONE, "feature:lamp-dim"])
check("the tier on record counts, and not the one in the frame", keyword("kim", "hal", "feature:lamp-dim"), (1, "", NOT_YOURS))
check("no such person, no such act, and a text that is no keyword are refused", [keyword("ivy", *wrongWords) for wrongWords in (("nobody", "role:lighting"), ("hal", "role:lighting", "hold"), ("hal", ""), ("hal", "role:a b"))], [(1, "", "no such person"), (1, "", "a keyword is given or taken")] + [(1, "", KEYWORD_FORM)] * 2)
check("a star ends a keyword of features, and stands nowhere else", [keyword("ivy", "hal", keywordText) for keywordText in ("x:lamp-*", "role:*", "*", "feature:*-dim", "feature:lamp-**")], [(1, "", KEYWORD_FORM)] * 5)
check("what opens all that begins so is the owner’s to give, and hiding it takes the highest over what it names", [keyword("ivy", "hal", keywordText) for keywordText in ("feature:*", "hide:feature:*", "hide:feature:lamp-d*")] + fieldsOf("hal", "keywords"), ["open", "open", DONE, "role:lighting, feature:lamp-power, role:power, hide:feature:lamp-d*"])
check("it is taken away as it stands", (keyword("ivy", "hal", "hide:feature:lamp-d*", "take"), fieldsOf("hal", "keywords")), (DONE, ["role:lighting, feature:lamp-power, role:power"]))
wordStamp = act("person-keyword", "ivy", id="hal", keyword="x:none", act="give").get("stamp")
check("a yes to one state of the keywords counts for no other", (keyword("olga", "hal", "role:power", "take"), keyword("ivy", "hal", "x:none", "give", {**AGREED, "stamp": wordStamp}), fieldsOf("hal", "keywords")), (DONE, (1, "", "the person was changed after this was asked"), ["role:lighting, feature:lamp-power"]))
check("a call from a shell gives none, whatever variable it carries", (contacts("--collect-contact", "--id", "hal", "--keyword", "feature:lamp-dim", "--reached-by", "keeper-x", callerWords={"contactsTiersGiver": "boss"}).returncode, fieldsOf("hal", "keywords")), (1, ["role:lighting, feature:lamp-power"]))

print("-- 7. what a person has, and the way it came --")


def accessOf(accountName, **commandArguments):
    ## a card with nothing on it where the command is refused, so a red run counts its failures
    accessAnswer = act("person-access", accountName, **commandArguments)
    return accessAnswer if isinstance(accessAnswer, dict) else {"refused": accessAnswer, "roles": [], "features": [], "words": [], "offers": []}


def wordsOf(accessCard):
    return [[wordData["keyword"], wordData["title"], wordData["isRecorded"], [[wayData["layer"], wayData["source"], wayData["holders"], wayData["isTaken"]] for wayData in wordData["ways"]]] for wordData in accessCard["words"]]


ON_RECORD = [["rig", "contact", ["user:hal"], False]]
POWER_FEATURE = {"id": "lamp-power", "title": "Power", "purpose": "Cuts it", "project": "farm/web-lamp", "state": "open", "decided": "feature:lamp-power", "by": ["user:hal"]}
for keywordText in ("hide:feature:lamp-dim", "x:lamp-id:7"):
    keyword("ivy", "hal", keywordText)
halAccess, ownAccess = accessOf("ivy", id="hal"), accessOf("hal")
check("an admin reads whose access it is, the tiers, and that it may be changed", [halAccess.get(fieldName) for fieldName in ("id", "name", "mayChange", "asksOthers", "tiers", "meta")], ["hal", "Hal New", True, False, [{"scope": "team", "tier": "tier-contact"}, {"scope": "rmm2", "tier": "tier-contact"}], []])
check("the roles, and each feature with the word that decides on it and who holds that word", (halAccess["roles"], halAccess["features"]), ([{"keyword": "role:lighting", "title": "Lighting"}], [{"id": "lamp-dim", "title": "Dim the lamp", "purpose": "Makes it darker", "project": "farm/web-lamp", "state": "hidden", "decided": "hide:feature:lamp-dim", "by": ["user:hal"]}, POWER_FEATURE]))
check("each keyword has a title, the ways it came, and whether it stands on the record", wordsOf(halAccess), [["role:lighting", "Lighting", True, ON_RECORD], ["feature:lamp-power", "Power", True, ON_RECORD], ["hide:feature:lamp-dim", "Dim the lamp", True, ON_RECORD], ["x:lamp-id:7", "Lamp number 7", True, ON_RECORD], ["feature:lamp-dim", "Dim the lamp", False, [["projects", "farm/web-lamp", ["user:hal", "role:lighting"], False]]]])
check("what may be given is what the projects declare", [[offerData[fieldName] for fieldName in ("keyword", "kind", "isMany", "title")] for offerData in halAccess["offers"]], [["feature:lamp-dim", "feature", False, "Dim the lamp"], ["feature:lamp-power", "feature", False, "Power"], ["role:lighting", "role", False, "Lighting"], ["role:power", "role", False, "power"], ["x:lamp-id:", "text", False, "Lamp number"]])
check("a feature with no word on it is decided by its default and the tier held", [accessOf("ivy", id="kim")["features"][:1]], [[{"id": "lamp-dim", "title": "Dim the lamp", "purpose": "Makes it darker", "project": "farm/web-lamp", "state": "hidden", "decided": "default:nobody", "by": ["tier-contact"]}]])
check("a person reads the own access, and nothing of a hidden feature, of what hides it or of what may be given", (ownAccess.get("id"), ownAccess.get("mayChange"), ownAccess["features"], wordsOf(ownAccess), ownAccess["offers"]), ("hal", False, [POWER_FEATURE], [["role:lighting", "Lighting", True, ON_RECORD], ["x:lamp-id:7", "Lamp number 7", True, ON_RECORD]], []))
check("nobody below tier-admin reads that of another", [accessOf(accountName, id="ivy").get("refused") for accountName in ("hal", "kim")], [(1, "", "no such person")] * 2)
check("another admin is changed by the admins together, an owner by none of them, and the own access by the human-owner alone", [[accessOf(accountName, id=contactId).get(fieldName) for fieldName in ("mayChange", "asksOthers")] for accountName, contactId in (("ivy", "ian"), ("ivy", "olga"), ("ivy", "ivy"), ("boss", "boss"))], [[True, True], [False, False], [False, False], [True, False]])
check("an admin finds everyone who has a keyword, by its start too", act("access-holders", "ivy", keyword="x:lamp-id:"), {"keyword": "x:lamp-id:", "people": [{"id": "hal", "name": "Hal New", "ways": [{"keyword": "x:lamp-id:7", "layer": "rig", "source": "contact", "holders": ["user:hal"]}]}]})
check("a keyword that nobody has gives nobody, a star at its end too", [act("access-holders", "ivy", keyword=keywordText) for keywordText in ("x:none", "feature:lamp-*")], [{"keyword": "x:none", "people": []}, {"keyword": "feature:lamp-*", "people": []}])
check("what came by a role stands with the way it came, beside what stands on another record", act("access-holders", "ivy", keyword="feature:lamp-dim"), {"keyword": "feature:lamp-dim", "people": [{"id": "boss", "name": "The Owner", "ways": [{"keyword": "feature:lamp-dim", "layer": "rig", "source": "contact", "holders": ["user:boss"]}]}, {"id": "hal", "name": "Hal New", "ways": [{"keyword": "feature:lamp-dim", "layer": "projects", "source": "farm/web-lamp", "holders": ["user:hal", "role:lighting"]}]}]})
check("a text that is no keyword finds nobody", act("access-holders", "ivy", keyword="x lamp"), (1, "", KEYWORD_FORM))
for keywordText in ("hide:feature:lamp-dim", "x:lamp-id:7"):
    keyword("ivy", "hal", keywordText, "take")

print("-- 8. a person removed --")
check("an admin removes a person: no tier, no address and no key stay, and the record does", (act("person-drop", "ivy", id="nina-novak"), fieldsOf("nina-novak", "display-name", "tier", "email"), keysOf("nina-novak")), (DONE, ["Nina N.", "tier-moot", ""], [("nina-novak-desk", "revoked"), ("nina-novak-phone", "revoked")]))
check("a tier for a project goes too, and every keyword, whoever gave it", (fieldsOf("hal", "keywords"), act("person-drop", "ivy", id="hal"), fieldsOf("hal", "tier", "scope-tiers", "email", "keywords")), (["role:lighting, feature:lamp-power"], DONE, ["tier-moot", "rmm2=tier-moot", "", ""]))
check("an admin removes no owner, and alone no admin", [stateOf(act("person-drop", "ivy", id=contactId)) for contactId in ("olga", "ian", "kim")] + fieldsOf("ian", "tier"), [(1, "", NOT_YOURS)] + ["open"] * 2 + ["tier-admin"])
check("nobody removes the human-owner, and nobody the own account by this way", [act("person-drop", "olga", id=contactId) for contactId in ("boss", "olga")] + fieldsOf("boss", "tier"), [(1, "", "the owner of the rig is not removed here"), (1, "", "your own account is removed in the menu of your account"), "tier-owner"])
check("a person removes the own account, with its keywords", (keyword("olga", "oleg-l", "feature:lamp-power"), fieldsOf("oleg-l", "keywords"), act("drop-account", "oleg-l"), fieldsOf("oleg-l", "tier", "email", "keywords")), (DONE, ["feature:lamp-power"], DONE, ["tier-moot", "", ""]))
check("an admin too, and the human-owner does not", (act("drop-account", "ian"), fieldsOf("ian", "tier"), act("drop-account", "boss"), fieldsOf("boss", "tier")), (DONE, ["tier-moot"], (1, "", "the owner of the rig is not removed here"), ["tier-owner"]))
check("one who was removed is given access again", (act("person-save", "ivy", **{**HAL, "position": "Seller", "language": "ru", "scopes": ""}), fieldsOf("hal", "tier", "email")), (DONE, ["tier-client", "hal@example.org, hal.two@example.org"]))

print("-- 9. what the admins decide together --")
HAL_ADMIN = {**HAL, "position": "Seller", "language": "ru", "tier": "tier-admin", "scopes": "rmm2=tier-moot"}
check("two of four are no majority", (stateOf(act("person-save", "ivy", {"answers": "ivy=yes ada-new=yes"}, **HAL_ADMIN)), fieldsOf("hal", "tier")), ("open", ["tier-client"]))
check("who is no admin, and who is one of a project alone, count for nothing", stateOf(act("person-save", "ivy", {"answers": "ivy=yes ada-new=yes hal=yes kim=yes nobody=yes"}, **HAL_ADMIN)), "open")
check("the no of an owner closes it", (stateOf(act("person-save", "ivy", {"answers": "ivy=yes ada-new=yes olga=no"}, **HAL_ADMIN)), fieldsOf("hal", "tier")), ("refused", ["tier-client"]))
check("of two owners the first to answer decides", (act("person-save", "ivy", {"answers": "ivy=yes ada-new=yes boss=yes olga=no"}, **HAL_ADMIN), fieldsOf("hal", "tier")), (DONE, ["tier-admin"]))
check("the record says who asked and who answered", any("ivy" in logLine and "ada-new=yes" in logLine for logLine in recordOf("hal").get("log", [])), True)
check("three of five admins close it with no owner", (act("person-drop", "ivy", {"answers": "ivy=yes ada-new=yes hal=yes"}, id="kim"), fieldsOf("kim", "tier", "scope-tiers")), (DONE, ["tier-moot", "rmm2=tier-moot"]))
check("three that say no close it too", (stateOf(act("person-drop", "ivy", {"answers": "ivy=no ada-new=no hal=no"}, id="ada-new")), fieldsOf("ada-new", "tier")), ("refused", ["tier-admin"]))
halStamp = act("person-drop", "ivy", id="hal").get("stamp")
check("the yes of an owner closes it alone, on the record as it was asked about", (act("person-save", "olga", **{**HAL_ADMIN, "name": "Hal Later"}), act("person-drop", "ivy", {"answers": "ivy=yes olga=yes", "stamp": halStamp}, id="hal"), fieldsOf("hal", "tier")), (DONE, (1, "", "the person was changed after this was asked"), ["tier-admin"]))
halStamp = act("person-drop", "ivy", id="hal").get("stamp")
check("and it is done, with the addresses gone", (act("person-drop", "ivy", {"answers": "ivy=yes olga=yes", "stamp": halStamp}, id="hal"), fieldsOf("hal", "tier", "email")), (DONE, ["tier-moot", ""]))
check("an asker who is no admin any more gets nothing done", (act("person-drop", "hal", {"answers": "hal=yes olga=yes"}, id="ada-new"), fieldsOf("ada-new", "tier")), ((1, "", NOT_YOURS), ["tier-admin"]))
check("a new person is made an admin the same way", (act("person-save", "ivy", {"answers": "ivy=yes olga=yes"}, **{**NEW_PERSON, "name": "Una New", "email": "una@example.org", "tier": "tier-admin"}), fieldsOf("una-new", "tier", "email")), (DONE, ["tier-admin", "una@example.org"]))
check("no answers open the record of the human-owner, or the own tier", [act("person-save", "ivy", {"answers": "ivy=yes olga=yes boss=yes"}, **{**NEW_PERSON, "id": contactId, "name": "Taken", "email": "taken@example.org", "tier": tierName})[0] for contactId, tierName in (("boss", "tier-client"), ("ivy", "tier-owner"))] + fieldsOf("boss", "tier") + fieldsOf("ivy", "tier"), [1, 1, "tier-owner", "tier-admin"])

print("-- 10. the log of what is done --")


def logOf(*actWords, **commandArguments):
    ## the lines that one act adds, without their moments
    rowsBefore, rowsAfter = 0, []
    for isDone in (False, True):
        if isDone:
            rowsBefore = len(rowsAfter)
            act(*actWords, **commandArguments)
        rowsAfter = []
        for logFile in sorted(glob.glob(os.path.join(os.environ["MMDAPP"], ".local/parts/writes.*.log"))):
            with open(logFile, encoding="utf-8") as logStream:
                rowsAfter += [logLine.rstrip("\n").split("\t")[2:] for logLine in logStream]
    return rowsAfter[rowsBefore:]


HAL_BACK = {**HAL, "position": "Seller", "language": "ru", "scopes": ""}
check("an act is logged before and after, with who, for whom and what", logOf("person-save", "ivy", **HAL_BACK), [[stateWord, "ivy", "-", "-", "person-save", "hal", "tier-client Hal Client"] for stateWord in ("asked", "done")])
check("a refusal is logged", logOf("person-keyword", "kim", id="hal", keyword="feature:lamp-dim", act="give"), [[stateWord, "kim", "-", "-", "person-keyword", "hal", "give feature:lamp-dim"] for stateWord in ("asked", "refused")])
check("what waits for the others names who answers, the role, and every answer", logOf("person-drop", "ivy", {"answers": "ivy=yes una-new=yes", "actor": {"account": "una-new", "role": "role:lighting"}}, id="ada-new"), [[stateWord, "una-new", "role:lighting", "-", "person-drop", "ada-new", "[ivy=yes una-new=yes]"] for stateWord in ("asked", "waits")])
check("what the others refuse is refused", logOf("person-drop", "ivy", {"answers": "ivy=yes olga=no"}, id="ada-new")[1:], [["refused", "ivy", "-", "-", "person-drop", "ada-new", "[ivy=yes olga=no]"]])
check("a role by keyword, and else the group", [logOf("account-save", "hal", roleFields, name="Hal Client", language="ru")[1:] for roleFields in ({"keywordRole": "role:lighting"}, {"role": "product:rmm2"})], [[["done", "hal", roleName, "-", "account-save", "-", "-"]] for roleName in ("role:lighting", "product:rmm2")])
check("what the API has done itself is one line", [logOf(commandName, "ivy", **commandArguments) for commandName, commandArguments in (("access-request-drop", {"address": "a\tb\nc"}), ("feature-request", {"feature": "lamp-dim", "note": "private"}), ("feature-request-drop", {"id": "hal", "keyword": "feature:lamp-dim"}), ("person-request-drop", {"id": "hal", "name": "Hal"}))], [[["done", "ivy", "-", "-", *rowTail]] for rowTail in (("access-request-drop", "a b c", "-"), ("feature-request", "-", "lamp-dim"), ("feature-request-drop", "hal", "feature:lamp-dim"), ("person-request-drop", "hal", "-"))])
check("each names what it is about, and nothing that was written in it", [logOf(commandName, "hal", **commandArguments)[:1] for commandName, commandArguments in (("task-stop", {"task": "t9"}), ("question-answer", {"question": "q9", "answer": "private"}), ("execute-action", {"action": "message", "device": "s9", "text": "private"}), ("execute-action", {"action": "launch", "member": "m9", "goal": "private"}), ("dispatch-ask", {"ask": "order", "item": "task-9", "text": "private"}), ("account-key-add", {"name": "desk", "key": "private"}), ("account-key-drop", {"key": "hal-none"}))], [[["asked", "hal", "-", "-", *rowTail]] for rowTail in (("task-stop", "t9", "-"), ("question-answer", "q9", "-"), ("execute-action", "s9", "message"), ("execute-action", "-", "launch m9"), ("dispatch-ask", "task-9", "order"), ("account-key-add", "-", "desk"), ("account-key-drop", "-", "hal-none"))])
check("a command that only reads is not logged", [logOf("person-read", "ivy", id="hal"), logOf("person-access", "hal"), logOf("account-keys", "hal")], [[]] * 3)

print("-- 11. the Hub looked at as another --")


def lookedAt(accountName, personId, *fieldNames):
    ## those fields of the person, or the refusal
    lookAnswer = act("look-at", accountName, person=personId)
    return [lookAnswer.get(fieldName) for fieldName in fieldNames] if isinstance(lookAnswer, dict) else lookAnswer


def statesFor(personId, lookerTier):
    partsAnswer = act("parts-read", personId, {"person": {"account": personId, "tier": "tier-client", "looker": {"account": "ivy", "tier": lookerTier}}})
    return {featureData["id"]: featureData["state"] for partData in partsAnswer["parts"] for featureData in partData.get("features", [])} if isinstance(partsAnswer, dict) else partsAnswer


NOT_BELOW = (1, "", "the tier of the person is not below yours")
for keywordText in ("role:lighting", "feature:lamp-power", "x:yes:1"):
    keyword("olga", "hal", keywordText)
check("an admin gets the person as a sign-in would answer them, and no way to sign in", lookedAt("ivy", "hal", "account", "name", "tier", "roles", "keywords", "credential"), ["hal", "Hal Client", "tier-client", {"role:lighting": "Lighting"}, ["role:lighting", "feature:lamp-power", "x:yes:1"], ""])
check("nobody below tier-admin looks, by the tier on record", [lookedAt(accountName, "kim", "account") for accountName in ("hal", "kim")], [(1, "", "this needs tier-admin")] * 2)
check("an admin looks at no admin, no owner and not at the own person, and an owner at no owner", [lookedAt("ivy", personId, "account") for personId in ("una-new", "olga", "boss", "ivy")] + [lookedAt("olga", "boss", "account")], [NOT_BELOW] * 5)
check("an owner looks at an admin", lookedAt("olga", "una-new", "account", "tier"), ["una-new", "tier-admin"])
act("person-save", "olga", **{**HAL_BACK, "scopes": "rmm2=tier-admin"})
check("the tier held for a project counts as much", (lookedAt("ivy", "hal", "account"), lookedAt("olga", "hal", "tiers")), (NOT_BELOW, [{"rmm2": "tier-admin"}]))
act("person-save", "olga", **{**HAL_BACK, "scopes": "rmm2=tier-moot"})
check("nobody is found where nobody is", [lookedAt("ivy", personId, "account") for personId in ("nobody", "../persons/hal", "")], [(1, "", "no such person")] * 3)
check("a role is somebody at the lowest tier who has that role alone", lookedAt("ivy", "role:lighting", "account", "name", "tier", "tiers", "roles", "keywords"), ["role:lighting", "Lighting", "tier-contact", {}, {"role:lighting": "Lighting"}, ["role:lighting"]])
check("a role that no project declares is none", [lookedAt("ivy", personId, "account") for personId in ("role:none", "role:a b", "role:")], [(1, "", "no such role")] * 3)
check("a feature that only the owner gives stays closed to an admin who looks, and is open to an owner", [statesFor("hal", tierName) for tierName in ("tier-admin", "tier-owner")], [{"lamp-dim": "open", "lamp-power": "shown"}, {"lamp-dim": "open", "lamp-power": "open"}])
check("a role shows what it opens", statesFor("role:lighting", "tier-admin"), {"lamp-dim": "open"})
LOOKED_HAL = {"person": {"account": "hal", "tier": "tier-client", "looker": {"account": "ivy", "tier": "tier-admin"}}}
check("a call of a part that writes is refused, and nothing of it is logged", (act("part-call", "hal", LOOKED_HAL, part="lamp", call="dim"), logOf("part-call", "hal", LOOKED_HAL, part="lamp", call="dim")), ((1, "", "you only look here"), []))
check("the log names who looked at whom, a refusal too", (logOf("look-at", "ivy", person="hal"), logOf("look-at", "ivy", person="olga")[1:]), ([[stateWord, "ivy", "-", "-", "look-at", "hal", "-"] for stateWord in ("asked", "done")], [["refused", "ivy", "-", "-", "look-at", "olga", "-"]]))
check("a look that goes on answers the same, and is not logged again", (act("look-check", "ivy", person="hal") == act("look-at", "ivy", person="hal"), logOf("look-check", "ivy", person="hal")), (True, []))

print("-- 12. a person suspended, and let in again --")


def whoHas(keywordText):
    holdersAnswer = act("access-holders", "ivy", keyword=keywordText)
    return [personData["id"] for personData in holdersAnswer["people"]] if isinstance(holdersAnswer, dict) else holdersAnswer


act("account-key-add", "hal", name="Desk", key=makeKey("hal-desk"))
HAL_KEPT = (fieldsOf("hal", "tier", "scope-tiers", "keywords", "email"), keysOf("hal"))
check("before it, the person has the role", "hal" in whoHas("role:lighting"), True)
check("an admin suspends a person, and the record and the log say so", (logOf("person-suspend", "ivy", id="hal", act="suspend"), fieldsOf("hal", "is-suspended"), any("suspended by ivy in the Hub" in logLine for logLine in recordOf("hal")["log"])), ([[stateWord, "ivy", "-", "-", "person-suspend", "hal", "suspend"] for stateWord in ("asked", "done")], ["yes"], True))
check("the tiers, the keywords, the addresses and the keys stay", (fieldsOf("hal", "tier", "scope-tiers", "keywords", "email"), keysOf("hal")), HAL_KEPT)
check("and none of them counts: the person has no role, and nobody looks as them", ("hal" in whoHas("role:lighting"), lookedAt("olga", "hal", "account")), (False, (1, "", "the person is suspended")))
check("who is suspended is not suspended again, and another word is no act", [act("person-suspend", "ivy", id="hal", act=actWord) for actWord in ("suspend", "", "drop")], [(1, "", "the person is suspended already")] + [(1, "", "a person is suspended or let in")] * 2)
check("let in again, the person has all of it as before", (act("person-suspend", "ivy", id="hal", act="admit"), "hal" in whoHas("role:lighting"), (fieldsOf("hal", "tier", "scope-tiers", "keywords", "email"), keysOf("hal")), any("let in by ivy in the Hub" in logLine for logLine in recordOf("hal")["log"])), (DONE, True, HAL_KEPT, True))
check("who is not suspended is not let in", act("person-suspend", "ivy", id="hal", act="admit"), (1, "", "the person is not suspended"))
check("nobody suspends the owner of the rig, the own person, or one who is not there", [act("person-suspend", accountName, id=contactId, act="suspend") for accountName, contactId in (("olga", "boss"), ("boss", "boss"), ("ivy", "ivy"), ("ivy", "nobody"))], [(1, "", "the owner of the rig is not suspended")] * 2 + [(1, "", "your own account is suspended by another person"), (1, "", "no such person")])
check("nobody below tier-admin suspends, and no admin an owner", [act("person-suspend", accountName, id=contactId, act="suspend") for accountName, contactId in (("hal", "oleg-l"), ("ivy", "olga"))], [(1, "", NOT_YOURS)] * 2)
check("an admin is suspended by the admins together", [stateOf(act("person-suspend", "ivy", {"answers": answerText}, id="una-new", act="suspend")) for answerText in ("", "ivy=yes ada-new=no olga=no")] + fieldsOf("una-new", "is-suspended"), ["open", "refused", ""])
dropAsked = act("person-drop", "ivy", id="una-new")
check("with the yes of an owner it is done", (act("person-suspend", "ivy", {"answers": "ivy=yes olga=yes"}, id="una-new", act="suspend"), fieldsOf("una-new", "is-suspended", "tier")), (DONE, ["yes", "tier-admin"]))
check("what was asked before it is asked anew", act("person-drop", "ivy", {"answers": "ivy=yes olga=yes", "stamp": dropAsked["stamp"]}, id="una-new"), (1, "", "the person was changed after this was asked"))
check("an admin who is suspended gives nothing and suspends nobody", [act("person-keyword", "una-new", id="hal", keyword="feature:lamp-dim", act="give"), act("person-suspend", "una-new", id="hal", act="suspend")], [(1, "", NOT_YOURS)] * 2)
check("and the answer of one does not count", stateOf(act("person-suspend", "ivy", {"answers": "ivy=yes ada-new=yes una-new=yes"}, id="ada-new", act="suspend")), "open")
check("such an admin is let in by the admins together, or by an owner, with the tier of before", (stateOf(act("person-suspend", "ivy", id="una-new", act="admit")), act("person-suspend", "olga", id="una-new", act="admit"), fieldsOf("una-new", "is-suspended", "tier")), ("open", DONE, ["no", "tier-admin"]))
check("a call from a shell suspends nobody, whatever variable it carries", (contacts("--collect-contact", "--id", "hal", "--suspended", "yes", "--reached-by", "keeper-x", callerWords={"contactsTiersGiver": "boss", "managerPortalAccount": "boss"}).returncode, fieldsOf("hal", "is-suspended")), (1, ["no"]))

print("-- 13. a feature that everyone has, hidden by a role --")
with open(os.path.join(os.environ["MMDAPP"], "source/farm/web-lamp/data/access.list"), "a", encoding="utf-8") as accessStream:
    accessStream.write("feature\tshelf\teveryone\ttier-admin\tShelf\tThe shelf\nrole:night\ttitle\tNight\nrole:night\trequires\thide:feature:shelf\n")
check("the person comes with what each role hides, and with nothing where none does", [lookedAt("olga", personId, "hidden") for personId in ("role:night", "hal")], [[{"role:night": ["shelf"]}], [{}]])

print("-- 14. the rig’s own settings of a role --")


def hiddenOf(personId):
    return lookedAt("olga", personId, "hidden")


def planOf(holderId, keywordText, actWord):
    ## what the keyword would change, or the answer as it came where it is refused
    planAnswer = act("keyword-plan", "ivy", id=holderId, keyword=keywordText, act=actWord)
    return [list(changeData.values()) for changeData in planAnswer["changes"]] if isinstance(planAnswer, dict) else planAnswer


def contactsTouched():
    return os.stat(os.path.join(os.environ["MMDAPP"], ".local/agents/contacts-index.wanted")).st_mtime_ns


OWN_ACCESS = (1, "", "your own access is given by another person")
NO_ROLE = (1, "", "no such role")
NOT_SET = (1, "", "this keyword does not stand in the settings of the role")
nightCard = accessOf("ivy", id="role:night")
check("an admin reads the card of a role, with what its project says and no tier", ([nightCard.get(fieldName) for fieldName in ("id", "name", "mayChange", "asksOthers", "tiers", "roles")], wordsOf(nightCard)), (["role:night", "Night", True, False, [], []], [["hide:feature:shelf", "Shelf", False, [["projects", "farm/web-lamp", ["role:night"], False]]]]))
touchedBefore = contactsTouched()
check("an admin hides a list for a role, and the log names the role", logOf("person-keyword", "ivy", id="role:lighting", keyword="hide:feature:shelf", act="give"), [[stateWord, "ivy", "-", "-", "person-keyword", "role:lighting", "give hide:feature:shelf"] for stateWord in ("asked", "done")])
check("whoever has the role has it hidden, and is read anew at the next call", (hiddenOf("hal"), hiddenOf("role:lighting"), contactsTouched() > touchedBefore), ([{"role:lighting": ["shelf"]}], [{"role:lighting": ["shelf"]}], True))
check("the card says that it is a setting of the rig", [wordData for wordData in wordsOf(accessOf("ivy", id="role:lighting")) if wordData[2]], [["hide:feature:shelf", "Shelf", True, [["rig", "settings", ["role:lighting"], False]]]])
SHELF_OPENS, SHELF_HIDES = [["feature", "shelf", "hidden", "open", "Shelf", "The shelf"]], [["feature", "shelf", "open", "hidden", "Shelf", "The shelf"]]
check("before a setting of a role is taken back, the rig says what that opens", planOf("role:lighting", "hide:feature:shelf", "take"), SHELF_OPENS)
check("given twice it stands once: taken back once, the list is there again, and nothing is left to take", (keyword("ivy", "role:lighting", "hide:feature:shelf"), keyword("ivy", "role:lighting", "hide:feature:shelf", "take"), hiddenOf("hal"), keyword("ivy", "role:lighting", "hide:feature:shelf", "take")), (DONE, DONE, [{}], NOT_SET))
touchedBefore = contactsTouched()
check("before a role is given, it says what that hides, and writes nothing", (planOf("hal", "role:night", "give"), contactsTouched() == touchedBefore, hiddenOf("hal")), (SHELF_HIDES, True, [{}]))
check("a keyword that nobody declares changes nothing", planOf("hal", "x:nobody", "give"), [])
check("no such person, no such act and a keyword of a wrong form are refused", [planOf(*planWords) for planWords in (("nobody", "role:night", "give"), ("../persons/hal", "role:night", "give"), ("hal", "role:night", "keep"), ("hal", "role night", "give"))],
      [(1, "", "no such person")] * 2 + [(1, "", "a keyword is given or taken"), (1, "", "a keyword is letters, digits and : . _ @ / -, and one of features may end with *")])
check("a setting lies over what the project says, which counts again without it", (keyword("ivy", "role:night", "feature:shelf"), hiddenOf("role:night"), keyword("ivy", "role:night", "feature:shelf", "take"), hiddenOf("role:night")), (DONE, [{}], DONE, [{"role:night": ["shelf"]}]))
check("what the project says is no setting to take", keyword("ivy", "role:night", "hide:feature:shelf", "take"), NOT_SET)
check("a role that brings what the owner alone gives, and such a keyword for another role, wait for the others", (keyword("ivy", "role:power", "hide:feature:shelf"), keyword("ivy", "role:lighting", "feature:lamp-power"), [accessOf("ivy", id="role:power").get(fieldName) for fieldName in ("mayChange", "asksOthers")], hiddenOf("role:power")), ("open", "open", [True, True], [{}]))
check("an owner does it alone, and the admins together", (keyword("olga", "role:power", "hide:feature:shelf"), keyword("ivy", "role:power", "hide:feature:shelf", "take", {"answers": "ivy=yes ian=yes ada-new=yes una-new=yes"}), hiddenOf("role:power")), (DONE, DONE, [{}]))
roleStamp = act("person-keyword", "ivy", id="role:power", keyword="hide:feature:shelf", act="give").get("stamp")
check("a yes to one state of the settings counts for no other", (keyword("olga", "role:power", "hide:feature:lamp-dim"), keyword("ivy", "role:power", "hide:feature:shelf", "give", {**AGREED, "stamp": roleStamp}), keyword("olga", "role:power", "hide:feature:lamp-dim", "take")), (DONE, (1, "", "the role was changed after this was asked"), DONE))
check("in the role of a product an admin reads the own card alone, with nothing to give or change", [act("person-access", "ivy", {"role": "product:lamps"}, id=readId) for readId in ("hal", "role:night")] + [act("person-access", accountName, {"role": "product:lamps"})[fieldName] for accountName in ("ivy", "olga") for fieldName in ("mayChange", "asksOthers", "offers")],
      [(1, "", "no such person"), NO_ROLE, False, False, [], False, False, []])
check("in the role of the team an admin reads the card of another", act("person-access", "ivy", {"role": "team"}, id="hal"), act("person-access", "ivy", id="hal"))
check("in a role by keyword an admin reads the own card alone", [act("person-access", "ivy", {"keywordRole": "role:night"}, id=readId) for readId in ("hal", "role:night")] + [act("person-access", "ivy", {"keywordRole": "role:night"})[fieldName] for fieldName in ("id", "mayChange", "offers")], [(1, "", "no such person"), NO_ROLE, "ivy", False, []])
check("in a look nothing can be changed, and what the person reads stays", [(cardData["id"], cardData["mayChange"], cardData["asksOthers"], cardData["offers"] != []) for cardData in (act("person-access", "ivy", requestFields, id="hal") for requestFields in ({}, {"person": {"account": "ivy", "tier": "tier-admin", "looker": {"account": "olga", "tier": "tier-owner"}}}))],
      [("hal", True, False, True), ("hal", False, False, True)])
check("nobody below tier-admin reads or changes a role", [answerOf(accountName) for answerOf in (lambda accountName: act("person-access", accountName, id="role:night"), lambda accountName: keyword(accountName, "role:night", "feature:shelf")) for accountName in ("hal", "kim")], [NO_ROLE] * 2 + [(1, "", NOT_YOURS)] * 2)
check("a role that no project declares has no card and no settings", [act("person-access", "olga", id=roleId) for roleId in ("role:none", "role:a b", "role:")] + [keyword("olga", roleId, "feature:shelf") for roleId in ("role:none", "role:a b", "role:../x")], [NO_ROLE] * 6)
keyword("olga", "una-new", "role:night")
check("nobody changes a role they have, together with others neither", (keyword("una-new", "role:night", "feature:shelf"), keyword("una-new", "role:night", "feature:shelf", "give", {"answers": "una-new=yes ivy=yes olga=yes"}), accessOf("una-new", id="role:night").get("mayChange")), (OWN_ACCESS, OWN_ACCESS, False))
with open(os.path.join(os.environ["MMDAPP"], "source/farm/web-lamp/data/access.list"), "a", encoding="utf-8") as accessStream:
    accessStream.write("role:Shift/2.a\ttitle\tShift two\nrole:Shift/2.a\trequires\trole:lighting x:lamp-id:2\n")
shiftCard = accessOf("ivy", id="role:Shift/2.a")
check("a role may be named by letters, a dot and a slash, and its card tells of the roles it brings", (shiftCard["roles"], keyword("ivy", "role:Shift/2.a", "hide:feature:shelf"), hiddenOf("role:Shift/2.a")), ([{"keyword": "role:lighting", "title": "Lighting"}], DONE, [{"role:Shift/2.a": ["shelf"]}]))
keyword("boss", "boss", "role:night")
check("the owner of the rig does", (keyword("boss", "role:night", "feature:shelf"), keyword("boss", "role:night", "feature:shelf", "take")), (DONE, DONE))

HAL_GRANTS = [{"tool": "Read", "target": "/rig/a, b/**", "by": "human-owner", "at": "2026-12-23T00:00:00Z", "ends": ""}, {"tool": "Edit", "target": "/rig/x/**", "by": "olga", "at": "2026-12-23T01:02:03Z", "ends": "2027-01-02T03:04:05Z"}]
check("the owner reads the standing permissions of a contact, each with who gave it and its end", act("person-grants", "olga", id="hal"), {"id": "hal", "name": "Hal Client", "grants": HAL_GRANTS})
check("a contact with none has an empty list", act("person-grants", "olga", id="ian"), {"id": "ian", "name": "Ian Admin", "grants": []})
check("nobody below tier-owner reads or takes one back, whatever the frame says", [act(commandName, "ivy", id="hal", tool="Edit", target="/rig/x/**") for commandName in ("person-grants", "person-grant-drop")], [(1, "", "the permissions of a person are for the owner")] * 2)
check("nobody is named who is not there", act("person-grants", "olga", id="nobody"), (1, "", "no such person"))
check("one that is not held is not taken back", act("person-grant-drop", "olga", id="hal", tool="Read", target="/rig/x/**"), (1, "", "the person does not hold this permission"))
personsFolder = os.path.join(scratchFolder, "data/contacts/persons")
os.chmod(personsFolder, 0o555)
check("a record that cannot be written is said to be that, and not a permission nobody holds", act("person-grant-drop", "olga", id="hal", tool="Edit", target="/rig/x/**"), (1, "", "the contact could not be changed: nothing is taken back"))
os.chmod(personsFolder, 0o755)
check("one is taken back, and the record and the log say who did", (logOf("person-grant-drop", "olga", id="hal", tool="Read", target="/rig/a, b/**"), any("olga -- revoked: Read /rig/a, b/** (standing)" in logLine for logLine in recordOf("hal")["log"])),
      ([[stateWord, "olga", "-", "-", "person-grant-drop", "hal", "Read /rig/a, b/**"] for stateWord in ("asked", "done")], True))
check("the others stay", act("person-grants", "olga", id="hal"), {"id": "hal", "name": "Hal Client", "grants": HAL_GRANTS[1:]})

print("%d PASS, %d FAIL" % (caseCounts["PASS"], caseCounts["FAIL"]))
sys.exit(1 if caseCounts["FAIL"] else 0)
