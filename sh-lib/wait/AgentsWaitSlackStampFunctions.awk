#!/usr/bin/env awk

# Takes nothing by itself: gives the functions secOf( stamp ), the whole seconds of a Slack ts, and fracOf( stamp ), its six digits after the dot, for the rules that compare a ts with a floor.
function secOf( stampText ) { sub( /\..*$/, "", stampText ) ; return ( stampText == "" ? 0 : stampText + 0 ) ; }
function fracOf( stampText ) { if ( stampText !~ /\./ ) { return "000000" ; } ; sub( /^[^.]*\./, "", stampText ) ; return substr( stampText "000000", 1, 6 ) ; }
