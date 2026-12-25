#!/usr/bin/env awk
## Takes the rows of five sessions with the control fields. Prints them with the tokens and the usage-limit wording set on the second session row and a dash in those fields of every other session row.
BEGIN { OFS = "\t" ; }
$1 != "session" { print ; next ; }
{ sessionNo++ ; $12 = ( sessionNo == 2 ? "100" : "-" ) ; $13 = ( sessionNo == 2 ? "stopped on the provider usage limit: reopens 2026-11-01 00:00 UTC" : "-" ) ; print ; }
