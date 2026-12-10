## The rows in full: the lines that cannot be changed, how many are not shaped as such, and over how many subjects. Takes the TAB rows; prints `rows|few:<bad> <subjects>`.
$1 == "line" && $9 != "yes" && !( $2 == "workspace" && $4 == "MDAT_WORKSPACE_MODE" ) && !( $2 == "systems" && $12 != "-" ) { rowCount++ ; if ( $9 != "no:set_at_deployment:_a_wizard_will_change_it" || $10 $11 $12 $13 $14 != "-----" || $15 != "configuration" ) badCount++ ; subjectSet[$2] = 1 ; }
END { for ( subjectName in subjectSet ) seenCount++ ; print ( rowCount > 20 ? "rows" : "few" ) ":" badCount + 0, seenCount + 0 ; }
