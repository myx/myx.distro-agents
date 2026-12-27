## AgentsRigPortalQuestionWords.awk -- words, one a line, as the frame `question-worded` of the rig portal: {query, words}, at most eight words.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalQuestionWords.awk`, with SEARCH_TEXT, the question, in the environment.
BEGIN { printf "{\"command\":\"question-worded\",\"arguments\":{\"query\":\"" ; emitText( ENVIRON["SEARCH_TEXT"] ) ; printf "\",\"words\":[" ; }
NF && wordCount < 8 { printf "%s\"", ( wordCount++ ? "," : "" ) ; emitText( $0 ) ; printf "\"" ; }
END { print "]}}" ; }
