# Takes notebook JSON; gives each cell's number, type and source, then its outputs as text; an image is named, not shown.
def flat: if type == "array" then join("") else . end ;
.cells | to_entries[]
| "--- cell \(.key + 1): \(.value.cell_type // "unknown") ---",
	(.value.source // "" | flat),
	(.value.outputs // [] | .[]
		| "--- output: \(.output_type // "unknown") ---",
		(if .text then (.text | flat) elif .data["text/plain"] then (.data["text/plain"] | flat) else (.traceback // [] | join("\n")) end),
		(.data // {} | keys[] | select(startswith("image/")) | "[image output: \(.), not shown]"))
