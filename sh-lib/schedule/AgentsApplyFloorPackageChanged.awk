#!/usr/bin/env awk

# Takes -v pkgPrefix and a list of paths. Gives exit 0 where a path opens with pkgPrefix, else exit 1. Prints nothing.
index( $0, pkgPrefix ) == 1 { pkgFound = 1 ; exit ; }
END { exit ! pkgFound ; }
