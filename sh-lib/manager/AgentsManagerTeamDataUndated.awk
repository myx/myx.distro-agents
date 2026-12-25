#!/usr/bin/env awk

# Takes -F TAB and the sorted item rows of a folder, whose first column is a date key, `-` for an item with none. Gives each row without that column, the dated ones in the order given and the undated ones after them.
$1 == "-" { undatedText = undatedText substr( $0, 3 ) "\n" ; next ; }
{ print substr( $0, index( $0, "\t" ) + 1 ) ; }
END { printf "%s", undatedText ; }
