#!/usr/bin/env awk

# Takes -v spanFirst, -v spanLast and an epic file. Gives how many numbered item lines (`<n>. `) stand after line spanFirst up to line spanLast.
NR > spanFirst && NR <= spanLast && $0 ~ /^[0-9]+\. / { count++ ; }
END { print count + 0 ; }
