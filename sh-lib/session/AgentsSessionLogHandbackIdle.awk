#!/usr/bin/env awk
## Takes the session log of a run. Exits 0 where the log shows a handback with no tool call but Wait after it, and exits 1 where it does not.
/📦 (Post|Subagent)Handback/ {
	hasHandback = 1 ;
	hasLaterTool = 0 ;
	next ;
}
/^   [^ ]+ +[A-Za-z]/ && ! / Wait / && ! /prompt cache/ {
	hasLaterTool = 1 ;
}
END {
	exit ( hasHandback && ! hasLaterTool ) ? 0 : 1 ;
}
