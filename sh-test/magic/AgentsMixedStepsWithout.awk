#!/usr/bin/env awk

# Takes a routine file, with wantText set by -v to a `# ` heading line and skipName to a step name. Prints the step names under that heading as AgentsMixedHeadingSteps.awk does,
# leaving out the skipped step and every heading nested under it.

/^# / { onFlag = ( $0 == wantText ) ; skippingFlag = 0 ; next ; }

onFlag && /^##+ / {
	stepName = $0 ; levelNumber = match( $0, /[^#]/ ) - 1 ; sub( /^#+ /, "", stepName ) ;
	if ( skippingFlag && levelNumber <= skipLevel ) { skippingFlag = 0 ; }
	if ( stepName == skipName ) { skippingFlag = 1 ; skipLevel = levelNumber ; }
	if ( ! skippingFlag ) { printf "%s%s", sepText, stepName ; sepText = " " ; }
}
