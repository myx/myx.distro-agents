#!/usr/bin/env awk

# Takes the `owner` file of a wait folder. Gives `<host><TAB><pid> <start>` where both are set and well formed, else nothing.
index( $0, "host: " ) == 1 { ownerHost = substr( $0, 7 ) ; }
index( $0, "process: " ) == 1 { ownerProcess = substr( $0, 10 ) ; }
END { if ( ownerHost != "" && ownerProcess ~ /^[0-9]+ [^ ]+$/ ) { print ownerHost "\t" ownerProcess ; } ; }
