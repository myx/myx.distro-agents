---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# DevOps craft: host OS, bootstrap and deploy identity

Read this before choosing a host OS or fixing a deploy that stops early.

## Contents

- Host OS choice
- Build the result from source, not by hand
- A helper's success is not a step's result

## Host OS choice

- **Use FreeBSD by default; use Ubuntu only when the service requires Ubuntu to run.**

## Build the result from source, not by hand

- **Host state must come from source.** A missing guest, account, SSH key, sudoers entry or writable path is fixed in its source, not made by hand; a hand-made result exists on one host and is absent from what the next deploy repeats.

## A helper's success is not a step's result

- **A retry wrapper can print `SUCCESS` after every attempt failed.** Read the step's own exit status and first error, not the helper's last line.
