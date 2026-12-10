## The lines of one field in the stored part of a read, its name taken off. Takes the read's output, with `-v wantField="<name>: "`.
storedPart && index( $0, wantField ) == 1 { print substr( $0, length( wantField ) + 1 ) ; }
index( $0, "PENDING-REPLY-STORED: " ) == 1 { storedPart = 1 ; }
