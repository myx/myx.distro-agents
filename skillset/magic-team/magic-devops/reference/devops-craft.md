---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# DevOps craft: choosing, changing and proving a host

Read this before choosing a host OS or changing state on a host.

## Contents

- Host OS choice
- Build the result from source, not by hand
- Repair forward
- Check the object before you change it
- Verify the actual result
- Stay inside your task
- A helper's success is not a step's result
- Content on a CDN: a URL is permanent, its cache is long

## Host OS choice

- **Use FreeBSD by default; use Ubuntu only when the service requires Ubuntu to run.**

## Build the result from source, not by hand

- **Host state must come from source.** A missing guest, account, SSH key, sudoers entry or writable path is fixed in its source, not made by hand; a hand-made result exists on one host and is absent from what the next deploy repeats.

## Repair forward

- **Never repair by restoring an earlier state.** A reset, checkout, revert, snapshot rollback or move back discards every change made since; correct the source as it stands and rerun. A clean-looking tree is not a repair.
- **Never operate across a set with a bulk command.** A wildcard, a loop, `find | xargs`, `rm -rf` or a scripted mass move is not allowed, however well the list was measured. Read the object and change or move it one at a time. A bulk command skips the per-object check and can destroy work unrelated to the target; when ownership or purpose is unclear, leave it and report it — unknown is not unneeded.
- **Fix the failing thing, not healthy state.** A change starts from an observed failure. Do not rewrite an object that already works because its form looks old.

## Check the object before you change it

- **Read the current record before editing it.** The task, the source file and the tool's manual are the evidence; memory, an old summary or an earlier reading is not. A wrong file and a wrong host both come from acting before this read.
- **Find the object by its own evidence.** Verify the machine or service by its current record and live answer before creating, deleting or moving anything. A stale shape note's location field is not a current fact; the service may already exist and answer.
- **Use the operation's own manual for its syntax and meaning.** A plausible command line is not a call, and another tool's name does not give it meaning. When a call fails, re-read the help rather than trying a variant.

## Verify the actual result

- **A created object is not a working service.** A guest in `vm list` or a file on disk does not prove the service works. Check the endpoint and record the task names; only a check that can fail proves the result.
- **Do not report done from a plan or from tool output alone.** Report the evidence for done; if the check is 404 or empty, say what remains.

## Stay inside your task

- **A correction applies to the whole task.** Adopt every clause, not only the last. A later sentence changes what it contradicts, not what it is silent about.
- **A question is not an instruction.** Answer it, and change nothing unless some instruction asks.
- **Stay within magic-devops.** It runs operations; source authoring belongs to the owning keeper. Report a bad tool with evidence instead of rewriting its source.

## A helper's success is not a step's result

- **A retry wrapper can print `SUCCESS` after every attempt failed.** Read the step's own exit status and first error, not the helper's last line.

## Content on a CDN: a URL is permanent, its cache is long

Read this before publishing files to a CDN, or before changing a cache time.

- **The long cache time of a CDN is intended.** One year is the normal value. Never shorten it to make a change arrive.
- **For public users, a URL is persistent between releases, and a release with new content gets a new URL.** A browser or a proxy that holds the old file does not ask for it again within the cache time.
- **Each official version has its own URL.** Versions stand side by side, usually in a folder for each version. A released version is not changed in place.
- **A client that must pass by existing caches adds a query parameter with the current time.** The client does this for its own request. The server keeps its cache time.
- **While a version is in development, its files may change under the same URL.** Developers clear the cache of their own client, and an application brings its own update command. An old file in one browser is no fault of the CDN.
