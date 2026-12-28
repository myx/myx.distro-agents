#!/usr/bin/env python3
## AgentsSolidContracts.py -- the breaches of an internal contract in myx.distro-agents, one row each: `<class>\t<file>:<line>\t<detail>`, for AgentsSolidBreachScan.sh to prioritise. Usage: AgentsSolidContracts.py <package root>
## Classes: unreached (a call whose function's file is not loaded on the path to the call), silent-load (a package load that discards its stderr or falls back silently), optional-call (a call made only if the function happens to be loaded), load-missing (a literal load that no file answers), guarded-op (a dispatcher arm that sources its file behind a guard), dual-use (a library that runs a command at load, or a file sourced with a dummy word), duplicate-def, dead (a function named nowhere else), guard-target (a guarded load whose file does not define the guarded function), guard-name (a guarded load whose function is neither the gate of the loaded file nor called by the guarded code), undefined-call (a call to a family function defined nowhere, or whose file is not loaded on the call's own branch).
## Left out on purpose: the universal harness's served-mode stubs, the two wire implementations that share one interface, the client hooks, a define-once guard, a self-replacing lazy stub, and the entry scripts' bootstrap AgentsContext.
import collections, glob, os, re, sys

packageRoot = sys.argv[1]
os.chdir(packageRoot)
codeFiles = sorted(filePath for filePath in glob.glob('sh-lib/**/*', recursive=True) + glob.glob('sh-scripts/*.sh')
              if os.path.isfile(filePath) and (filePath.endswith('.include') or filePath.endswith('.sh'))
              and '/client-hooks/' not in filePath and '.include-green' not in filePath and not filePath.endswith('template.sh'))
fileText = {filePath: open(filePath, errors='replace').read() for filePath in codeFiles}
fnRe = re.compile(r'^([A-Za-z_][A-Za-z0-9_]*)\(\)\s*\{?\s*(?:#.*)?$')
## The forms the package loads by: `$MDLT_ORIGIN/...` and its two origin fallbacks, `$MMDAPP/.local` and the sourced file's own tree.
loadRe = re.compile(r'(?:^\s*|[;&|()]\s*|\$\(\s*|\{\s*|\bthen\s+|\bdo\s+|\belse\s+|\bif\s+)\.\s+"(?:\$MDLT_ORIGIN|\$\{MDLT_ORIGIN:-(?:\$MMDAPP/\.local|\$\{BASH_SOURCE\[0\]%/\*\}(?:/\.\.)+)\})/myx/myx\.distro-agents/((?:sh-lib|sh-scripts)/[A-Za-z0-9._/-]+)"')
callRe = re.compile(r'(?:^|[;|&(`]|\$\(|\bthen\b|\bdo\b|\belse\b|\bif\b|\bwhile\b|\buntil\b|!|\{)\s*([A-Za-z_][A-Za-z0-9_]*)\b(?!\.fn\.sh)')
breachRows = []
def addRow(rowClass, filePath, lineNo, rowDetail): breachRows.append(f'{rowClass}\t{filePath}:{lineNo}\t{rowDetail}')

# --- the load graph and the calls
graphDefs, topLoads, fnLoads, fnCalls, topCalls, loadSites = {}, {}, {}, {}, {}, {}
## What a line can already have loaded: the file's unconditional loads, those of its case arm and those of its function; a call is checked against this set, never against another arm's or function's loads.
lineFn, lineArm, armSeq = {}, {}, 0
## A file that defines a function of its own; one that defines none is a fragment, sourced inside a function that runs it, so its file-scope `if` blocks are that function's branches.
libFile = {codePath for codePath in codeFiles if any(fnRe.match(lineText) for lineText in fileText[codePath].split('\n'))}
## Every load a scope makes, `(line, arm, path)`: a call is covered only by a load before it, in its own case arm or an enclosing one.
scopeLoadAt = collections.defaultdict(list)
ownLoads, siteAt = {}, {}
for codePath in codeFiles:
    topLoads[codePath], fnLoads[codePath], fnCalls[codePath], topCalls[codePath] = set(), {}, {}, []
    lineFn[codePath], lineArm[codePath] = {}, {}
    curFn = None ; prevSt = '' ; heredocWord = None ; ifTyped = {} ; inSq = False ; armPath = [] ; armText = ''
    for lineNo, lineText in enumerate(fileText[codePath].split('\n'), 1):
        if heredocWord:
            if lineText.strip() == heredocWord: heredocWord = None
            continue
        ## a single-quoted string that spans lines is text, not code, on every line it covers
        quoteCount = re.sub(r'"(?:[^"\\]|\\.)*"', '', lineText.split(' #')[0] if not lineText.lstrip().startswith('#') else '').count("'")
        if inSq:
            if quoteCount % 2: inSq = False
            continue
        if quoteCount % 2: inSq = True
        heredocMatch = re.search(r"<<-?\s*'?\"?([A-Za-z_]+)'?\"?", lineText)
        if heredocMatch and '<<<' not in lineText: heredocWord = heredocMatch.group(1)
        codeLine = '' if lineText.lstrip().startswith('#') else lineText
        matchObj = fnRe.match(lineText)
        if matchObj:
            curFn = matchObj.group(1) ; graphDefs.setdefault(curFn, codePath) ; fnLoads[codePath][curFn] = set() ; fnCalls[codePath][curFn] = [] ; armPath = [] ; armText = ''
            continue
        if curFn and lineText == '}':
            curFn = None ; armPath = [] ; armText = '' ; continue
        lineStrip = codeLine.strip()
        ## Branch scopes, at file scope and inside a function: a `case` arm and a shell `if` block; a load inside one is on that branch's path only, and only a shell `if` (with a `then`) counts.
        if lineStrip:
            armText += ' ' + re.sub(r'"(?:[^"\\]|\\.)*"', ' ', re.sub(r"'[^']*'", "''", lineText.split(' #')[0]))
            if armText.rstrip().endswith('\\'):
                armText = armText.rstrip()[:-1]
            else:
                ## Inside a function a `case` arm and an `if` block are both branches; at file scope of a library only the `case` counts, since its `if` block runs at load, and in a fragment every keyword counts.
                armKwAll = [(matchObj.group(1)) for matchObj in re.finditer(r'\b(if|elif|else|then|fi|case|esac)\b', armText)]
                armToks = armKwAll if (curFn or codePath not in libFile) else [defItem for defItem in armKwAll if defItem in ('case', 'esac')]
                for armIdx, armKw in enumerate(armToks):
                    if armKw in ('if', 'elif'):
                        if 'then' not in armToks[armIdx + 1:]: continue
                        if armKw == 'elif' and armPath and armPath[-1][0] == 'if': armSeq += 1 ; armPath[-1] = ('if', armSeq)
                        else: armSeq += 1 ; armPath.append(('if', armSeq))
                    elif armKw == 'else':
                        if armPath and armPath[-1][0] == 'if': armSeq += 1 ; armPath[-1] = ('if', armSeq)
                    elif armKw == 'fi':
                        if armPath and armPath[-1][0] == 'if': armPath.pop()
                    elif armKw == 'case':
                        armPath.append(('case', 0))
                    elif armKw == 'esac':
                        while armPath and armPath[-1][0] != 'case': armPath.pop()
                        if armPath: armPath.pop()
                if armPath and armPath[-1][0] == 'case' and re.match(r'^[-A-Za-z0-9_*.|$(){}\[\]%:,/\x27"]+\s*\)\s*$', armText.strip()):
                    armSeq += 1 ; armPath[-1] = ('case', armSeq)
                armText = ''
        lineFn[codePath][lineNo], lineArm[codePath][lineNo] = curFn, tuple(armPath)
        loadBranch = bool(re.match(r'^[^()#"]*[^\s(]\)\s*\.\s', lineStrip)) or (lineStrip.startswith('. ') and prevSt.endswith(')') and not prevSt.endswith('$( )'))
        for loadMatch in loadRe.finditer(codeLine):
            pathName = loadMatch.group(1)
            if not loadBranch: (fnLoads[codePath][curFn] if curFn else topLoads[codePath]).add(pathName)
            loadSites.setdefault(pathName, []).append((codePath, curFn))
            siteAt.setdefault(pathName, []).append((codePath, curFn, tuple(armPath), lineNo))
            scopeLoadAt[(codePath, curFn)].append((lineNo, tuple(armPath), pathName))
        ## A file-scope load outside every case arm is `own`: the only kind on the path of the whole file; an arm's load is on that arm's path alone.
        if not curFn and not armPath and not loadBranch:
            for loadMatch in loadRe.finditer(codeLine): ownLoads.setdefault(codePath, set()).add(loadMatch.group(1))
        if lineStrip: prevSt = lineStrip
        callLine = re.sub(r"'[^']*'", "''", codeLine)
        callLine = re.sub(r'"(?:[^"\\$]|\\.|\$(?!\())*"', '""', callLine)
        callLine = re.sub(r'type [A-Za-z_]+ ?> ?/dev/null 2>&1 &&', '', callLine)
        callLine = re.sub(r'^\s*[A-Za-z0-9_*.|-]+\)(\s|$)', ' ', callLine)
        for typedName in re.findall(r'\b(?:if|elif) type ([A-Za-z_]+)', callLine): ifTyped[typedName] = lineNo
        callLine = re.sub(r'\b(?:if|elif) !? ?type .*', '', callLine)
        for callMatch in callRe.finditer(callLine):
            if lineNo - ifTyped.get(callMatch.group(1), -99) <= 3: continue
            (fnCalls[codePath][curFn] if curFn else topCalls[codePath]).append((lineNo, callMatch.group(1)))

def loadClosure(seedSet):
    reachedSet, todoList = set(), list(seedSet)
    while todoList:
        pathName = todoList.pop()
        if pathName in reachedSet: continue
        reachedSet.add(pathName) ; todoList += list(topLoads.get(pathName, ()))
    return reachedSet
allFiles = set(topLoads)
loadCtx = {codePath: set(allFiles) for codePath in allFiles}
entryFiles = {codePath for codePath in allFiles if codePath.startswith('sh-scripts/') or codePath not in loadSites}
for _ in range(40):
    hasChanged = False
    for codePath in allFiles:
        if codePath in entryFiles: nextCtx = loadClosure({codePath})
        else:
            ctxParts = [loadCtx[pathName] | loadClosure(fnLoads[pathName].get(fnName, set()) if fnName else set()) for (pathName, fnName) in loadSites[codePath] if pathName in loadCtx]
            nextCtx = loadClosure({codePath}) | (set.intersection(*ctxParts) if ctxParts else set())
        if nextCtx != loadCtx[codePath]: loadCtx[codePath] = nextCtx ; hasChanged = True
    if not hasChanged: break
## The load context a call's own path sees, against the arm-free loads alone (`own`): a case arm's load never reaches the file's other arms or its loaders. `ctx` above keeps its wider reading for `unreached`.
def ownClosure(seedSet):
    reachedSet, todoList = set(), list(seedSet)
    while todoList:
        pathName = todoList.pop()
        if pathName in reachedSet: continue
        reachedSet.add(pathName) ; todoList += list(ownLoads.get(pathName, ()))
    return reachedSet
ctxPath = {codePath: set(allFiles) for codePath in allFiles}
for _ in range(400):
    hasChanged = False
    for codePath in allFiles:
        if codePath in entryFiles: nextCtx = ownClosure({codePath})
        else:
            ctxParts = [ctxPath[pathName] | ownClosure({siteLoadPath for (siteLoadLine, siteLoadArm, siteLoadPath) in scopeLoadAt.get((pathName, fnName), ()) if siteLoadLine <= atLine and siteLoadArm == loadArm[:len(siteLoadArm)]}) for (pathName, fnName, loadArm, atLine) in siteAt[codePath] if pathName in ctxPath]
            nextCtx = ownClosure({codePath}) | (set.intersection(*ctxParts) if ctxParts else set())
        if nextCtx != ctxPath[codePath]: ctxPath[codePath] = nextCtx ; hasChanged = True
    if not hasChanged: break
## The front door of an operation loads the bare-name gate and the caller-check gate before every tool file's and entry script's `case`, so a call to either is covered on every path; the harness core, which runs without it, guard-loads the gate where it calls it.
frontDoorGates = {'sh-lib/member/AgentsTools.BareName.decl.include', 'sh-lib/member/AgentsTools.CallerCheck.decl.include'}

## The two wire implementations share one interface: a call into a wire file is satisfied wherever the harness core loads the selected wire, so no guard load is ever added for one.
wireFiles = {'sh-lib/harness/AgentsOpenAiChatWire.sh', 'sh-lib/harness/AgentsAnthropicMessagesWire.sh'}
## The MCP client enumerates servers as it loads, so no caller guard-loads it; the core loads it exactly when it loads the wire, and the two files below are sourced on the same terms.
mcpClientFile = 'sh-lib/harness/AgentsHarnessMcpClient.sh'
mcpClientReachedByCoreGated = {'sh-lib/harness/AgentsHarnessMcpResources.decl.include', 'sh-lib/harness/AgentsHarnessRun.decl.include'}
## A function the package writes at run time is no source file's to define: AgentsCommonSyntaxIndex.awk prints `AgentsCommonSyntaxRow` into its cache, which AgentsCommonSyntax.decl.include sources before its first call.
generatedCalls = {'AgentsCommonSyntaxRow'}
for codePath in sorted(allFiles):
    if codePath.startswith('sh-lib/harness/AgentsUniversalHarness.sh'): continue
    fileLines = fileText[codePath].split('\n')
    def checkCalls(callList, extraLoads):
        haveSet = loadCtx[codePath] | loadClosure(extraLoads) ; seenCalls = set()
        for lineNo, callName in callList:
            defOwner = graphDefs.get(callName)
            if not defOwner or defOwner == codePath or defOwner in haveSet or callName in seenCalls or callName == 'AgentsContext' or any(defOwner in fileLines[aboveIdx] for aboveIdx in range(max(0, lineNo - 3), lineNo - 1)): continue
            if defOwner in wireFiles or (defOwner == mcpClientFile and codePath in mcpClientReachedByCoreGated): continue
            seenCalls.add(callName) ; addRow('unreached', codePath, lineNo, f'{callName} of {defOwner} is not loaded on this path')
    checkCalls(topCalls[codePath], set())
    for fnName, callList in fnCalls[codePath].items(): checkCalls(callList, fnLoads[codePath][fnName])

# --- silent loads, optional calls, dual use
pkgFn = set(graphDefs)
for codePath in codeFiles:
    for lineNo, lineText in enumerate(fileText[codePath].split('\n'), 1):
        if lineText.lstrip().startswith('#'): continue
        if re.search(r'\.\s+"\$MDLT_ORIGIN/myx/myx\.distro-agents/[^"]+"\s*(?:[^|;&]*\s)?(?:2>\s?/dev/null|>\s?/dev/null 2>&1)', lineText) \
           or re.search(r'\.\s+"\$MDLT_ORIGIN/myx/myx\.distro-agents/[^"]+"[^|;&]*\|\|\s*(?::|true|return 0|exit 0|continue)(?:\s|;|$|\))', lineText):
            addRow('silent-load', codePath, lineNo, 'a package load that hides its failure')
        for matchObj in re.finditer(r'(?:\bif !? ?type|type) ([A-Za-z_][A-Za-z0-9_]*) ?> ?/dev/null 2>&1( &&|\s*;\s*then)|! type ([A-Za-z_][A-Za-z0-9_]*) ?> ?/dev/null 2>&1 \|\|', lineText):
            optName = matchObj.group(1) or matchObj.group(3)
            ## The family's entry functions are optional by design: the bootstrap asks for its context function as myx.distro-source does, and a lazy tool entry falls back to running the same tool script.
            if optName in pkgFn and not re.match(r'^(DistroAgents[A-Za-z]*|Agent[A-Z][a-z]+Tools|AgentsContext)$', optName) and not re.search(r'if ! type ' + optName + r'\b', lineText) and not re.search(r'type ' + optName + r' > ?/dev/null 2>&1 &&\s*return\b', lineText) and not codePath.endswith('AgentsUniversalHarness.sh'):
                addRow('optional-call', codePath, lineNo, f'{optName} is called only if it happens to be loaded')
        if re.search(r'\.\s+"\$MDLT_ORIGIN/myx/myx\.distro-agents/sh-lib/[^"]+\.include"\s+--definitions-only', lineText):
            addRow('dual-use', codePath, lineNo, 'a file sourced with a dummy word to reach its functions')
for codePath in codeFiles:
    if not codePath.endswith('.include') or codePath.endswith('AgentsTools.MyRoot.decl.include'): continue
    fileLines = fileText[codePath].split('\n') ; braceDepth = 0 ; hasFn = False
    for lineNo, lineText in enumerate(fileLines, 1):
        if braceDepth == 0 and fnRe.match(lineText): braceDepth = 1 ; hasFn = True ; continue
        if braceDepth == 1 and lineText == '}': braceDepth = 0 ; continue
        if braceDepth == 0 and hasFn:
            matchObj = re.match(r'^([A-Z][A-Za-z0-9_]+)(\s|$)', lineText)
            if matchObj and matchObj.group(1) in pkgFn: addRow('dual-use', codePath, lineNo, f'a library that runs {matchObj.group(1)} at its load')

# --- duplicate definitions and dead functions
skipDup = ('AgentsUniversalHarness.sh', 'AgentsOpenAiChatWire.sh', 'AgentsAnthropicMessagesWire.sh')
defSites = collections.defaultdict(list)
for codePath in codeFiles:
    for lineNo, lineText in enumerate(fileText[codePath].split('\n'), 1):
        matchObj = re.match(r'^(\s*)([A-Za-z_][A-Za-z0-9_]*)\(\)', lineText)
        if matchObj and not matchObj.group(1) and not codePath.endswith(skipDup): defSites[matchObj.group(2)].append((codePath, lineNo))
for fnName, siteList in defSites.items():
    for codePath, lineNo in siteList[:-1]: addRow('duplicate-def', codePath, lineNo, f'{fnName} is defined again at {siteList[-1][0]}:{siteList[-1][1]}')
wordCount = collections.Counter()
for filePath in glob.glob('**/*', recursive=True):
    if os.path.isfile(filePath) and not filePath.endswith('.keep') and '.include-green' not in filePath:
        wordCount.update(re.findall(r'[A-Za-z_][A-Za-z0-9_]*', open(filePath, errors='replace').read()))
dynPrefixes = set()
for fileBody in fileText.values(): dynPrefixes.update(re.findall(r'\b([A-Z][A-Za-z0-9_]{6,})\$\{?[A-Za-z_]', fileBody))
for fnName, siteList in defSites.items():
    if wordCount[fnName] <= len(siteList) and not any(fnName.startswith(pathName) for pathName in dynPrefixes):
        addRow('dead', siteList[0][0], siteList[0][1], f'{fnName} is named nowhere else')
# --- calls to a function nobody defines
knownNames = set(pkgFn)
for fileBody in fileText.values(): knownNames.update(re.findall(r'^\s*(?:function\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*\(\)', fileBody, re.M))
## The file each name is defined in, from the whole text: a column-one definition settles the name, an indented one only where the name has none, and a self-replacing stub is no definition.
defFile, defFileIndented = {}, {}
for codePath in codeFiles:
    for lineText in fileText[codePath].split('\n'):
        matchObj = re.match(r'^(\s*)(?:function\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*\(\)', lineText)
        if not matchObj or 'unset -f ' + matchObj.group(2) in lineText: continue
        (defFileIndented if matchObj.group(1) else defFile).setdefault(matchObj.group(2), codePath)
for nameKey, codePath in defFileIndented.items(): defFile.setdefault(nameKey, codePath)
for filePath in glob.glob('sh-test/**/*.sh', recursive=True):
    knownNames.update(re.findall(r'^\s*([A-Za-z_][A-Za-z0-9_]*)\(\)', open(filePath, errors='replace').read(), re.M))
for filePath in glob.glob('../myx.distro-*/sh-lib/**/*', recursive=True) + glob.glob('../myx.distro-*/sh-scripts/*'):
    if os.path.isfile(filePath):
        knownNames.update(re.findall(r'^\s*([A-Za-z_][A-Za-z0-9_]*)\(\)', open(filePath, errors='replace').read(), re.M))
famRe = re.compile(r'(?:^|[;|&(`]|\$\(|\bthen\b|\bdo\b|\belse\b|\bif\b|\bwhile\b|!|\{)\s*((?:Agents|DistroAgents|Agent[A-Z][a-z]+Tools)[A-Za-z0-9_]*)(?![A-Za-z0-9_.=\[])')
for codePath in codeFiles:
    ## The universal harness is left out on purpose, as `unreached` leaves it out: its served-mode stubs are its own.
    if codePath.startswith('sh-lib/harness/AgentsUniversalHarness.sh'): continue
    seenAt = set()
    fileLines = fileText[codePath].split('\n')
    for lineNo, lineText in enumerate(fileLines, 1):
        if lineText.lstrip().startswith('#'): continue
        codeLine = re.sub(r"'[^']*'", "''", lineText) ; codeLine = re.sub(r'"(?:[^"\\$]|\\.|\$(?!\())*"', '""', codeLine)
        if re.match(r'^\s*local\s', codeLine): continue
        codeLine = re.sub(r'^\s*[A-Za-z0-9_*.|:-]+\)(\s|$)', ' ', codeLine)
        ## A line the load graph never read is text: a heredoc body, or a single-quoted string across lines.
        if lineNo not in lineFn[codePath]: continue
        for matchObj in famRe.finditer(codeLine):
            callName = matchObj.group(1)
            ## A call the same function, arm or file tests for with `type F` is the package's optional form, its own guard being the load: no row.
            if (lineNo, callName) in seenAt or any(re.search(r'\btype\s+' + re.escape(callName) + r'\b', fileLines[aboveIdx]) for aboveIdx in range(max(0, lineNo - 4), lineNo - 1)): continue
            seenAt.add((lineNo, callName))
            if callName not in knownNames and callName not in generatedCalls: addRow('undefined-call', codePath, lineNo, f'{callName} is defined nowhere') ; continue
            defOwner = defFile.get(callName)
            if not defOwner or defOwner == codePath or callName == 'AgentsContext': continue
            ## What is loaded when line n runs: its loaders' loads, the file's own arm-free loads, and the scope's loads before the call in its own case arm or an enclosing one, with what those load in turn.
            pathDirect = set(ctxPath[codePath]) | set(ownLoads.get(codePath, ()))
            for atLine, loadArm, pathName in scopeLoadAt.get((codePath, lineFn[codePath].get(lineNo)), ()):
                if atLine <= lineNo and loadArm == lineArm[codePath].get(lineNo, ())[:len(loadArm)]: pathDirect.add(pathName)
            if defOwner in ownClosure(pathDirect): continue
            if defOwner in wireFiles or defOwner in frontDoorGates or (defOwner == mcpClientFile and codePath in mcpClientReachedByCoreGated): continue
            addRow('undefined-call', codePath, lineNo, f'{callName} of {defOwner} is not loaded on this path')
# --- guarded loads: the guard names a function its file defines, and the guarded code calls
guardRe = re.compile(r'type ([A-Za-z_][A-Za-z0-9_]*) > /dev/null 2>&1 \|\| \. "\$MDLT_ORIGIN/myx/myx\.distro-agents/((?:sh-lib|sh-scripts)/[^"]+)"')
anyDef = re.compile(r'^\s*([A-Za-z_][A-Za-z0-9_]*)\(\)\s*\{')
fileDefs = collections.defaultdict(set)
for codePath in codeFiles:
    for lineText in fileText[codePath].split('\n'):
        matchObj = anyDef.match(lineText)
        if matchObj: fileDefs[codePath].add(matchObj.group(1))
for codePath in codeFiles:
    fileLines = fileText[codePath].split('\n')
    for lineIdx, lineText in enumerate(fileLines):
        if lineText.lstrip().startswith('#'): continue
        matchObj = guardRe.search(lineText)
        if not matchObj or matchObj.group(2) not in fileDefs: continue
        fnName, guardTarget = matchObj.group(1), matchObj.group(2)
        if fnName not in fileDefs[guardTarget]:
            addRow('guard-target', codePath, lineIdx + 1, f'{fnName} is not defined in {guardTarget}') ; continue
        if lineFn[codePath].get(lineIdx + 1) is None:
            ## a top-level load guards the whole file's own calls, not one function's
            guardedText = lineText[matchObj.end():] + '\n' + '\n'.join(fileLines[lineIdx + 1:])
        else:
            scanIdx, bodyLines = lineIdx + 1, []
            ## the guarded code: to the end of its function, or of its case arm (`;;`), whichever comes first
            while scanIdx < len(fileLines) and not fileLines[scanIdx].startswith('}') and not anyDef.match(fileLines[scanIdx]):
                if not fileLines[scanIdx].lstrip().startswith('#'): bodyLines.append(fileLines[scanIdx])
                if fileLines[scanIdx].rstrip().endswith(';;'): break
                scanIdx += 1
            guardedText = lineText[matchObj.end():] + '\n' + ('' if lineText.rstrip().endswith(';;') else '\n'.join(bodyLines))
        callList = {defItem for defItem in fileDefs[guardTarget] if re.search(r'(?<![A-Za-z0-9_])' + re.escape(defItem) + r'(?![A-Za-z0-9_])', guardedText)}
        ## The gate of a file is its main function, named as the file: the file's name without its dots and its `.decl.include`, `.exec.include` or `.fn.sh` tail.
        gateName = re.sub(r'\.(decl|exec)\.include$|\.fn\.sh$', '', os.path.basename(guardTarget)).replace('.', '')
        if callList and fnName != gateName and fnName not in callList and not re.search(r'(?<![A-Za-z0-9_])' + re.escape(fnName) + r'(?![A-Za-z0-9_])', guardedText):
            addRow('guard-name', codePath, lineIdx + 1, f'{fnName} guards a load whose code calls {sorted(callList)[0]} of {guardTarget}')
# --- a guard on an op arm: the arm's result is the sourced file's, so the file must run every time
for codePath in codeFiles:
    if not codePath.startswith('sh-scripts/'): continue
    fileLines = fileText[codePath].split('\n')
    for lineIdx in range(1, len(fileLines) - 1):
        if re.match(r'^\s*--[a-z0-9-]+\)\s*$', fileLines[lineIdx - 1]) and fileLines[lineIdx + 1].strip() == 'return $?' and guardRe.search(fileLines[lineIdx]):
            addRow('guarded-op', codePath, lineIdx + 1, 'an op arm sources its file behind a guard: a second call in one process runs nothing')
# --- a load whose literal path names no file
anyLoadRe = re.compile(r'\.\s+"\$MDLT_ORIGIN/myx/myx\.distro-agents/((?:sh-lib|sh-scripts)/[A-Za-z0-9._/-]+)"')
for codePath in codeFiles:
    for lineNo, lineText in enumerate(fileText[codePath].split('\n'), 1):
        if lineText.lstrip().startswith('#'): continue
        for matchObj in anyLoadRe.finditer(lineText):
            if not os.path.isfile(matchObj.group(1)): addRow('load-missing', codePath, lineNo, f'{matchObj.group(1)} is no file')
if breachRows: print('\n'.join(sorted(breachRows)))
