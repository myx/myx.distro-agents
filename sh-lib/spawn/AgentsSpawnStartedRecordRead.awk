## Takes a spawn record; gives `<routine>|<for-member>`, the first value of each header, empty where the record has none.
index( $0, "routine: " ) == 1 && routineName == "" { routineName = substr( $0, 10 ) ; }
index( $0, "for-member: " ) == 1 && memberName == "" { memberName = substr( $0, 13 ) ; }
END { print routineName "|" memberName ; }
