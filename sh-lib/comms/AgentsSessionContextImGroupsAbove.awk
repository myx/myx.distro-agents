#!/usr/bin/env awk
## How many conversations already read rank strictly above a thread whose latest reply is `est`. Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
function trim(v) { gsub(/^[ \t]+|[ \t\r]+$/, "", v) ; return v ; }
function flush(   g) {
	if (!inblk) return
	g = (curSource == "" ? "(source unstated)" : curSource)
	if (curKey == "") gmax[g] = "~"
	else if (gmax[g] != "~" && curKey > gmax[g]) gmax[g] = curKey
	inblk = 0
}
/^## / { flush() ; dropping = ($0 in hseen) ; hseen[$0] = 1 ; inblk = !dropping ; curKey = "" ; curSource = "" ; next ; }
dropping { next ; }
/^ts:/     { if (inblk && curKey == "")    curKey    = tskey(substr($0, index($0, ":") + 1)) ; }
/^source:/ { if (inblk && curSource == "") curSource = trim(substr($0, index($0, ":") + 1)) ; }
END {
	flush()
	ek = tskey(est)
	n = 0
	if (ek != "") for (g in gmax) if (gmax[g] > ek) n++
	print n
}
