## A send log split into one file a month. A line with no readable time stays with the month of the line before,
## or of the first readable one.
## Takes (with -F '\t'): logDir, then the log. Gives: nothing, appends to <logDir>/comms-slack-send.<yyyy-mm>.log.
$1 ~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]T/ { logMonth = substr($1, 1, 4) "-" substr($1, 5, 2) ; }
logMonth == "" { heldLines[++heldCount] = $0 ; next ; }
{
	logFile = logDir "/comms-slack-send." logMonth ".log"
	for ( heldAt = 1 ; heldAt <= heldCount ; heldAt++ ) { print heldLines[heldAt] >> logFile ; }
	heldCount = 0
	print >> logFile
}
