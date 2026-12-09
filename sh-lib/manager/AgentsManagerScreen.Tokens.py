##
## AgentsManagerScreen.Tokens.py -- the tokens views of the Dashboard under `Agents: Tokens` (by day, weekday, hour, preset, credential, agent and routine, plus the distribution and trend charts), each the tokens summed by one key, with a switch between the sum and the average per run and a switch between the table and a chart. A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`), executed by that file in its own namespace in the order of its PARTS; never run by itself.
## The screen renders what the Dispatcher gives and computes nothing: the average of a run and the shares come from `--manager-stats-tokens --average --share` (the Dispatcher's `--token-stats`, AgentsTools.ManagerStats.include), its rows `tokens <key> <runs> <in> <cache-read> <cache-write> <out>`.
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
## The two fields `--share` adds after them: the share of the key's `in` tokens in the total of all keys, and in the largest key, each in whole percent.
TOKEN_SHARE_FIELDS = ("share", "peak")
TOKEN_HEADS = ("RUNS", "IN", "CACHE READ", "CACHE WRITE", "OUT")
## Whether the views show the average per run in place of the sum: one switch for all of them, `s`.
TOKENS_AVERAGE = [False]
## The height of a column of the charts, in cells, not counting its label line.
TOKEN_CHART_HEIGHT = 6
## The tallest the chart may stand: it takes what the pane has, up to this.
TOKEN_CHART_MAX = 12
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
        parseToken.update(zip(TOKEN_SHARE_FIELDS, parseFields[1 + len(TOKEN_FIELDS):]))
        parseRow = newRow(parseToken["key"], parseToken["key"], "record", False, parseFields)
        parseRow["tokens"] = parseToken
        parseRow["tail"] = "%s run%s" % (parseToken["runs"], "" if parseToken["runs"] == "1" else "s")
        parseRows.append(parseRow)
    return {parseLevel: parseRows}


ROW_FORMS["tokens"] = {"parse": parseTokenRows}


## The tokens of a view as a chart, in place of the table: two panels of the Dashboard's own drawing, the distribution of the `in` tokens over the keys (each a share of their total) and their trend (each a share of the largest), a bar for every key, drawn by the block drawing the Dashboard uses (blockGrid, the bar of a share).
def tokensChart(plotState, plotTokens, plotLabel, plotView=None):
    ## Vertical bar charts fitted to the room the pane has: a column per key, as many as fit, each cut to its width, so a narrow pane or many keys only shortens what a column can say.
    def plotColumns(plotTitle, plotNames, plotNumbers, plotLabels, plotPercents, plotRoom, plotHeight=TOKEN_CHART_HEIGHT, plotKinds=None):
        plotCount = max(1, len(plotNames))
        plotGap = 1 if plotCount > 1 else 0
        ## A column is a band that never grows past a readable width and shrinks to fit many keys; with wrap off it is drawn wide and the pane pans over it (LEFT/RIGHT).
        if plotWrapOn:
            plotWidth = min(6, max(2, (plotRoom - plotGap * (plotCount - 1)) // plotCount))
        else:
            plotWidth = 10
        plotTop = max(plotNumbers + [0])
        ## Eighths: a bar is measured in eighths of a cell, so its top stands on a partial block (▁▂▃▄▅▆▇█).
        PLOT_EIGHTHS = " ▁▂▃▄▅▆▇█"
        plotEighths = [max(0, (value * plotHeight * 8 + plotTop // 2) // plotTop) if value and plotTop else 0 for value in plotNumbers]
        def plotCut(plotText):
            plotText = str(plotText)
            if len(plotText) <= plotWidth:
                return plotText
            return (plotText[:plotWidth - 1] + "~") if plotWidth > 1 else plotText[:plotWidth]
        ## A bar is narrow and centred in its column's band, so a chart reads as bars with air around them.
        PLOT_GLYPHS = tuple(plotGlyph for plotName, plotGlyph, plotLook in TOKEN_KINDS)
        def plotStacked(plotAmounts, plotTop):
            plotTotal = sum(plotAmounts)
            plotGlyphs = [" "] * plotHeight
            if plotTotal and plotTop:
                plotSpans = [max(1, (amount * plotHeight + plotTotal // 2) // plotTotal) if amount else 0 for amount in plotAmounts]
                plotExcess = sum(plotSpans) - plotHeight
                while plotExcess > 0:
                    plotSpans[plotSpans.index(max(plotSpans))] -= 1
                    plotExcess -= 1
                plotPosition = plotHeight - 1
                for plotIndex, plotSpan in enumerate(plotSpans):
                    for _ in range(plotSpan):
                        if plotPosition < 0:
                            break
                        plotGlyphs[plotPosition] = PLOT_GLYPHS[plotIndex]
                        plotPosition -= 1
            return plotGlyphs
        plotBar = "\u2588" * min(2, plotWidth)
        plotPad = " " * ((plotWidth - len(plotBar)) // 2)
        plotCell = plotPad + plotBar + " " * (plotWidth - len(plotBar) - len(plotPad))
        ## The axis is never a full name: the interval is said on top, and the legend below maps a number to its key.
        plotInterval = ""
        if len(plotNames) > 1:
            plotInterval = " -- %s .. %s" % (str(plotNames[0])[:24], str(plotNames[-1])[:24])
        plotOut = [looked(plotTitle + plotInterval, BOLD)]
        plotFiller = " " * plotWidth
        plotKindCells = []
        for plotIndex in range(len(plotNumbers)):
            plotAmounts = plotKinds[plotIndex] if plotKinds and plotIndex < len(plotKinds) else [plotNumbers[plotIndex], 0, 0, 0]
            plotKindCells.append(plotStacked(plotAmounts, plotTop))
        for plotLevel in range(plotHeight, 0, -1):
            if TOKENS_STACK[0]:
                ## A segment of a stack carries its own colour: the shade glyph of a kind maps to a look, so a reader who cannot tell the shades still sees four colours.
                PLOT_LOOKS = dict((plotGlyph, plotLook) for plotName, plotGlyph, plotLook in TOKEN_KINDS)
                plotPieces, plotSpans, plotAt = [], [], 0
                for plotIndex in range(len(plotNumbers)):
                    plotGlyphs = plotKindCells[plotIndex][plotLevel - 1]
                    plotText = plotPad + "".join(plotGlyph * len(plotBar) for plotGlyph in plotGlyphs) + " " * (plotWidth - len(plotBar) * len(plotGlyphs) - len(plotPad))
                    plotHeld = plotAt + len(plotPad)
                    for plotGlyph in plotGlyphs:
                        plotSpans.append((plotHeld, len(plotBar), PLOT_LOOKS.get(plotGlyph, BOLD)))
                        plotHeld += len(plotBar)
                    plotPieces.append(plotText)
                    plotAt += plotWidth + len(plotFiller)
                plotOut.append(lookedAt("".join(plotPieces).rstrip(), plotSpans))
            else:
                def plotPlain(plotIndex, plotLevel):
                    plotHeld = plotEighths[plotIndex]
                    plotFull = plotHeld // 8
                    plotRest = plotHeld % 8
                    if plotLevel <= plotFull:
                        return plotCell
                    if plotLevel == plotFull + 1 and plotRest:
                        plotGlyph = PLOT_EIGHTHS[plotRest]
                        return (plotPad + plotGlyph * len(plotBar) + " " * (plotWidth - len(plotBar) - len(plotPad)))
                    return " " * plotWidth
                plotOut.append(looked(plotFiller.join(plotPlain(plotIndex, plotLevel) for plotIndex in range(len(plotNumbers))).rstrip(), BOLD))
        plotOut.append(looked(plotFiller.join("-" * plotWidth for plotName in plotNames).rstrip(), DIM))
        ## The axis carries the short of a key: a date is its day, an hour its hour, a name itself while it fits its column; only what does not fit is numbered, with a legend below.
        def plotAxis(plotName):
            plotText = str(plotName)
            if len(plotText) == 10 and plotText[4] == "-" and plotText[7] == "-":
                return plotText[8:10]
            if len(plotText) >= 16 and plotText[10] == " " and plotText[13] == ":":
                return plotText[11:16]
            if len(plotText) >= 13 and plotText[10] == "T" and plotText[13] == ":":
                return plotText[11:13] + "h"
            return plotText
        plotShort = [plotAxis(plotName) for plotName in plotNames]
        plotFitting = all(len(plotName) <= plotWidth for plotName in plotShort)
        ## Every field of a column is centred in its band, as the bar is.
        def plotCentred(plotText):
            plotText = str(plotText)
            return plotText.center(plotWidth) if len(plotText) <= plotWidth else plotText[:plotWidth]
        if plotFitting:
            plotOut.append(looked(plotFiller.join(plotCentred(plotName) for plotName in plotShort).rstrip(), DIM))
        else:
            plotOut.append(looked(plotFiller.join(plotCentred(plotIndex + 1) for plotIndex in range(len(plotNames))).rstrip(), DIM))
        for plotField in ([plotLabels] + ([plotPercents] if plotPercents else [])):
            plotOut.append(looked(plotFiller.join(plotCentred(plotCut(plotItem)) for plotItem in plotField).rstrip(), DIM))
        if not plotFitting:
            plotLine = "  "
            for plotIndex, plotName in enumerate(plotShort):
                plotEntry = "%d=%s" % (plotIndex + 1, plotCut(plotName))
                if len(plotLine) + len(plotEntry) + 2 > plotRoom and plotLine.strip():
                    plotOut.append(looked(plotLine.rstrip(), None))
                    plotLine = "  "
                plotLine += plotEntry + "  "
            if plotLine.strip():
                plotOut.append(looked(plotLine.rstrip(), None))
        return plotOut
    plotRoom = max(12, plotState.viewWidth - 2)
    plotWrapOn = bool(getattr(plotState, "wrap", True))
    ## The key, the number and the label of every token come before anything decides what to draw.
    plotNumbers = [int(plotToken["in"]) if plotToken["in"].isdigit() else 0 for plotToken in plotTokens]
    plotLabels = [plotToken["in"] for plotToken in plotTokens]
    plotNames = [plotToken.get("key") or plotToken.get("member") or "" for plotToken in plotTokens]
    ## A pane too short for a plot gets a sparkline: one line of eighths, the labels beneath.
    if (getattr(plotState, "viewHeight", 0) or 0) < 14:
        return sparkLines(plotNames, plotNumbers, plotLabels, plotRoom)
    ## a taller pane, a taller chart: six cells is a strip, not a plot
    chartHeight = max(6, min(TOKEN_CHART_MAX, (getattr(plotState, "viewHeight", 0) or 0) - 9))
    plotChart = [looked("%s, %s" % (plotLabel, "the average of a run" if TOKENS_AVERAGE[0] else "summed over its runs"), BOLD)]
    plotKinds = [[int(plotHeld) if str(plotHeld).isdigit() else 0 for plotHeld in (
        plotToken.get("in", "0"), plotToken.get("cacheRead", "0"), plotToken.get("cacheWrite", "0"), plotToken.get("out", "0"))] for plotToken in plotTokens]
    ## A panel view shows its own panel alone; a data view shows both.
    plotDedicated = plotView in TOKEN_PANELS
    ## One chart a view: the Distribution view the distribution, the Trend view the trend, and a data view the one chart of what it groups.
    wantDistribution = (not plotDedicated) or plotView == "distribution"
    wantTrend = plotView == "trendview"
    if wantDistribution:
        plotChart += plotColumns("Distribution of the tokens (in)", plotNames, plotNumbers, plotLabels, ["%s%%" % plotToken.get("share", "0") for plotToken in plotTokens], plotRoom, plotKinds=plotKinds)
        if TOKENS_STACK[0]:
            legendText, legendSpans = "", []
            for kindName, kindGlyph, kindLook in TOKEN_KINDS:
                legendSpans.append((len(legendText), 1, kindLook))
                legendText += "%s %s  " % (kindGlyph, kindName)
            plotChart.append(lookedAt(legendText.rstrip(), legendSpans))
    ## The trend is over its day buckets, not over the view's keys: the `trend` read of every view is the same `--by day` rows.
    trendRows = plotState.rows.get(pluginLevel("tokens") + "/*/trend") or []
    ## A chart of buckets holds the rows that are a bucket: the total a view may carry beside them is no key of the chart.
    trendTokens = [plotHeld for plotHeld in trendRows if plotHeld.get("tokens") and plotHeld.get("key")]
    if not wantTrend:
        return plotChart
    if trendTokens:
        ## A row of the trend that carries no key is named by its member, and by nothing where it has neither.
        trendNames = [plotHeld.get("key") or plotHeld.get("member") or "" for plotHeld in trendTokens]
        trendNumbers = [int(plotHeld["tokens"]["in"]) if plotHeld["tokens"].get("in", "").isdigit() else 0 for plotHeld in trendTokens]
        trendLabels = [plotHeld["tokens"]["in"] for plotHeld in trendTokens]
        trendPeak = max(trendNumbers + [0])
        ## A time series plots the values, not a share of its own peak, so the reader sees whether the series rose or fell; the scale is stated in the title.
        plotChart += plotColumns("Trend of the tokens (in) -- up to %s a day" % trendLabels[trendNumbers.index(trendPeak)] if trendPeak else "Trend of the tokens (in)",
                         trendNames, trendNumbers, trendLabels, None, plotRoom, plotHeight=chartHeight)
    else:
        plotChart += plotColumns("Trend of the tokens (in)", plotNames, plotNumbers, plotLabels, ["%s%%" % plotToken.get("peak", "0") for plotToken in plotTokens], plotRoom, plotHeight=chartHeight)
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
