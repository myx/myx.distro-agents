# AgentsContactsTierAskOpen.awk -- the question files, read once: prints the id (the file name without .md) of the first file that stands reply-pending for one contact's tier.
# Takes the question files as arguments, in the order they are to be read, and the wanted values through the environment: askOf (request-of), askScope (request-scope, may be empty), askWhat (request-what).
# A field is the first line of the file's front matter, the lines between its first two `---` lines, that starts `<name>: `. Prints nothing where no file matches.
function fileMatches() {
	return fileSeen["status"] == "reply-pending" && fileSeen["request-of"] == ENVIRON["askOf"] && fileSeen["request-scope"] == ENVIRON["askScope"] && fileSeen["request-what"] == ENVIRON["askWhat"];
}
FNR == 1 {
	if (NR > 1 && fileMatches()) { print fileId; found = 1; exit; }
	delete fileSeen;
	fileDashes = 0;
	fileId = FILENAME;
	sub(/^.*\//, "", fileId);
	sub(/\.md$/, "", fileId);
}
$0 == "---" { fileDashes++; next; }
fileDashes != 1 { next; }
{
	fieldAt = index($0, ": ");
	if (fieldAt < 2) { next; }
	fieldName = substr($0, 1, fieldAt - 1);
	if ((fieldName in fileSeen) == 0) { fileSeen[fieldName] = substr($0, fieldAt + 2); }
}
END { if (!found && NR > 0 && fileMatches()) { print fileId; } }
