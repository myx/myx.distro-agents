## For AgentsEventTrackPostCheck: the box header beside each model and restart line.
/^BOX / { boxLine = $0 ; next ; } /^🤖 model/ || /^♻️ restart/ { print boxLine "|" $0 ; }
