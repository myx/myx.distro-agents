## AgentsRigPortalKeys.awk -- the rows of `--all-rig-clients` as the frame `account-keys` of the rig portal. KEYS_USED in the environment is the id of the key in use.
## Use as `LC_ALL=C awk -F'\t' -f AgentsRigJsonEmit.awk -f AgentsRigPortalKeys.awk`.
BEGIN { printf "{\"command\":\"account-keys\",\"arguments\":{\"keys\":[" ; }
$1 == "rig-client" {
	printf "%s{\"id\":\"", ( keyCount++ ? "," : "" ) ; emitText( $2 )
	printf "\",\"name\":\"" ; emitText( $6 )
	printf "\",\"state\":\"" ; emitText( $4 )
	printf "\",\"fingerprint\":\"" ; emitText( $5 )
	printf "\",\"isUsed\":%s}", ( $2 == ENVIRON["KEYS_USED"] ? "true" : "false" )
}
END { print "]}}" ; }
