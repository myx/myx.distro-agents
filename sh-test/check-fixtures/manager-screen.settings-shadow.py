## Takes a screen's lines on standard input, then the tags of the screen before, with the dialog and of its roles, and the dialog's box.
## Gives how many cells of the box's shadow keep what stood there before, whether they hold a character, and whether each is a shadow.
import sys
beforeTag, duringTag, rolesTag, boxWords = sys.argv[1:5]
boxLeft, boxTop, boxWidth, boxHeight = (int(boxWord) for boxWord in boxWords.split(","))
heldLines = {}
for screenLine in sys.stdin.read().splitlines():
    lineTag, barMark, lineRest = screenLine.partition("|")
    if barMark:
        heldLines.setdefault(lineTag, []).append(lineRest[:-1])
shadowCells = [(lineNo, columnNo) for lineNo in range(boxTop + 1, boxTop + boxHeight) for columnNo in (boxLeft + boxWidth, boxLeft + boxWidth + 1)]
shadowCells += [(boxTop + boxHeight, columnNo) for columnNo in range(boxLeft + 2, boxLeft + boxWidth + 2)]
keptCells = [heldLines[duringTag][lineNo][columnNo] for lineNo, columnNo in shadowCells if heldLines[duringTag][lineNo][columnNo] == heldLines[beforeTag][lineNo][columnNo]]
print("kept %d of %d %s %s" % (len(keptCells), len(shadowCells), "drawn" if "".join(keptCells).strip() else "blank",
                               "shadow" if all(heldLines[rolesTag][lineNo][columnNo] == "w" for lineNo, columnNo in shadowCells) else "not-shadow"))
