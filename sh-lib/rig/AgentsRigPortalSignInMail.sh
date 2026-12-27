#!/usr/bin/env bash
## AgentsRigPortalSignInMail.sh challenge|verify|check <peer id> <provider> -- the sign-in program of the rig portal by a code sent to the address of a contact (AgentsRigPortalApi.py names the contract). Arguments, one JSON object on stdin:
##   challenge {"email"} answers {"request"}, the same for an address nobody holds. verify {"email", "request", "code"} and check, with the person, answer the person. Exit 1 refuses.
## `from-member: ` in MDAT_RIG_PORTAL_PROVIDERS/<provider>.conf names the member whose account sends. A code works once, for 10 minutes and 5 tries, and an address gets 5 an hour. What a sending said is in `<slot>.log`.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}" "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}" "${MDAT_DATA_ROOT:?⛔ ERROR: MDAT_DATA_ROOT is not set}"
MDSC_CMD="rig-portal-mail"
MailRefuse(){ echo "$1" >&2 ; exit 1 ; }
type AgentsToolsRigPortalField > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigPortalField.decl.include" || exit 2
toolInput="$( < /dev/stdin )"
mailAddress="$( AgentsToolsRigPortalField email | tr 'A-Z' 'a-z' )"
case "$mailAddress" in -*|*[!a-z0-9@._%+-]*|*@*@*) MailRefuse "the address has a wrong form" ;; ?*@?*) ;; *) MailRefuse "the address has a wrong form" ;; esac
type AgentsToolsRigPortalAddress > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigPortalAddress.decl.include" || exit 2
mailFolder="$MMDAPP/.local/agents/rig-portal-mail"
mailSlots="$mailFolder/$( printf '%s' "$mailAddress" | openssl dgst -sha256 | sed 's/^.*= *//' )"
case "$1" in
	challenge)
		mailMember=""
		while IFS= read -r mailLine || [ -n "$mailLine" ] ; do
			case "$mailLine" in 'from-member: '*) mailMember="${mailLine#*: }" ;; esac
		done < "${MDAT_RIG_PORTAL_PROVIDERS:?⛔ ERROR: MDAT_RIG_PORTAL_PROVIDERS is not set}/$3.conf" || exit 2
		[ -n "$mailMember" ] || { echo "⛔ ERROR: $3.conf needs from-member" >&2 ; exit 2 ; }
		( umask 077 && mkdir -p "$mailFolder" ) || exit 2
		find "$mailFolder" -type f -mmin +60 -exec rm -f {} +
		mailRequest="$( od -An -v -tx1 -N 16 /dev/urandom | tr -d ' \n' )"
		mailCode="$( od -An -v -tu4 -N 4 /dev/urandom | tr -d ' \n' )"
		printf -v mailCode '%08d' "$(( mailCode % 100000000 ))"
		addressStatus=0
		AgentsToolsRigPortalAddress "$mailAddress" "$3" > /dev/null || addressStatus=$?
		[ "$addressStatus" -le 1 ] || exit 2
		printf '{"request":"%s"}\n' "$mailRequest"
		[ "$addressStatus" = 0 ] || exit 0
		for mailSlot in 1 2 3 4 5 ; do
			## the file is made only where there is none, so two asks at once never share a slot
			( umask 077 && set -C && printf '%s %s %s\n' "$mailRequest" "$mailCode" "$(( $( date +%s ) + 600 ))" > "$mailSlots.$mailSlot" ) 2> /dev/null || continue
			rm -f "$mailSlots.$mailSlot".*
			type AgentsToolsCommsEmail > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/email/AgentsTools.CommsEmail.decl.include" || exit 2
			## apart from this program: the time a sending takes would tell who is known. The mail library reads names that may be unset
			( umask 077 ; set +u ; AgentsToolsCommsEmailSend "$mailMember" "$mailAddress" "Your code for $MDAT_RIG_PORTAL_NAME" > "$mailSlots.$mailSlot.log" 2>&1 \
				<<< "Your code to sign in to the Hub of $MDAT_RIG_PORTAL_NAME is $mailCode."$'\n\n'"It works once, for 10 minutes. If you did not ask for it, do nothing." ) > /dev/null 2>&1 &
			break
		done
	;;
	verify)
		mailRequest="$( AgentsToolsRigPortalField request )" mailCode="$( AgentsToolsRigPortalField code | tr -d ' \t-' )"
		for mailSlot in 1 2 3 4 5 ; do
			{ IFS=' ' read -r slotRequest slotCode slotEnd < "$mailSlots.$mailSlot" ; } 2> /dev/null && [ "$slotRequest" = "$mailRequest" ] || continue
			[ "$slotEnd" -gt "$( date +%s )" ] || MailRefuse "the code is over"
			## each try takes a file of its own, so tries at once are counted too
			for mailTry in 1 2 3 4 5 end ; do
				[ "$mailTry" != "end" ] || MailRefuse "the code had its five tries"
				! ( set -C && : > "$mailSlots.$mailSlot.$mailTry" ) 2> /dev/null || break
			done
			[ "$slotCode" = "$mailCode" ] || MailRefuse "the code is wrong"
			( set -C && : > "$mailSlots.$mailSlot.used" ) 2> /dev/null || MailRefuse "the code was used"
			AgentsToolsRigPortalAddress "$mailAddress" "$3"
			exit
		done
		MailRefuse "no code was asked for with this request"
	;;
	check)
		mailAccount="$( AgentsToolsRigPortalField account )"
		[ -n "$mailAccount" ] || MailRefuse "the person has no account"
		AgentsToolsRigPortalAddress "$mailAddress" "$3" "$mailAccount"
	;;
	*) echo "⛔ ERROR: ${0##*/}: challenge, verify or check" >&2 ; exit 2 ;;
esac
