## For AgentsSlackClientPersonaCheck: the function holding each code line that matches a pattern.
## Takes: namePattern, then a shell include. Gives: one function name per matching non-comment line.
/^case "\$1" in/ { inFunction = "(send dispatcher arm)" ; }
/^[A-Za-z0-9_]+\(\)[ \t]*\{/ { inFunction = $1 ; sub(/\(\).*/, "", inFunction) ; }
$0 ~ namePattern && $0 !~ /^[ \t]*#/ && inFunction != "" { print inFunction ; }
