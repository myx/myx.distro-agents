#!/usr/bin/env awk

# Takes -F ": " and spawn records. Gives one row `<session id><TAB><running|ended|failed><TAB><member or -><TAB><started at or ->` for each record whose status is started, succeeded, failed or ended without close, leaving out the plain agent.
function flushRow() {
	if ( sessionId != "" && memberName != "plain-agent" && ( statusText == "spawn-started" || statusText == "spawn-succeeded" || statusText == "spawn-failed" || statusText == "spawn-ended-without-close" ) ) {
		printf "%s\t%s\t%s\t%s\n", sessionId, ( statusText == "spawn-started" ? "running" : ( statusText == "spawn-succeeded" ? "ended" : "failed" ) ), ( memberName != "" ? memberName : "-" ), ( startedAt != "" ? startedAt : "-" ) ;
	} ;
	sessionId = "" ; memberName = "" ; statusText = "" ; startedAt = "" ;
}
FNR == 1 { flushRow() ; frontCount = 0 ; }
$0 == "---" { frontCount++ ; next ; }
frontCount != 1 { next ; }
$1 == "session-id" { sessionId = $2 ; }
$1 == "owner" { memberName = $2 ; }
$1 == "status" { statusText = $2 ; }
$1 == "started-at" { startedAt = $2 ; gsub( / /, "_", startedAt ) ; }
END { flushRow() ; }
