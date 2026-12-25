#!/usr/bin/env awk
## Takes the tab-separated rows of a session read. Prints them with three more fields on each session row and a control row after each dispatch row.
$1 == "session" { storedFields = ( $4 == "running" ? "running\t2026-10-12_16:58_+0000\talive" : "finished\t2026-10-11_14:51_+0000\tnone" ) ; print $0 "\t" storedFields ; sessionId = $2 ; next ; }
{ print ; }
$1 == "dispatch" { print "control\t" sessionId "\t" storedFields "\t" ( storedFields ~ /alive$/ ? "4242" : "-" ) ; }
