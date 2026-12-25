## Takes `pid ppid args` rows of the host and, in RIG_THREAD_ARGS, the command line sought; gives how many processes end
## in it whose parent does not: one thread counted once.
BEGIN { wantArgs = ENVIRON["RIG_THREAD_ARGS"] ; }
{ argsLine = $0 ; sub( /^[ \t]*[0-9]+[ \t]+[0-9]+[ \t]+/, "", argsLine ) ; tailAt = length( argsLine ) - length( wantArgs ) + 1 ; }
tailAt >= 1 && substr( argsLine, tailAt ) == wantArgs && ( tailAt == 1 || substr( argsLine, tailAt - 1, 1 ) ~ /[ \/]/ ) { parentOf[$1] = $2 ; }
END { threadCount = 0 ; for ( threadPid in parentOf ) { if ( ! ( parentOf[threadPid] in parentOf ) ) { threadCount++ ; } ; } ; print threadCount ; }
