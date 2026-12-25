#!/usr/bin/env awk
## Takes -v floorNew and -v floorOld, two Slack message timestamps.
## Exits 0 where the first is newer than the second, else 1.
BEGIN {
	secondsNew = floorNew ; sub( /\..*$/, "", secondsNew ) ; secondsOld = floorOld ; sub( /\..*$/, "", secondsOld ) ;
	fractionNew = floorNew ; sub( /^[^.]*\.?/, "", fractionNew ) ; fractionOld = floorOld ; sub( /^[^.]*\.?/, "", fractionOld ) ;
	fractionNew = substr( fractionNew "000000", 1, 6 ) ; fractionOld = substr( fractionOld "000000", 1, 6 ) ;
	exit ( ( secondsNew + 0 > secondsOld + 0 || ( secondsNew + 0 == secondsOld + 0 && fractionNew > fractionOld ) ) ? 0 : 1 ) ;
}
