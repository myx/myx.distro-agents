## Takes the spawn proxy's source; gives `<n> <m>`, the lines that set MMDAPP outside an `env` hand-over and the client-* arms.
/^[[:space:]]*#/ { next ; }
! index( $0, "env MMDAPP=" ) && /(^|[^A-Za-z_"$])MMDAPP=/ { setCount++ ; }
index( $0, "client-*)" ) { armCount++ ; }
END { print setCount + 0, armCount + 0 ; }
