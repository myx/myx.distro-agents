## Takes the output folders, a line each, a line `=`, then the paths found in them; gives each output folder once where a found path stands within five levels below it.
! outputsListed { if ( $0 == "=" ) { outputsListed = 1 ; } else { outputKnown[ $0 ] = 1 ; } next ; }
{ foundPath = $0 ; for ( levelUp = 0 ; levelUp < 5 && index( foundPath, "/" ) ; levelUp++ ) { sub( /\/[^\/]*$/, "", foundPath ) ; if ( ( foundPath in outputKnown ) && ! ( foundPath in outputTold ) ) { outputTold[ foundPath ] = 1 ; print foundPath ; break ; } ; } ; }
