#!/usr/bin/env bash
## AgentsRigPortalConsolePerson.sh check - console -- the console program of the rig portal (AgentsRigPortalApi.py names the contract): {"account": <login account>} on stdin, and the person as JSON on stdout.
## The person is the one contact that the keyword `login:<login account>` names. Exit 1 refuses.
[ -z "${LC_ALL:-}" ] || { LANG="$LC_ALL" ; export LANG ; unset LC_ALL ; } ; LC_COLLATE=C ; export LC_COLLATE
set -u
: "${MMDAPP:?⛔ ERROR: MMDAPP is not set}" "${MDLT_ORIGIN:?⛔ ERROR: MDLT_ORIGIN is not set}" "${MDAT_DATA_ROOT:?⛔ ERROR: MDAT_DATA_ROOT is not set}"
MDSC_CMD="rig-portal-console"
. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigPortalField.decl.include" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ConsoleContact.decl.include" \
	&& . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRecord.decl.include" && . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsKeywordAccess.decl.include" || exit 2
toolInput="$( < /dev/stdin )"
loginAccount="$( AgentsToolsRigPortalField account )"
case "$loginAccount" in ''|*[!A-Za-z0-9._-]*) echo "the account has a wrong form" >&2 ; exit 1 ;; esac
## these read names that may be unset
set +u
loginContact="$( AgentsToolsConsoleContact "$loginAccount" )" || exit 2
[ -n "$loginContact" ] || { echo "no contact is named for the account $loginAccount" >&2 ; exit 1 ; }
AgentsToolsContactsRecord rig-portal || exit 2
AgentsToolsContactsRecordPersonRead "$contactsPersons/$loginContact.md" || { echo "the contact is not known" >&2 ; exit 1 ; }
loginAccess="$( AgentsToolsContactsKeywordAccess --access-read "$loginContact" )" || exit 2
printf '%s\n' "$loginContact" "$crName" "$crEmail" "$loginAccount" "$crKeywords" "$loginAccess" \
	| LC_ALL=C awk -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigJsonEmit.awk" -f "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsRigPortalPerson.awk"
