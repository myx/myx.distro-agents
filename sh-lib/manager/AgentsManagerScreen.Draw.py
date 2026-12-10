##
## AgentsManagerScreen.Draw.py -- the drawing: the frame, the list, the left window, the menu bar and the status line.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the drawing ----

## The marks ahead of a title: what is shown is being read, what is shown is old.
def readMarks(state, key):
    marks = ""
    if key in state.reading.values():
        marks += MARK_READING
    if key in state.failed:
        marks += MARK_OLD
    return marks + " " if marks else ""


## The line of an answered view with no text of its own: `no data`, or whose check list is empty.
def emptyViewLine(state):
    row = selectedRow(state)
    if row is None or row["kind"] != "checklist":
        return "no data"
    folder = participantFolderOf(state, state.path)
    if folder is None:
        return "no data"
    member = participantValues(state, folder).get("member")
    ## Where the item is entered by its path, the participant's own row names the member.
    if not member and len(state.path) >= 2:
        for one in listedRows(state, state.path[:-1]) or ():
            if one["id"] == state.path[-1]:
                member = (one.get("session") or {}).get("member") or one.get("member")
                break
    return CHECKLIST_NONE % member if member else CHECKLIST_NONE_UNNAMED


## The spinner's frames by style: a watch face for `nu`, else the plain bar.
SPINNER_NU = ("\u25f4", "\u25f5", "\u25f6", "\u25f7")
SPINNER_PLAIN = ("|", "/", "-", "\\")


## Every frame of either set, for the harness to read a title without the mark.
SPINNER = SPINNER_NU + SPINNER_PLAIN


## The frame of the spinner for this moment.
def spinnerNow():
    frames = SPINNER_NU if STYLE.get("name") == "nu" else SPINNER_PLAIN
    return frames[int(nowEpoch() * 8) % len(frames)]


## Whether the screen is waiting on the tooling at all: a read out, a call queued, or a call acting.
def loadingShown(state):
    return bool(state.reading or state.calls or state.follow is not None)


## A spinner where the left window waits: a big one centred while it holds nothing of its item yet.
def drawLoading(surface, state, top, column, room, height):
    if not loadingShown(state) or state.view["lines"] or room < 9 or height < 3:
        return
    frame = spinnerNow()
    left = column + max(0, (room - 9) // 2)
    middle = top + height // 2
    surface.put(middle - 1, left, "\u250c" + "\u2500" * 7 + "\u2510", PLAIN)
    surface.put(middle, left, "\u2502   " + frame + "   \u2502", PLAIN)
    state.spinSpots.append((middle, left + 4))
    surface.put(middle + 1, left, "\u2514" + "\u2500" * 7 + "\u2518", PLAIN)


def listTitle(state):
    title = ROOT_TITLE
    if state.path:
        title = state.path[-1]
        for row in levelRowsAt(state, state.path[:-1]):
            if row["id"] == state.path[-1] and row["kind"] != "up":
                title = row["label"]
                break
    entry = READS.get("list:" + levelPattern(state.path))
    if entry and entry.get("active"):
        title += "  [active]" if state.activeOnly else "  [all]"
    shown = listReadOf(state.path)
    return readMarks(state, shown[0] if shown else "list:" + levelKey(state.path)) + title


@onShownLevel
## The title of the left window as it stands: the one its pane was made with, so a pane held while the selection moves keeps its title with it.
def viewTitle(state):
    ## THE TITLE IS THE ROW'S, TAKEN AS IT IS DRAWN.
    return rowTitle(state, selectedRow(state))


## The title one row's pane carries, as the window draws it.
def rowTitle(state, row):
    if row is None:
        return ""
    ## A LEVEL'S OWN TITLE CARRIES NO READ MARK: what stands in the pane of the row that goes up is the list itself, not an item read that could be old.
    marks = "" if row.get("kind") in ("up", "section") else readMarks(state, "view:" + (viewKeyOf(state) or "")) + readMarks(state, "feed:" + (viewKeyOf(state) or ""))
    marks = "".join(mark for mark in (MARK_READING, MARK_OLD) if mark in marks)
    ## the mode of the window, where the item has a log: it shows in the title
    form = " " + modeOf(state)["mark"] if viewReadOf(state, row, "feed") is not None else ""
    ## and a text that is Markdown, whether it is rendered or raw
    if markdownShown(state, row):
        form = " " + (dict(VIEW_MODES)["raw"]["mark"] if textRawShown(state) else MARKDOWN["mark"])
    ## The title always says whether long lines are wrapped or cut; a label's hot-letter tildes are markup, not text.
    return (marks + " " if marks else "") + hotText(row.get("title") or row["label"]) + form + " " + (WRAP_MARK if state.wrap or panelsShown(state) else CUT_MARK)


## A label with its hot letter between tildes, as parts to draw in two looks.
def hotParts(label, look, hotLook):
    return [(part, hotLook if index % 2 else look) for index, part in enumerate(label.split("~")) if part]


def hotText(label):
    return label.replace("~", "")


def hotLetter(label):
    parts = label.split("~")
    return parts[1].lower() if len(parts) > 2 else ""


## The names of the keys in the style of now: its own (KEY_NAMES) over KEY_WORDS.
def keyWords():
    return dict(KEY_WORDS, **KEY_NAMES.get(STYLE.get("names"), {}))


## The name of a key as a menu and the status line show it.
def keyShown(key):
    if key.startswith("ALT-"):
        return "Alt-" + key[4:].upper()
    if key.startswith("CTRL-"):
        return "^" + key[5:].upper()
    return keyWords().get(key, key)


## The names of keys with / between, as one: each as keyShown names it.
def keysShown(keys):
    return "/".join(keyShown(key) for key in keys.split("/"))


def partsWidth(parts):
    return sum(textWidth(text) for text, look in parts)


## Draws parts one after another in at most that many cells, cutting what does not fit; gives the column after.
def putParts(surface, line, column, parts, room):
    for text, look in parts:
        if room <= 0:
            break
        width = textWidth(text)
        if width > room:
            text, width = cutToCells(text, room), room
        surface.put(line, column, text, look)
        column += width
        room -= width
    return column


## The end of parts in at most that many cells: what stands last stays whole.
def tailParts(parts, room):
    kept = []
    for text, look in reversed(parts):
        if room <= 0:
            break
        tail, used = tailToCells(text, room)
        kept.insert(0, (tail, look))
        room -= used
        if used < textWidth(text):
            break
    return kept


## A text in at most that many cells: cut with the cut mark, never padded.
def fitToCells(text, width):
    return text if textWidth(text) <= width else cutToCells(text, width)


## Cuts the start of a text, with the cut mark, so its end fits.
def leftCut(text, room):
    if textWidth(text) <= room:
        return text
    return MARKS["cut"] + tailToCells(text, room - 1)[0] if room > 0 else ""


## The machine and the clock are cut last: workspace first, then seconds, then the host's start.
def whereShown(state, room, extra):
    name = os.path.basename(state.workspace.rstrip("/"))
    host = state.counters["host"] if state.counters.get("host", "-") not in ("", "-") else ""
    for clock in (state.clock, state.clock[:5]):
        left = room - extra - textWidth(clock) - (1 + textWidth(host) if host else 0)
        if left >= min(textWidth(name), 2 if clock == state.clock else 1):
            return leftCut(name, left), host, clock
    if not host:
        return leftCut(name, max(1, room - extra - textWidth(clock))), host, clock
    return MARKS["cut"], leftCut(host, max(1, room - extra - textWidth(clock) - 2)), clock


## The menu bar: the system mark and the menus; at its right workspace@machine and the clock.
def drawMenuBar(surface, state, columns):
    surface.put(0, 0, " " * columns, BAR)
    parts = [(" " + MARKS["system"] + " ", BAR)]
    for index in menusShown(state):
        opened = state.menu is not None and state.menu["menu"] == index
        parts.extend(hotParts(" " + MENUS[index][1] + " ", BAR_ON if opened else BAR, BAR_ON_HOT if opened else BAR_HOT))
    after = putParts(surface, 0, 0, parts, columns)
    column = textWidth(MARKS["system"]) + 2
    for index in menusShown(state):
        label = MENUS[index][1]
        spot(state, column, 0, textWidth(hotText(label)) + 2, 1, ("menu", index))
        column += textWidth(hotText(label)) + 2
    ## where the bar is too narrow for all of it, the machine and the clock stay longest
    name, host, clock = whereShown(state, columns - after - 1, 3)
    right = tailParts([(name, BAR)] + ([("@", BAR_AT), (host, BAR)] if host else []) + [("  " + clock + " ", BAR)], columns - after - 1)
    if partsWidth(right) >= 10:
        putParts(surface, 0, columns - partsWidth(right), right, columns)


## The table the shown rows belong to, whose header stays above them while they scroll; None without one.
def listTableOf(state):
    for row in listedRows(state, state.path) or ():
        if row.get("table"):
            return row["table"]
    return None


## The table's header and row lines: the icon and first column, then each column that fits whole; a non-row stands as a heading.
def listTableLines(state, rows, table, columns):
    head, blocks = paneTable(table["heads"], [row["cells"][1:] if row.get("table") else row["label"] for row in rows], columns,
                             icons=[row["cells"][0] if row.get("table") else "" for row in rows], wrap=state.wrap, kinds=table["kinds"],
                             indent="", cut=table["cut"], looks=[row.get("tableLooks") if row.get("table") else None for row in rows])
    return head[0], [block[0] for block in blocks]


## How many lines the rows of the list have: the pane's, less the one a header takes and the one a filter line takes.
def listRowsHeight(state, layout):
    return layout["listHeight"] - (1 if listTableOf(state) else 0) - (1 if listFilterLineShown(state) else 0)


## Whether Enter enters a row: it dives, or a command declared with "enters" acts on it.
def rowEnters(state, row):
    if row["dive"]:
        return True
    place = placeOf(state, row)
    return any(command.get("enters") and place in command.get("on", ()) and actionShown(state, row, command["does"][1])
               for command in COMMANDS)


## Only the Magic (`nu`) style marks no selection at the left and draws a mark at the right.
def magicListLook():
    ## a terminal that is not UTF-8 keeps the marks of one byte, and draws as Basic B/W does
    return STYLE.get("name") == "nu" and not MARKS["plain"]


## One row in exactly that many cells: text, where a folder or dialog mark stands (or None), and the mark; a dialog mark is never cut.
def listRowParts(row, chosen, width, enters=False, dives=False, position=0, tableAt=None):
    table = row.get("table")
    ## the folder mark and its blank, where the list is wide enough for them
    edge = textWidth(styleMark("folder")) + 1 if (dives or (table or {}).get("marks")) and width >= textWidth(styleMark("folder")) + 6 else 0
    columns = width - edge - 1
    if table and dives and not table.get("marks") and textWidth(tableAt(width - 1)[1][position].rstrip()) + 1 + edge <= width:
        columns = width - 1
    width -= edge
    shown = tableAt(columns)[1][position].rstrip() if table else " " * row.get("indent", 0) + row.get("lead", "") + row["label"] + countedText(row)
    ## No selection mark at the left in the Magic style: the bar says which row is on.
    head = (MARK_SELECTED if chosen and not magicListLook() else " ") + shown
    tail = row.get("tail", "")
    if row.get("wide") and width + edge >= LIST_WIDE["from"]:
        ## the narrow column after the tail
        tail = (tail + " " if tail else "") + " " * max(0, LIST_WIDE["cells"] - textWidth(row["wide"])) + row["wide"]
    tailWidth = textWidth(tail)
    room = width if not tail or tailWidth + 4 > width else width - tailWidth - 1
    markAt = None
    mark = MARKS["dialog"]
    if enters and not dives and not row.get("table") and room > textWidth(mark) + 2:
        if textWidth(head) > room - textWidth(mark):
            head = cutToCells(head, room - textWidth(mark))
        markAt = textWidth(head)
        head += mark
    text = cutToCells(head, room)
    text = text if room == width else text + " " + cutToCells(tail, tailWidth)
    if edge:
        ## in a table the mark stands in the look of its row, as every cell of the table does
        mark = styleMark("folder")
        markAt = width + 1 if dives and not row.get("table") else None
        text += " " + (mark if dives else " " * textWidth(mark))
    return text, markAt, mark


## Draws one row in its look or the selection's; a folder or dialog mark in the folder look, except on the selected row.
def putListRow(surface, state, line, column, row, chosen, width, position=0, tableAt=None):
    text, markAt, mark = listRowParts(row, chosen, width, rowEnters(state, row), row["dive"] and row.get("kind") != "up", position, tableAt)
    look = row.get("look", PLAIN)
    if row.get("table"):
        ## A table row takes the look of its ground (THE TABLE COLOUR RULE), also where it stands out or is dimmed.
        ground = tableAt(width - 1)[1][position].looks[0][2]
        look = ground if look == PLAIN else look + (LOOK_ALT if ground == TABLE_LOOKS["alt"] else LOOK_LINE if ground == TABLE_LOOKS["line"] else 0)
    if chosen:
        look = REVERSE if state.focus == "list" else BOLD
    surface.put(line, column, text, look)
    if row.get("table") and not chosen:
        ## the cells of a table row that have a look of their own (tableLooks) are drawn over the row's, one cell to the right of the line of the table: the mark of the selection comes first
        for start, cells, cellLook in tableAt(width - 1)[1][position].looks[1:]:
            ahead = cutToCells(text, 1 + start)
            surface.put(line, column + textWidth(ahead), text[len(ahead):len(ahead) + cells], cellLook)
    if markAt is not None and not chosen:
        surface.put(line, column + markAt, mark, FOLDER)


## The word of a command in the status line now: of one that toggles, what its key will do.
def statusWord(state, command):
    word = command.get("status")
    if isinstance(word, tuple):
        return word[1 if getattr(state, command["toggle"]) else 0]
    if command["does"][0] == "open":
        ## on an item that does not open, Enter runs its main action (mainActionOf): the line names that, and not Open
        row = selectedRow(state)
        main = mainActionOf(state) if row is not None and not row["dive"] and row["kind"] != "up" else None
        if main is not None and main.get("status"):
            return main["status"]
    return word


## The status line's keys: only those that act now, the window's own first, the global ones last so they are cut first.
def statusItems(state):
    if state.dialog is not None:
        return dialogStatus(state.dialog)
    if state.menu is not None:
        return [(keysShown(keys), word) for keys, word in STATUS_KEYS["menu"]]
    if metaPending(state):
        ## after Esc: the keys that are Alt with a letter, each by its letter alone
        return ([(hotLetter(MENUS[index][1]), hotText(MENUS[index][1])) for index in menusShown(state)]
                + [(key[4:], statusWord(state, command) or hotText(command["label"])) for command in COMMANDS
                   for key in commandKeys(command) if key.startswith("ALT-")])
    own = []
    everywhere = []
    for command in COMMANDS:
        if command.get("status") and commandOffered(state, command) and command["does"] != ("mode", modeNow(state)):
            wide = commandWindow(command) is None and "on" not in command
            (everywhere if wide else own).append((keysShown(command["shown"]) if command.get("shown") else keyShown(commandKeyNow(state, command) or commandKeys(command)[0]), statusWord(state, command)))
    return own + everywhere


## The status line: keys that work now, as many as fit; a notice stands on the line above.
def drawStatusLine(surface, state, line, columns):
    surface.put(line, 0, " " * columns, BAR)
    reserved = 0
    column = 1
    items = statusItems(state)
    for key, word in items:
        width = textWidth(key) + 1 + textWidth(word)
        if column + width > columns - reserved:
            break
        if styleDraws("chips"):
            surface.put(line, column - 1, " " + key + " ", KEY_CHIP)
        else:
            surface.put(line, column, key, BAR_HOT)
        surface.put(line, column + textWidth(key) + 1, word, BAR)
        spot(state, column, line, width, 1, ("key", key))
        column += width + 2
    ## A command line is never blank: the first key stands even where it must be cut.
    if column == 1 and items:
        key, word = items[0]
        surface.put(line, 1, key, BAR_HOT)
        surface.put(line, 2 + textWidth(key), cutToCells(word, max(1, columns - textWidth(key) - 3)), BAR)
    ## This line is commands only; a console's child outcome is drawn on the line above, nowhere else.
    if state.notice and line > 0 and levelPattern(state.path).startswith("consoles"):
        surface.put(line - 1, 0, " " * columns, PLAIN)
        surface.put(line - 1, 1, cutToCells(state.notice, max(1, columns - 2)), DIM)


## A title in the top border between the frame's marks; "titles" styles give it its own look, "left" sets it at TITLE_INSET.
def putTitle(surface, line, left, width, title, look, ends, chip):
    before, after = styleMark(ends)
    text = fitToCells(title, width - 4 - textWidth(before) - textWidth(after))
    if not STYLE.get("titles"):
        text = before + text + after
        surface.put(line, left + (width - textWidth(text)) // 2, text, look)
        return
    before, after = before.strip(), after.strip()
    column = left + (width - textWidth(text) - 2 - textWidth(before) - textWidth(after)) // 2
    if styleDraws("titles", "left"):
        text = fitToCells(title, max(0, width - 2 * TITLE_INSET - 2 - textWidth(before) - textWidth(after)))
        column = left + TITLE_INSET
    surface.put(line, column, before, look)
    surface.put(line, column + textWidth(before), " " + text + " ", chip)
    surface.put(line, column + textWidth(before) + textWidth(text) + 2, after, look)


## How far from the left a "left" title stands, and the least kept at its right.
TITLE_INSET = 3


## A window's frame, double when active: title, foot, scroll bar where `bar` says more than shows, and the icons.
def drawFrame(surface, box, title, active, foot="", bar=None, lit=None, count=""):
    left, top, width, height = box
    marks = styleMark("frameOn" if active else "frame")
    ## `lit` overrides the active look: behind a dialog no frame is lit, and the double line stays.
    look = FRAME_ON if (active if lit is None else lit) else FRAME
    if styleDraws("edges", "blocks"):
        return drawEdges(surface, box, title, look == FRAME_ON, bar, count)
    room = width - 2
    bottom = top + height - 1
    surface.put(top, left, marks[0] + marks[1] * room + marks[2], look)
    if title and room >= 6:
        putTitle(surface, top, left, width, title, look, "titleOn" if active else "title", TITLE_ON if look == FRAME_ON else TITLE)
    if look == FRAME_ON and iconsFit(width, title or ""):
        close, zoom = styleMark("icons")
        surface.put(top, left + 2, close, look)
        surface.put(top, left + width - 2 - textWidth(zoom), zoom, look)
    rows = height - 2
    barred = bar is not None and bar[0] > bar[2] and rows >= 3
    thumb = 1 + bar[1] * (rows - 3) // max(1, bar[0] - bar[2]) if barred else 0
    for offset in range(rows):
        surface.put(top + 1 + offset, left, marks[3], look)
        if barred:
            mark = "barUp" if offset == 0 else "barDown" if offset == rows - 1 else "barThumb" if offset == thumb else "barTrack"
            surface.put(top + 1 + offset, left + width - 1, styleMark(mark), SCROLL)
        else:
            surface.put(top + 1 + offset, left + width - 1, marks[3], look)
    surface.put(bottom, left, marks[4] + marks[1] * room + marks[5], look)
    if foot and room >= 6:
        surface.put(bottom, left + 2, " " + fitToCells(foot, room - 4) + " ", look)
    if count:
        putCount(surface, bottom, left, width, count, look, "titleOn" if active else "title", TITLE_ON if look == FRAME_ON else TITLE)


## A count in the bottom border at the right, in a title's marks and looks; none without room.
def putCount(surface, line, left, width, count, look, ends, chip):
    before, after = styleMark(ends)
    if not STYLE.get("titles"):
        text = before + count + after
        if textWidth(text) + 6 <= width:
            surface.put(line, left + width - 3 - textWidth(text), text, look)
        return
    before, after = before.strip(), after.strip()
    cells = textWidth(before) + textWidth(count) + 2 + textWidth(after)
    if cells + 6 > width:
        return
    column = left + width - 3 - cells
    surface.put(line, column, before, look)
    surface.put(line, column + textWidth(before), " " + count + " ", chip)
    surface.put(line, column + textWidth(before) + textWidth(count) + 2, after, look)


## A window of "edges" blocks: a thin top line with a title tab, a shadow column, or a slim scroll bar where it holds more.
def drawEdges(surface, box, title, lit, bar, count=""):
    left, top, width, height = box
    rim = styleMark("rim")
    look, shade = (EDGE_ON, EDGE_ON_SHADE) if lit else (EDGE, EDGE_SHADE)
    rows = height - 2
    surface.put(top, left, rim[0] + rim[1] * (width - 2) + " ", shade)
    if title and width >= 8:
        putTitle(surface, top, left, width - 1, title, shade, "titleOn" if lit else "title", TITLE_ON if lit else TITLE)
    barred = bar is not None and bar[0] > bar[2] and rows >= 3
    lower = barLower() if barred else 0
    if barred:
        size = max(1, (rows - 2) * bar[2] // bar[0])
        start = 1 + (rows - 2 - size) * bar[1] // max(1, bar[0] - bar[2])
    for offset in range(rows):
        surface.put(top + 1 + offset, left, rim[3], look)
    surface.put(top + height - 1, left, rim[5] + rim[6] * (width - 2), look)
    if count:
        putCount(surface, top + height - 1, left, width - 1, count, look, "titleOn" if lit else "title", TITLE_ON if lit else TITLE)
    ## the right column, from the window's first line to its last: the shadow, or the scroll bar
    for offset in range(rows + 1):
        place = offset - lower
        if not barred or not 0 <= place < rows:
            surface.put(top + 1 + offset, left + width - 1, rim[4], shade if offset == 0 and rows else SHADOW)
        elif place in (0, rows - 1):
            surface.put(top + 1 + offset, left + width - 1, styleMark("barUp" if place == 0 else "barDown"), SCROLL if lit else TRACK)
        else:
            thumb = start <= place < start + size
            mark = ("barThumb" if lit else "barThumbOff") if thumb else "barTrack"
            surface.put(top + 1 + offset, left + width - 1, styleMark(mark), THUMB if thumb and lit else TRACK)


## How many lines lower the scroll bar of an edged window starts.
def barLower():
    return STYLE.get("barLower", 0) if styleDraws("edges", "blocks") else 0


## Empty lines fixed between an edged window's top and its content.
def bodyLower():
    return STYLE.get("bodyLower", 0) if styleDraws("edges", "blocks") else 0


## One line of the left window in exactly that many cells, with its own looks over it; `placing` applies the location rule.
def putViewLine(surface, state, line, column, position, room, placing=False, marked=None):
    lines = state.view["lines"]
    text = lines[position] if position < len(lines) else ""
    if marked is not None and marked[0] <= position <= marked[1]:
        ## A selected table line is selected only as wide as the table.
        look = REVERSE if state.focus == "view" else BOLD
        own = getattr(text, "looks", ())
        if own and getattr(text, "row", None) is not None:
            putLooked(surface, state, line, column, text, room, lineLook(state.view, position), [(own[0][0], textWidth(text) - own[0][0], look)], placing)
        else:
            putLooked(surface, state, line, column, text, room, look, (), placing)
        return
    putLooked(surface, state, line, column, text, room, lineLook(state.view, position),
              state.view["looks"].get(position, ()) if text else (), placing)


## A left-window text in that many cells with its spans, never over the cut mark; `placing` draws a location's path by its key.
def putLooked(surface, state, line, column, text, room, look, spans, placing, left=None):
    pinned = getattr(text, "pinned", 0)
    if placing and "/" in text:
        placed, keys = placedLine(state, text)
        if keys:
            text, spans, pinned = placed, keys, 0
    ## from the cell the pane stands at sideways (panOf, at the drawing of its body)
    viewLeft = state.view["left"] if left is None else left
    if pinned and viewLeft and 0 < pinned < room:
        ## the columns that stay: the cells they take as they stand, and the rest of the line scrolled in the room that is left
        kept, rest = splitAtCell(text, pinned)
        putLooked(surface, state, line, column, kept, pinned, look, spansWithin(spans, 0, pinned), False, 0)
        putLooked(surface, state, line, column + pinned, rest, room - pinned, look, spansWithin(spans, pinned, None), False, viewLeft)
        return
    surface.put(line, column, panToCells(text, viewLeft, room), look)
    if not spans:
        return
    cells = []
    total = 0
    for cluster, clusterWidth in textCells(text):
        cells.append((total, cluster, clusterWidth))
        total += clusterWidth
    ## What the window shows of the line: from the first cell in view to the last before any cut mark.
    first = viewLeft + 1 if viewLeft else 0
    limit = viewLeft + (room if total - viewLeft <= room else room - 1)
    for start, count, look in spans:
        shown = [(at, cluster) for at, cluster, clusterWidth in cells
                 if max(start, first) <= at and at + clusterWidth <= min(start + count, limit)]
        if shown:
            surface.put(line, column + shown[0][0] - viewLeft, "".join(cluster for at, cluster in shown), look)


## A text cut in two at that cell: the cells before it, filled out to it, and the rest. A character of two cells that the cut would part goes to the rest.
def splitAtCell(text, cell):
    cells = textCells(text)
    used = 0
    taken = 0
    for cluster, clusterWidth in cells:
        if used + clusterWidth > cell:
            break
        used += clusterWidth
        taken += 1
    return "".join(cluster for cluster, clusterWidth in cells[:taken]) + " " * (cell - used), "".join(cluster for cluster, clusterWidth in cells[taken:])


## The parts of a line that lie from that cell to that cell (None: to its end), each as the cell it starts at there, how many cells and its look.
def spansWithin(spans, first, last):
    kept = []
    for start, count, look in spans or ():
        begin = max(start, first)
        end = start + count if last is None else min(start + count, last)
        if end > begin:
            kept.append((begin - first, end - begin, look))
    return kept


## The body of a lines window: a head that does not scroll, its lines under it.
def drawLinesBody(surface, state, layout, box):
    column = box[0] + 1
    top = box[1] + 1
    room = box[2] - 2
    contentHeight = viewContentHeight(state, layout)
    headHeight = min(len(state.view["head"]), contentHeight)
    placing = placedShown(state)
    panOf(state, room)
    for offset in range(headHeight):
        putLooked(surface, state, top + offset, column, state.view["head"][offset], room, PLAIN, (), placing)
    scrollView(state, contentHeight - headHeight, 0)
    ## a table whose header has gone up out of the pane keeps it over its rows, sideways with them (paneTable)
    lines = state.view["lines"]
    stuck = headerStuck(state)
    marked = rowCursorLines(state)
    for offset in range(contentHeight - headHeight):
        if offset == 0 and stuck is not None:
            putLooked(surface, state, top + headHeight, column, stuck, room, PLAIN, stuck.looks, placing)
            continue
        putViewLine(surface, state, top + headHeight + offset, column, state.view["top"] + offset, room, placing, marked)
    ## The spinner while still being read, else the empty-view line: never both, never nothing.
    if contentHeight > headHeight and loadingShown(state) and not state.view["lines"]:
        drawLoading(surface, state, top + headHeight, column, room, contentHeight - headHeight)
    elif contentHeight > headHeight and not state.view["lines"] and state.reads and state.answered.get("view:" + (viewKeyOf(state) or "")):
        surface.put(top + headHeight, column, cutToCells(emptyViewLine(state), room), DIM)
    if filterLineShown(state):
        ## the line of the filter, on the last line of the window; the cursor stands after what is typed while the line is open
        typed = filterLine(state)
        surface.put(top + contentHeight, column, cutToCells(typed, room), BOLD)
        if state.view["table"].get("filterOpen") and state.focus == "view" and state.dialog is None and state.menu is None:
            surface.cursor(top + contentHeight, column + min(textWidth(typed), room - 1))
    return (len(state.view["lines"]), state.view["top"], contentHeight - headHeight)


## The body of a rows window: the level's rows with the selection and spacers; gives what the scroll bar goes by.
def drawRowsBody(surface, state, layout, box):
    column = box[0] + 1
    top = box[1] + 1
    room = box[2] - 2
    rows = levelRows(state)
    rowsHeight = listRowsHeight(state, layout)
    table = listTableOf(state)
    drawn = {}

    def tableAt(columns):
        if columns not in drawn:
            drawn[columns] = listTableLines(state, rows, table, columns)
        return drawn[columns]
    if table:
        surface.put(top, column, cutToCells(" " + tableAt(room - 1)[0], room), TABLE_LOOKS["head"])
        top += 1
    cursor = cursorOf(state, rows, rowsHeight)
    spacers = spacersAt(state, rows)
    position = cursor["top"]
    spaced = True
    for offset in range(rowsHeight):
        if position < len(rows) and position in spacers and not spaced:
            surface.put(top + offset, column, " " * room, PLAIN)
            spaced = True
            continue
        spaced = False
        if position < len(rows):
            putListRow(surface, state, top + offset, column, rows[position], position == cursor["index"],
                       max(1, room - (LIST_PAD if magicListLook() else 0)), position, tableAt)
            spot(state, column, top + offset, room, 1, ("row", position))
        elif position == len(rows) and not rows and listReadOf(state.path) and listReadOf(state.path)[0] in state.levelsOf:
            ## Nothing came back and nothing is being waited for: say so, palely, rather than an empty pane.
            surface.put(top + offset, column, cutToCells(" no data", room), DIM)
        else:
            surface.put(top + offset, column, " " * room, PLAIN)
        position += 1
    if listFilterLineShown(state):
        ## the line of the filter of the list, on the last line of the window; the cursor stands after what is typed while the line is open
        typed = listFilterLine(state)
        surface.put(box[1] + box[3] - 2, column, cutToCells(typed, room), BOLD)
        if state.listFilterOpen and state.focus == "list" and state.dialog is None and state.menu is None:
            surface.cursor(box[1] + box[3] - 2, column + min(textWidth(typed), room - 1))
    if not rows:
        return (0, 0, rowsHeight)
    return (rowLinesBetween(spacers, 0, len(rows) - 1), rowLinesBetween(spacers, 0, cursor["top"]) - 1, rowsHeight)


## The bodies the engine draws, by the name a window of WINDOWS gives under "shows".
BODIES = {"lines": drawLinesBody, "rows": drawRowsBody}


## One window of WINDOWS, drawn from its declaration: its body, then its frame around it.
def drawWindow(surface, state, layout, window):
    box = layout["boxes"][window["name"]]
    spot(state, box[0], box[1], box[2], box[3], ("window", window["name"]))
    ## the empty lines under its top, where the style keeps them (bodyLower): its body stands under them
    under = bodyLower()
    for offset in range(under):
        surface.put(box[1] + 1 + offset, box[0] + 1, " " * (box[2] - 2), PLAIN)
    held = BODIES[window["shows"]["body"]](surface, state, layout, (box[0], box[1] + under, box[2], box[3] - under))
    foot = globals()[window["foot"]](state) if window.get("foot") else ""
    drawFrame(surface, box, globals()[window["title"]](state), state.focus == window["name"], foot,
              held if window.get("bar") else None, state.focus == window["name"] and state.dialog is None,
              globals()[window["count"]](state) if window.get("count") else "")
    ## One spinner at a time: the title takes one only where the pane already holds lines.
    if window["name"] == "view" and box[2] >= 8 and loadingShown(state) and state.view["lines"]:
        since = state.view.get("loadingSince")
        if since is None:
            state.view["loadingSince"] = nowEpoch()
        elif nowEpoch() - since >= 0.4:
            surface.put(box[1], box[0] + box[2] - 2, spinnerNow(), PLAIN)
            state.spinSpots.append((box[1], box[0] + box[2] - 2))
    elif window["name"] == "view":
        state.view["loadingSince"] = None
    rows = box[3] - 2
    if window.get("bar") and held is not None and held[0] > held[2] and rows >= 3:
        ## the scroll bar, where it stands (barLower): its upper half pages up, its lower half down
        lower = barLower()
        spot(state, box[0] + box[2] - 1, box[1] + 1 + lower, 1, rows // 2, ("bar", -1, window["name"]))
        spot(state, box[0] + box[2] - 1, box[1] + 1 + lower + rows // 2, 1, rows - rows // 2, ("bar", 1, window["name"]))


## The open menu: its items with hot letters and keys, group lines, inapplicable ones greyed, and its shadow.
def drawMenu(surface, state, layout):
    menu = state.menu
    items = menuItems(state, MENUS[menu["menu"]][0])
    listed = [command for command in items if command is not None]
    if not listed:
        ## the view has left the menu behind: it closes
        state.menu = None
        return
    labelWidth = max(textWidth(hotText(command["label"])) for command in listed)
    keyWidth = max(textWidth(keyShown(commandKeys(command)[0])) if commandKeys(command) else 0 for command in listed)
    width = labelWidth + keyWidth + 6
    left = 3 + sum(textWidth(hotText(MENUS[index][1])) + 2 for index in menusShown(state) if index < menu["menu"])
    left = max(0, min(left, layout["columns"] - width - 2))
    frame = boxMarks("frame")
    rule = styleMark("rule")
    slim = STYLE.get("shadow") == "slim"
    ## Turbo Vision's keeps what lies under it, and is drawn once over the whole box at the end
    dim = STYLE.get("shadow") == "dim"
    last = layout["lines"] - 2
    ## one that hangs from the bar has no top border: its first item stands on the line under the bar
    line = 0 if styleDraws("menus", "hung") else 1
    if line:
        surface.put(1, left, frame[0] + frame[1] * (width - 2) + frame[2], BAR)
    for index, command in enumerate(items):
        if line + 1 >= last:
            break
        line += 1
        ## the shadow beside every row, a line between two groups as much as an item
        if not slim and not dim:
            surface.put(line, left + width, "  ", SHADOW)
        if command is None:
            surface.put(line, left, rule[0] + rule[1] * (width - 2) + rule[2], BAR)
            continue
        on = index == menu["item"]
        spot(state, left + 1, line, width - 2, 1, ("item", index))
        look = BAR_ON if on else BAR if commandApplies(state, command) else BAR_OFF
        hotLook = look if look == BAR_OFF else BAR_ON_HOT if on else BAR_HOT
        surface.put(line, left, frame[3], BAR)
        ## the mode the left window is in is marked
        lead = MARKS["on"] if command["does"] == ("mode", modeNow(state)) else " "
        column = putParts(surface, line, left + 1, hotParts(lead + command["label"], look, hotLook), width - 2)
        keyText = keyShown(commandKeys(command)[0]) if commandKeys(command) else ""
        surface.put(line, column, " " * (left + width - 2 - column - textWidth(keyText)) + keyText + " ", look)
        surface.put(line, left + width - 1, frame[4], BAR)
    line += 1
    surface.put(line, left, frame[5] + frame[6] * (width - 2) + frame[7], BAR)
    if slim:
        drawSlimShadow(surface, (left, 1, width, line), last, layout["columns"], SHADE, False)
        return
    if dim:
        drawDimShadow(surface, (left, 1, width, line), last, layout["columns"], SHADOW)
        return
    surface.put(line, left + width, "  ", SHADOW)
    if line + 1 <= last:
        surface.put(line + 1, left + 2, " " * width, SHADOW)


## The whole screen drawn again: desktop, windows, input line, menu bar, dialog, status line, menu.
def drawScreen(surface, state):
    columns, lines = surface.size()
    layout = layoutOf(columns, lines, state.split)
    ## The frame is sent whole once when its shape or overlay changed, since curses may no longer know those cells.
    shape = (columns, lines, STYLE["value"], layout["listLeft"] if layout else None)
    over = ("dialog", id(state.dialog)) if state.dialog is not None else ("menu", state.menu["menu"]) if state.menu is not None else None
    if state.drawnAs is not None and (state.drawnAs[0] != shape or state.drawnAs[1] not in (None, over)):
        surface.repaint()
    state.drawnAs = (shape, over)
    surface.clear()
    surface.cursor(None, None)
    state.spots = []
    state.spinSpots = []
    if layout is not None and state.dialog is not None:
        state.dialog["plan"] = dialogPlan(state.dialog, columns, lines)
    if layout is None:
        if columns > 0 and lines > 0:
            surface.put(0, 0, cutToCells("Too small: %dx%d (needs %dx%d)" % (columns, lines, MIN_COLUMNS, MIN_LINES), columns), PLAIN)
        surface.show()
        return
    ## the desktop shows where no window stands
    for line in range(1, lines - 1):
        column = 0
        for left, top, width, height in sorted(layout["boxes"].values()):
            if top <= line < top + height:
                if left > column:
                    surface.put(line, column, MARKS["shade"] * (left - column), DESKTOP)
                column = max(column, left + width)
        if column < columns:
            surface.put(line, column, MARKS["shade"] * (columns - column), DESKTOP)
    for window in WINDOWS:
        drawWindow(surface, state, layout, window)
    ## The border between the windows is the mouse's split handle, shown differently while held.
    spot(state, layout["listLeft"], 1, 1, lines - 2, ("split",))
    if state.splitHeld is not None:
        for line in range(2, lines - 2):
            surface.put(line, layout["listLeft"], MARKS["frame"][3], REVERSE)
    drawMenuBar(surface, state, columns)
    if state.dialog is not None:
        drawDialog(surface, state, columns, lines)
    drawStatusLine(surface, state, layout["bottomLine"], columns)
    if state.menu is not None:
        drawMenu(surface, state, layout)
    surface.show()


## The terminal's size taken into the state; gives its layout, or None where too small.
def sizeTaken(surface, state):
    columns, lines = surface.size()
    layout = layoutOf(columns, lines, state.split)
    ## lines that are not wrapped are set out wide, and the window shows a part of them
    state.viewWidth = (layout["viewWidth"] if state.wrap else max(layout["viewWidth"], UNWRAPPED_WIDTH)) if layout else 0
    state.paneWidth = layout["viewWidth"] if layout else 0
    state.viewHeight = layout["viewHeight"] if layout else 0
    return layout


## Redraws the status line alone for the clock, dropping what it put last so the record does not grow.
def drawStatusOnly(surface, state, layout):
    line = layout["bottomLine"]
    surface.puts.pop(line, None)
    surface.apart.pop(line, None)
    surface.wide.pop(line, None)
    state.spots = [one for one in state.spots if one[4][0] != "key"]
    drawStatusLine(surface, state, line, surface.size()[0])
    surface.show()


## The spinner turns on its own, writing only its cells; True where it wrote.
def spinnerTurn(surface, state):
    spinFrame = spinnerNow()
    if not state.spinSpots or not loadingShown(state) or spinFrame == state.spinFrame:
        return False
    state.spinFrame = spinFrame
    for spinLine, spinColumn in state.spinSpots:
        surface.put(spinLine, spinColumn, spinFrame, PLAIN)
    return True


## One turn of the screen: key, child, finished calls, actions, due reads, drawing; `now` only goes forward.
def screenTurn(surface, state, reader, now, key, idle=False):
    ## a setting of the mouse was saved: the terminal is told at once, as the start of the screen tells it (CursesSurface.mouse)
    if state.mouseAsk:
        state.mouseAsk = False
        if getattr(surface, "mouse", None) is not None:
            surface.mouse(True)
    clockWas = state.clock
    readingWas = state.reading
    ranChild = state.child is not None
    results = ()
    layout = sizeTaken(surface, state)
    state.clock = time.strftime("%H:%M:%S", time.localtime(nowEpoch()))
    state.now = now
    state.reads = reader is not None
    noteRoots(state)
    handleKey(state, key, layout)
    if key is not None:
        ## a key may have moved the split, or changed how the lines of the left window are set out
        sizeTaken(surface, state)
    if state.child is not None:
        ## what an operation of the tooling runs is started by the dispatcher the reads are made by
        if state.child.get("tools") and reader is not None:
            state.child["words"] = list(reader.toolsCommand) + state.child["words"]
        ## the terminal is another's until that ends: its size is taken again after it
        runChild(surface, state)
        sizeTaken(surface, state)
    if reader is not None:
        results = reader.collect()
        wantedNow = wantedReads(state) if results else ()
        for result in results:
            ## when its read ended: the period of a read is counted from there (startDueReads)
            if result.get("key") in state.started:
                state.started[result["key"]]["ended"] = now
            applyResult(state, result)
            ## One operation, one call: a read asked under another name in the same words takes this result too.
            for aliasKind, aliasKey, aliasWords in wantedNow:
                if aliasKey == result["key"] or list(aliasWords) != list(result.get("words") or ()) or aliasKey in state.started:
                    continue
                state.started[aliasKey] = {"at": now, "words": list(aliasWords), "ended": now}
                applyResult(state, dict(result, key=aliasKey))
        startCalls(state, reader)
        startDueReads(state, reader, now)
        state.reading = reader.runningKeys()
    if state.dialog is not None and state.dialog["name"] in DIALOG_FILLS:
        DIALOG_FILLS[state.dialog["name"]](state, state.dialog)
    followSelection(state, idle)
    ## A frame is drawn only when something changed; `idle` is the running screen's ask for that, checks get every frame.
    columns, lines = surface.size()
    shape = (columns, lines, STYLE["value"], layout["listLeft"] if layout else None)
    if key is not None or results or ranChild:
        state.movedAt = now
    if (not idle or key is not None or results or ranChild or state.clock != clockWas or state.reading != readingWas
            or state.drawnAs is None or state.drawnAs[0] != shape or getattr(surface, "whole", False)):
        drawScreen(surface, state)
    elif layout is not None:
        ## Nothing but another second: only the status line is drawn again.
        spinnerTurn(surface, state)
        drawStatusOnly(surface, state, layout)

