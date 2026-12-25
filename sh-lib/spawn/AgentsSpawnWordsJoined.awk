## Takes one name a line; gives the names once each, in the order met, joined by one space on one line. A blank line names nothing.
NF && ! isSeen[$0]++ { memberList = memberList ( memberList == "" ? "" : " " ) $0 ; }
END { print memberList ; }
