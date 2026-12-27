## AgentsRigPortalQuestionAnswer.awk -- the rows of `--manager-pending-reply-read` as the frame `question-answers` of the rig portal: {question, form, answers}, each answer {value, word, label}.
## QUESTION_ID and QUESTION_FORM are in the environment. The form is `words`, `one` or `many`. `value` is what is sent back.
## Use as `LC_ALL=C awk -F'\t' -f AgentsRigJsonEmit.awk -f AgentsRigPortalQuestionAnswer.awk`.
BEGIN { printf "{\"command\":\"question-answers\",\"arguments\":{\"question\":\"%s\",\"form\":\"%s\",\"answers\":[", ENVIRON["QUESTION_ID"], ENVIRON["QUESTION_FORM"] ; }
$1 == "answer" {
	printf "%s{\"value\":\"", ( answerCount++ ? "," : "" ) ; emitText( $2 == "-" ? $3 : $2 )
	printf "\",\"word\":\"" ; emitText( $3 )
	printf "\",\"label\":\"" ; emitText( $5 == "-" ? "" : $5 )
	printf "\"}"
}
END { print "]}}" ; }
