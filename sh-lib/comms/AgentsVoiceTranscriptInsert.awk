## Takes a rendered thread, with the transcripts in the environment VOICE_TRANSCRIPTS (`<file id> TAB <words>` a line); gives the thread with each `[file: <id> ..., audio/...]` annotation of a voice
## file that has a transcript replaced by its words, and any other annotation as it stood.
BEGIN {
	rowCount = split(ENVIRON["VOICE_TRANSCRIPTS"], rowList, "\n")
	for (rowIndex = 1 ; rowIndex <= rowCount ; rowIndex++) {
		atPos = index(rowList[rowIndex], "\t")
		if (atPos > 0) wordList[substr(rowList[rowIndex], 1, atPos - 1)] = substr(rowList[rowIndex], atPos + 1)
	}
}
{
	outText = "" ; lineText = $0
	while (( atPos = index(lineText, "[file: ") ) > 0) {
		outText = outText substr(lineText, 1, atPos - 1)
		restText = substr(lineText, atPos + 7)
		idText = restText ; sub(/ .*/, "", idText)
		annText = restText ; sub(/\].*/, "", annText)
		if ((annText ~ /, audio\//) && (idText in wordList)) outText = outText wordList[idText]
		else outText = outText "[file: " annText "]"
		lineText = substr(restText, length(annText) + 2)
	}
	print outText lineText
}
