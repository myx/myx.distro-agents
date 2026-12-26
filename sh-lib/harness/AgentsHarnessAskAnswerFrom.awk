#!/usr/bin/env awk

# Takes the reply lines of a thread, with -v wantTs (the stamp of the reply the answer was read from, or empty).
# Gives the lines from that reply on, and nothing where wantTs is empty or names no line.
wantTs != "" && ! answerStarted && index( $0, wantTs " | " ) == 1 { answerStarted = 1 ; }
answerStarted { print ; }
