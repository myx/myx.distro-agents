## Takes the screen's file. Gives the colour pair of each shown look of each style, on stand-in terminals of 256, 8 and no colours,
## and which styles declare every look of theirs; AgentsManagerScreenSettingsCheck.test.sh reads its lines by their leading words.
import importlib.util, sys
screenSpec = importlib.util.spec_from_file_location("LocalManagerScreen", sys.argv[1])
screenModule = importlib.util.module_from_spec(screenSpec)
screenSpec.loader.exec_module(screenModule)
class CursesStub:
    A_NORMAL, A_BOLD, A_REVERSE, A_DIM = 0, 1 << 21, 1 << 18, 1 << 20
    COLOR_BLACK, COLOR_RED, COLOR_GREEN, COLOR_YELLOW, COLOR_BLUE, COLOR_MAGENTA, COLOR_CYAN, COLOR_WHITE = range(8)
    error = Exception
    def __init__(self, colourCount):
        self.COLORS, self.COLOR_PAIRS, self.pairs, self.changed = colourCount, 256, {}, 0
    def has_colors(self):
        return self.COLORS > 0
    def use_default_colors(self):
        pass
    def init_pair(self, pairNumber, textColour, groundColour):
        self.pairs[pairNumber] = (textColour, groundColour)
    def init_color(self, *colourWords):
        self.changed += 1
    def color_pair(self, pairNumber):
        return pairNumber << 8
def shadesOf(colourCount, styleName, shownLooks=("PLAIN", "REVERSE", "FRAME_ON", "BOX_BUTTON")):
    screenModule.curses = CursesStub(colourCount)
    screenSurface = screenModule.CursesSurface.__new__(screenModule.CursesSurface)
    plainLooks, colouredLooks = screenSurface.looksOf()
    screenModule.setStyle(styleName)
    screenSurface.plain, screenSurface.coloured = plainLooks, colouredLooks
    drawnLooks = screenSurface.looks()
    saidList = []
    for lookCode in [getattr(screenModule, lookName) for lookName in shownLooks]:
        colourPair = screenModule.curses.pairs.get((drawnLooks[lookCode] >> 8) & 0xff)
        saidList.append("%s/%s%s" % (colourPair[0], colourPair[1], "b" if drawnLooks[lookCode] & CursesStub.A_BOLD else "") if colourPair else "none")
    return "%s:%s:%s" % (styleName, " ".join(saidList), screenModule.curses.changed)
magicLooks = ("PLAIN", "REVERSE", "FRAME_ON", "BOX_BUTTON", "EDGE_ON", "EDGE_ON_SHADE", "TITLE_ON", "KEY_CHIP", "ALERT_HEAD")
print("256 " + shadesOf(256, "magic", magicLooks))
print("256 " + shadesOf(256, "tv"))
print("8 " + shadesOf(8, "magic", magicLooks))
# a terminal of eight colours may have no more than 64 pairs (TERM=screen): every style keeps its colours there
print("pairs 8 %s" % (len(screenModule.curses.pairs) <= 63))
print("8 " + shadesOf(8, "tv"))
print("0 " + shadesOf(0, "magic", magicLooks))
print("order %s first %s" % (" ".join(styleName for styleName, styleEntry in screenModule.STYLES), screenModule.STYLE_FIRST))
for colourCount in (256, 8):
    for styleName in ("tv-system", "tv-blue", "tv-gray", "bw-system", "bw-dark", "bw-light"):
        print("%d %s" % (colourCount, shadesOf(colourCount, styleName)))
colourNames = ("black", "red", "green", "yellow", "blue", "magenta", "cyan", "white")
def exactlyDeclared(styleName):
    return all(textName in colourNames and groundName in colourNames and 16 <= fineText <= 255 and 16 <= fineGround <= 255
               for textName, groundName, brightFlag, fineText, fineGround, boldFlag in screenModule.STYLE_LOOKS[styleName].values())
for styleName in ("tv-blue", "tv-gray", "bw-dark", "bw-light"):
    print("exact %s %d of %d %s" % (styleName, len(screenModule.STYLE_LOOKS[styleName]), len(screenModule.LOOKS), exactlyDeclared(styleName)))
for styleName in ("nu-blue", "nu-gray"):
    print("declared %s %d of %d %s" % (styleName, len(screenModule.STYLE_LOOKS[styleName]), len(screenModule.LOOKS), exactlyDeclared(styleName)))
# the terminal's own colours: the eight of the light set, and no shade of the palette
print("declared nu-system %d of %d %s" % (len(screenModule.STYLE_LOOKS["nu-system"]), len(screenModule.LOOKS), all(
    ownEntry[:3] == screenModule.STYLE_LOOKS["nu-blue"][lookCode][:3] and ownEntry[3:] == (None, None, False)
    for lookCode, ownEntry in screenModule.STYLE_LOOKS["nu-system"].items())))
print("256 system " + shadesOf(256, "nu-system", magicLooks))
# the desktop and its shadow apart from a window, and the menu bar apart from the active window's title tab, in each of Magic's colours
for styleName in ("nu-system", "nu-blue", "nu-gray"):
    groundsOf = lambda shownLooks: " ".join(saidText.split("/")[1].rstrip("b") for saidText in shadesOf(256, styleName, shownLooks).split(":")[1].split())
    desktopGrounds, windowGrounds = groundsOf(("DESKTOP", "EDGE_ON_SHADE", "EDGE_SHADE")), groundsOf(("PLAIN", "EDGE_ON", "EDGE"))
    print("apart %s %s / %s / %s %s" % (styleName, desktopGrounds, windowGrounds, groundsOf(("SHADOW",)), not set(desktopGrounds.split()) & set(windowGrounds.split())))
    barLooks = shadesOf(256, styleName, ("BAR", "BAR_HOT", "BAR_AT", "BAR_OFF", "TITLE_ON")).split(":")[1].split()
    print("bar %s %s %s" % (styleName, " ".join(barLooks), barLooks[-1].split("/")[1].rstrip("b") not in [saidText.split("/")[1].rstrip("b") for saidText in barLooks[:-1]]))
