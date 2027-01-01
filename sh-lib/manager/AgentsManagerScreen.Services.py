##
## AgentsManagerScreen.Services.py -- `T` on the panel Services of the Dashboard: starts a service that is stopped.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

CALLS["servicestart"] = ["--manager-service-start", "{id}"]


## The stopped services of the panel, as (name, label): those the operation starts, whose figure says they do not run.
def stoppedServices(state, row):
    return [(figure["key"], unspaced(figure["label"])) for figure in row["block"]["figures"] if figure["key"] in ("schedule-thread", "comms-reader") and figure["value"] in ("stopped", "not-started")] if row and row.get("block") and row["id"] == "services" else []


def askServiceStart(state, row):
    state.answer = None
    startList = stoppedServices(state, row)
    openDialog(state, "servicestart", {"which": {"options": startList, "value": startList[0][0]}}, {"viewKey": viewKeyOf(state), "labels": dict(startList)})
    return ""


def submitServiceStart(state, dialog, button):
    serviceName = dialogValue(dialog, "which")
    askCall(state, "servicestart", serviceName, callWords("servicestart", serviceName), None, {"viewKey": dialog["about"]["viewKey"], "serviceLabel": dialog["about"]["labels"][serviceName]})
    state.notice = "asked of the tooling"
    state.noticeOf = None
    return None


def serviceStartAnswer(text, about, width):
    startSaid = about["serviceLabel"] + (": started" if text.rstrip().endswith("\tstarted") else ": it runs already")
    return "the service", [startSaid], startSaid


DIALOGS["servicestart"] = {"title": "Start a stopped service", "feeds": "servicestart", "first": "which",
                           "controls": ({"name": "which", "kind": "list", "label": "Service"},),
                           "buttons": (("ok", "Start"), ("cancel", "Cancel"))}
DIALOG_HANDLERS["servicestart"] = submitServiceStart
ACTION_HANDLERS["servicestart"] = askServiceStart
ACTION_FITS["servicestart"] = lambda state, row: bool(stoppedServices(state, row))
ACTION_REFUSALS["servicestart"] = lambda state, row: "no service is stopped here"
ACTION_ANSWERS["servicestart"] = serviceStartAnswer

registerPlugin({
    "name": "services",
    "apps": ("agents",),
    "commands": (
        {"name": "servicestart", "keys": ("T",), "menu": ("view", 9), "label": "Start a stopped service...", "status": "Start",
         "views": ("@dashboard",), "for": "the panel Services", "on": ("@dashboard:record",), "does": ("action", "servicestart"), "calls": ("servicestart",)},
    ),
})
