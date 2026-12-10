## The UTC month of an epoch, YYYYMM, by arithmetic: monthOf(), as AgentsToolsCommsCacheMonthInto gives it in the shell.
function monthOf( epochAt,    dayZ, eraNum, dayOfEra, yearOfEra, yearNum, dayOfYear, monthPart, monthNum ) {
	dayZ = int( epochAt / 86400 ) + 719468 ;
	eraNum = int( dayZ / 146097 ) ;
	dayOfEra = dayZ - eraNum * 146097 ;
	yearOfEra = int( ( dayOfEra - int( dayOfEra / 1460 ) + int( dayOfEra / 36524 ) - int( dayOfEra / 146096 ) ) / 365 ) ;
	yearNum = yearOfEra + eraNum * 400 ;
	dayOfYear = dayOfEra - ( 365 * yearOfEra + int( yearOfEra / 4 ) - int( yearOfEra / 100 ) ) ;
	monthPart = int( ( 5 * dayOfYear + 2 ) / 153 ) ;
	monthNum = monthPart + ( monthPart < 10 ? 3 : -9 ) ;
	if ( monthNum <= 2 ) { yearNum++ ; }
	return sprintf( "%04d%02d", yearNum, monthNum ) ;
}
