## AgentsWordingStats.awk -- per model, each arm's result, and whether its difference from the first arm is noise.
## Input, tab separated, one run a line: model scenario arm run mark critPass critTotal normPass normTotal
##   mark is "-" for a clean run, else the word that marks it: capped, markup or error (the run is not the model's whole
##   answer, so it is left out of the score) or cut (a reply was ended where the model wrote results itself, by the same rule for every arm, so the
##   run is scored). For both, the report says what treating them the other way would do to the verdict.
## -v arms="<first> <second> ..."  the first is the baseline each other arm is compared with
## -v iters=20000 -v seed=1 -v alpha=0.05
##
## A run's score is the share of its checks that passed. The difference is the mean, over the scenarios both arms ran, of
## (arm mean - baseline mean) inside that scenario, so arms are never compared across scenarios. Its p value comes from a
## permutation test that shuffles the arm labels inside each scenario only; the seed is fixed, so a re-run says the same.

BEGIN {
	FS = "\t"
	nArm = split( arms, armName, " " )
	if ( !iters ) iters = 20000
	if ( !seed ) seed = 1
	if ( !alpha ) alpha = 0.05
	if ( nArm < 2 ) { print "⛔ ERROR: -v arms names fewer than two arms" ; bad = 1 ; exit 1 ; }
}
/^#/ || NF == 0 { next ; }
NF != 9 || $7 + 0 <= 0 || $9 + 0 <= 0 { printf "⛔ ERROR: line %d is not a run: %s\n", NR, $0 ; bad = 1 ; next ; }
{
	model = $1 ; scen = $2 ; arm = $3 ; mark = $5
	if ( !( model in seenModel ) ) { seenModel[model] = 1 ; modelName[++nModel] = model ; }
	if ( !( scen in seenScen ) ) { seenScen[scen] = 1 ; scenName[++nScen] = scen ; }
	total[model, arm]++
	key = model SUBSEP scen SUBSEP arm
	if ( mark != "-" ) {
		marked[model, arm]++ ; markKind[model, arm, mark]++
		if ( !( mark in seenMark ) ) { seenMark[mark] = 1 ; markName[++nMark] = mark ; }
	}
	leftOut = ( mark != "-" && mark != "cut" )
	if ( leftOut ) { hasLeftOut[model, arm] = 1 ; take( "asFailed", key, 0, 0 ) ; next ; }
	if ( mark == "cut" ) hasCut[model, arm] = 1
	else take( "noCut", key, $6 / $7, $8 / $9 )
	take( "main", key, $6 / $7, $8 / $9 ) ; take( "asFailed", key, $6 / $7, $8 / $9 )
	sum["critical", model, arm] += $6 / $7 ; sum["normal", model, arm] += $8 / $9 ; scored[model, arm]++
}

## a run's two scores, kept under one way of counting: main, asFailed (left-out runs as failures) or noCut
function take( way, key, c, n,   i ) { i = ++count[way, key] ; value[way, "critical", key, i] = c ; value[way, "normal", key, i] = n ; }

function magnitude( x ) { return x < 0 ? -x : x ; }
function ways( n, k,   i, out ) { out = 1 ; for ( i = 1 ; i <= k ; i++ ) { out = out * ( n - k + i ) / i ; if ( out > 1e12 ) return 1e12 ; } return out ; }

## the comparison of one arm with the baseline on one metric, under one way of counting the runs
function compare( model, base, other, metric, way,   s, strata, kb, ko, i, j, m, it, pool, size, baseSize, at, obs, sumBase, sumAll, space, spread, t, hits, tmp ) {
	obs = 0 ; strata = 0 ; space = 1 ; spread = 0
	for ( s = 1 ; s <= nScen ; s++ ) {
		kb = model SUBSEP scenName[s] SUBSEP base ; ko = model SUBSEP scenName[s] SUBSEP other
		m = count[way, kb] + 0 ; j = count[way, ko] + 0
		if ( !m || !j ) continue
		strata++ ; size[strata] = m + j ; baseSize[strata] = m ; space *= ways( m + j, m ) ; if ( space > 1e12 ) space = 1e12
		sumBase = 0 ; sumAll = 0
		for ( i = 1 ; i <= m + j ; i++ ) {
			t = i <= m ? value[way, metric, kb, i] : value[way, metric, ko, i - m]
			pool[strata, i] = t ; sumAll += t ; if ( i <= m ) sumBase += t
			if ( magnitude( t - pool[strata, 1] ) > 1e-9 ) spread = 1
		}
		total_[strata] = sumAll
		obs += ( sumAll - sumBase ) / j - sumBase / m
	}
	if ( !strata ) { result["diff"] = 0 ; result["p"] = 1 ; result["verdict"] = "no scenario run by both arms" ; return ; }
	obs /= strata
	result["diff"] = obs
	## the smallest two sided p this design can reach: above alpha, no result of it could be told from noise
	if ( 2 / space > alpha ) { result["p"] = 1 ; result["verdict"] = "too few runs to tell" ; return ; }
	if ( !spread || magnitude( obs ) < 1e-9 ) { result["p"] = 1 ; result["verdict"] = "no difference" ; return ; }
	srand( seed ) ; hits = 0
	for ( it = 1 ; it <= iters ; it++ ) {
		t = 0
		for ( s = 1 ; s <= strata ; s++ ) {
			m = baseSize[s] ; sumBase = 0
			for ( i = 1 ; i <= size[s] ; i++ ) at[i] = pool[s, i]
			for ( i = 1 ; i <= m ; i++ ) {
				j = i + int( rand() * ( size[s] - i + 1 ) )
				tmp = at[i] ; at[i] = at[j] ; at[j] = tmp
				sumBase += at[i]
			}
			t += ( total_[s] - sumBase ) / ( size[s] - m ) - sumBase / m
		}
		if ( magnitude( t / strata ) >= magnitude( obs ) - 1e-9 ) hits++
	}
	result["p"] = ( hits + 1 ) / ( iters + 1 )
	result["verdict"] = result["p"] < alpha ? other ( obs > 0 ? " better" : " worse" ) : "noise"
}

function otherWay( model, base, other, metric, way, words, verdict ) {
	compare( model, base, other, metric, way )
	if ( result["verdict"] != verdict ) printf "  MARKED: %s %s: %s the verdict changes to \"%s\"\n", metric, other, words, result["verdict"]
	else printf "  MARKED: %s %s: %s the verdict stays \"%s\"\n", metric, other, words, verdict
}

END {
	if ( bad ) exit 1
	if ( !nModel ) { print "⛔ ERROR: no run to compare" ; exit 1 ; }
	metricName[1] = "critical" ; metricName[2] = "normal"
	for ( mi = 1 ; mi <= nModel ; mi++ ) {
		model = modelName[mi]
		printf "MODEL %s\n", model
		for ( a = 1 ; a <= nArm ; a++ ) {
			arm = armName[a] ; kinds = ""
			for ( k = 1 ; k <= nMark ; k++ ) if ( markKind[model, arm, markName[k]] ) kinds = kinds ( kinds == "" ? "" : ", " ) markName[k] " " markKind[model, arm, markName[k]]
			printf "  arm %s runs=%d scored=%d marked=%d%s", arm, total[model, arm], scored[model, arm], marked[model, arm], ( kinds == "" ? "" : " (" kinds ")" )
			if ( scored[model, arm] ) printf " critical=%.3f normal=%.3f \n", sum["critical", model, arm] / scored[model, arm], sum["normal", model, arm] / scored[model, arm]
			else printf " no clean run \n"
			for ( s = 1 ; s <= nScen ; s++ ) {
				key = model SUBSEP scenName[s] SUBSEP arm ; got = count["main", key] + 0 ; if ( !got ) continue
				c = 0 ; n = 0 ; for ( i = 1 ; i <= got ; i++ ) { c += value["main", "critical", key, i] ; n += value["main", "normal", key, i] ; }
				printf "    %s runs=%d critical=%.3f normal=%.3f\n", scenName[s], got, c / got, n / got
			}
		}
		for ( x = 1 ; x <= 2 ; x++ ) {
			for ( a = 2 ; a <= nArm ; a++ ) {
				metric = metricName[x] ; arm = armName[a]
				compare( model, armName[1], arm, metric, "main" )
				verdict = result["verdict"]
				printf "  %s %s against %s: difference=%+.3f p=%.4f -> %s\n", metric, arm, armName[1], result["diff"], result["p"], verdict
				if ( hasLeftOut[model, arm] || hasLeftOut[model, armName[1]] ) otherWay( model, armName[1], arm, metric, "asFailed", "with left-out runs counted as failures", verdict )
				if ( hasCut[model, arm] || hasCut[model, armName[1]] ) otherWay( model, armName[1], arm, metric, "noCut", "with cut runs left out", verdict )
			}
		}
	}
}
