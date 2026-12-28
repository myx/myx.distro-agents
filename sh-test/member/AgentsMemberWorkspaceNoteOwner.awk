## For the member workspace checks: whose workspace the note read last is, once per file.
## Gives: the RIG-<w>-SESSION each holds.
match( $0, /RIG-[a-z]*-SESSION/ ) && ! fileSaid[FILENAME]++ { print substr( $0, RSTART, RLENGTH ) ; }
