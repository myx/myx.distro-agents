## Takes the screen's file. Gives the styles, the colours, the style the screen starts in, and what each offered style name is taken as.
import importlib.util, sys
screenSpec = importlib.util.spec_from_file_location("LocalManagerScreen", sys.argv[1])
screenModule = importlib.util.module_from_spec(screenSpec)
screenSpec.loader.exec_module(screenModule)
print("first %s %s" % (screenModule.STYLE_FIRST, screenModule.STYLE["value"]))
print("styles %s" % ",".join("%s=%s" % (styleName, styleEntry["label"]) for styleName, styleEntry in screenModule.STYLES))
print("colours %s" % ",".join("%s=%s" % colourPair for colourPair in screenModule.COLOURS))
takenList = []
for styleName in ("tv-system", "tv-blue", "tv-gray", "tv-dark", "tv-light", "bw-system", "bw-dark", "bw-light", "bw-blue",
                  "nu-system", "nu-blue", "nu-gray", "nu-dark", "nu-light", "tv", "bw", "magic", "nu", "magic-light", "magic-dark",
                  "magic-system", "mc", "zz", "tv-", "tv-green", "-dark", "tv-dark-x", "TV-blue", ""):
    screenModule.setStyle("tv-gray")
    takenList.append(screenModule.STYLE["value"] if screenModule.setStyle(styleName) else "refused:" + screenModule.STYLE["value"])
print("taken %s" % " ".join(takenList))
