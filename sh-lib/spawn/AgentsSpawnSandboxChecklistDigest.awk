#!/usr/bin/env awk

# Takes -v ownList, -v listKept, -v listAt and the CheckList files of a sandbox. Gives `<listKept><TAB><listAt><TAB><open items of ownList><TAB><yes where any file holds an open item, else no><TAB><the item of ownList in progress>`.
/^- \[ \]/ { anyOpen = 1 ; }
FILENAME != ownList { next ; }
/^- \[ \] / { openCount++ ; }
/^- \[~\] / && doingText == "" { doingText = $0 ; sub( /^- \[~\] /, "", doingText ) ; sub( / \(in progress: .*/, "", doingText ) ; }
END { printf "%s\t%s\t%d\t%s\t%s\n", listKept, listAt, openCount, ( anyOpen ? "yes" : "no" ), doingText ; }
