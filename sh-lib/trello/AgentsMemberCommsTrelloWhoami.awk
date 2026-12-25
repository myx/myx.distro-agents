#!/usr/bin/env awk
# Prints TRELLO_USER_ID/TRELLO_USERNAME parsed out of a Trello members/me JSON response.
function fieldText(fieldKey,   fieldValue) {
	if (!match(bodyText, "\"" fieldKey "\"[ \t]*:[ \t]*\"[^\"]*\"")) return ""
	fieldValue = substr(bodyText, RSTART, RLENGTH)
	sub(/^"[^"]*"[ \t]*:[ \t]*"/, "", fieldValue)
	sub(/"$/, "", fieldValue)
	return fieldValue
}
{ bodyText = bodyText $0 ; }
END {
	userId = fieldText("id") ; userName = fieldText("username")
	if (userId == "" || userName == "") {
		printf("⛔ ERROR: --trello-whoami: members/me carried no id/username -- the acting identity is UNKNOWN, not absent\n") > "/dev/stderr"
		exit 1
	}
	printf("TRELLO_USER_ID=%s\nTRELLO_USERNAME=%s\n", userId, userName)
}
