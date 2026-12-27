#!/usr/bin/env bash
## manager-screen.tools-part.sh <call> <tier held> -- the program of a made-up part, for the checks of `Tools` in the console: each call answers other kinds of block, one answers what is no list of blocks, and one refuses.
partInput="$( < /dev/stdin )"
case "$1" in
	home) printf '%s' '{"blocks":[{"kind":"table","title":"Gauges of the hall","columns":["Gauge",{"name":"read","label":"Read at","kind":"moment"},{"name":"secret","hidden":true},{"name":"size","label":"Size","kind":"bytes"}],"rows":[["north",{"time":1790000000},"unseen-cell",2048],{"cells":{"Gauge":"south","size":512},"menu":[{"name":"Empty it","call":"set","values":{"level":"low"}}]}]}]}' ;;
	facts) printf '%s' '{"blocks":[{"kind":"message","level":"warn","text":"The north gauge is old.","detail":"It was made long ago."},{"kind":"record","title":"North","fields":[["State","open"],{"name":"load","label":"Load","kind":"period"},{"name":"key","hidden":true,"value":"unseen-field"},{"name":"side","label":"Side","kind":"choice","value":"n","options":[{"id":"n","name":"Hall side"}]}],"values":{"load":3700}},{"kind":"figures","items":[{"name":"Gauges","value":2,"note":"of three","state":"running"}]},{"kind":"dial","text":"A dial reads seven."},{"kind":"record"},{"kind":"text","text":"After the broken one."}]}' ;;
	views) printf '%s' '{"blocks":[{"kind":"chart","title":"Reads of the days","items":[{"name":"mon","value":0.5},{"name":"tue","value":1,"label":"one"}]},{"kind":"markdown","text":"Read the **manual** first."},{"kind":"select","options":[{"name":"Older reads","block":{"kind":"text","text":"Nothing older."}}]},{"kind":"form","name":"Set a gauge","call":"set"},{"kind":"menu","items":[{"name":"Start again","call":"set"}]}]}' ;;
	odd) printf '%s' '{"blocks":7}' ;;
	*) printf '%s' '{"blocks":[{"kind":"text","text":"' "$1" '"}]}' ;;
esac
