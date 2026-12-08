#!/usr/bin/env awk
## Thread reads in launch order: unknown recency first, then known recency newest first. Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
BEGIN {
n = split(ENVIRON["THREAD_LATEST"], tl, "\n")
for (i = 1; i <= n; i++) {
	if (tl[i] == "") continue
	split(tl[i], f, " ")
	## An unparseable latest reply is no recency at all: read, never capped.
	if (tskey(f[2]) == "") continue
	if (!(f[1] in late) || tskey(f[2]) > tskey(late[f[1]])) late[f[1]] = f[2]
}
n = split(ENVIRON["THREAD_FLOORS"], fr, "\n")
for (i = 1; i <= n; i++) {
	if (fr[i] == "") continue
	split(fr[i], tf, "\t")
	if (tf[1] == "") continue
	floorOf[tf[1]] = tf[2] ; originOf[tf[1]] = tf[3]
}
passCut = ENVIRON["PASS_CUTOFF"]
}
NF { idx++ ; if ($1 in late) { kn++ ; kt[kn] = $1 ; ki[kn] = idx ; } else { printf "%s\t%s\t-\t%s\t%s\n", idx, $1, (($1 in floorOf) ? floorOf[$1] : passCut), (($1 in originOf) ? originOf[$1] : "pass cut-off") ; } ; }
END {
for (x = 2; x <= kn; x++) {
	v = kt[x] ; w = ki[x] ; j = x - 1
	while (j >= 1 && tskey(late[kt[j]]) < tskey(late[v])) { kt[j + 1] = kt[j] ; ki[j + 1] = ki[j] ; j-- ; }
	kt[j + 1] = v ; ki[j + 1] = w
}
for (x = 1; x <= kn; x++) printf "%s\t%s\t%s\t%s\t%s\n", ki[x], kt[x], late[kt[x]], ((kt[x] in floorOf) ? floorOf[kt[x]] : passCut), ((kt[x] in originOf) ? originOf[kt[x]] : "pass cut-off")
}
