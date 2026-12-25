#!/usr/bin/env awk

# Takes a mixed routine text, with wantText set by -v to a `# ` heading line. Prints the step names under it, in order, a space between them:
# the headings of depth 3 and below, and the numbered root steps `N. **name**`.

/^# / { onFlag = ( $0 == wantText ) ; next ; }

onFlag && /^###+ / { stepName = $0 ; sub( /^#+ /, "", stepName ) ; printf "%s%s", sepText, stepName ; sepText = " " ; next ; }

onFlag && /^[0-9]+\. \*\*[^*]+\*\*/ { stepName = $0 ; sub( /^[0-9]+\. \*\*/, "", stepName ) ; sub( /\*\*.*$/, "", stepName ) ; printf "%s%s", sepText, stepName ; sepText = " " ; }
