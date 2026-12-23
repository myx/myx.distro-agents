##
## AgentsManagerScreen.Tokens.py -- the tokens views of the Dashboard under `Agents: Tokens` (by day, weekday, hour, preset, credential, agent and routine, plus the distribution and trend charts), each the tokens summed by one key, with a switch between the sum and the average per run and a switch between the table and a chart. A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`), executed by that file in its own namespace in the order of its PARTS; never run by itself.
## The screen renders what the Dispatcher gives and computes nothing: the average of a run and the shares come from `--manager-stats-tokens --average --share` (the Dispatcher's `--token-stats`, AgentsTools.ManagerStats.exec.include), its rows `tokens <key> <runs> <in> <cache-read> <cache-write> <out>`.
##

## The four kinds of tokens a stacked column is divided by, the order they stand in, each with its glyph and its look (the legend below the chart says which is which).
TOKEN_KINDS = (("in", "\u2588", BOLD), ("cache read", "\u2593", LEVEL_OK), ("cache write", "\u2592", LEVEL_WARN), ("out", "\u2591", LEVEL_BAD))


## The id of the group of the Dashboard (the agents' `dashboard-panels.list`) these views stand in.
TOKEN_GROUP = "tokens"
## The views: the id of each, what it shows as, and the key of the Dispatcher's `--by` it is read by; the two panels, first in the group, each show one of the two charts.
TOKEN_PANELS = ("distribution", "trendview")
TOKEN_VIEWS = (("distribution", "Tokens, Distribution", "day"), ("trendview", "Tokens, Trend", "day"),
               ("day", "Tokens By Day", "day"), ("preset", "Tokens By Preset", "preset"), ("credential", "Tokens By Credential", "credential"),
               ("weekday", "Tokens By Weekday", "weekday"), ("hour", "Tokens By Hour", "hour"),
               ("agent", "Tokens By Agent", "member"), ("routine", "Tokens By Routine", "routine"))
## The fields of a `tokens` row after its first, and the columns they show as.
TOKEN_FIELDS = ("key", "runs", "in", "cacheRead", "cacheWrite", "out")
TOKEN_HEADS = ("RUNS", "IN", "CACHE READ", "CACHE WRITE", "OUT")
## Whether the views show the average per run in place of the sum: one switch for all of them, `s`.
TOKENS_AVERAGE = [False]
## Whether the views show a chart in place of the table: one switch for all of them, `c`.
TOKENS_CHART = [True]
## The second chart view: a column divided by token kind; one key cycles the plain chart, the stacked chart and the table.
TOKENS_STACK = [False]


## Whether the level that is shown is the group of the tokens: the views stand in no other group of the Dashboard (a fixed row of the level asks).
def tokensGroupHere(groupState, groupPath):
    return bool(groupPath) and groupPath[-1] == TOKEN_GROUP


## What `--manager-stats-tokens` printed, as rows: a `tokens` row is a key, shown by it and with its runs after it; a row too short, and a line of another name, is left out.
def parseTokenRows(readKey, parseLevel, parseText):
    parseRows = []
    for parseLine in parseText.split("\n"):
        parseFields = parseLine.split("\t")
        if parseFields[0] != "tokens" or len(parseFields) <= len(TOKEN_FIELDS):
            continue
        parseToken = dict(zip(TOKEN_FIELDS, parseFields[1:1 + len(TOKEN_FIELDS)]))
        ## the two fields `--share` adds: the share of the key's `in` tokens in the total of all keys, and in the largest key, in whole percent
        parseToken.update(zip(("share", "peak"), parseFields[1 + len(TOKEN_FIELDS):]))
        parseRow = newRow(parseToken["key"], parseToken["key"], "record", False, parseFields)
        parseRow["tokens"] = parseToken
        parseRow["tail"] = "%s run%s" % (parseToken["runs"], "" if parseToken["runs"] == "1" else "s")
        parseRows.append(parseRow)
    return {parseLevel: parseRows}


ROW_FORMS["tokens"] = {"parse": parseTokenRows}


## The tokens of a view as a chart, in place of the table: two panels of the Dashboard's own drawing, the distribution of the `in` tokens over the keys (each a share of their total) and their trend (each a share of the largest), a bar for every key, drawn by the block drawing the Dashboard uses (blockGrid, the bar of a share).
def tokensChart(plotState, plotTokens, plotLabel, plotView=None):
    ## The key, the number and the label of every token come before anything decides what to draw.
    plotNumbers = [int(plotToken["in"]) if plotToken["in"].isdigit() else 0 for plotToken in plotTokens]
    plotLabels = [plotToken["in"] for plotToken in plotTokens]
    plotNames = [plotToken.get("key") or plotToken.get("member") or "" for plotToken in plotTokens]
    ## a taller pane, a taller chart: six cells is a strip, not a plot
    chartHeight = max(6, min(12, (getattr(plotState, "viewHeight", 0) or 0) - 9))
    plotChart = [looked("%s, %s" % (plotLabel, "the average of a run" if TOKENS_AVERAGE[0] else "summed over its runs"), BOLD)]
    plotKinds = [[int(plotHeld) if str(plotHeld).isdigit() else 0 for plotHeld in (
        plotToken.get("in", "0"), plotToken.get("cacheRead", "0"), plotToken.get("cacheWrite", "0"), plotToken.get("out", "0"))] for plotToken in plotTokens]
    plotSeries = [{"name": kindName, "glyph": kindGlyph, "look": kindLook,
                   "values": [plotKinds[plotIndex][plotKind] for plotIndex in range(len(plotKinds))]}
                  for plotKind, (kindName, kindGlyph, kindLook) in enumerate(TOKEN_KINDS)] if TOKENS_STACK[0] else ()
    ## One chart a view: a panel view shows its own panel alone (the Distribution view the distribution, the Trend view the trend), and a data view the one chart of what it groups.
    if plotView not in TOKEN_PANELS or plotView == "distribution":
        plotChart += viewKindLines(plotState, {
            "kind": "chart", "title": "Distribution of the tokens (in)",
            "names": plotNames, "values": plotNumbers, "valueLabels": plotLabels,
            "shareLabels": ["%s%%" % plotToken.get("share", "0") for plotToken in plotTokens],
            "height": chartHeight, "series": plotSeries})
    if plotView != "trendview":
        return plotChart
    ## The trend is over its day buckets, not over the view's keys: the `trend` read of every view is the same `--by day` rows; a chart of buckets holds the rows that are a bucket, and the total a view may carry beside them is no key of the chart.
    trendTokens = [plotHeld for plotHeld in (plotState.rows.get(pluginLevel("tokens") + "/*/trend") or []) if plotHeld.get("tokens") and plotHeld.get("key")]
    if trendTokens:
        ## A row of the trend that carries no key is named by its member, and by nothing where it has neither.
        trendNames = [plotHeld.get("key") or plotHeld.get("member") or "" for plotHeld in trendTokens]
        trendNumbers = [int(plotHeld["tokens"]["in"]) if plotHeld["tokens"].get("in", "").isdigit() else 0 for plotHeld in trendTokens]
        trendLabels = [plotHeld["tokens"]["in"] for plotHeld in trendTokens]
        trendPeak = max(trendNumbers + [0])
        ## A time series plots the values, not a share of its own peak, so the reader sees whether the series rose or fell; the scale is stated in the title.
        plotChart += viewKindLines(plotState, {
            "kind": "chart",
            "title": "Trend of the tokens (in) -- up to %s a day" % trendLabels[trendNumbers.index(trendPeak)] if trendPeak else "Trend of the tokens (in)",
            "names": trendNames, "values": trendNumbers, "valueLabels": trendLabels, "height": chartHeight})
    else:
        plotChart += viewKindLines(plotState, {
            "kind": "chart", "title": "Trend of the tokens (in)",
            "names": plotNames, "values": plotNumbers, "valueLabels": plotLabels,
            "shareLabels": ["%s%%" % plotToken.get("peak", "0") for plotToken in plotTokens], "height": chartHeight})
    return plotChart


## The rows of a view as one table: the key, the runs, and the four kinds of tokens, as the Dispatcher gave them, summed or averaged by the switch (the read is made again with `--average`).
def tokensSummary(summaryState, summaryPath, summaryRow, summaryForm):
    summaryRows = summaryState.rows.get(levelKey(summaryPath))
    if summaryRows is None:
        ## A pane that is reading says so: it never stands empty.
        return [looked("Tokens: the runs are being read...", BOLD)]
    summaryTokens = [summaryHeld["tokens"] for summaryHeld in summaryRows if summaryHeld.get("tokens")]
    summaryLabel = next((summaryView[1] for summaryView in TOKEN_VIEWS if summaryView[0] == summaryForm["view"]), summaryForm["view"])
    if not summaryTokens:
        return [looked("%s: no run is recorded for it." % summaryLabel, BOLD)]
    if TOKENS_CHART[0]:
        return tokensChart(summaryState, summaryTokens, summaryLabel, summaryForm.get("view"))
    summaryLines = [looked("%s, %s" % (summaryLabel, "the average of a run" if TOKENS_AVERAGE[0] else "summed over its runs"), BOLD)]
    summaryLines.extend(tableSummaryLines(summaryState, ("KEY",) + TOKEN_HEADS, [[summaryToken["key"], summaryToken["runs"]] + [shortCount(summaryToken[tokenField]) if summaryToken[tokenField].isdigit() else summaryToken[tokenField] for tokenField in ("in", "cacheRead", "cacheWrite", "out")] for summaryToken in summaryTokens],
                                   ("key",) + ("enum",) * len(TOKEN_HEADS)))
    return summaryLines


## The focus of a row of a view: the same table, whichever row is selected.
def tokensFocus(focusState, focusRow):
    focusView = next((focusHeld for focusHeld in TOKEN_VIEWS if levelPattern(focusState.path).endswith("/" + focusHeld[0])), None)
    return tokensSummary(focusState, focusState.path, focusRow, {"view": focusView[0]}) if focusView else None


## The words the switch adds to the read of a view: `--average` while the averages are shown (readWords).
def tokensWords(wordsState):
    return ["--average"] if TOKENS_AVERAGE[0] else []


## `s`: the average per run in place of the sum, and back. The read of every view has other words with the switch on (tokensWords), so it is made again by the Dispatcher.
def tokensMode(modeState, modeRow):
    TOKENS_AVERAGE[0] = not TOKENS_AVERAGE[0]
    modeState.view.pop("blocksFor", None)
    return "Tokens: %s" % ("the average of a run" if TOKENS_AVERAGE[0] else "summed over their runs")


ACTION_HANDLERS["tokensmode"] = tokensMode


## `c`: the chart in place of the table, and back. The rows of the views are drawn from their tokens at every turn, so none is read again.
def tokensChartMode(chartModeState, chartModeRow):
    ## One key cycles the three views of this pane: plain chart -> stacked chart -> table -> plain.
    if not TOKENS_CHART[0]:
        TOKENS_CHART[0] = True ; TOKENS_STACK[0] = False
    elif not TOKENS_STACK[0]:
        TOKENS_STACK[0] = True
    else:
        TOKENS_CHART[0] = False ; TOKENS_STACK[0] = False
    if not TOKENS_CHART[0]:
        return "Tokens: a table"
    return "Tokens: a chart, %s" % ("stacked by kind" if TOKENS_STACK[0] else "one total a column")


ACTION_HANDLERS["tokenschart"] = tokensChartMode


## `k`: both charts stacked by token kind, and back to one total a column.
def tokensStackMode(stackModeState, stackModeRow):
    TOKENS_STACK[0] = not TOKENS_STACK[0]
    return "Tokens: %s" % ("stacked by kind" if TOKENS_STACK[0] else "one total a column")


ACTION_HANDLERS["tokensstack"] = tokensStackMode

registerPlugin({
    "name": "tokens",
    "apps": ("agents",),
    "mount": "dashboard",
    ## the views stand in the group of the tokens alone (tokensGroupHere): a row of the level of every group, shown in that one
    "rows": {
        "*": tuple((viewId, viewLabel, "tokens-view", True, "tokensGroupHere") for viewId, viewLabel, viewBy in TOKEN_VIEWS),
    },
    "focus": dict(("*/" + viewId, "tokensFocus") for viewId, viewLabel, viewBy in TOKEN_VIEWS),
    "summaries": dict(("*/" + viewId, {"lines": "tokensSummary", "view": viewId}) for viewId, viewLabel, viewBy in TOKEN_VIEWS),
    "reads": dict(
        [("list:*/" + viewId, ({"operation": ["--manager-stats-tokens", "--by", viewBy, "--share"], "rows": "tokens", "extra": "tokensWords"}
                              if viewId in TOKEN_PANELS else
                              {"operation": ["--manager-stats-tokens", "--by", viewBy, "--share"], "rows": "tokens", "once": True, "extra": "tokensWords",
                               "also": () if viewId == "day" else ("list:*/trend",)}))
         for viewId, viewLabel, viewBy in TOKEN_VIEWS]
        + [("list:*/trend", {"operation": ["--manager-stats-tokens", "--by", "day"], "rows": "tokens", "once": True})]
    ),
    "commands": (
        {"name": "tokensmode", "keys": ("s",), "menu": ("view", 3), "label": "~S~um or average", "status": "Sum/Avg",
         "views": tuple("*/" + viewId for viewId, viewLabel, viewBy in TOKEN_VIEWS), "does": ("action", "tokensmode")},
        {"name": "tokenschart", "keys": ("v",), "menu": ("view", 3), "label": "~V~iew: chart, stacked, table", "status": "View",
         "views": tuple("*/" + viewId for viewId, viewLabel, viewBy in TOKEN_VIEWS), "does": ("action", "tokenschart")},
        {"name": "tokensstack", "keys": ("k",), "menu": ("view", 4), "label": "~K~inds or total", "status": "Kinds",
         "views": tuple("*/" + viewId for viewId, viewLabel, viewBy in TOKEN_VIEWS), "does": ("action", "tokensstack")},
    ),
})
