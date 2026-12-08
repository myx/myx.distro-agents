#!/usr/bin/env awk
## One floor per derived thread read: the oldest floor among the sources that found it. Needs AgentsSessionContextTsKey.awk loaded before it, with -f.
NF >= 4 && $1 != "" {
t = $1 ; f = $3 ; o = $4
k = tskey(f)
if (k == "") next
if (!(t in seen)) { seen[t] = 1 ; order[++n] = t ; kfloor[t] = k ; floor[t] = f ; origin[t] = o ; next ; }
if (k < kfloor[t]) { kfloor[t] = k ; floor[t] = f ; origin[t] = o ; }
}
END { for (i = 1 ; i <= n ; i++) printf "%s\t%s\t%s\n", order[i], floor[order[i]], origin[order[i]] ; }
