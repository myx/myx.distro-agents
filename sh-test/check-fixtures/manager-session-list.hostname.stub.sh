#!/bin/sh
## The rig's `hostname`: `-s` by hostname.real, `-f` as hostname.mode beside its folder says, counted in hostname.asked, a bare call hostname.plain.
rigHostnameDir="${0%/*}/.."
case "$*" in
	-s) exec "${0%/*}/hostname.real" -s ;;
	-f)
		echo asked >> "$rigHostnameDir/hostname.asked"
		case "$( cat "$rigHostnameDir/hostname.mode" 2> /dev/null )" in
			unresolved) echo "hostname: nodename nor servname provided, or not known" >&2 ; exit 1 ;;
			localhost) echo localhost ; exit 0 ;;
			slow)
				trap 'echo ended >> "$rigHostnameDir/hostname.ended" ; exit 143' TERM
				rigHostnameTurns=0
				while [ ! -e "$rigHostnameDir/hostname.release" ] && [ "$rigHostnameTurns" -lt 300 ] ; do sleep 0.1 ; rigHostnameTurns=$(( rigHostnameTurns + 1 )) ; done
				echo slow.rig.invalid ; exit 0
			;;
		esac
		echo "$( "${0%/*}/hostname.real" -s ).rig.invalid" ; exit 0
	;;
	'')
		[ ! -f "$rigHostnameDir/hostname.plain" ] || { cat "$rigHostnameDir/hostname.plain" ; exit 0 ; }
		exec "${0%/*}/hostname.real" -s
	;;
esac
exit 1
