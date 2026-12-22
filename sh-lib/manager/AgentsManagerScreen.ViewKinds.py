##
## AgentsManagerScreen.ViewKinds.py -- the kinds of view the left window shows: table, panels, Markdown, parameter, sequence and chart.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself. The part is plain text of the screen.
##
## What the left window shows of the row selected in the list is given by the focus handler of the plugin whose level the list is at (the
## "focus" of a plugin, localView): a spec of one of these kinds, a dict whose "kind" names it, or lines the feature sets out itself.
## The kinds, each a function (state, spec) that gives the lines:
##   table      the one table of the left window: "heads", "rows" (each a list of cells), and the optional "kinds" of the columns, "icons", "looks",
##              "numbered", and "pin", how many columns at the left stay while the table is scrolled sideways (tableSummaryLines)
##   panels     a dashboard-like set of panels, the boxes of figures: "blocks", each {"key", "label", "figures"} (blockGrid)
##   markdown   a text of Markdown rendered, tables included, which are catMarkdown's: "text" (markdownLines)
##   parameter  one variable or parameter: "name", "value", "description", and "more", the pairs (head, text) that follow, as in a setting
##   sequence   a list of blocks, each a spec of a kind, one after another in one view, a blank line between them: "blocks"
##   chart      a vertical bar chart: "title", "names" (the columns), "values" (their amounts), optional "labels", "axis",
##              "height", "legend" and "series" (stacked amounts, each with "name", "glyph", "look" and "values");
##              narrow columns and short labels, the legend below the bars (chartKindLines)

VIEW_KINDS = {}


def viewKind(name):
    def register(function):
        VIEW_KINDS[name] = function
        return function
    return register


## The lines a spec of a kind gives, for the left window of now.
def viewKindLines(state, spec):
    return VIEW_KINDS[spec["kind"]](state, spec)


## What the focus handler of a level gave, as the lines of the left window: the lines it set out itself as they are, a spec as its kind sets it out.
def focusLines(state, content):
    return viewKindLines(state, content) if isinstance(content, dict) else content


## A line with the parts of it that are drawn in a look of its own: the cell each starts at, how many cells, the look.
def lookedAt(text, spans):
    line = Looked(text)
    line.looks = list(spans or ())
    return line


@viewKind("table")
def tableKindLines(state, spec):
    return tableSummaryLines(state, spec["heads"], spec["rows"], spec.get("kinds"), spec.get("icons"), spec.get("looks"), spec.get("numbered", False), spec.get("pin"))


## Panels as lines that fill that many cells, each line with the looks of its parts.
def panelLines(blocks, width, place=None):
    lines, looks = blockGrid(blocks, width, place)
    return [lookedAt(line, looks.get(number)) for number, line in enumerate(lines)]


@viewKind("panels")
def panelsKindLines(state, spec):
    return panelLines(spec["blocks"], max(20, state.paneWidth - 2), spec.get("place"))


@viewKind("markdown")
def markdownKindLines(state, spec):
    lines, spans = markdownLines(spec["text"], state.viewWidth)
    return [lookedAt(line, spans.get(number)) for number, line in enumerate(lines)]


## One parameter: its name and its value as the head, bold and the value in the look the spec names for it where it names one; the notes, lines
## that follow the head; its description, broken to the pane, under a blank line; and the pairs of more after another blank line.
def parameterLines(spec, width):
    value = spec["value"]
    head = Looked("%s = %s" % (spec["name"], value))
    head.looks = [(0, textWidth(head), BOLD)] + ([(textWidth(head) - textWidth(value), textWidth(value), spec["valueLook"])] if spec.get("valueLook") is not None else [])
    lines = [head]
    lines.extend(spec.get("notes", ()))
    if spec.get("description"):
        lines.append("")
        lines.extend(wrapToCells(spec["description"], max(10, width - 1)))
    if spec.get("more") is not None:
        lines.append("")
        lines.extend(factLines(spec["more"], width))
    return lines


@viewKind("parameter")
def parameterKindLines(state, spec):
    return parameterLines(spec, state.viewWidth)


@viewKind("sequence")
def sequenceKindLines(state, spec):
    lines = []
    for block in spec["blocks"]:
        if lines:
            lines.append("")
        lines.extend(viewKindLines(state, block))
    return lines


## A vertical bar chart fitted to the left pane: one narrow column for each name, its amount as a bar from the baseline.
## The axis stays short: a name fits its column or it is numbered and named in a legend below the bars, as in the tokens chart.
@viewKind("chart")
def chartKindLines(state, spec):
    chartNames = [str(name) for name in spec.get("names", ())]
    chartSeries = spec.get("series", ())
    if chartSeries:
        if any(len(chartSeriesItem.get("values", ())) != len(chartNames) for chartSeriesItem in chartSeries):
            return [looked("chart: the series and names do not match", LEVEL_BAD)]
        chartValues = [sum(max(0, int(chartSeriesItem["values"][chartIndex])) for chartSeriesItem in chartSeries) for chartIndex in range(len(chartNames))]
    else:
        chartValues = [max(0, int(value)) for value in spec.get("values", ())]
    if not chartNames or len(chartNames) != len(chartValues):
        return [looked("chart: the names and values do not match", LEVEL_BAD)]
    chartCount = len(chartNames)
    chartGap = 1 if chartCount > 1 else 0
    if getattr(state, "wrap", True):
        chartColumn = max(2, (max(20, state.viewWidth) - chartGap * (chartCount - 1)) // chartCount)
    else:
        chartColumn = 10
    chartHeight = max(1, min(12, int(spec.get("height", 6))))
    chartTop = max(chartValues)
    chartBar = "\u2588" * min(2, chartColumn)
    chartPad = " " * ((chartColumn - len(chartBar)) // 2)
    chartGlyphs = None
    if chartSeries:
        chartGlyphs = []
        for chartIndex in range(chartCount):
            chartAmounts = [max(0, int(chartSeriesItem["values"][chartIndex])) for chartSeriesItem in chartSeries]
            chartTotal = sum(chartAmounts)
            chartColumnGlyphs = [" "] * chartHeight
            if chartTotal and chartTop:
                chartSpans = [max(1, (chartAmount * chartHeight + chartTotal // 2) // chartTotal) if chartAmount else 0 for chartAmount in chartAmounts]
                chartExcess = sum(chartSpans) - chartHeight
                while chartExcess > 0:
                    chartSpans[chartSpans.index(max(chartSpans))] -= 1
                    chartExcess -= 1
                chartPosition = chartHeight - 1
                for chartKindIndex, chartSpan in enumerate(chartSpans):
                    for _ in range(chartSpan):
                        if chartPosition < 0:
                            break
                        chartColumnGlyphs[chartPosition] = chartSeries[chartKindIndex].get("glyph", "\u2588")
                        chartPosition -= 1
            chartGlyphs.append(chartColumnGlyphs)
    chartOut = []
    if spec.get("title"):
        chartOut.append(looked(spec["title"] + (" -- %s" % spec["axis"] if spec.get("axis") else ""), BOLD))
    chartLooks = dict((chartSeriesItem.get("glyph", "\u2588"), chartSeriesItem.get("look", BOLD)) for chartSeriesItem in chartSeries) if chartSeries else {}
    for chartLevel in range(chartHeight, 0, -1):
        if chartGlyphs is not None:
            chartCells = []
            chartSpans = []
            chartAt = 0
            for chartIndex in range(chartCount):
                chartGlyph = chartGlyphs[chartIndex][chartLevel - 1]
                chartCells.append(chartPad + chartGlyph * len(chartBar) + " " * (chartColumn - len(chartBar) - len(chartPad)))
                if chartGlyph != " ":
                    chartSpans.append((chartAt + len(chartPad), len(chartBar), chartLooks.get(chartGlyph, BOLD)))
                chartAt += chartColumn + chartGap
            chartOut.append(lookedAt((" " * chartGap).join(chartCells).rstrip(), chartSpans))
        else:
            chartCells = []
            for chartValue in chartValues:
                chartEighths = (chartValue * chartHeight * 8 + chartTop // 2) // chartTop if chartValue and chartTop else 0
                chartFull = chartEighths // 8
                chartRest = chartEighths % 8
                if chartLevel <= chartFull:
                    chartCells.append(chartPad + chartBar + " " * (chartColumn - len(chartBar) - len(chartPad)))
                elif chartLevel == chartFull + 1 and chartRest:
                    chartCells.append(chartPad + " \u2581\u2582\u2583\u2584\u2585\u2586\u2587\u2588"[chartRest] * len(chartBar) + " " * (chartColumn - len(chartBar) - len(chartPad)))
                else:
                    chartCells.append(" " * chartColumn)
            chartOut.append(looked((" " * chartGap).join(chartCells).rstrip(), BOLD))
    chartOut.append(looked((" " * chartGap).join("-" * chartColumn for _ in chartNames).rstrip(), DIM))
    chartLabels = [str(name) for name in spec.get("labels", chartNames)]
    chartFitting = all(len(chartLabel) <= chartColumn for chartLabel in chartLabels)
    if chartFitting:
        chartOut.append(looked((" " * chartGap).join(chartLabel.center(chartColumn) for chartLabel in chartLabels).rstrip(), DIM))
    else:
        chartOut.append(looked((" " * chartGap).join(str(number).center(chartColumn) for number in range(1, chartCount + 1)).rstrip(), DIM))
    chartLegend = list(spec.get("legend", ()))
    if chartSeries and not chartLegend:
        chartLegendText, chartLegendSpans = "", []
        for chartSeriesItem in chartSeries:
            chartGlyph = chartSeriesItem.get("glyph", "\u2588")
            chartLegendSpans.append((len(chartLegendText), len(chartGlyph), chartSeriesItem.get("look", BOLD)))
            chartLegendText += "%s %s  " % (chartGlyph, chartSeriesItem.get("name", ""))
        chartLegend.append(lookedAt(chartLegendText.rstrip(), chartLegendSpans))
    if not chartFitting:
        chartLegend.extend("%d %s" % (number, chartLabel) for number, chartLabel in enumerate(chartLabels, 1))
    if chartLegend:
        chartOut.extend(chartLine if isinstance(chartLine, Looked) else looked(chartLine, DIM) for chartLine in chartLegend)
    return chartOut
