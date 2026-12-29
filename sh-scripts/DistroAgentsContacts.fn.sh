#!/usr/bin/env bash

##
## DistroAgentsContacts.fn.sh -- Contacts: the people subsystem. A subsystem interface: results are read from it, by agent tools,
## the shell console and shell automation alike. Every member uses it, the coordinator and the client-* members most: they collect a
## contact, check one, escalate about one and record what that contact may ask for. The store is the team data root's `contacts/`, one record
## a person and one an organisation (sh-lib/contacts/AgentsTools.Contacts.exec.include); the records are written by this file and kept by no one by hand.
##   --collect-contact, --collect-organisation   record or fill a contact, or an organisation
##   --find-contact, --all-contacts, --all-organisations, --contact-record   read them
##   --contacted-by, --reach-contact   the two scenarios: being contacted by a contact, and reaching one
##   --collect-rig-client, --revoke-rig-client, --find-rig-client, --all-rig-clients, --rig-client-record   the keys of rig-client workspaces a contact holds
##   --collect-product, --find-product, --all-products   the products of the team: a keyword with a home, which projects attach to in their project.inf
##   --product-cards-refresh, --product-cards, --product-card-read, --product-card-declares   the product cards a Confluence search finds, kept as a cache file, read from it, one card read whole, and the project lines the cards propose
##   --keyword-holders   every contact that holds a keyword with a given start
##   --contact-holders   every contact that holds a tier at the team, a project, a product, a service or a namespace
##   --access-read, --access-why, --access-card, --access-change, --access-giver, --access-holders   what one contact has, tiers, roles, keywords and features, the way one keyword came, what one would change, who may give one, and who has it by whatever way
##   --access-projects, --access-project-read, --access-project-approve, --access-project-drop   what a limited project declares, and the approval of a limited project for its files, without which its access rows and parts do not count
##   --product-items, --product-sessions, --product-inbox   the board items, the sessions and the inbox items that record a scope, through the product map, filtered by product and by the products a contact holds
##   --product-map, --product-backfill   the map of products, projects, contacts and cards; the products that have no record yet, proposed or recorded
##   --rig-client-authorized-keys   the authorized_keys lines of the rig clients that are not revoked, for the SSH carrier of the rig
##   --rig-client-offer, --rig-client-offers, --rig-client-offer-record, --rig-client-offer-stop, --rig-client-sessions   a session offered to a rig client, the offers made, one whole, a stop, and the sessions of the clients
##   --contact-access, --escalate-contact, --allow-contact, --extend-contact-grant   what a contact may ask for, asked of the permission model, and the end of a standing grant
## A contact's access is not stored here: it is read from the permission model, the grants given to `contact:<id>`.
##
## From DistroAgentsTools.fn.sh: --send-contact-digest (sh-lib/harness/AgentsContext.FrontTable.decl.include).
##
## NOTE:
## Designed to be able to run without distro context. Starts console sessions.
##

if [ -z "$MMDAPP" ] ; then
	set -e
	MMDAPP="$( cd "${0%/*}/../../../.." && pwd )"
	export MMDAPP
	echo "$0: Working in: $MMDAPP" >&2
	[ -d "$MMDAPP/.local" ] || ( echo "⛔ ERROR: expecting '.local' directory." >&2 && exit 1 )
fi
## No workspace is a relative path, the tooling tree itself, or a folder of its packages: the tooling writes its stores under
## $MMDAPP/.local, and there they would stand in the source tree.
case "$MMDAPP" in /?*) ;; *) echo "⛔ ERROR: ${0##*/}: MMDAPP is not an absolute workspace path: $MMDAPP" >&2 ; return 1 2> /dev/null || exit 1 ;; esac
case "${MMDAPP%/}/" in "${MDLT_ORIGIN:-/nonexistent}/"|"${MDLT_ORIGIN:-/nonexistent}/myx/"*) echo "⛔ ERROR: ${0##*/}: MMDAPP is inside the tooling tree, so it is no workspace: $MMDAPP" >&2 ; return 1 2> /dev/null || exit 1 ;; esac

## Every child finds the bash this runs in, as DistroAgentsTools.fn.sh does.
case "$BASH" in
	/*/bash)
		command -v bash > /dev/null 2>&1 || { PATH="${PATH:+$PATH:}${BASH%/*}" ; export PATH ; }
		export MDAT_BASH="$BASH"
	;;
esac

## The operations that came here from DistroAgentsTools.fn.sh: every one of them is asked what each name of the table is asked, in AgentsContext.FrontDoor.exec.include.
DistroAgentsContactsMoved(){
	local MDSC_CMD='DistroAgentsContacts' frontDone="" frontRc=0
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
	if [ -z "${agentsCommonFronted:-}" ] ; then . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoor.exec.include" ; else . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontDoorPost.exec.include" ; fi
	[ -z "$frontDone" ] || return "$frontRc"
	case "$1" in

		--send-contact-digest)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.MemberContact.exec.include"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: $1" >&2
			set +e ; return 1
		;;
	esac
}

DistroAgentsContacts(){
	local MDSC_CMD='DistroAgentsContacts' commonRc=0 hoistOperation="" hoistPairs=() hoistRest=()
	## The family's context, here and in this file's arm, for a console that calls this function.
	if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext > /dev/null 2>&1 ; then
		. "${MDLT_ORIGIN:=$MMDAPP/.local}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto
	fi
	## F1.4: a name that came here from DistroAgentsTools.fn.sh runs its operation in the function below.
	type AgentsContextFrontTable > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.FrontTable.decl.include"
	if AgentsContextFrontTable DistroAgentsContacts "$@" ; then
		DistroAgentsContactsMoved "$@"
		return $?
	fi
	## The three help forms, as DistroAgentsTools.fn.sh has them: no word the default syntax (the entry points a reader
	## starts from), --help-syntax the syntax line of every operation of this file, --help the manual.
	case "${1:-}" in
		''|--help|--help-syntax)
			. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/help/Help.DistroAgentsContacts.exec.include"
			return $?
		;;
	esac
	## THE TEAM MEMBER OPTION STANDS ANYWHERE AFTER THE NAME: put after the operation's own words, it is taken as if it stood first. Words after `--` stay as given.
	## A re-call from AgentsToolsCommonOptionsCommonRun has taken the option already, and only a word that is the option itself counts, never one inside a value.
	## Every pair moves, in its order, so AgentsToolsCommonOptionsCommonRun judges a repeat: two different values are refused there.
	## A forwarding operation (--client-operation-run) keeps its words as given: a --team-member among them is its own.
	case "${agentsCommonFronted:-}:$1: ${*:3} " in
		:--client-operation-run:*) ;;
		:*:*" --team-member "*)
			hoistOperation="$1" hoistPairs=() hoistRest=()
			shift
			while [ $# -gt 0 ] ; do
				case "$1" in
					--team-member) hoistPairs+=( --team-member "${2:-}" ) ; shift ; [ $# -eq 0 ] || shift ;;
					--) hoistRest+=( "$@" ) ; break ;;
					*) hoistRest+=( "$1" ) ; shift ;;
				esac
			done
			set -- "$hoistOperation" ${hoistPairs[@]+"${hoistPairs[@]}"} ${hoistRest[@]+"${hoistRest[@]}"}
		;;
	esac
	## The common option set: a run of --team-member, --session-id, --spawn-id, --select-workspace and --tooling-origin after the operation is taken here,
	## and the call is made again under what they resolve (sh-lib/common/AgentsTools.CommonOptions.decl.include).
	case "${agentsCommonFronted:-}:${2:-}" in
		:--team-member|:--session-id|:--spawn-id|:--select-workspace|:--tooling-origin)
			type AgentsToolsCommonOptions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/common/AgentsTools.CommonOptions.decl.include"
			AgentsToolsCommonOptionsCommonRun DistroAgentsContacts DistroAgentsContacts.fn.sh "$@" || commonRc=$?
			return "$commonRc"
		;;
	esac
	## The data root, the skillset root and the bare-name gate, as every operation of the tooling settles them.
	. "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/harness/AgentsContext.UseAgentsTools.exec.include"
	type AgentsToolsContactsCollect > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsCollect.decl.include"
	case "$1" in

		## --id <slug> [--name <text>] [--organisation <slug>] [--role <text>] [--relationship <text>] [--how-to-meet <text>] [--owner yes|no] [--suspended yes|no]
		## [--tier tier-moot|tier-contact|tier-client|tier-admin|tier-owner] [--scope-tier <scope>=<tier>]... [--slack <team>:<id>]... [--slack-handle <team>:@<handle>]... [--slack-conversation <team>:<id>]...
		## [--email <address>]... [--drop <coordinate>]... [--note <text>] [--correct]: a contact recorded, or filled where it is recorded
		## already; the calling member is added to who holds it, and --tier, the human-owner's alone, is the record's tier.
		--collect-contact)
			AgentsToolsContactsCollectContact "$@"
			return $?
		;;

		## --id <slug> [--name <text>] [--domain <text>] [--note <text>] [--correct]: an organisation recorded or filled.
		--collect-organisation)
			AgentsToolsContactsCollect "$@"
			return $?
		;;

		## <value> [--team <scope>] [--reached-by <member>] [--scope <scope>[=<tier>]]: the contacts a value names; rows, rc 1 with none.
		--find-contact)
			type AgentsToolsContactsQuery > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include"
			AgentsToolsContactsQueryFind "$@"
			return $?
		;;

		## [--organisation <slug>] [--reached-by <member>] [--scope <scope>[=<tier>]]: every contact, a row each.
		--all-contacts)
			type AgentsToolsContactsQuery > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include"
			AgentsToolsContactsQuery "$@"
			return $?
		;;

		## Every organisation, a row each.
		--all-organisations)
			type AgentsToolsContactsQuery > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include"
			AgentsToolsContactsQueryAllOrganisations "$@"
			return $?
		;;

		## <id>: the record, whole.
		--contact-record)
			type AgentsToolsContactsQuery > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include"
			AgentsToolsContactsQueryRecord "$@"
			return $?
		;;

		## <value> [--team <scope>]: being contacted. The sender looked up: its record, what it holds, the tier and the next step.
		--contacted-by)
			type AgentsToolsContactsContactedBy > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsContactedBy.decl.include"
			AgentsToolsContactsContactedByNotAddedFresh "$@"
			return $?
		;;

		## <id>: reaching one. Its coordinates by channel, how to meet it, the send lines.
		--reach-contact)
			type AgentsToolsContactsQuery > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsQuery.decl.include"
			AgentsToolsContactsQueryReach "$@"
			return $?
		;;

		## <id> [--tool <tool> --target <target>] [--session-id <id>]: the permission model's answer for a call, or what the contact holds standing.
		--contact-access)
			type AgentsToolsContactsAccess > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include"
			AgentsToolsContactsAccess "$@"
			return $?
		;;

		## <id> --tool <tool> --target <target> --asked <text> [--session-id <id>]: what the contact asks for and holds no access to: the refusal recorded for
		## the contact, and the call that asks the human-owner (RequestPermission) printed.
		--escalate-contact)
			type AgentsToolsContactsAccess > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include"
			AgentsToolsContactsAccessEscalate "$@"
			return $?
		;;

		## <id> --session-id <id> --refusal-id <id> --kind session|contact [--seconds <n>]: a member gives the contact what the member holds (a stub over grant-open, signed by the member).
		--allow-contact)
			type AgentsToolsContactsAccess > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include"
			AgentsToolsContactsAccessAllow "$@"
			return $?
		;;

		## <id> --tool <tool> --target <target> --seconds <n>: the end of the contact's standing grant for that tool and target moves to <n> seconds from now.
		--extend-contact-grant)
			type AgentsToolsContactsAccess > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsAccess.decl.include"
			AgentsToolsContactsAccessExtend "$@"
			return $?
		;;

		## --contact <id> --workspace <text> [--access <text>] [--note <text>], the one public key line on the standard input: a rig-client key registered, the human-owner’s alone.
		--collect-rig-client)
			type AgentsToolsContactsRigClients > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRigClients.decl.include"
			AgentsToolsContactsRigClients "$@"
			return $?
		;;

		## <client-id> [--note <text>]: a rig client revoked, its record kept; the human-owner’s alone.
		--revoke-rig-client)
			type AgentsToolsContactsRigClients > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRigClients.decl.include"
			AgentsToolsContactsRigClientsRevoke "$@"
			return $?
		;;

		## <fingerprint-or-client-id>: the rig clients that value names; rows, rc 1 with none.
		--find-rig-client)
			type AgentsToolsContactsRigClients > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRigClients.decl.include"
			AgentsToolsContactsRigClientsFind "$@"
			return $?
		;;

		## [--contact <id>]: every rig client, a row each.
		--all-rig-clients)
			type AgentsToolsContactsRigClients > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRigClients.decl.include"
			AgentsToolsContactsRigClientsAll "$@"
			return $?
		;;

		## <client-id>: the record, whole.
		--rig-client-record)
			type AgentsToolsContactsRigClients > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRigClients.decl.include"
			AgentsToolsContactsRigClientsRecord "$@"
			return $?
		;;

		## --rig-name <name> [--fingerprint <fingerprint>]: the authorized_keys lines of the rig clients that are not revoked.
		--rig-client-authorized-keys)
			type AgentsToolsContactsRigClients > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsRigClients.decl.include"
			AgentsToolsContactsRigClientsAuthorizedKeys "$@"
			return $?
		;;

		## --client <id> --kind <word> --place <name> --seconds <n> [--answer-seconds <n>], the brief on the standard input: a rig client offered a session on its machine, the human-owner’s alone.
		--rig-client-offer)
			type AgentsToolsRigFlowOffer > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include"
			AgentsToolsRigFlowOffer "$@"
			return $?
		;;

		## [--client <id>]: the offers made to rig clients, a row each, with the state each is in.
		--rig-client-offers)
			type AgentsToolsRigFlowOffers > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include"
			AgentsToolsRigFlowOffers "$@"
			return $?
		;;

		## [--client <id>]: the sessions of the rig’s clients, a row each: the ones the rig started (its offers) and the ones a client announced of its own.
		--rig-client-sessions)
			type AgentsToolsRigFlowSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include"
			AgentsToolsRigFlowSessions "$@"
			return $?
		;;

		## <offer id>: one offer whole, its fields, its states and the text of its handback; the human-owner’s to read.
		--rig-client-offer-record)
			type AgentsToolsRigFlowOfferRecord > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include"
			AgentsToolsRigFlowOfferRecord "$@"
			return $?
		;;

		## <offer id>: the agent started for a granted offer told to stop; the human-owner’s alone.
		--rig-client-offer-stop)
			type AgentsToolsRigFlowOfferStop > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigFlow.decl.include"
			AgentsToolsRigFlowOfferStop "$@"
			return $?
		;;

		## [--contact <id>] [--day <YYYY-MM-DD>]: what the model proxy has cost, a row for each contact, client, provider and UTC day; the human-owner’s to read.
		--rig-client-usage)
			type AgentsToolsRigModelUsage > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/rig/AgentsTools.RigModel.decl.include"
			AgentsToolsRigModelUsage "$@"
			return $?
		;;

		## --id <slug> [--name <text>] [--summary <text>] [--confluence <key>]... [--jira <key>]... [--link <url>]... [--doc <name>]...: a product recorded or changed, the human-owner’s alone.
		--collect-product)
			type AgentsToolsContactsProducts > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProducts.decl.include"
			AgentsToolsContactsProducts "$@"
			return $?
		;;

		## <id>: the row of that product; rc 1 with none.
		--find-product)
			type AgentsToolsContactsProductsFind > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProducts.decl.include"
			AgentsToolsContactsProductsFind "$@"
			return $?
		;;

		## Every product, a row each.
		--all-products)
			type AgentsToolsContactsProductsAll > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProducts.decl.include"
			AgentsToolsContactsProductsAll "$@"
			return $?
		;;

		## The search of the setting MDAT_PRODUCT_CARDS_CQL, once, kept as the cache of product cards, a row a page.
		--product-cards-refresh)
			type AgentsToolsContactsProductCardsRefresh > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductCards.decl.include"
			AgentsToolsContactsProductCardsRefresh "$@"
			return $?
		;;

		## <start>: the keywords that begin with it, each with its contact, a row each.
		--keyword-holders)
			type AgentsToolsContactsKeywordHolders > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsKeywordHolders.decl.include"
			AgentsToolsContactsKeywordHolders "$@"
			return $?
		;;

		## <contact id> [--role role:<id>]: what the contact has. <contact id> <keyword>: the ways the keyword came, and what cut it. One contact id, as a card: both for all of it, and what the projects offer. <contact id> give|take <keyword>: what that would change. <keyword> alone: the tier that may give it, or everyone who has it.
		--access-read|--access-why|--access-card|--access-change|--access-giver|--access-holders)
			type AgentsToolsContactsKeywordAccess > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsKeywordAccess.decl.include"
			AgentsToolsContactsKeywordAccess "$@"
			return $?
		;;

		## [<project> [<digest>]]: the limited projects with the state of their approval, what one declares, one approved for that digest of its files, an approval taken back; the last two are the human-owner’s.
		--access-projects|--access-project-read|--access-project-approve|--access-project-drop)
			type AgentsToolsContactsProjectsSet > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProjectsSet.decl.include"
			AgentsToolsContactsProjectsSet "$@"
			return $?
		;;

		## <tier> [--item <file>] [<scope word>...]: the contacts that hold at least that tier at the team or at any of the scopes, a row each.
		--contact-holders)
			type AgentsToolsContactsHolders > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsHolders.decl.include"
			AgentsToolsContactsHolders "$@"
			return $?
		;;

		## [--product <id>] [--contact <id> [--tier <tier>]] [--board-state <state>]...: the board items with their products and projects, filtered through the product map in one pass.
		--product-items)
			type AgentsToolsContactsProductItems > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include"
			AgentsToolsContactsProductItems "$@"
			return $?
		;;

		## [--product <id>] [--contact <id> [--tier <tier>]]: the sessions that record a scope, through the product map, in one pass over their spawn records.
		--product-sessions)
			type AgentsToolsContactsProductSessions > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include"
			AgentsToolsContactsProductSessions "$@"
			return $?
		;;

		## [--product <id>] [--contact <id> [--tier <tier>]] [--include-processed]: the inbox items of every member that record a scope, through the product map, in one pass.
		--product-inbox)
			type AgentsToolsContactsProductInbox > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include"
			AgentsToolsContactsProductInbox "$@"
			return $?
		;;

		## The product map, TAB rows: the store, the projects in no product, a row a product, then the pairs project and product, product and contact.
		--product-map)
			type AgentsToolsContactsProductMapRead > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include"
			AgentsToolsContactsProductMapRead "$@"
			return $?
		;;

		## [--apply]: the products named by a project, a contact or a card that no record holds, proposed; with --apply, recorded by the human-owner.
		--product-backfill)
			type AgentsToolsContactsProductBackfill > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include"
			AgentsToolsContactsProductBackfill "$@"
			return $?
		;;

		## The cache of product cards, a row a page: id, title, page id, modified, url; rc 1 with none.
		--product-cards)
			type AgentsToolsContactsProductCardsRead > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductCards.decl.include"
			AgentsToolsContactsProductCardsRead "$@"
			return $?
		;;

		## The `Declares: magic-team:product:<id>` lines the cards propose for the source projects of their repositories, as rows; nothing is written.
		--product-card-declares)
			type AgentsToolsContactsProductCardDeclares > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductMap.decl.include"
			AgentsToolsContactsProductCardDeclares "$@"
			return $?
		;;

		## <product id> [--projects]: the card of that product read once from Confluence, its repositories and its whom-to-ask rows, and with --projects the source projects of the repositories.
		--product-card-read)
			type AgentsToolsContactsProductCardRead > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/contacts/AgentsTools.ContactsProductCards.decl.include"
			AgentsToolsContactsProductCardRead "$@"
			return $?
		;;

		*)
			echo "$MDSC_CMD: ⛔ ERROR: invalid option: ${1:-}" >&2
			set +e ; return 1
		;;
	esac
}

## A relative or symlinked path to this very file dispatches too: it is resolved to the real file before the match, and only a path that
## resolves elsewhere is refused. Sourced ($0 differs from BASH_SOURCE[0]), nothing is resolved.
selfPath="$0"
case "$0" in
	*/myx/myx.distro-agents/sh-scripts/*.fn.sh) ;;
	*) [ "${BASH_SOURCE[0]:-}" != "$0" ] || selfPath="$( cd "${0%/*}" 2> /dev/null && pwd -P )/${0##*/}" ;;
esac
case "$selfPath" in
	*/myx/myx.distro-agents/sh-scripts/DistroAgentsContacts.fn.sh)

		set -e

		if [ -z "$MDLT_ORIGIN" ] || ! type AgentsContext > /dev/null 2>&1 ; then
			. "${MDLT_ORIGIN:=${selfPath%/myx/myx.distro-agents/sh-scripts/*}}/myx/myx.distro-agents/sh-lib/harness/AgentsContext.decl.include"
		fi
		AgentsContext --run-from-detect
		AgentsContext --distro-path-auto

		DistroAgentsContacts "$@"
	;;
	*)
		## Executed by an unrecognised path: error. Sourced ($0 differs from BASH_SOURCE[0]): stay silent.
		if [ "${BASH_SOURCE[0]:-}" = "$0" ] ; then
			echo "⛔ ERROR: DistroAgentsContacts.fn.sh: executed as '$0', which this file's own dispatch does not match, so nothing ran. Invoke it by a path ending in /myx/myx.distro-agents/sh-scripts/DistroAgentsContacts.fn.sh." >&2
			exit 1
		fi
	;;
esac
