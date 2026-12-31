##
## AgentsManagerScreen.Roles.py -- the role the person at this console acts in, chosen on `W`: the lists, commands and panels are then those the rig portal gives that role. No role chosen is the whole console.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself. It is what the person looks at, and no guard: what an operation permits is asked by the operation itself.
##

## Kept in `state.rows`: `role:asked`, the id of the role asked for, and `role:shown`, what the last good answer says of the role that is shown (parseRoleList). Both are empty with no role.
ROLE_TIERS = {"tier-owner": "Owner", "tier-admin": "Admin", "tier-client": "Client", "tier-contact": "Contact", "tier-moot": "New"}
ROLE_NONE = "No role: the whole console"
ROLE_HIDDEN = "the role you act in does not have it"


## A role in words: what its keyword stands for, and the product or project it is for.
def roleLabel(roleKeyword, roleTitle):
    return "%s: %s" % (ROLE_TIERS.get(roleKeyword, roleKeyword.partition(":")[2] or roleKeyword), roleTitle or "< All >")


## What `--manager-role-list` printed: the roles held as (id, label), and of a role asked for its id, whether its rows are narrowed, what it opens and closes by kind, and what it is shown by kind.
def parseRoleList(roleText):
    roleFacts = {"held": [], "role": "", "isNarrow": False, "opens": {}, "closes": {}, "shown": {}}
    for roleLine in roleText.splitlines():
        roleFields = roleLine.split("\t")
        if roleFields[0] == "role" and len(roleFields) >= 6:
            roleFacts["held"].append((roleFields[1], roleLabel(roleFields[2], roleFields[4])))
        elif roleFields[0] == "acting" and len(roleFields) >= 3:
            roleFacts["role"], roleFacts["isNarrow"] = roleFields[1], roleFields[2] == "some"
        elif roleFields[0] in ("opens", "closes", "shown") and len(roleFields) >= 3:
            roleFacts[roleFields[0]].setdefault(roleFields[1], set()).add(roleFields[2])
    return roleFacts


PLAN_FORMS["role-list"] = formRow("role-list", parseRoleList, "always")


## The operation with its plain words, as the list of what the rig portal has names it.
def roleUnit(unitWords):
    return " ".join([unitWords[0]] + [unitWord for unitWord in unitWords[1:] if unitWord[:1] not in "-/{"])


## The levels the role does not have: each that is not open itself and has no open one below it.
def roleLevelsClosed(roleFacts):
    levelPaths = set(sectionId for sectionId, sectionLabel in SECTIONS) | set(DERIVED) | set(readKey[len("list:"):] for readKey in READS if readKey.startswith("list:"))
    levelPaths.update((levelPath + "/" if levelPath else "") + fixedRow[0] for levelPath, fixedRows in FIXED_ROWS.items() for fixedRow in fixedRows if fixedRow[3])
    levelsOpen = set()
    for levelPath in levelPaths:
        unitWords = (READS.get("list:" + levelPath) or {}).get("operation")
        if (roleUnit(unitWords) in roleFacts["opens"].get("read", ())) if unitWords else levelPath in roleFacts["opens"].get("level", ()):
            levelSteps = levelPath.split("/")
            levelsOpen.update("/".join(levelSteps[:stepCount]) for stepCount in range(1, len(levelSteps) + 1))
    return levelPaths - levelsOpen


## Whether a row is of something the role is not shown: each record it carries is asked by its id, and a row of none, such as a heading, stays.
def roleRowHidden(roleFacts, row):
    roleGroups, rolePersons, roleSessions, roleAsks = (roleFacts["shown"].get(shownKind, ()) for shownKind in ("group", "person", "session", "ask"))
    if row.get("session"):
        return row["session"]["id"] not in roleSessions
    if row.get("run"):
        return row["run"]["session"] not in roleSessions
    if row.get("member"):
        return "member:" + row["member"]["name"] not in rolePersons
    if row.get("contact"):
        return row["contact"]["id"] not in rolePersons
    if row.get("organisation"):
        return "organisation:" + row["organisation"]["id"] not in roleGroups
    if row.get("product"):
        return "product:" + row["product"]["id"] not in roleGroups
    if row.get("ask"):
        return row["ask"]["id"] not in roleAsks
    if row.get("stuck"):
        return row["stuck"]["id"] not in (roleAsks if row["stuck"]["kind"] == "question" else roleSessions) and row["stuck"]["device"] not in roleSessions
    return False


## The filter of the list (listHidden): why the role shown does not have a level, the number of a level, a row or a command. A number and a panel count the whole rig, so a role whose rows are narrowed has none.
def roleHides(state, subjectKind, listSubject):
    roleFacts = state.rows.get("role:shown")
    if roleFacts is None:
        return ""
    if subjectKind == "path":
        levelSteps = levelPattern(listSubject).split("/")
        isHidden = any("/".join(levelSteps[:stepCount]) in roleFacts["levels"] for stepCount in range(1, len(levelSteps) + 1))
    elif subjectKind == "count":
        isHidden = roleFacts["isNarrow"]
    elif subjectKind == "row":
        if listSubject.get("block") or listSubject["kind"] == "dashboard-group":
            isHidden = roleFacts["isNarrow"] or listSubject["id"] in roleFacts["closes"].get("panel", ())
        else:
            isHidden = roleFacts["isNarrow"] and roleRowHidden(roleFacts, listSubject)
    elif listSubject["does"][0] != "action":
        isHidden = False
    elif listSubject.get("calls"):
        isHidden = not any(CALLS.get(callName) and roleUnit(CALLS[callName]) in roleFacts["opens"].get("act", ()) for callName in listSubject["calls"])
    else:
        isHidden = listSubject["name"] not in roleFacts["opens"].get("command", ())
    return ROLE_HIDDEN if isHidden else ""


## What the role is shown changes: what was read is filtered anew, and the screen leaves a level the role does not have.
def roleTurn(state, roleFacts):
    state.rows["role:shown"] = roleFacts
    filtersChanged(state)
    noteRoots(state)
    if pathHidden(state, state.path):
        state.path = []


## The answer for the role asked for has come. One that failed leaves the role shown as it is and says why, and one that comes after the role was given up changes nothing.
def roleTaken(state):
    rolePlan, roleAsked, roleShown = state.plans["role:acting"], state.rows.get("role:asked"), state.rows.get("role:shown")
    if not roleAsked:
        return
    if rolePlan["error"]:
        state.notice = "Act as: %s" % rolePlan["error"].rpartition("--manager-role-list: ")[2]
        state.rows["role:asked"] = roleShown["role"] if roleShown else ""
    elif rolePlan["rows"]["role"] == roleAsked:
        rolePlan["rows"]["levels"] = roleLevelsClosed(rolePlan["rows"])
        if rolePlan["rows"] != roleShown:
            roleTurn(state, rolePlan["rows"])


## The read of the role asked for (`extra`, `shown`): the word it adds, and that it is made only where one is asked for.
def roleWords(state):
    return [state.rows.get("role:asked", "")]


def roleWanted(state, path):
    return bool(state.rows.get("role:asked"))


## The roles the person holds, none while that is not known.
def rolesHeld(state):
    return state.plans["role:held"]["rows"]["held"] if "role:held" in state.plans else []


## The menu bar says the role: the one shown, and the one asked for until it is there.
def roleBar(state):
    roleAsked, roleShown = state.rows.get("role:asked"), state.rows.get("role:shown")
    if not roleAsked:
        return ""
    return "%s %s" % ("Acting as" if roleShown and roleShown["role"] == roleAsked else "Asking for", dict(rolesHeld(state)).get(roleAsked, roleAsked))


## `W`: the box of the roles. The roles held are asked for again at each press, so the next one offers what is held by then.
def askRole(state, row):
    state.forced.add("role:held")
    if not rolesHeld(state):
        return "No role is known here: the rig portal does not run on this host, or no contact is named for this login account"
    openDialog(state, "act-as", {"about": {"lines": ["The lists, commands and panels are those of the role you act in."]},
                                 "role": {"options": [("", ROLE_NONE)] + rolesHeld(state), "value": state.rows.get("role:asked", "")}})
    return ""


def submitRole(state, dialog, button):
    if button == "ok":
        state.rows["role:asked"] = dialogValue(dialog, "role")
        if state.rows["role:asked"]:
            state.forced.add("role:acting")
        elif state.rows.get("role:shown"):
            roleTurn(state, None)
    return None


DIALOGS["act-as"] = {"title": "Act As", "first": "role",
                     "controls": ({"name": "about", "kind": "text"}, {"name": "role", "kind": "radios", "label": "Role"}),
                     "buttons": (("ok", "OK"), ("cancel", "Cancel"))}
DIALOG_HANDLERS["act-as"] = submitRole
ACTION_HANDLERS["act-as"] = askRole

registerPlugin({
    "name": "roles",
    "apps": ("agents",),
    "reads": {
        "role:held": {"operation": ["--manager-role-list"], "rows": "role-list", "kind": "role", "always": True, "seldom": True},
        "role:acting": {"operation": ["--manager-role-list"], "extra": "roleWords", "shown": "roleWanted", "then": "roleTaken",
                        "rows": "role-list", "kind": "role", "always": True, "seldom": True, "recheck": True},
    },
    "commands": (
        {"name": "act-as", "keys": ("W",), "menu": ("view", 9), "label": "Act ~a~s a role...", "does": ("action", "act-as")},
    ),
    "integrates": {"list": {"filters": ("roleHides",), "bar": ("roleBar",)}},
})

