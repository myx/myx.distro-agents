#!/usr/bin/env awk
## Keeps the item blocks newer than the cut-off `cut`, oldest first, with `ctx` dated blocks of context before the first.
## Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
function flush(   i, t) {
	if (nb == 0) return
	t = ""
	for (i = 1; i <= nb; i++) t = t blk[i] "\n"
	body[++nblk] = t
	bkey[nblk] = curKey
	nb = 0 ; curKey = "" ;
}
BEGIN {
	cutKey = tskey(cut)
	## An unparseable cut-off must never widen the scan to everything:
	## an empty key makes every real key compare greater.
	if (cutKey == "") {
		printf("⛔ ERROR: AgentsTools.InternOpSessionContextScan.include: cut-off is not a parseable timestamp: %s -- treat as NOT SCANNED, never as empty\n", cut) > "/dev/stderr"
		bad = 1
		exit 1
	}
}
## Must precede the buffering rule, so a heading closes the PREVIOUS
## block and then lands in the new one. Never `next` here.
/^## / { flush() ; }
{ if ($0 != "") blk[++nb] = $0 ; }
## Offset derived from the colon, never a second hardcoded count
## that has to keep agreeing with the pattern.
/^ts:/ { if (curKey == "") curKey = tskey(substr($0, index($0, ":") + 1)) ; }
END {
	if (bad) exit 1
	flush()
	## Oldest-first over a plain index array -- POSIX awk has no asort.
	## Collected back-to-front: Slack pages back newest-first.
	m = 0
	for (i = nblk; i >= 1; i--) ord[++m] = i
	for (x = 2; x <= m; x++) {
		v = ord[x] ; j = x - 1
		while (j >= 1 && bkey[ord[j]] > bkey[v]) { ord[j + 1] = ord[j] ; j-- ; }
		ord[j + 1] = v
	}
	## Dated and undatable separated, so the context window counts real
	## messages rather than blocks with no position in the ordering.
	nd = 0 ; nu = 0
	for (x = 1; x <= m; x++) {
		if (bkey[ord[x]] == "") { und[++nu] = ord[x] ; }
		else { dat[++nd] = ord[x] ; }
	}
	first = 0
	for (x = 1; x <= nd; x++) {
		if (bkey[dat[x]] > cutKey) { first = x ; break ; }
	}
	## Nothing newer than the cut-off emits NOTHING, undatable blocks
	## included: a conversation with no new content is not new.
	if (first == 0) exit 0
	for (x = 1; x <= nu; x++) printf("%s\n", body[und[x]])
	start = first - ctx
	if (start < 1) start = 1
	for (x = start; x <= nd; x++) printf("%s\n", body[dat[x]])
}
