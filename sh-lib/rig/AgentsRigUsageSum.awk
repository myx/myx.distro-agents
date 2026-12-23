## AgentsRigUsageSum.awk -- adds up the rows of one contact’s model usage (.local/agents/rig-usage/<contact-id>.tsv: epoch, client, provider, method, path, status, request bytes, response bytes, input tokens, output tokens) by
## client, provider and UTC day: `usage<TAB>contact<TAB>client<TAB>provider<TAB>day<TAB>requests<TAB>input<TAB>output`. Given -v contact=<id> and, to narrow, -v only=<YYYY-MM-DD>. A row that is no row is skipped.
function civil( days,    z, era, doe, yoe, y, doy, mp, d, m ){
	z = days + 719468 ; era = int( ( z >= 0 ? z : z - 146096 ) / 146097 ) ; doe = z - era * 146097
	yoe = int( ( doe - int( doe / 1460 ) + int( doe / 36524 ) - int( doe / 146096 ) ) / 365 ) ; y = yoe + era * 400
	doy = doe - ( 365 * yoe + int( yoe / 4 ) - int( yoe / 100 ) ) ; mp = int( ( 5 * doy + 2 ) / 153 )
	d = doy - int( ( 153 * mp + 2 ) / 5 ) + 1 ; m = mp < 10 ? mp + 3 : mp - 9
	return sprintf( "%04d-%02d-%02d", m <= 2 ? y + 1 : y, m, d )
}
BEGIN { FS = "\t" }
NF >= 10 && $1 ~ /^[0-9]+$/ {
	day = civil( int( $1 / 86400 ) )
	if( only != "" && day != only ) next
	key = $2 FS $3 FS day
	reqs[key]++ ; tin[key] += $9 ; tout[key] += $10
}
END { for( key in reqs ){ split( key, part, FS ) ; printf "usage\t%s\t%s\t%s\t%s\t%d\t%d\t%d\n", contact, part[1], part[2], part[3], reqs[key], tin[key], tout[key] } }
