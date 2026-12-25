#!/usr/bin/env awk

# Takes -v itemName, -v storeRoot and the rows of spawned-sessions.registry (field 1 the tracking id, 2 the session, 8 the spawn id, 18 the item). Gives the record path `<storeRoot>/<tracking id>/<spawn id>.spawn.md` of each row of the item, the session standing for a spawn id that is `-` or empty. A row whose ids hold more than letters, digits, dot, underscore and hyphen gives none.
$18 != itemName { next ; }
{ trackingId = $1 ; spawnId = $8 ; if ( spawnId == "-" || spawnId == "" ) { spawnId = $2 ; } ; }
trackingId ~ /^[A-Za-z0-9._-]+$/ && spawnId ~ /^[A-Za-z0-9._-]+$/ { print storeRoot "/" trackingId "/" spawnId ".spawn.md" ; }
