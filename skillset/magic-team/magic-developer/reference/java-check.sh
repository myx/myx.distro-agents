#!/usr/bin/env bash
# java-check.sh — mechanical checks for magic-developer/reference/java.md rules.
# Usage: java-check.sh <file.java> ...   (any number of files)
# Prints one line per finding: path:line: rule-id: text
# Exits 1 when any finding was printed, 0 when none.
# bash 3.2 compatible. The awk used must be a full POSIX awk (gawk, mawk or
# nawk): BSD awk on macOS silently fails on alternation, bracket groups and
# anchored groups, so every rule here is proven red on a bad file first.
# One pass per rule, one awk invocation over all files.

if [ $# -eq 0 ]; then
	echo "usage: java-check.sh <file.java> ..." >&2
	exit 2
fi

findings=0

run() {
	script="$1"
	shift
	out=$(awk "$script" "$@" 2>/dev/null)
	if [ -n "$out" ]; then
		printf '%s\n' "$out"
		findings=1
	fi
}

# java-empty-block: every empty block holds the one comment line "// empty".
# An empty block opens on a line ending in "{" and closes on a line that is
# only "}", with nothing but blanks and comments between.
run '
{
	trim = $0
	gsub(/^[ \t]+/, "", trim)
	gsub(/[ \t]+$/, "", trim)
	if (inblock) {
		if (trim == "}") {
			inblock = 0
			if (blank > 0)
				print FILENAME ":" openline ": java-empty-block: blank line between the braces of a body"
			else if (ncomment == 0)
				print FILENAME ":" openline ": java-empty-block: empty block with no comment"
			else if (ncomment == 1 && ctext != "// empty")
				print FILENAME ":" openline ": java-empty-block: empty block comment is not \"// empty\": " ctext
			else if (ncomment > 1)
				print FILENAME ":" openline ": java-empty-block: empty block holds " ncomment " comment lines, not one"
		} else if (trim == "") {
			blank++
		} else if (trim ~ /^\/\// || trim ~ /^\/\*/ || trim ~ /^\*/) {
			ncomment++
			if (ncomment == 1) ctext = trim
		} else {
			inblock = 0
		}
	} else if ($0 ~ /\{$/) {
		inblock = 1
		openline = FNR
		blank = 0
		ncomment = 0
		ctext = ""
	}
}
' "$@"

# java-no-var: "var" is never used for local inference. Only statement-initial
# var counts; string literals and prose mentioning var are not declarations.
run '
{
	if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) {
		cond1 = $0 ~ /^[ \t]*var[ \t]+[A-Za-z_]/
		cond2 = $0 ~ /\{[ \t]*var[ \t]+/
		cond3 = $0 ~ /;[ \t]*var[ \t]+/
		cond4 = $0 ~ /\([ \t]*var[ \t]+/
		if (cond1 || cond2 || cond3 || cond4)
			print FILENAME ":" FNR ": java-no-var: no var, declare the type"
	}
}
' "$@"

# java-no-stream: no java.util.stream use, ".stream()" and a java.util.stream
# import never appear.
run '
{
	trim = $0
	gsub(/^[ \t]+/, "", trim)
	cond1 = index($0, ".stream()") > 0
	cond2 = $0 ~ /^import[ \t]+java\.util\.stream\./
	cond3 = trim !~ /^\*/ && trim !~ /^\/\// && trim !~ /^\/\*\*/
	if ((cond1 || cond2) && cond3)
		print FILENAME ":" FNR ": java-no-stream: no streams, use a plain loop"
}
' "$@"

# java-no-optional: Optional is never used.
run '
{
	if ($0 ~ /(^|[^A-Za-z._])Optional[ \t.<]/ && $0 !~ /^[ \t]*(\*|\/\/|\/\*)/)
		print FILENAME ":" FNR ": java-no-optional: no Optional, use null checks"
}
' "$@"

# java-no-lambda: no lambda arrow on a code line.
# Comment lines and string literals holding "->" are excluded; the six real
# lambdas this check catches were proven red on them by hand.
run '
{
	trim = $0
	gsub(/^[ \t]+/, "", trim)
	cond1 = index($0, "->") > 0
	cond2 = trim !~ /^\*/ && trim !~ /^\/\// && trim !~ /^\/\*\*/
	cond3 = $0 !~ /"[^"]*->/
	cond4 = $0 !~ /"\\t/
	if (cond1 && cond2 && cond3 && cond4)
		print FILENAME ":" FNR ": java-no-lambda: no lambda, write the class or loop"
}
' "$@"

# java-no-wildcard-import: no "import x.y.*".
run '
{
	if ($0 ~ /^import[ \t]+[A-Za-z0-9_.]+\.\*/)
		print FILENAME ":" FNR ": java-no-wildcard-import: no wildcard import"
}
' "$@"

# java-no-trailing-whitespace: no line ends with space or tab.
run '
{
	if ($0 ~ /[ \t]+$/)
		print FILENAME ":" FNR ": java-no-trailing-whitespace: trailing whitespace"
}
' "$@"

# java-no-crlf: no line ends with a carriage return.
run '
{
	if ($0 ~ /\r$/)
		print FILENAME ":" FNR ": java-no-crlf: CRLF line ending, use LF"
}
' "$@"

# java-no-class-forname: Class.forName stays at the framework edge.
run '
{
	if ($0 ~ /Class\.forName\(/ && $0 !~ /^[ \t]*(\*|\/\/|\/\*)/)
		print FILENAME ":" FNR ": java-no-class-forname: reflection at the edge only"
}
' "$@"

# java-no-read-all-bytes: never read a whole input into memory.
run '
{
	if (index($0, "readAllBytes(") > 0 && $0 !~ /^[ \t]*(\*|\/\/|\/\*)/)
		print FILENAME ":" FNR ": java-no-read-all-bytes: bounded buffers, never read-all"
	if (index($0, "readAllLines(") > 0 && $0 !~ /^[ \t]*(\*|\/\/|\/\*)/)
		print FILENAME ":" FNR ": java-no-read-all-bytes: bounded buffers, never read-all"
}
' "$@"

# java-no-objects-helper: no Objects.* helper calls, this code has none.
run '
{
	if ($0 ~ /(^|[^A-Za-z_])Objects\./ && $0 !~ /^[ \t]*(\*|\/\/|\/\*)/)
		print FILENAME ":" FNR ": java-no-objects-helper: this code has no Objects helpers"
}
' "$@"

# java-no-throwable-catch: never catch Throwable, final Throwable included; catch
# the specific exception.
run '
{
	if ($0 !~ /^[ \t]*(\*|\/\/|\/\*)/) {
		cond1 = $0 ~ /catch[ \t]*\([ \t]*Throwable/
		cond2 = $0 ~ /catch[ \t]*\([ \t]*final[ \t]+Throwable/
		if (cond1 || cond2)
			print FILENAME ":" FNR ": java-no-throwable-catch: catch the specific exception, not Throwable"
	}
}
' "$@"

# java-k-r-braces: K&R braces; else and catch stay on the closing brace line.
run '
{
	trim = $0
	gsub(/^[ \t]+/, "", trim)
	cond1 = trim ~ /^else/
	cond2 = trim ~ /^catch/
	cond3 = trim !~ /^\*/ && trim !~ /^\/\// && trim !~ /^\/\*\*/
	if ((cond1 || cond2) && cond3)
		print FILENAME ":" FNR ": java-k-r-braces: else and catch stay on the closing brace line"
}
' "$@"

if [ "$findings" -ne 0 ]; then
	exit 1
fi
exit 0
