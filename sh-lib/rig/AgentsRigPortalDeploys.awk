## AgentsRigPortalDeploys.awk -- the rows of LocalTools.ManagerDeploy.include as a frame of the rig portal. With no DEPLOY_NAME the rows of its target list, `deploy-projects` {entries: [{name, targets, last}]}, where `last` {way, state, at, by} stands for a project that was deployed from here. With one, those of the read of that project, `deploy-facts` {name, plan, compare, commit, hosts, folders, steps, settings, scripts, runs, keys, requires, changes, files, uningested, uncommitted}, each group in the order of its rows and empty where it has none, as the plan, `compare` and `commit` are with no host. The place of a key comes only where the key is missing.
## Use as `LC_ALL=C awk -f AgentsRigJsonEmit.awk -f AgentsRigPortalDeploys.awk`, with DEPLOY_NAME in the environment.
BEGIN {
	FS = "\t" ; isRead = ENVIRON["DEPLOY_NAME"] != ""
	groupCount = split( "hosts folders steps settings scripts runs keys requires changes files uningested uncommitted", groupNames, " " )
	## the kind of a row: its group, and the names of its fields
	rowGroup["deploy-host"] = 1 ; rowFields["deploy-host"] = "target"
	rowGroup["deploy-folder"] = 2 ; rowFields["deploy-folder"] = "folder place by"
	rowGroup["deploy-step"] = 3 ; rowFields["deploy-step"] = "script by"
	rowGroup["deploy-setting"] = 4 ; rowFields["deploy-setting"] = "name does by"
	rowGroup["deploy-script"] = 5 ; rowFields["deploy-script"] = "kind made"
	rowGroup["deploy-run"] = 6 ; rowFields["deploy-run"] = "task way state at by"
	rowGroup["deploy-key"] = 7 ; rowFields["deploy-key"] = "target state where"
	rowGroup["deploy-require"] = 8 ; rowFields["deploy-require"] = "name"
	rowGroup["deploy-change"] = 9 ; rowFields["deploy-change"] = "change kind what"
	rowGroup["deploy-file"] = 10 ; rowFields["deploy-file"] = "change path"
	rowGroup["deploy-not-ingested"] = 11 ; rowFields["deploy-not-ingested"] = "file"
	rowGroup["deploy-uncommitted"] = 12 ; rowFields["deploy-uncommitted"] = "change path"
}
$1 == "deploy-target" { if ( ! targetCount[$2]++ ) { projectNames[++projectCount] = $2 ; } next ; }
$1 == "deploy-last" { lastDeploy[$2] = $0 ; next ; }
$1 == "deploy-plan" { planDigest = $2 ; next ; }
$1 == "deploy-compare" { compareState = $2 ; next ; }
$1 == "deploy-commit" { commitState = $2 ; next ; }
$1 == "deploy-key" && $3 == "found" { $0 = $1 FS $2 FS $3 FS ; }
$1 in rowGroup { groupRows[rowGroup[$1], ++rowCount[rowGroup[$1]]] = $0 ; }
END {
	if ( ! isRead ) {
		printf "{\"command\":\"deploy-projects\",\"arguments\":{\"entries\":["
		for ( rowAt = 1 ; rowAt <= projectCount ; rowAt++ ) {
			printf "%s{\"name\":\"", ( rowAt > 1 ? "," : "" ) ; emitText( projectNames[rowAt] )
			printf "\",\"targets\":%d", targetCount[projectNames[rowAt]]
			if ( projectNames[rowAt] in lastDeploy ) {
				split( lastDeploy[projectNames[rowAt]], rowValues, "\t" )
				printf ",\"last\":{\"way\":\"" ; emitText( rowValues[3] ) ; printf "\",\"state\":\"" ; emitText( rowValues[4] )
				printf "\",\"at\":%d,\"by\":\"", rowValues[5] ; emitText( rowValues[6] ) ; printf "\"}"
			}
			printf "}"
		}
		print "]}}"
		exit
	}
	printf "{\"command\":\"deploy-facts\",\"arguments\":{\"name\":\"" ; emitText( ENVIRON["DEPLOY_NAME"] ) ; printf "\",\"plan\":\"" ; emitText( planDigest ) ; printf "\",\"compare\":\"" ; emitText( compareState ) ; printf "\",\"commit\":\"" ; emitText( commitState ) ; printf "\""
	for ( groupAt = 1 ; groupAt <= groupCount ; groupAt++ ) {
		printf ",\"%s\":[", groupNames[groupAt]
		for ( rowAt = 1 ; rowAt <= rowCount[groupAt] ; rowAt++ ) {
			split( groupRows[groupAt, rowAt], rowValues, "\t" )
			fieldCount = split( rowFields[rowValues[1]], fieldNames, " " )
			printf "%s{", ( rowAt > 1 ? "," : "" )
			for ( fieldAt = 1 ; fieldAt <= fieldCount ; fieldAt++ ) {
				printf "%s\"%s\":", ( fieldAt > 1 ? "," : "" ), fieldNames[fieldAt]
				if ( fieldNames[fieldAt] == "made" || fieldNames[fieldAt] == "at" ) { printf "%d", rowValues[fieldAt + 1] ; continue ; }
				printf "\"" ; emitText( rowValues[fieldAt + 1] ) ; printf "\""
			}
			printf "}"
		}
		printf "]"
	}
	print "}}"
}
