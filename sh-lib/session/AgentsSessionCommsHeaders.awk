## Takes the header lines curl wrote (-D), ending in CR LF; gives `<HTTP status>|<Retry-After>`, either empty where none stood.
/^HTTP\// { httpStatus = $2 ; sub( /\r$/, "", httpStatus ) ; }
tolower( $1 ) == "retry-after:" { retryAfter = $2 ; sub( /\r$/, "", retryAfter ) ; }
END { print httpStatus "|" retryAfter ; }
