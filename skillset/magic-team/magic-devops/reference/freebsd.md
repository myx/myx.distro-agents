---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# FreeBSD

Read this for FreeBSD host and guest filesystem norms.

## Contents

- Host and guest filesystems

## Host and guest filesystems

- **FreeBSD only: the host filesystem is ZFS; the guest filesystem is UFS.** A guest disk is a host zvol; that block device holds UFS, not a ZFS dataset. Do not look for guest filesystems in the host's ZFS datasets.
