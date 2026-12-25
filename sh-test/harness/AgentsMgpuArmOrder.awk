#!/usr/bin/env awk
## Takes the model-daemon step, `firstText` and `secondText`.
## Prints before where `firstText` last stands ahead of the first `secondText` inside the `vllm)` arm, after where it does not, and missing where either is absent.
/^vllm\)/ { armFlag = 1 ; }
armFlag && index( $0, firstText ) { firstAt = NR ; }
armFlag && index( $0, secondText ) && ! secondAt { secondAt = NR ; }
END { print ( firstAt && secondAt ) ? ( firstAt < secondAt ? "before" : "after" ) : "missing" ; }
