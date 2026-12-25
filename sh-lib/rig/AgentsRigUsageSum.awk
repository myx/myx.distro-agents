## AgentsRigUsageSum.awk -- the usage rows of one contact (.local/agents/rig-usage/<contact-id>.tsv) added up by client, provider and UTC day.
## Prints `usage<TAB>contact<TAB>client<TAB>provider<TAB>day<TAB>requests<TAB>input<TAB>output`. Needs -v useContact=<id>, and -v onlyDay=<YYYY-MM-DD> to narrow. A row that is no row is skipped.
## Days since 1970-01-01 as a civil date, by the days-from-civil inverse.
function civilDate( dayCount,   zeroDay, eraNumber, eraDay, eraYear, yearNumber, yearDay, monthIndex, monthDay, monthNumber ){
	zeroDay = dayCount + 719468 ; eraNumber = int( ( zeroDay >= 0 ? zeroDay : zeroDay - 146096 ) / 146097 ) ; eraDay = zeroDay - eraNumber * 146097
	eraYear = int( ( eraDay - int( eraDay / 1460 ) + int( eraDay / 36524 ) - int( eraDay / 146096 ) ) / 365 ) ; yearNumber = eraYear + eraNumber * 400
	yearDay = eraDay - ( 365 * eraYear + int( eraYear / 4 ) - int( eraYear / 100 ) ) ; monthIndex = int( ( 5 * yearDay + 2 ) / 153 )
	monthDay = yearDay - int( ( 153 * monthIndex + 2 ) / 5 ) + 1 ; monthNumber = monthIndex < 10 ? monthIndex + 3 : monthIndex - 9
	return sprintf( "%04d-%02d-%02d", monthNumber <= 2 ? yearNumber + 1 : yearNumber, monthNumber, monthDay )
}
BEGIN { FS = "\t" ; }
NF >= 10 && $1 ~ /^[0-9]+$/ {
	usageDay = civilDate( int( $1 / 86400 ) )
	if( onlyDay != "" && usageDay != onlyDay ) next
	usageKey = $2 FS $3 FS usageDay
	usageRequests[usageKey]++ ; usageInput[usageKey] += $9 ; usageOutput[usageKey] += $10
}
END { for( usageKey in usageRequests ){ split( usageKey, keyParts, FS ) ; printf "usage\t%s\t%s\t%s\t%s\t%d\t%d\t%d\n", useContact, keyParts[1], keyParts[2], keyParts[3], usageRequests[usageKey], usageInput[usageKey], usageOutput[usageKey] ; } ; }
