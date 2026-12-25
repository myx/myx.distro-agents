#!/usr/bin/env awk

# Takes -v stampText (`yyyyMMddTHHmmssSSS`) and -v boundSeconds. Gives the Slack floor `seconds.micros` of that moment, boundSeconds earlier and never below nought.
BEGIN {
	yearValue = substr( stampText, 1, 4 ) + 0 ; monthValue = substr( stampText, 5, 2 ) + 0 ; dayValue = substr( stampText, 7, 2 ) + 0 ;
	hourValue = substr( stampText, 10, 2 ) + 0 ; minuteValue = substr( stampText, 12, 2 ) + 0 ; secondValue = substr( stampText, 14, 2 ) + 0 ;
	milliValue = substr( stampText, 16, 3 ) + 0 ;
	if ( monthValue <= 2 ) { yearValue-- ; monthValue += 12 ; } ;
	eraValue = int( yearValue / 400 ) ; yearOfEra = yearValue - eraValue * 400 ;
	dayOfEra = int( ( 153 * ( monthValue - 3 ) + 2 ) / 5 ) + dayValue - 1 ;
	dayCount = eraValue * 146097 + yearOfEra * 365 + int( yearOfEra / 4 ) - int( yearOfEra / 100 ) + dayOfEra - 719468 ;
	floorSecond = dayCount * 86400 + hourValue * 3600 + minuteValue * 60 + secondValue - boundSeconds ;
	if ( floorSecond < 0 ) { floorSecond = 0 ; } ;
	printf "%d.%06d\n", floorSecond, milliValue * 1000 ;
}
