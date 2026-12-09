#!/usr/bin/env python3
## AgentsSolidTrivials.py -- the trivial functions and trivial variables of myx.distro-agents, one row each: `trivial\t<file>:<line>\t<function|variable> <name>: <why it is trivial>`, for AgentsSolidBreachScan.sh. Usage: AgentsSolidTrivials.py <package root> [--explain].
## A trivial function is one simple command, or one printf of its arguments: no pipeline, no `||`, no `;`, no `if`. A trivial variable is one value from a literal or another variable, read once nearby. Every trivial is inlined, except a name kept for a reason code-craft.md names: callback (its own file hands it over as a bare word), API (another file holds the name as data), interface (two files each define it), shim (another file's definition rebinds it), filter (its input arrives on its stdin), contract (a sibling package names it), knowledge (its comment states a reason), algorithm (a variable the algorithm needs).
## The class is a gauge, not a verdict: a row names a name that carries less than the body behind it, and a reader settles it. `--explain` prints each kept name and why to stderr.
import glob, os, re, sys

nearbyLines = 3
keptRows = []
## A comment states more than the signature when it carries a reason, a trap, a consequence or a rule a caller must keep.
knowledgeWords = re.compile(r'''(?ix)
    \b(?: because | never | must | always | otherwise | silently | silent | gotcha | warning | carefull?y
       | deliberate(?:ly)? | intentional(?:ly)? | legacy | quirk | workaround | cannot | breaks | fails
       | failing | do\ not | don.t | no\ fork | the\ reason | so\ that | in\ case | only\ one | exactly\ one
       | at\ most\ one | no\ more\ than | reads\ as | as\ if | is\ not\ a | is\ no | left\ in\ place
       | rather\ than | unimplemented | the\ callers? | every\ caller | inert | forward\ compat
       | owner\s+\d{4} | \d{4}-\d{2}-\d{2} )
''')

rootDir = sys.argv[1] if len(sys.argv) > 1 else os.getcwd()
os.chdir(rootDir)
if not os.path.isdir('sh-lib'):
    sys.exit(f'⛔ ERROR: no package at {rootDir}')

codeFiles = [fileName for fileName in sorted(glob.glob('sh-lib/**/*', recursive=True)) + sorted(glob.glob('sh-scripts/*.sh'))
             if os.path.isfile(fileName) and (fileName.endswith('.include') or fileName.endswith('.sh'))
             and '/client-hooks/' not in fileName and '.include-green' not in fileName and not fileName.endswith('template.sh')]
testFiles = sorted(fileName for fileName in glob.glob('sh-test/**/*.sh', recursive=True) if os.path.isfile(fileName))
linesOf = {fileName: open(fileName, errors='replace').read().split('\n') for fileName in codeFiles + testFiles}

def maskHeredocs(textLines):
    maskList, heredocTag = [False] * len(textLines), None
    for lineIdx, lineText in enumerate(textLines):
        if heredocTag:
            maskList[lineIdx] = True
            if lineText.strip() == heredocTag: heredocTag = None
            continue
        tagMatch = re.search(r"<<-?\s*'?\"?([A-Za-z_][A-Za-z0-9_]*)'?\"?", lineText)
        if tagMatch and '<<<' not in lineText: heredocTag = tagMatch.group(1)
    return maskList

## One pass over every file: the heredoc mask, the lines each name appears on and is assigned on, the function each line belongs to, and the names the file hands over as a bare word. Comments are left out throughout.
maskOf, mentionLines, assignLines, spanOf, handedOver = {}, {}, {}, {}, {}
## The code files' own definitions, `name` -> the `(file, line)` of every one: a name two files define is a shape.
defineSites = {}
## A name, whole: a dot either side is part of a longer name (a file name), so it is not this name.
wordRe = re.compile(r'(?<![A-Za-z0-9_.])[A-Za-z_][A-Za-z0-9_]*(?![A-Za-z0-9_.])')
assignRe = re.compile(r'^[ \t]*(?:(local|declare|typeset|export|readonly)\s+)?([A-Za-z_][A-Za-z0-9_]*)=(.*)$')
defStartRe = re.compile(r'^([A-Za-z_][A-Za-z0-9_]*)\(\)\s*\{')
## A command position: the start of a line, or after an operator, a keyword or a `$(`, where the shell runs a word.
commandRe = re.compile(r'(?:^|[;|&({]|\$\(|\b(?:then|do|else|elif|if|while|until)\b|!|\|\||&&)\s*'
                       r'([A-Za-z_][A-Za-z0-9_]*)')
holderRe = re.compile(r'^[ \t]*(?:(?:local|export|readonly|declare|typeset)\s+)?[A-Za-z_][A-Za-z0-9_]*=(.*)$')
armRe = re.compile(r'^\s*[A-Za-z0-9_|*.-]+\)\s*(.*?)\s*(?:;;)?\s*$')
for fileName in linesOf:
    textLines = linesOf[fileName]
    maskOf[fileName] = maskHeredocs(textLines)
    mentionLines[fileName], assignLines[fileName], spanOf[fileName] = {}, {}, {}
    handedWords = set()
    defStartLine = None
    fileIsCode = fileName in codeFiles
    for lineNo, lineText in enumerate(textLines, 1):
        if not maskOf[fileName][lineNo - 1]:
            defMatch = defStartRe.match(lineText)
            if defMatch:
                defStartLine = lineNo
                if fileIsCode: defineSites.setdefault(defMatch.group(1), []).append((fileName, lineNo))
            elif defStartLine and lineText.strip() == '}': defStartLine = None
        spanOf[fileName][lineNo] = defStartLine or 0
        if maskOf[fileName][lineNo - 1] or lineText.lstrip().startswith('#'): continue
        for wordMatch in wordRe.finditer(lineText): mentionLines[fileName].setdefault(wordMatch.group(0), []).append(lineNo)
        assignMatch = assignRe.match(lineText)
        if assignMatch: assignLines[fileName].setdefault(assignMatch.group(2), []).append(lineNo)
        ## A name handed over as a bare word: a trap handler, a case arm's command, a value or an array entry.
        if re.search(r'\btrap\b', lineText):
            handedWords.update(re.findall(r'(?<![A-Za-z0-9_$])[A-Za-z_][A-Za-z0-9_]*(?![A-Za-z0-9_(])', lineText))
        armMatch = armRe.match(lineText)
        if armMatch: handedWords.update(commandMatch[1] for commandMatch in commandRe.finditer(armMatch.group(1)))
        holderMatch = holderRe.match(lineText)
        if holderMatch:
            heldText = holderMatch.group(1).strip()
            if heldText.startswith('('): handedWords.update(wordText for wordText in wordRe.findall(heldText) if len(wordText) > 3)
            else:
                bareWord = heldText.strip('"\'')
                if re.match(r'^[A-Za-z_][A-Za-z0-9_]*$', bareWord): handedWords.add(bareWord)
    handedOver[fileName] = handedWords

## The names a sibling package names, one entry a name: every package beside this one is an optional part of one system at matching versions, so a sibling's naming a name is a contract and that name stays. A folder with no sh-lib and no sh-scripts is no package, and a file that cannot be read is left out.
siblingNames = {}
for siblingDir in sorted(glob.glob(os.path.join(os.pardir, '*'))):
    if not os.path.isdir(siblingDir) or os.path.abspath(siblingDir) == os.getcwd(): continue
    if not (os.path.isdir(os.path.join(siblingDir, 'sh-lib')) or os.path.isdir(os.path.join(siblingDir, 'sh-scripts'))): continue
    for areaName in ('sh-lib', 'sh-scripts', 'sh-test'):
        for siblingFile in sorted(glob.glob(os.path.join(siblingDir, areaName, '**', '*'), recursive=True)):
            if not os.path.isfile(siblingFile) or not siblingFile.endswith(('.include', '.sh', '.py', '.awk')): continue
            try: siblingLines = open(siblingFile, errors='replace').read().split('\n')
            except OSError: continue
            siblingMask = maskHeredocs(siblingLines)
            for lineIdx, lineText in enumerate(siblingLines):
                if siblingMask[lineIdx] or lineText.lstrip().startswith('#'): continue
                for wordText in wordRe.findall(lineText): siblingNames.setdefault(wordText, siblingFile)

def textMask(lineText):
    ## One flag a character: inside a single-quoted string or a double-quoted one. A `$(` opens code again, and the quotes inside that code open their own strings.
    textFlags = [False] * len(lineText)
    modeStack = [['code', 0, False]]                   ## mode, the `$(` depth, entered from a double-quoted string
    charAt = 0
    while charAt < len(lineText):
        charText, modeName = lineText[charAt], modeStack[-1][0]
        if modeName == 'single':
            textFlags[charAt] = True
            if charText == "'": modeStack.pop()
            charAt += 1 ; continue
        if modeName == 'double':
            if charText == '"': modeStack.pop() ; charAt += 1 ; continue
            if charText == '\\': textFlags[charAt] = True ; charAt += 2 ; continue
            if lineText[charAt:charAt + 2] == '$(':
                modeStack.append(['code', 1, True]) ; charAt += 2 ; continue
            textFlags[charAt] = True ; charAt += 1 ; continue
        if charText == "'": modeStack.append(['single', 0, False]) ; charAt += 1 ; continue
        if charText == '"': modeStack.append(['double', 0, True]) ; charAt += 1 ; continue
        if charText == '\\': charAt += 2 ; continue
        if lineText[charAt:charAt + 2] == '$(':
            modeStack[-1][1] += 1 ; charAt += 2 ; continue
        if charText == '(' and modeStack[-1][1]: modeStack[-1][1] += 1 ; charAt += 1 ; continue
        if charText == ')' and modeStack[-1][1]:
            modeStack[-1][1] -= 1
            if not modeStack[-1][1] and modeStack[-1][2]: modeStack.pop()
            charAt += 1 ; continue
        charAt += 1
    return textFlags

## The keywords a command position starts after, beside the `!` and `time` prefixes.
commandWords = {'if', 'elif', 'while', 'until', 'then', 'do', 'else', '!', 'time'}
## The commands that only ask whether a name exists: a load guard tests loaded-ness and never runs the name, so the name a guard holds is no API.
guardWords = {'type', 'command', 'declare', 'hash', 'builtin', 'whence', 'which'}
guardFlags = {'-v', '-V', '-t', '-F', '-f', '-p', '-a', '-A'}
## A word that sets a variable for one command, as `LC_ALL=C`: the command is the word after it, not this one.
assignWord = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*=')

def positionKind(codeText, charAt):
    ## How a file names a name at `charAt`: `guard` where it only tests loaded-ness, `runs` where the shell runs it there, `holds` where it stands as data (an argument word, a value, an array entry) and is run by that name. A name straight after `=` is that assignment's value; every other word is read back to the start of its command. Where the words before it are all blanked, as in `"$runner" name`, the name is read as a call.
    if charAt and codeText[charAt - 1] == '=': return 'holds'
    wordList, restText = [], codeText[:charAt].rstrip()
    while restText:
        cutAt = len(restText)
        while cutAt and not restText[cutAt - 1].isspace(): cutAt -= 1
        wordList.append(restText[cutAt:]) ; restText = restText[:cutAt].rstrip()
    wordList = [wordText for wordText in wordList if wordText]
    if wordList and wordList[0] in guardWords: return 'guard'
    if len(wordList) > 1 and wordList[0] in guardFlags and wordList[1] in guardWords: return 'guard'
    if not wordList: return 'runs'
    for prevText in wordList:
        prevText = prevText.rstrip()
        if not prevText: continue
        bareText = prevText.rstrip('"\'')
        if not bareText: continue                           ## a run of quote marks is the quote of a blanked value
        prevText = bareText                                 ## `NAME="` before a blanked value is the prefix `NAME=`
        if prevText[-1] in ';|&=':
            if prevText[-1] == '=': continue                ## an assignment prefix: `X=` or a blanked `="value"`
            return 'runs'
        if prevText.endswith(')'): return 'runs'
        if prevText.endswith('{') or prevText.endswith('('):
            return 'holds' if (prevText.endswith('(') and len(prevText) > 1 and (prevText[-2].isalnum() or prevText[-2] in '_=')) else 'runs'
        if prevText in commandWords: return 'runs'
        if assignWord.match(prevText): continue
        return 'holds'
    return 'runs'

def bodyNamesItself(nameText, fileName, defLineNo):
    ## Whether the definition at `fileName:defLineNo` names the name again inside its own body, which is a rebind: the file hands the name its real definition when the shim is first run. The body may stand on the definition line itself.
    namePattern = r'(?<![A-Za-z0-9_$])' + re.escape(nameText) + r'(?![A-Za-z0-9_])'
    defText = linesOf[fileName][defLineNo - 1]
    if re.search(namePattern, defText[defText.index('{') + 1:]): return True
    for lineIdx in range(defLineNo + 1, len(linesOf[fileName]) + 1):
        lineText = linesOf[fileName][lineIdx - 1]
        if maskOf[fileName][lineIdx - 1] or lineText.lstrip().startswith('#'): continue
        if lineText.strip() == '}': return False
        if re.search(namePattern, lineText): return True
    return False

reportRows = []
compoundRe = re.compile(r'[|;&]|\bthen\b|\bdo\b|\besac\b|\bdone\b|\bfi\b')
leadWord = re.compile(r'^(?:if|case|for|while|until|select|function|eval|\{|\()\b')
trailingComment = re.compile(r'(?:^|\s)#.*$')

## --- functions: the definition line, then every line of the body up to the bare `}` that closes it
for fileName in codeFiles:
    textLines = linesOf[fileName]
    for lineIdx, lineText in enumerate(textLines):
        if maskOf[fileName][lineIdx] or lineText.lstrip().startswith('#'): continue
        defMatch = defStartRe.match(lineText)
        if not defMatch: continue
        funcName = defMatch.group(1)
        restText = lineText[defMatch.end():]
        remarkText, innerLines = '', []
        if '}' in restText:
            ## a whole body on the definition line, as `f(){ body ; }`
            bodyLines = [restText.split('}')[0].strip().strip(';').strip()]
        else:
            remarkMatch = re.match(r'^\s*(##.*)$', restText)
            if remarkMatch: remarkText = remarkMatch.group(1).strip()
            else:
                firstText = trailingComment.sub('', restText).strip()
                if firstText: innerLines.append(firstText)
            endIdx = lineIdx + 1
            while endIdx < len(textLines) and textLines[endIdx].strip() != '}':
                innerLines.append(textLines[endIdx])
                endIdx += 1
            if any(maskOf[fileName][maskIdx] for maskIdx in range(lineIdx + 1, min(endIdx + 1, len(textLines)))): continue
            bodyLines = [innerText.strip() for innerText in innerLines if innerText.strip() and not innerText.strip().startswith('#')]
        if len(bodyLines) != 1: continue
        stmtText = bodyLines[0]
        if not stmtText or compoundRe.search(stmtText) or leadWord.match(stmtText): continue
        namePattern = r'(?<![A-Za-z0-9_$])' + re.escape(funcName) + r'(?![A-Za-z0-9_])'
        ## The lines of its own file that run the name at a command position, and those that name it in code any other way (a trap handler, a case arm's command, a value, an array entry). A mention inside a quoted string is text and counts for neither.
        runLines, handedLines = [], []
        for mentionNo in mentionLines[fileName].get(funcName, []):
            if mentionNo == lineIdx + 1: continue
            mentionText = textLines[mentionNo - 1]
            textFlags = textMask(mentionText)
            codeText = ''.join(' ' if textFlags[charIdx] else charText for charIdx, charText in enumerate(mentionText))
            if not re.search(namePattern, codeText): continue
            if any(commandMatch.group(1) == funcName for commandMatch in commandRe.finditer(codeText)): runLines.append(mentionNo)
            else: handedLines.append(mentionNo)
        ## Each place another file names the name in code: `defines` where it defines it too, `runs` where the shell calls it, `guard` where it only tests the name exists, `holds` where it stands as data and is run by that name.
        elsewhere = []
        for otherFile in sorted(otherName for otherName in mentionLines if otherName != fileName and funcName in mentionLines[otherName]):
            for mentionNo in mentionLines[otherFile][funcName]:
                otherText = linesOf[otherFile][mentionNo - 1]
                textFlags = textMask(otherText)
                codeText = ''.join(' ' if textFlags[charIdx] else charText for charIdx, charText in enumerate(otherText))
                nameMatch = re.search(namePattern, codeText)
                if not nameMatch: continue
                if defStartRe.match(otherText): elsewhere.append(('defines', f'{otherFile}:{mentionNo}'))
                else: elsewhere.append((positionKind(codeText, nameMatch.start()), f'{otherFile}:{mentionNo}'))
        ## The comment block attached to the definition: the run of comment lines straight above it. A run reaching the file's first line is its own header, so only the part after its last bare `#` line counts.
        commentLines, aboveIdx = [], lineIdx
        while aboveIdx >= 1 and textLines[aboveIdx - 1].lstrip().startswith('#'):
            commentLines.insert(0, textLines[aboveIdx - 1].strip())
            aboveIdx -= 1
        if aboveIdx < 1:
            for markIdx in range(len(commentLines) - 1, -1, -1):
                if re.match(r'^#+$', commentLines[markIdx]):
                    commentLines = commentLines[markIdx + 1:]
                    break
        commentLines = [remarkText] + commentLines + [innerText.strip() for innerText in innerLines if innerText.strip().startswith('#')]
        heldFiles = [position for kindName, position in elsewhere if kindName == 'holds']
        if heldFiles: keptRows.append(f'function\t{fileName}:{lineIdx + 1} {funcName}\ta name another file runs by string, from {heldFiles[0].rsplit(":", 1)[0]}') ; continue
        ## A rebind: another file defines the same name and names it again inside that definition, so that copy is a lazy shim and this file's is the real one.
        otherDefs = [(defFile, defNo) for defFile, defNo in defineSites.get(funcName, []) if defFile != fileName]
        rebindAt = ''
        for defFile, defNo in otherDefs:
            if bodyNamesItself(funcName, defFile, defNo): rebindAt = f'{defFile}:{defNo}' ; break
        if rebindAt: keptRows.append(f'function\t{fileName}:{lineIdx + 1} {funcName}\trebound by the shim at {rebindAt}, which loads this file') ; continue
        ## An interface: another file defines the same name as a plain implementation, and a file that defines neither copy runs or holds it. Two copies and no third caller is a duplicate, which is no API.
        plainDefs = [(defFile, defNo) for defFile, defNo in otherDefs if not bodyNamesItself(funcName, defFile, defNo)]
        if plainDefs:
            callerFiles = {position.rsplit(':', 1)[0] for kindName, position in elsewhere if kindName in ('runs', 'holds')}
            callerFiles -= {fileName} | {defFile for defFile, _ in plainDefs}
            if callerFiles:
                keptRows.append(f'function\t{fileName}:{lineIdx + 1} {funcName}\tan interface, defined again at {plainDefs[0][0]}:{plainDefs[0][1]} and run from {sorted(callerFiles)[0]}') ; continue
        if funcName in siblingNames: keptRows.append(f'function\t{fileName}:{lineIdx + 1} {funcName}\tthe sibling package names it, in {siblingNames[funcName]}') ; continue
        if handedLines or funcName in handedOver[fileName]: keptRows.append(f'function\t{fileName}:{lineIdx + 1} {funcName}\thanded over as a bare word') ; continue
        if any(commentText and knowledgeWords.search(commentText) for commentText in commentLines): keptRows.append(f'function\t{fileName}:{lineIdx + 1} {funcName}\tits comment states why') ; continue
        ## A filter: the name is run and fed on its own stdin, by a `<` redirect after it or a single `|` before it. `||` and `&&` are no pipe, and `<<`/`<<<` and `<(` feed something else.
        fedAt = []
        for stdinFile in sorted(otherName for otherName in mentionLines if funcName in mentionLines[otherName]):
            for mentionNo in mentionLines[stdinFile][funcName]:
                stdinText = linesOf[stdinFile][mentionNo - 1]
                textFlags = textMask(stdinText)
                codeText = ''.join(' ' if textFlags[charIdx] else charText for charIdx, charText in enumerate(stdinText))
                for nameMatch in re.finditer(namePattern, codeText):
                    if positionKind(codeText, nameMatch.start()) != 'runs': continue
                    if re.search(r'(?<![\|])\|(?![\|])', codeText[:nameMatch.start()]) or \
                            re.search(r'(?<!<)<(?![<(])', codeText[nameMatch.end():]):
                        fedAt.append(f'{stdinFile}:{mentionNo}')
                        break
        if fedAt: keptRows.append(f'function\t{fileName}:{lineIdx + 1} {funcName}\ta filter, its document arrives on its stdin, as at {fedAt[0]}') ; continue
        siteText = (f'{len(runLines)} call site' + ('' if len(runLines) == 1 else 's')) if runLines else 'no call site'
        calledFrom = [position for kindName, position in elsewhere if kindName == 'runs']
        alsoFrom = f', also called from {calledFrom[0]}' if calledFrom else ''
        reportRows.append(f'trivial\t{fileName}:{lineIdx + 1}\tfunction {funcName}: one simple command, `{stmtText[:90]}`, {siteText} in this file{alsoFrom}')

## --- variables
literalRe = re.compile(r'^(?:"[^"$`\\]*"|\'[^\']*\'|[A-Za-z0-9_./:%,+=@-]+)$')
copyRe = re.compile(r'^(?:"?)\$\{?[A-Za-z_][A-Za-z0-9_]*\}?(?:"?)(?:/[^ $]*)?$')
envRe = re.compile(r'^[A-Z][A-Z0-9_]*$')
writeTarget = re.compile(r'(?:\bread\s+(?:-\S+\s+)*|printf\s+-v\s+|\blet\s+)([A-Za-z_][A-Za-z0-9_]*)')
for fileName in codeFiles:
    for lineNo, lineText in enumerate(linesOf[fileName], 1):
        if maskOf[fileName][lineNo - 1] or lineText.lstrip().startswith('#'): continue
        assignMatch = assignRe.match(lineText)
        if not assignMatch: continue
        declareWord, varName, valueText = assignMatch.group(1) or '', assignMatch.group(2), assignMatch.group(3).strip()
        if declareWord in ('export', 'readonly') or envRe.match(varName): continue
        if not (literalRe.match(valueText) or copyRe.match(valueText)): continue
        ## one assignment of the name in its own function
        if assignLines[fileName][varName] != [lineNo]: continue
        ## exactly one other mention in the file: the read. Anything more is not one value read once.
        otherLines = [mentionNo for mentionNo in mentionLines[fileName].get(varName, []) if mentionNo != lineNo]
        if len(otherLines) != 1: continue
        readAt = otherLines[0]
        if not (lineNo < readAt <= lineNo + nearbyLines): continue
        if spanOf[fileName].get(lineNo) != spanOf[fileName].get(readAt): continue
        readText = linesOf[fileName][readAt - 1]
        ## a second assignment, a counter's read-modify-write, or a line the shell writes the value into
        if re.match(r'^[ \t]*(?:(?:local|declare|typeset|export|readonly)\s+)?' + re.escape(varName) + r'=', readText): continue
        if re.search(r'\$\(\(|\$\{\{|\$\{!' + re.escape(varName), readText): continue
        ## the read slices or substitutes the variable itself (`${n:2}`, `${#n}`, `${s//a/b}`): the algorithm needs a name there
        if re.search(r'\$(?:\{#' + re.escape(varName) + r'|\{' + re.escape(varName) + r'[:#%/^,-])', readText): continue
        if writeTarget.search(readText): continue
        ## a copy of another variable: inlining writes that variable where the copy is read, so the copy only goes where the source cannot change in between. A source set in more than one place, in any file, keeps it; an environment name counts as one place.
        sourceMatch = re.match(r'^"?\$\{?([A-Za-z_][A-Za-z0-9_]*)\}?"?', valueText)
        if sourceMatch and not envRe.match(sourceMatch.group(1)):
            sourceName = sourceMatch.group(1)
            if sum(len(assignLines[otherName][sourceName]) for otherName in assignLines if sourceName in assignLines[otherName]) > 1: continue
        awayFiles = sorted(otherName for otherName in mentionLines if otherName != fileName and varName in mentionLines[otherName])
        if awayFiles:
            keptRows.append(f'variable\t{fileName}:{lineNo} {varName}\tnamed in {awayFiles[0]}') ; continue
        reportRows.append(f'trivial\t{fileName}:{lineNo}\tvariable {varName}: one value `{valueText[:70]}`, '
                          f'read once at {fileName}:{readAt}, nothing else uses it')

if '--explain' in sys.argv:
    for keptLine in sorted(keptRows): print(f'kept\t{keptLine}', file=sys.stderr)
if reportRows: print('\n'.join(sorted(reportRows)))
