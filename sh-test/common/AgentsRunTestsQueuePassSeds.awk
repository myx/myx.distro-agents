## Takes the shim log of a waiter; counts its `SED` lines between its first and second long pause, one pass of the line.
## Gives `fewer` where they are under 40, else the count.
/^SLEEP ([5-9]|[1-9][0-9]+)$/ { pauseCount++ ; next ; }
pauseCount == 1 && $0 == "SED" { sedCount++ ; }
END { print ( sedCount < 40 ) ? "fewer" : sedCount + 0 ; }
