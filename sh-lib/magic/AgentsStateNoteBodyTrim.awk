#!/usr/bin/env awk

# Takes lines. Gives them without the blank lines at their start.
startedFlag == 0 && $0 == "" { next ; }
{ startedFlag = 1 ; print ; }
