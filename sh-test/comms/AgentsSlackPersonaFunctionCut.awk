## For AgentsSlackClientPersonaCheck: one function's text, from its first line to its closing brace.
## Takes: wantName, then a shell include. Gives: those lines.
index($0, wantName "(){") == 1 { insideCut = 1 ; }
insideCut { print ; }
insideCut && /^}/ { exit ; }
