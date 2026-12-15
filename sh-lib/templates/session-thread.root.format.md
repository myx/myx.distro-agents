---
maintainers: magic-coordinator, magic-librarian, magic-architect, keeper-myx, human-owner
---
# session-thread root — the first post of a coworking session's thread

Not a member/routine contract — this is the fixed text of the one post the tooling seeds a coworking session's thread with, in the team's own conversation (`magic-team`). The thread under it is the participants' own: everything else in it is a member's message. The tooling fills it (`AgentsSessionThreadRootFill.awk`) and posts it as the bot (`AgentsToolsSpawnProxyEventTrack`).

## Contents

- Summary
  - Goals
  - Scope
- Skeleton
  - root

# Summary

One short line that says a session started, which one, and who started it, then the server it runs on.

## Goals

- The root reads as the session's own, never as one participant's: it names no member as its owner, and carries no author line and no addressee.
- It is short: one line, the server the session runs on as a second, and the session's routine frames as a third, with no id block and no time. That detail is the tracking thread's.
- The server line exists because several rigs post to one team channel, and a reader must see which machine a session runs on.
- The frames line exists so a reader can see, at the session's own head, the path it starts on and where it stands on it.

## Scope

- Does: fix the text of the root post of a session thread.
- Doesn't: shape anything else in that thread. What follows the root is the participants' own.
- Doesn't: shape a tracking post. Those are another thread's, for the tooling (`event-track.post.format.md`).

# Skeleton

`{{session-name}}` is the session's name or comment, else its id. `{{started-by}}` is the member whose session brings the others in; its part is left out where that is not known. `{{server}}` is the host name of the machine the session runs on; its line is left out where that is not known. `{{routines}}` is the session's routine frames, bottom frame first, `<routine>:<state>` each; its line is left out where the session records no frame.

## root

```
🧵 Session *{{session-name}}*[[, started by {{started-by}}]]
[[Server: {{server}}]]
[[Routines: {{routines}}]]
```
