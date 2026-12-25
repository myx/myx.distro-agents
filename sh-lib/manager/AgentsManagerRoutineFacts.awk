## Takes the paths of routine files, a line each; opens each whole and once; gives `<file> \034 <title> \034 <runs-at> \034 <runs-after>` a line for each, the title the first `# ` line below the frontmatter
## (never `# Summary`), the other two from the frontmatter, each trimmed on the right. The fields are apart by \034, not a tab: a routine with no runs-at leaves that field empty, and a tab read collapses it into the next.
{
	fileName = $0 ; titleText = "" ; runsAt = "" ; runsAfter = "" ; inFront = 0
	while (( getline lineText < fileName ) > 0) {
		if (lineText == "---") { inFront = ( inFront ? 0 : 1 ) ; continue ; }
		if (inFront) {
			if (runsAt == "" && index(lineText, "runs-at: ") == 1) runsAt = substr(lineText, 10)
			else if (runsAfter == "" && index(lineText, "runs-after: ") == 1) runsAfter = substr(lineText, 13)
			continue
		}
		if (titleText == "" && index(lineText, "# ") == 1 && lineText != "# Summary") titleText = substr(lineText, 3)
	}
	close(fileName)
	sub(/[ \t]+$/, "", titleText) ; sub(/[ \t]+$/, "", runsAt) ; sub(/[ \t]+$/, "", runsAfter)
	printf "%s\034%s\034%s\034%s\n", fileName, titleText, runsAt, runsAfter
}
