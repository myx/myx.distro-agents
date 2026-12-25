#!/usr/bin/env awk

# Takes -v millisCount. Gives the date-time part of an event id, `yyyyMMddTHHmmssSSSZ`, by the civil-from-days rule.
BEGIN {
	dayCount = int( millisCount / 86400000 ) + 719468 ; secOfDay = int( ( millisCount % 86400000 ) / 1000 ) ;
	eraValue = int( dayCount / 146097 ) ; dayOfEra = dayCount - eraValue * 146097 ;
	yearOfEra = int( ( dayOfEra - int( dayOfEra / 1460 ) + int( dayOfEra / 36524 ) - int( dayOfEra / 146096 ) ) / 365 ) ;
	yearValue = yearOfEra + eraValue * 400 ;
	dayOfYear = dayOfEra - ( 365 * yearOfEra + int( yearOfEra / 4 ) - int( yearOfEra / 100 ) ) ;
	monthPrime = int( ( 5 * dayOfYear + 2 ) / 153 ) ;
	dayValue = dayOfYear - int( ( 153 * monthPrime + 2 ) / 5 ) + 1 ;
	monthValue = monthPrime < 10 ? monthPrime + 3 : monthPrime - 9 ;
	if ( monthValue <= 2 ) { yearValue++ ; } ;
	printf "%04d%02d%02dT%02d%02d%02d%03dZ", yearValue, monthValue, dayValue, int( secOfDay / 3600 ), int( ( secOfDay % 3600 ) / 60 ), secOfDay % 60, millisCount % 1000 ;
}
