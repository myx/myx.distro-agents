## For AgentsSlackClientPersonaCheck: the make-workspace-integrations arm of the Make include.
## Takes: the include. Gives: the arm's lines, from its pattern to its `;;`.
/^\t--make-workspace-integrations\)/ { insideArm = 1 ; }
insideArm { print ; }
insideArm && /^\t;;/ { exit ; }
