#!/usr/bin/env awk
## Takes -F: -v localPath, -v agentsPath and one PATH value.
## Prints yes where the local scripts folder stands before the agents' one on it, else no.
{ for (fieldIndex = 1 ; fieldIndex <= NF ; fieldIndex++) { if ($fieldIndex == localPath && !localPos) { localPos = fieldIndex ; } ; if ($fieldIndex == agentsPath && !agentsPos) { agentsPos = fieldIndex ; } ; } ; }
END { print ( localPos && agentsPos && localPos < agentsPos ) ? "yes" : "no" ; }
