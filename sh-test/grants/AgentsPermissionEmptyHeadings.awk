## Takes a permission-set post; gives how many of its bold headings have a blank line right under them.
/^\*\*/ { afterHead = 1 ; next ; }
afterHead && /^$/ { emptyCount++ ; }
{ afterHead = 0 ; }
END { print emptyCount + 0 ; }
