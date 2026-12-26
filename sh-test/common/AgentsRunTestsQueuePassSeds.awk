## Takes the shim log of one waiter pass; counts its `SED` lines.
## Gives `fewer` where they are under 40, else the count.
$0 == "SED" { sedCount++ ; }
END { print ( sedCount < 40 ) ? "fewer" : sedCount + 0 ; }
