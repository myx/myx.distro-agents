## The range a served Read shows. Takes its result; prints `<from> <to> <total>` by its footer, `whole` where it carries none or shows every line, and nothing for a
## footer of no line.
/^\.\.\. read [0-9]+ line\(s\) from line [0-9]+; the file has [0-9]+ lines \.\.\.$/ { shownCount = $3 ; fromLine = $7 ; sub( /;$/, "", fromLine ) ; totalLines = $11 ; footerSeen = 1 ; }
END { if ( ! footerSeen || ( fromLine == 1 && shownCount + 0 == totalLines + 0 ) ) { print "whole" ; } else if ( shownCount > 0 ) { print fromLine " " ( fromLine + shownCount - 1 ) " " totalLines ; } ; }
