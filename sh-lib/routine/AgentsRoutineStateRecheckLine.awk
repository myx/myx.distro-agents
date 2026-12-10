## Takes the lock-owned lines and -v recheckLine; gives them with that recheck-date line, added where none stood.
/^recheck-date: / { print recheckLine ; recheckDone = 1 ; next ; }
{ print ; }
END { if ( ! recheckDone ) { print recheckLine ; } ; }
