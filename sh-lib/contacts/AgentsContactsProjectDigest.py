#!/usr/bin/env python3
## AgentsContactsProjectDigest.py <source folder> -- the digest of each project over the files it declares, for AgentsTools.ContactsProjects.decl.include.
## Takes on stdin `<project> <access:...|part:...> <path below the project>` a declaration, a TAB between: an access file, or the folder of a part with every file in it.
## Gives `<project> <sha256>` a project: over its declarations in byte order, then over each file, its path below the project, its length and its bytes, in byte order of the paths.
## A link on the way to such a file or in such a folder is not followed, and a file that cannot be read is none to approve: then `<project> no digest: <why>`.

import hashlib
import os
import stat
import sys


class Unapprovable(Exception):
    pass


def shown(pathBytes):
    return pathBytes.decode("utf-8", "backslashreplace").replace("\t", " ").replace("\n", " ")


def raiseWalk(walkError):
    raise walkError


def takeFile(projectFolder, belowPath, fileBytes):
    fullPath = os.path.join(projectFolder, belowPath)
    fileMode = os.lstat(fullPath).st_mode
    if stat.S_ISLNK(fileMode):
        raise Unapprovable(shown(belowPath) + " is a link")
    if not stat.S_ISREG(fileMode):
        raise Unapprovable(shown(belowPath) + " is no plain file")
    with open(fullPath, "rb") as fileStream:
        fileBytes[belowPath] = fileStream.read()


sourceFolder = os.fsencode(sys.argv[1])
declaredOf = {}
for rowBytes in sys.stdin.buffer.read().split(b"\n"):
    if rowBytes:
        projectName, declareText, declarePath = rowBytes.split(b"\t", 2)
        declaredOf.setdefault(projectName, []).append((declareText, declarePath))
for projectName, declaredList in declaredOf.items():
    projectFolder = os.path.join(sourceFolder, projectName)
    fileBytes = {}
    try:
        for declareText, declarePath in declaredList:
            # a path the readers pass over is read by nobody
            if declarePath.startswith(b"/") or b".." in declarePath:
                continue
            declarePath = os.path.normpath(declarePath)
            walkedPath = b""
            for pathName in declarePath.split(b"/"):
                walkedPath = os.path.join(walkedPath, pathName)
                if os.path.islink(os.path.join(projectFolder, walkedPath)):
                    raise Unapprovable(shown(walkedPath) + " is a link")
            fullPath = os.path.join(projectFolder, declarePath)
            if declareText.startswith(b"access:"):
                if os.path.exists(fullPath):
                    takeFile(projectFolder, declarePath, fileBytes)
            elif os.path.isdir(fullPath):
                for folderPath, folderNames, fileNames in os.walk(fullPath, onerror=raiseWalk):
                    for entryName in folderNames:
                        entryPath = os.path.join(folderPath, entryName)
                        if os.path.islink(entryPath):
                            raise Unapprovable(shown(os.path.relpath(entryPath, projectFolder)) + " is a link")
                    for entryName in fileNames:
                        takeFile(projectFolder, os.path.normpath(os.path.relpath(os.path.join(folderPath, entryName), projectFolder)), fileBytes)
        digestSum = hashlib.sha256(b"\n".join(sorted(declareText for declareText, _ in declaredList)) + b"\0")
        for belowPath in sorted(fileBytes):
            digestSum.update(belowPath + b"\0" + str(len(fileBytes[belowPath])).encode() + b"\0" + fileBytes[belowPath])
        digestText = digestSum.hexdigest()
    except Unapprovable as whyNot:
        digestText = "no digest: " + str(whyNot)
    except OSError as readError:
        digestText = "no digest: " + shown(os.fsencode(readError.filename or b"a file")) + " cannot be read"
    sys.stdout.buffer.write(projectName + b"\t" + digestText.encode() + b"\n")
