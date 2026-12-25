#!/usr/bin/env awk

# Takes -F TAB and the rows of the rig clients, the fourth column being the state. Gives the store row `store<TAB>rig-clients<TAB>present<TAB>count<TAB>revoked count`, then each row as `rigclient` with its first column replaced.
BEGIN { OFS = "\t" ; }
{ rowList[++rowCount] = $0 ; if ( $4 == "revoked" ) { revokedCount++ ; } ; }
END { print "store", "rig-clients", "present", rowCount + 0, revokedCount + 0 ; for ( rowAt = 1 ; rowAt <= rowCount ; rowAt++ ) { print "rigclient" substr( rowList[rowAt], index( rowList[rowAt], "\t" ) ) ; } ; }
