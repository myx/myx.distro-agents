## Takes any text; -v wantFirst, wantSecond, wantThird. Gives <a>:<b>:<c>, how many lines hold each of the three.
index( $0, wantFirst ) { firstCount++ ; }
index( $0, wantSecond ) { secondCount++ ; }
index( $0, wantThird ) { thirdCount++ ; }
END { printf "%d:%d:%d", firstCount, secondCount, thirdCount ; }
