#!/usr/bin/env awk
## Takes the model-daemon step.
## Prints the glob list of its `case "${SERVED_NAME}" in` window gate, the text before the first closing parenthesis.
/^[[:space:]]*case "\$\{SERVED_NAME\}" in/ { armFlag = 1 ; next ; }
armFlag && /\)/ { globLine = $0 ; sub( /^[[:space:]]*/, "", globLine ) ; sub( /\).*/, "", globLine ) ; print globLine ; exit ; }
