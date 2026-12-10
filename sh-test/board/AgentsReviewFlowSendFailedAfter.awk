## Takes a served handback's result; gives the first six characters of the line before its `The send failed (rc=` line.
/^The send failed \(rc=/ { print substr( lineBefore, 1, 6 ) ; exit ; }
{ lineBefore = $0 ; }
