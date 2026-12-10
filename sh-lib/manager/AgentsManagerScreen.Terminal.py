##
## AgentsManagerScreen.Terminal.py -- the terminal: the surface the screen draws on and takes its keys from.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself. The part is plain text of the screen, moved whole.
##

## ---- the terminal ----

## The real terminal as a curses window; a character curses counts otherwise than the screen is written apart, so no cells are ever shifted.
CURSES_KEYS = {
    curses.KEY_UP: "UP", curses.KEY_DOWN: "DOWN", curses.KEY_LEFT: "LEFT", curses.KEY_RIGHT: "RIGHT",
    curses.KEY_PPAGE: "PGUP", curses.KEY_NPAGE: "PGDN", curses.KEY_HOME: "HOME", curses.KEY_END: "END", curses.KEY_ENTER: "ENTER",
    curses.KEY_BACKSPACE: "BACKSPACE", curses.KEY_RESIZE: "RESIZE", curses.KEY_BTAB: "BACKTAB",
    curses.KEY_F1: "F1", curses.KEY_F5: "F5", curses.KEY_F6: "F6", curses.KEY_F9: "F9", curses.KEY_F10: "F10",
} if curses else {}
## MDLT_MANAGER_MOUSE=disable leaves the mouse to the terminal, so its own selection copies text.
MOUSE_VARIABLE = "MDLT_MANAGER_MOUSE"


## Empty reads on a readable descriptor are the end of input; the status is a hangup's.
INPUT_LOST_READS = 5
INPUT_LOST_STATUS = 128 + signal.SIGHUP


class CursesSurface:
    def __init__(self, window):
        self.window = window
        for kept in (lambda: window.idcok(False), lambda: window.idlok(False)):
            try:
                kept()
            except (curses.error, AttributeError):
                pass
        self.plain, self.coloured = self.looksOf()
        ## what the terminal is told to place the cursor and to draw in a look by, or None where it cannot be
        self.codes = self.codesOf()
        self.sgrs = {}
        ## Cells curses counts for a character, and what it is handed for a text, both cached.
        self.counted = {}
        self.handed = {}
        try:
            self.counter = curses.newpad(1, 16)
        except curses.error:
            self.counter = None
        ## Per line: wide characters curses holds, characters written apart (this frame and the last), and the puts.
        self.wide = {}
        self.apart, self.apartDrawn = {}, {}
        self.puts, self.putsDrawn = {}, {}
        ## whether the next frame is sent to the terminal whole
        self.whole = True
        ## where the cursor stands once the frame is sent, or None where it is hidden (cursor)
        self.at = None
        self.keyNames = CURSES_KEYS
        self.charNames = {"\t": "TAB", "\n": "ENTER", "\r": "ENTER", "\x1b": "ESC", "\x7f": "BACKSPACE", "\b": "BACKSPACE",
                          "\x18": "CTRL-x", "\x12": "CTRL-r"}
        ## Where the pointer was last, for a turn of the wheel that comes with no place.
        self.pointer = (-1, -1)
        self.lost = 0
        self.mouse(True)

    ## Reports the mouse (first button at once, and the wheel), or not at all.
    def mouse(self, reported):
        try:
            curses.mousemask((curses.BUTTON1_PRESSED | curses.BUTTON1_RELEASED | curses.BUTTON1_CLICKED
                              | curses.BUTTON4_PRESSED | getattr(curses, "BUTTON5_PRESSED", WHEEL_DOWN))
                             if reported and os.environ.get(MOUSE_VARIABLE, "") != "disable" else 0)
            curses.mouseinterval(0)
        except (curses.error, AttributeError):
            pass

    ## Hands the terminal to a child: mouse off, cursor shown, keypad and mode the shell's.
    def leave(self):
        self.mouse(False)
        for restore in (lambda: curses.curs_set(1), lambda: self.window.keypad(False), curses.def_prog_mode, curses.endwin):
            try:
                restore()
            except curses.error:
                pass

    ## Takes the terminal back: typed input dropped, size read anew, next frame sent whole.
    def back(self):
        for restore in (curses.reset_prog_mode, lambda: self.window.keypad(True), curses.flushinp):
            try:
                restore()
            except curses.error:
                pass
        self.mouse(True)
        try:
            size = os.get_terminal_size(sys.stdout.fileno())
            if curses.is_term_resized(size.lines, size.columns):
                curses.resizeterm(size.lines, size.columns)
        except (OSError, ValueError, AttributeError, curses.error):
            pass
        self.repaint()

    ## Runs a child on the whole terminal, no shell; its status, below 0 the signal. OSError where it cannot start.
    def child(self, words, directory):
        self.leave()
        held = {}
        try:
            for number in (signal.SIGINT, signal.SIGQUIT):
                held[number] = signal.signal(number, lambda signalNumber, stackFrame: None)
            terminal = self.ownTerminal()
            if terminal is None:
                return subprocess.call(words, cwd=directory)
            return self.foreground(terminal, words, directory)
        finally:
            for number, handler in held.items():
                signal.signal(number, handler)
            self.back()

    ## The terminal's fileno where this process group is its foreground one, else None.
    def ownTerminal(self):
        try:
            terminal = sys.stdin.fileno()
            return terminal if os.tcgetpgrp(terminal) == os.getpgrp() else None
        except (OSError, ValueError, AttributeError):
            return None

    ## The child gets its own foreground group, set on both sides; a stopped child is continued at once.
    def foreground(self, terminal, words, directory):
        def lead():
            os.setpgid(0, 0)
            try:
                os.tcsetpgrp(terminal, os.getpgrp())
            except OSError:
                pass
            signal.signal(signal.SIGTTOU, signal.SIG_DFL)
        own = os.getpgrp()
        kept = signal.signal(signal.SIGTTOU, signal.SIG_IGN)
        try:
            process = subprocess.Popen(words, cwd=directory, preexec_fn=lead)
            while True:
                try:
                    os.tcsetpgrp(terminal, process.pid)
                except OSError:
                    pass
                try:
                    found, status = os.waitpid(process.pid, os.WUNTRACED)
                except InterruptedError:
                    continue
                if os.WIFSTOPPED(status):
                    try:
                        os.killpg(process.pid, signal.SIGCONT)
                    except OSError:
                        pass
                    continue
                process.returncode = -os.WTERMSIG(status) if os.WIFSIGNALED(status) else os.WEXITSTATUS(status)
                return process.returncode
        finally:
            try:
                os.tcsetpgrp(terminal, own)
            except OSError:
                pass
            signal.signal(signal.SIGTTOU, kept)

    ## Looks plain and per colour set, 256-colour shades where there are; a set with no colour pairs left draws without.
    def looksOf(self):
        flags = {"B": curses.A_BOLD, "R": curses.A_REVERSE, "D": curses.A_DIM}
        ## Kept so a shadow's block can stand over the ground of the cell it falls on.
        self.pairOf = None
        self.lookColours = {}
        self.shaded = {}
        try:
            underline = curses.A_UNDERLINE if curses.termattrs() & curses.A_UNDERLINE else 0
        except (curses.error, AttributeError):
            underline = 0
        lined = lambda number: underline if number in LINED_LOOKS else 0
        plain = []
        for number, (letter, mono, text, ground, bright) in enumerate(LOOKS):
            attribute = curses.A_NORMAL | lined(number)
            for flag in mono:
                attribute |= flags[flag]
            plain.append(attribute)
        try:
            if not (curses.has_colors() and curses.COLORS >= 8):
                return plain, None
            ## what is drawn with no colour stands in the terminal's own two, not in white on black
            curses.use_default_colors()
            pairs = {}

            def pairOf(text, ground, bold):
                if (text, ground) not in pairs:
                    curses.init_pair(len(pairs) + 1, text, ground)
                    pairs[(text, ground)] = len(pairs) + 1
                return curses.color_pair(pairs[(text, ground)]) | (curses.A_BOLD if bold else 0)

            def named(name):
                return getattr(curses, "COLOR_" + name.upper())
            coloured = {None: [pairOf(named(text), named(ground), bright) | lined(number) for number, (letter, mono, text, ground, bright) in enumerate(LOOKS)]}
            colours = {None: [(named(text), named(ground)) for (letter, mono, text, ground, bright) in LOOKS]}
        except (curses.error, AttributeError):
            return plain, None
        fine = curses.COLORS >= 256
        for name, own in STYLE_LOOKS.items():
            try:
                looks = []
                setColours = []
                for number, (letter, mono, text, ground, bright) in enumerate(LOOKS):
                    text, ground, bright, fineText, fineGround, bold = own.get(number, (text, ground, bright, None, None, False))
                    looks.append((pairOf(fineText, fineGround, bold) if fine and fineText is not None else pairOf(named(text), named(ground), bright)) | lined(number))
                    setColours.append((fineText, fineGround) if fine and fineText is not None else (named(text), named(ground)))
                coloured[name] = looks
                colours[name] = setColours
            except (curses.error, AttributeError):
                pass
        self.lookColours = colours
        self.pairOf = pairOf
        return plain, coloured

    def size(self):
        lines, columns = self.window.getmaxyx()
        return columns, lines

    ## The current style's colours where style and terminal have them, else the plain looks.
    def looks(self):
        named = STYLE.get("looks")
        coloured = self.coloured.get(named) if (STYLE["colours"] or named) and self.coloured is not None else None
        return coloured if coloured is not None else self.plain

    ## The look of the last put over the cell in this frame, or None.
    def cellLook(self, line, column):
        held = None
        for at, text, look in self.puts.get(line, ()):
            if at <= column < at + self.handedOf(text)[3]:
                held = look
        return held

    ## A shadow block keeps the ground of the cell under it (sketch 14.3); one pair per pair of looks.
    def shadowOver(self, shadowLook, line, column):
        under = self.cellLook(line, column)
        shown = self.looks()
        if under is None or self.pairOf is None or shown is self.plain:
            return shadowLook
        key = (STYLE.get("value"), shadowLook, under)
        placed = self.shaded.get(key)
        if placed is not None:
            return placed
        self.shaded[key] = shadowLook
        try:
            colours = self.lookColours[STYLE.get("looks")]
            attribute = self.pairOf(colours[shadowLook][0], colours[under][1], False) | self.plain[shadowLook]
        except (KeyError, IndexError, TypeError, curses.error, AttributeError):
            return shadowLook
        shown.append(attribute)
        self.shaded[key] = len(shown) - 1
        return self.shaded[key]

    ## One run of puts per look the shadow lands on.
    def putShadow(self, line, column, text, look):
        start, run, runLook = 0, "", None
        for cluster, cells in textCells(text):
            cellLook = self.shadowOver(look, line, column + start)
            if run and cellLook == runLook:
                run += cluster
            else:
                if run:
                    self.put(line, column + start - textWidth(run), run, runLook)
                run, runLook = cluster, cellLook
            start += cells
        if run:
            self.put(line, column + start - textWidth(run), run, runLook)

    def clear(self):
        self.apart, self.puts, self.wide = {}, {}, {}
        try:
            self.window.bkgdset(" ", self.looks()[PLAIN])
        except curses.error:
            pass
        self.window.erase()

    ## Next frame is sent whole.
    def repaint(self):
        self.whole = True
        try:
            self.window.clearok(True)
        except curses.error:
            pass

    def put(self, line, column, text, look):
        if MARKS["plain"]:
            text = plainText(text)
        if text.isascii() and text.isprintable():
            handed, apart, wide, cells = text, (), (), len(text)
        else:
            handed, apart, wide, cells = self.handedOf(text)
        self.puts.setdefault(line, []).append((column, text, look))
        held = self.wide.get(line)
        if held:
            ## A wide character half covered is blanked first, else curses keeps its other half.
            for start, end, was in [one for one in held if one[0] < column < one[1] or one[0] < column + cells < one[1]]:
                try:
                    self.window.addstr(line, start, " " * (end - start), self.looks()[was])
                except curses.error:
                    pass
            held[:] = [one for one in held if one[1] <= column or column + cells <= one[0]]
        for at, width in wide:
            self.wide.setdefault(line, []).append((column + at, column + at + width, look))
        held = self.apart.get(line)
        if held:
            ## what is put over a character written apart takes its cells
            for at in [at for at, (cluster, width, was) in held.items() if at < column + cells and column < at + width]:
                del held[at]
        for at, cluster, width in apart:
            self.apart.setdefault(line, {})[column + at] = (cluster, width, look)
        try:
            ## No look means the plain one; indexing with None dies.
            self.window.addstr(line, column, handed, self.looks()[look if look is not None else 0])
        except curses.error:
            ## the last cell of the screen: it is written, and the cursor has nowhere to go
            pass

    ## Redraws cells in a look with what this frame put there; half a wide character becomes a blank.
    def shade(self, line, column, count, look):
        owner, held = {}, {}
        for at, text, was in self.puts.get(line, ()):
            for cluster, cells in textCells(text):
                for cell in range(at, at + cells):
                    start = owner.get(cell)
                    if start is not None:
                        for gone in range(start, start + held.pop(start)[1]):
                            owner.pop(gone, None)
                for cell in range(at, at + cells):
                    owner[cell] = at
                held[at] = (cluster, cells)
                at += cells
        shown = []
        cell = column
        while cell < column + count:
            kept = held.get(cell)
            if kept is not None and cell + kept[1] <= column + count:
                shown.append(kept[0])
                cell += kept[1]
            else:
                shown.append(" ")
                cell += 1
        self.put(line, column, "".join(shown), look)

    ## Returns (text for curses, written apart, wide ones, cells); emoji and miscounted characters are blanks, written apart.
    def handedOf(self, text):
        held = self.handed.get(text)
        if held is None:
            parts = []
            apart = []
            wide = []
            at = 0
            for cluster, cells in textCells(text):
                if self.codes is not None and (len(cluster) > 1 or ord(cluster) >= 0x300) and (
                        isEmoji(cluster) or self.cursesCells(cluster) != cells):
                    parts.append(" " * cells)
                    apart.append((at, cluster, cells))
                elif self.codes is None and (len(cluster) > 1 or ord(cluster) >= 0x300) and (
                        isEmoji(cluster) or self.cursesCells(cluster) != cells):
                    ## No cursor placing: curses gets the character padded to the screen's cell count.
                    counted = self.cursesCells(cluster)
                    parts.append(cluster + " " * (cells - counted) if 0 < counted <= cells else " " * cells)
                else:
                    parts.append(cluster)
                    if cells > 1:
                        wide.append((at, cells))
                at += cells
            if len(self.handed) > 4096:
                self.handed.clear()
            held = self.handed[text] = ("".join(parts), tuple(apart), tuple(wide), at)
        return held

    ## How many cells curses counts a character in, as its own cursor moves over it.
    def cursesCells(self, cluster):
        cells = self.counted.get(cluster)
        if cells is None:
            cells = -1
            try:
                self.counter.erase()
                self.counter.addstr(0, 0, cluster)
                cells = self.counter.getyx()[1]
            except (curses.error, AttributeError):
                pass
            self.counted[cluster] = cells
        return cells

    ## The cup, save, restore and attribute codes, or None with no cursor placing.
    def codesOf(self):
        try:
            codes = dict((name, curses.tigetstr(name) or b"") for name in ("cup", "sc", "rc", "sgr0", "bold", "dim", "rev", "setaf", "setab"))
        except curses.error:
            return None
        if not codes["cup"]:
            return None
        codes["sc"] = codes["sc"] or b"\x1b7"
        codes["rc"] = codes["rc"] or b"\x1b8"
        return codes

    ## What the terminal is told to draw in that look by, as curses draws it.
    def sgrOf(self, look):
        attribute = self.looks()[look]
        held = self.sgrs.get(attribute)
        if held is None:
            held = self.codes["sgr0"]
            for flag, name in ((curses.A_BOLD, "bold"), (curses.A_DIM, "dim"), (curses.A_REVERSE, "rev")):
                if attribute & flag:
                    held += self.codes[name]
            try:
                pair = curses.pair_number(attribute)
                if pair:
                    text, ground = curses.pair_content(pair)
                    if text >= 0 and self.codes["setaf"]:
                        held += curses.tparm(self.codes["setaf"], text)
                    if ground >= 0 and self.codes["setab"]:
                        held += curses.tparm(self.codes["setab"], ground)
            except curses.error:
                pass
            self.sgrs[attribute] = held
        return held

    ## Written after curses' frame, cursor and attributes saved and restored, so its copy stays true.
    def apartWritten(self, renewed):
        written = []
        for line in sorted(self.apart):
            if self.whole or line in renewed or self.puts.get(line) != self.putsDrawn.get(line):
                for column, (cluster, width, look) in sorted(self.apart[line].items()):
                    written.append(curses.tparm(self.codes["cup"], line, column) + self.sgrOf(look) + cluster.encode("utf-8"))
        if written:
            data = self.codes["sc"] + b"".join(written) + self.codes["rc"]
            while data:
                try:
                    data = data[os.write(sys.stdout.fileno(), data):]
                except InterruptedError:
                    continue
                except OSError:
                    break

    ## Cursor of the frame being drawn, or None for hidden; placed at show.
    def cursor(self, line, column):
        self.at = None if line is None else (line, column)

    ## Leaves the terminal blank with its own colours, or its previous screen.
    def wipe(self):
        for leaving in (lambda: self.window.bkgdset(" ", curses.A_NORMAL), self.window.erase, lambda: self.window.clearok(True),
                        lambda: self.window.move(0, 0), self.window.refresh, lambda: curses.curs_set(1)):
            try:
                leaving()
            except curses.error:
                pass

    ## A line whose apart character changed is redrawn whole, else curses sends nothing for it.
    def show(self):
        renewed = []
        for line, held in self.apartDrawn.items():
            if self.apart.get(line) != held:
                renewed.append(line)
                try:
                    self.window.redrawln(line, 1)
                except curses.error:
                    pass
        try:
            if self.at is None:
                curses.curs_set(0)
            else:
                self.window.move(*self.at)
        except curses.error:
            pass
        self.window.refresh()
        if self.apart:
            self.apartWritten(renewed)
        if self.at is not None:
            try:
                curses.curs_set(1)
            except curses.error:
                pass
        self.apartDrawn, self.putsDrawn = self.apart, self.puts
        self.whole = False

    ## A few empty reads on a readable descriptor end the screen, instead of spinning on a lost terminal.
    def read(self):
        try:
            got = self.window.get_wch() if hasattr(self.window, "get_wch") else self.window.getch()
        except curses.error:
            self.inputGone()
            return None
        self.lost = 0
        return got

    def inputGone(self):
        try:
            readable = select.select([sys.stdin.fileno()], [], [], 0)[0]
        except (OSError, ValueError):
            readable = [0]
        self.lost = self.lost + 1 if readable else 0
        if self.lost >= INPUT_LOST_READS:
            raise SystemExit(INPUT_LOST_STATUS)

    ## The next key by name, or None; Esc plus a key at once is ALT-key.
    def key(self, seconds):
        self.window.timeout(int(seconds * 1000))
        got = self.read()
        if got is None:
            return None
        if isinstance(got, int):
            if got == getattr(curses, "KEY_MOUSE", -1):
                try:
                    device, column, line, depth, buttons = curses.getmouse()
                except curses.error:
                    ## With no BUTTON5, wheel down arrives as a mouse event curses cannot give.
                    if hasattr(curses, "BUTTON5_PRESSED"):
                        return None
                    return "MOUSE:down:%d:%d" % self.pointer
                self.pointer = (column, line)
                return mouseKey(column, line, buttons)
            if got in self.keyNames:
                return self.keyNames[got]
            if got < 0 or got > 255:
                return None
            got = chr(got)
        if got == "\x1b":
            self.window.timeout(0)
            after = self.read()
            if isinstance(after, str) and len(after) == 1 and after.isprintable() and after != " ":
                return "ALT-" + after.lower()
            return "ESC"
        if got in self.charNames:
            return self.charNames[got]
        return got if got.isprintable() else None

