## Takes a post's boxes as lines; gives the first box and its lines, up to the next box.
NR > 1 && /^BOX / { pastFirst = 1 ; }
! pastFirst { print ; }
