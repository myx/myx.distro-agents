## AgentsWordingStats.awk -- per model, each arm's result, and whether its difference from the first arm is noise.
## Input, tab separated, one run a line: model scenario arm run mark critPass critTotal normPass normTotal
##   mark is "-" for a clean run, else the word that marks it: capped, markup or error (the run is not the model's whole
##   answer, so it is left out of the score) or cut (a reply was ended where the model wrote results itself, by the same rule for every arm, so the
##   run is scored). For both, the report says what treating them the other way would do to the verdict.
## -v armList="<first> <second> ..."  the first is the baseline each other arm is compared with
## -v iterCount=20000 -v seedValue=1 -v alphaLevel=0.05
##
## A run's score is the share of its checks that passed. The difference is the mean, over the scenarios both arms ran, of
## (arm mean - baseline mean) inside that scenario, so arms are never compared across scenarios. Its p value comes from a
## permutation test that shuffles the arm labels inside each scenario only; the seed is fixed, so a re-run says the same.

BEGIN {
	FS = "\t"
	nArm = split( armList, armName, " " )
	if ( !iterCount ) iterCount = 20000
	if ( !seedValue ) seedValue = 1
	if ( !alphaLevel ) alphaLevel = 0.05
	if ( nArm < 2 ) { print "⛔ ERROR: -v armList names fewer than two arms" ; badFlag = 1 ; exit 1 ; }
}
/^#/ || NF == 0 { next ; }
NF != 9 || $7 + 0 <= 0 || $9 + 0 <= 0 { printf "⛔ ERROR: line %d is not a run: %s\n", NR, $0 ; badFlag = 1 ; next ; }
{
	modelId = $1 ; scenId = $2 ; armId = $3 ; markWord = $5
	if ( !( modelId in seenModel ) ) { seenModel[modelId] = 1 ; modelName[++nModel] = modelId ; }
	if ( !( scenId in seenScen ) ) { seenScen[scenId] = 1 ; scenName[++nScen] = scenId ; }
	totalCount[modelId, armId]++
	runKey = modelId SUBSEP scenId SUBSEP armId
	if ( markWord != "-" ) {
		markedCount[modelId, armId]++ ; markKind[modelId, armId, markWord]++
		if ( !( markWord in seenMark ) ) { seenMark[markWord] = 1 ; markName[++nMark] = markWord ; }
	}
	leftOut = ( markWord != "-" && markWord != "cut" )
	if ( leftOut ) { hasLeftOut[modelId, armId] = 1 ; takeRun( "asFailed", runKey, 0, 0 ) ; next ; }
	if ( markWord == "cut" ) hasCut[modelId, armId] = 1
	else takeRun( "noCut", runKey, $6 / $7, $8 / $9 )
	takeRun( "main", runKey, $6 / $7, $8 / $9 ) ; takeRun( "asFailed", runKey, $6 / $7, $8 / $9 )
	scoreSum["critical", modelId, armId] += $6 / $7 ; scoreSum["normal", modelId, armId] += $8 / $9 ; scoredCount[modelId, armId]++
}

## a run's two scores, kept under one way of counting: main, asFailed (left-out runs as failures) or noCut
function takeRun( countWay, runKey, critValue, numValue,   runAt ) { runAt = ++runCount[countWay, runKey] ; scoreValue[countWay, "critical", runKey, runAt] = critValue ; scoreValue[countWay, "normal", runKey, runAt] = numValue ; }

function absMagnitude( xValue ) { return xValue < 0 ? -xValue : xValue ; }
function permWays( numValue, pickIdx,   runAt, outValue ) { outValue = 1 ; for ( runAt = 1 ; runAt <= pickIdx ; runAt++ ) { outValue = outValue * ( numValue - pickIdx + runAt ) / runAt ; if ( outValue > 1e12 ) return 1e12 ; } return outValue ; }

## the comparison of one arm with the baseline on one metric, under one way of counting the runs
function compareArms( modelId, baseArm, otherArm, metricId, countWay,   scenAt, strataCount, baseKey, otherKey, runAt, secondAt, baseCount, iterAt, poolValue, strataSize, baseSize, shuffleCopy, obsDiff, sumBase, sumAll, permSpace, spreadFlag, valueTotal, hitCount, swapTemp ) {
	obsDiff = 0 ; strataCount = 0 ; permSpace = 1 ; spreadFlag = 0
	for ( scenAt = 1 ; scenAt <= nScen ; scenAt++ ) {
		baseKey = modelId SUBSEP scenName[scenAt] SUBSEP baseArm ; otherKey = modelId SUBSEP scenName[scenAt] SUBSEP otherArm
		baseCount = runCount[countWay, baseKey] + 0 ; secondAt = runCount[countWay, otherKey] + 0
		if ( !baseCount || !secondAt ) continue
		strataCount++ ; strataSize[strataCount] = baseCount + secondAt ; baseSize[strataCount] = baseCount ; permSpace *= permWays( baseCount + secondAt, baseCount ) ; if ( permSpace > 1e12 ) permSpace = 1e12
		sumBase = 0 ; sumAll = 0
		for ( runAt = 1 ; runAt <= baseCount + secondAt ; runAt++ ) {
			valueTotal = runAt <= baseCount ? scoreValue[countWay, metricId, baseKey, runAt] : scoreValue[countWay, metricId, otherKey, runAt - baseCount]
			poolValue[strataCount, runAt] = valueTotal ; sumAll += valueTotal ; if ( runAt <= baseCount ) sumBase += valueTotal
			if ( absMagnitude( valueTotal - poolValue[strataCount, 1] ) > 1e-9 ) spreadFlag = 1
		}
		poolTotal[strataCount] = sumAll
		obsDiff += ( sumAll - sumBase ) / secondAt - sumBase / baseCount
	}
	if ( !strataCount ) { resultMap["diff"] = 0 ; resultMap["p"] = 1 ; resultMap["verdict"] = "no scenario run by both arms" ; return ; }
	obsDiff /= strataCount
	resultMap["diff"] = obsDiff
	## the smallest two sided p this design can reach: above alpha, no result of it could be told from noise
	if ( 2 / permSpace > alphaLevel ) { resultMap["p"] = 1 ; resultMap["verdict"] = "too few runs to tell" ; return ; }
	if ( !spreadFlag || absMagnitude( obsDiff ) < 1e-9 ) { resultMap["p"] = 1 ; resultMap["verdict"] = "no difference" ; return ; }
	srand( seedValue ) ; hitCount = 0
	for ( iterAt = 1 ; iterAt <= iterCount ; iterAt++ ) {
		valueTotal = 0
		for ( scenAt = 1 ; scenAt <= strataCount ; scenAt++ ) {
			baseCount = baseSize[scenAt] ; sumBase = 0
			for ( runAt = 1 ; runAt <= strataSize[scenAt] ; runAt++ ) shuffleCopy[runAt] = poolValue[scenAt, runAt]
			for ( runAt = 1 ; runAt <= baseCount ; runAt++ ) {
				secondAt = runAt + int( rand() * ( strataSize[scenAt] - runAt + 1 ) )
				swapTemp = shuffleCopy[runAt] ; shuffleCopy[runAt] = shuffleCopy[secondAt] ; shuffleCopy[secondAt] = swapTemp
				sumBase += shuffleCopy[runAt]
			}
			valueTotal += ( poolTotal[scenAt] - sumBase ) / ( strataSize[scenAt] - baseCount ) - sumBase / baseCount
		}
		if ( absMagnitude( valueTotal / strataCount ) >= absMagnitude( obsDiff ) - 1e-9 ) hitCount++
	}
	resultMap["p"] = ( hitCount + 1 ) / ( iterCount + 1 )
	resultMap["verdict"] = resultMap["p"] < alphaLevel ? otherArm ( obsDiff > 0 ? " better" : " worse" ) : "noise"
}

function otherWay( modelId, baseArm, otherArm, metricId, countWay, wordsText, verdictText ) {
	compareArms( modelId, baseArm, otherArm, metricId, countWay )
	if ( resultMap["verdict"] != verdictText ) printf "  MARKED: %s %s: %s the verdict changes to \"%s\"\n", metricId, otherArm, wordsText, resultMap["verdict"]
	else printf "  MARKED: %s %s: %s the verdict stays \"%s\"\n", metricId, otherArm, wordsText, verdictText
}

END {
	if ( badFlag ) exit 1
	if ( !nModel ) { print "⛔ ERROR: no run to compare" ; exit 1 ; }
	metricName[1] = "critical" ; metricName[2] = "normal"
	for ( modelAt = 1 ; modelAt <= nModel ; modelAt++ ) {
		modelId = modelName[modelAt]
		printf "MODEL %s\n", modelId
		for ( armAt = 1 ; armAt <= nArm ; armAt++ ) {
			armId = armName[armAt] ; kindText = ""
			for ( pickIdx = 1 ; pickIdx <= nMark ; pickIdx++ ) if ( markKind[modelId, armId, markName[pickIdx]] ) kindText = kindText ( kindText == "" ? "" : ", " ) markName[pickIdx] " " markKind[modelId, armId, markName[pickIdx]]
			printf "  arm %s runs=%d scored=%d marked=%d%s", armId, totalCount[modelId, armId], scoredCount[modelId, armId], markedCount[modelId, armId], ( kindText == "" ? "" : " (" kindText ")" )
			if ( scoredCount[modelId, armId] ) printf " critical=%.3f normal=%.3f \n", scoreSum["critical", modelId, armId] / scoredCount[modelId, armId], scoreSum["normal", modelId, armId] / scoredCount[modelId, armId]
			else printf " no clean run \n"
			for ( scenAt = 1 ; scenAt <= nScen ; scenAt++ ) {
				runKey = modelId SUBSEP scenName[scenAt] SUBSEP armId ; gotCount = runCount["main", runKey] + 0 ; if ( !gotCount ) continue
				critValue = 0 ; numValue = 0 ; for ( runAt = 1 ; runAt <= gotCount ; runAt++ ) { critValue += scoreValue["main", "critical", runKey, runAt] ; numValue += scoreValue["main", "normal", runKey, runAt] ; }
				printf "    %s runs=%d critical=%.3f normal=%.3f\n", scenName[scenAt], gotCount, critValue / gotCount, numValue / gotCount
			}
		}
		for ( xValue = 1 ; xValue <= 2 ; xValue++ ) {
			for ( armAt = 2 ; armAt <= nArm ; armAt++ ) {
				metricId = metricName[xValue] ; armId = armName[armAt]
				compareArms( modelId, armName[1], armId, metricId, "main" )
				verdictText = resultMap["verdict"]
				printf "  %s %s against %s: difference=%+.3f p=%.4f -> %s\n", metricId, armId, armName[1], resultMap["diff"], resultMap["p"], verdictText
				if ( hasLeftOut[modelId, armId] || hasLeftOut[modelId, armName[1]] ) otherWay( modelId, armName[1], armId, metricId, "asFailed", "with left-out runs counted as failures", verdictText )
				if ( hasCut[modelId, armId] || hasCut[modelId, armName[1]] ) otherWay( modelId, armName[1], armId, metricId, "noCut", "with cut runs left out", verdictText )
			}
		}
	}
}
