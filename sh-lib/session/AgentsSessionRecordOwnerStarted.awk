#!/usr/bin/env awk

# Takes -v wantMember and a spawn record. Exits 0 where its front matter names the member as `owner:` and reads `status: spawn-started`, else 1. Prints nothing.
$0 == "---" { fenceCount++ ; if ( fenceCount > 1 ) { exit ; } ; next ; }
$0 == "owner: " wantMember { ownerMatch = 1 ; }
$0 == "status: spawn-started" { startedMatch = 1 ; }
END { exit ( ownerMatch && startedMatch ) ? 0 : 1 ; }
