## For the member workspace checks: how many of a console's roots entries carry a spawn settings workspace.
{ for ( fieldAt = 1 ; fieldAt <= NF ; fieldAt++ ) if ( $fieldAt ~ /^MDAT_SPAWN_SETTINGS_WORKSPACE=/ ) matchCount++ ; } END { print matchCount + 0 ; }
