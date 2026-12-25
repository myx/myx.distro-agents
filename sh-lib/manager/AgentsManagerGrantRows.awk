#!/usr/bin/env awk

# Takes -F TAB and the grant rows of a member. Gives each non-empty row as `grant<TAB>` and its fields, a blank inside a field written `_` and an empty field `-`.
BEGIN { OFS = "\t" ; }
NF { for ( fieldAt = 1 ; fieldAt <= NF ; fieldAt++ ) { gsub( /[ ]+/, "_", $fieldAt ) ; if ( $fieldAt == "" ) { $fieldAt = "-" ; } ; } ; print "grant", $0 ; }
