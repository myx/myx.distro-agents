#!/usr/bin/env awk

# Takes a conversation roster, `|`-separated, with -v memberName, floorTs and memberId. Prints one read job a direct
# conversation: member, id, identity, auth, floor, member id, and whether only a message tagging the member counts.

$1 == "CONV" {
	convId = "" ; convKind = "" ; convIdentity = "" ; convAuth = ""
	for ( fieldAt = 2 ; fieldAt <= NF ; ++fieldAt ) {
		if ( index( $fieldAt, "id=" ) == 1 ) convId = substr( $fieldAt, 4 )
		else if ( index( $fieldAt, "kind=" ) == 1 ) convKind = substr( $fieldAt, 6 )
		else if ( index( $fieldAt, "identity=" ) == 1 ) convIdentity = substr( $fieldAt, 10 )
		else if ( index( $fieldAt, "auth=" ) == 1 ) convAuth = substr( $fieldAt, 6 )
	}
	if ( convId == "" || convKind != "im" || seenConv[convId]++ ) next
	taggedOnly = ( convIdentity == "bot" && memberName != "magic-coordinator" ) ? "yes" : "-"
	printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n", memberName, convId, ( convIdentity != "" ? convIdentity : "-" ), ( convAuth != "" ? convAuth : "-" ), floorTs, memberId, taggedOnly
}
