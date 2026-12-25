#!/usr/bin/env awk
## Which events of one comms source a reader must be handed (S1.12 stage 2, item 12). Reads one source's `YYYYMM/events.txt`, the
## file argument, and prints:
##   MSG <TAB> <event id> <TAB> <message id> <TAB> <channel> <TAB> <the message's own minute, YYYYMMDD'T'HHmm'Z'> <TAB> <thread root ts> <TAB> <author> <TAB> <text>
##   LAST <TAB> <the greatest event id in the file>
## A message qualifies when its event sorts after the pointer, its kind is `msg` or `edit`, its author is not the reader, and either
## the source is a direct conversation the reader is party to or its text carries `<@the reader's id>`, and its author is none of -v teamIds, the team's own
## posting accounts as ` U1 U2 ` (a status post of the team is no work for a reader; LAST still passes it). The tag is tested on the raw
## column, before any escape is undone, because Slack's own text holds it as `<@U…>`.
## -v target is the source's own target, `<channel>:<ts>` or `D…`. -v dir names the month folder a long body's file sits in.
## THE TEXT IS PRINTED STILL ESCAPED, as the store keeps it: `\037` a newline, `\036` a TAB. One event is one physical line here, so
## THE THREAD ROOT is the row's own thread_ts (column 10). A top-level message prints `-`, and so does an empty author, so a tab-split read never collapses fields.
## An `edit` row takes the root of the `msg` row of the same message in the same file.
## the caller reads it whole by a line, and it is the caller that undoes the escapes where a body is written. LC_ALL=C.

function transferStamp(transferTs,   transferMs, dayCount, secOfDay, eraValue, dayOfEra, yearOfEra, yearValue, dayOfYear, monthPrime, dayValue, monthValue) {
	transferMs = int(transferTs * 1000)
	dayCount = int(transferMs / 86400000) + 719468
	secOfDay = int((transferMs % 86400000) / 1000)
	eraValue = int(dayCount / 146097)
	dayOfEra = dayCount - eraValue * 146097
	yearOfEra = int((dayOfEra - int(dayOfEra / 1460) + int(dayOfEra / 36524) - int(dayOfEra / 146096)) / 365)
	yearValue = yearOfEra + eraValue * 400
	dayOfYear = dayOfEra - (365 * yearOfEra + int(yearOfEra / 4) - int(yearOfEra / 100))
	monthPrime = int((5 * dayOfYear + 2) / 153)
	dayValue = dayOfYear - int((153 * monthPrime + 2) / 5) + 1
	monthValue = monthPrime < 10 ? monthPrime + 3 : monthPrime - 9
	if (monthValue <= 2) yearValue++
	return sprintf("%04d%02d%02dT%02d%02dZ", yearValue, monthValue, dayValue, int(secOfDay / 3600), int((secOfDay % 3600) / 60))
}

function transferEsc(transferValue) {
	gsub(/\r/, "", transferValue)
	gsub(/\t/, "\\036", transferValue)
	gsub(/\n/, "\\037", transferValue)
	return transferValue
}

BEGIN {
	FS = "\t"
	transferChannel = target
	sub(/:.*/, "", transferChannel)
	transferDirect = (target ~ /^D/)
	transferGreatest = ""
}

NF < 16 { next ; }

{
	if ($2 == "msg" && $10 ~ /^[0-9]+\.[0-9]+$/) rootOf[$3] = $10
	if (transferGreatest == "" || $1 > transferGreatest) transferGreatest = $1
	if ($1 <= pointerId) next
	if ($2 != "msg" && $2 != "edit") next
	if ($4 == myId) next
	if ($4 != "" && index(teamIds, " " $4 " ") > 0) next
	transferText = $7
	if ($16 != "") {
		transferText = ""
		while ((getline transferOne < (dir "/" $16)) > 0) transferText = (transferText == "" ? transferOne : transferText "\n" transferOne)
		close(dir "/" $16)
		transferText = transferEsc(transferText)
	}
	if (!transferDirect && index(transferText, "<@" myId ">") == 0) next
	transferRoot = $10
	if (transferRoot !~ /^[0-9]+\.[0-9]+$/) transferRoot = ($3 in rootOf) ? rootOf[$3] : "-"
	printf "MSG\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", $1, $3, transferChannel, transferStamp($3), transferRoot, ($4 == "" ? "-" : $4), transferText
}

END {
	if (transferGreatest != "") printf "LAST\t%s\n", transferGreatest
}
