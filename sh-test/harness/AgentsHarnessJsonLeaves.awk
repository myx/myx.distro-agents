#!/usr/bin/env awk
## Takes one JSON document and `outDir`, a folder.
## Writes there the parse result of AgentsHarnessJsonField.awk's library entry as rc, every leaf path as paths, and each leaf's value as v.<n>.
BEGIN { jfLibrary = 1 ; }
{ leavesDoc = (NR > 1) ? leavesDoc "\n" $0 : $0 ; }
END {
	leavesRc = jfParseText(leavesDoc)
	print leavesRc > (outDir "/rc")
	leavesCount = 0
	for (leavesPath in jfLeafSeen) {
		if (leavesPath ~ /[\n\t]/) continue
		leavesCount++
		print leavesPath > (outDir "/paths")
		printf("%sX", jfLeaf[leavesPath]) > (outDir "/v." leavesCount)
	}
	close(outDir "/paths")
}
