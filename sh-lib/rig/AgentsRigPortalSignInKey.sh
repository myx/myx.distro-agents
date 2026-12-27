#!/usr/bin/env bash
## AgentsRigPortalSignInKey.sh challenge|verify|check <peer id> -- the sign-in program of the rig portal for a browser's own key (AgentsRigPortalApi.py names the contract). The key is a rig-client key: the owner registers
## it with `DistroAgentsContacts.fn.sh --collect-rig-client` and revokes it with `--revoke-rig-client`, and the proof is the one of the rig link (AgentsTools.RigProof.decl.include). The arguments come as one JSON object on stdin:
##   challenge   nothing                                       answers {"session", "nonce", "rig"}, the values the proof signs
##   verify      {"nonce", "fingerprint", "signature"}          the signature as the base64 of the SSHSIG block, on one line; answers the person
##   check       the person                                     answers the person as the rig knows them now
## MDAT_RIG_PORTAL_NAME is the rig name the proof signs. Exit 1 refuses.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}" "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}" "${MDAT_DATA_ROOT:?⛔ ERROR: MDAT_DATA_ROOT is not set}" "${MDAT_RIG_PORTAL_NAME:?⛔ ERROR: MDAT_RIG_PORTAL_NAME is not set}"
MDSC_CMD="rig-portal-key"
sigInput="$( < /dev/stdin )"
SigField(){ ## name -- a text field of the input, empty where it is absent
	printf '%s' "$sigInput" | LC_ALL=C awk -v jsonPath="$1" -v optionalFlag=1 -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsHarnessJsonField.awk" || :
}
case "$1" in
	challenge)
		. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigProof.decl.include" || exit 2
		sigNonce="$( AgentsToolsRigProofChallenge "$2" )" || exit 2
		printf '{"session":"%s","nonce":"%s","rig":"%s"}\n' "$2" "${sigNonce%% *}" "$MDAT_RIG_PORTAL_NAME"
		exit 0
	;;
	verify)
		type AgentsToolsRigProofVerify > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigProof.decl.include" || exit 2
		sigText="$( SigField signature )"
		case "$sigText" in ''|*[!A-Za-z0-9+/=]*) echo "the signature is no base64" >&2 ; exit 1 ;; esac
		sigAnswer="$( { echo '-----BEGIN SSH SIGNATURE-----' ; printf '%s\n' "$sigText" | fold -w 70 ; echo '-----END SSH SIGNATURE-----' ; } \
			| AgentsToolsRigProofVerify "$2" "$( SigField nonce )" "$MDAT_RIG_PORTAL_NAME" "$( SigField fingerprint )" )" || { echo "$sigAnswer" >&2 ; exit 1 ; }
		sigClient="${sigAnswer#ok }" ; sigClient="${sigClient%% *}"
	;;
	check) sigClient="$( SigField credential )" ;;
	*) echo "⛔ ERROR: ${0##*/}: challenge, verify or check" >&2 ; exit 2 ;;
esac
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRigClients.decl.include" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" || exit 2
sigRow="$( AgentsToolsContactsRigClientsFind rig-portal "$sigClient" )" || exit 1
IFS=$'\t' read -r sigKind sigId sigContact sigState sigRest <<< "$sigRow"
[ "$sigState" = "active" ] || { echo "the key is revoked" >&2 ; exit 1 ; }
AgentsToolsContactsRecord rig-portal || exit 2
AgentsToolsContactsRecordPersonRead "$contactsPersons/$sigContact.md" || { echo "the contact is not known" >&2 ; exit 1 ; }
[ "$crSuspended" != yes ] || { echo "the account is suspended" >&2 ; exit 1 ; }
type AgentsToolsContactsKeywordAccess > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsKeywordAccess.decl.include" || exit 2
sigRows="$( set +u ; AgentsToolsContactsKeywordAccess --access-read "$sigContact" )" || exit 2
printf '%s\n' "$sigContact" "$crName" "$crEmail" "$sigId" "$crKeywords" "$sigRows" \
	| LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigJsonEmit.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalPerson.awk"
