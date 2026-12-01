#!/usr/bin/env python3
## runner-slot-keeper.py -- the slot keeper of sh-test/AgentsRunTests.sh, one small program for both ends of a slot: every change to the one state file
## ($dir/state: `H <pid>` a slot held, `W <pid>` one asked for, in arrival order) is made under an exclusive lock on $dir/lock, which the system gives back by
## itself when its holder dies, and an entry whose process no longer exists is dropped at every read.
##   take <dir> <default budget> <fd to say it on> <said marker> <started file> <hand lock> <own folder> <timeout> <command...>
##     asks for a slot as this very process, waits its place in the line, and while another session holds the hand lock, then lowers its priority,
##     runs the command as its child, the leader of a process group of its own, ends it at its time limit, and ends what it left in that group:
##     the slot is held by this keeper's pid from before the test starts until it is gone.
##   give <dir> <pid>   gives that process's slot back at once, where the runner saw it end.
import errno
import fcntl
import glob
import os
import re
import signal
import sys
import time


def die(text):
    sys.stderr.write("AgentsRunTests.sh: %s\n" % text)
    sys.exit(255)


args = sys.argv[1:]
if len(args) < 2:
    die("the slot keeper takes a mode and a folder")
mode, state_dir = args[0], args[1]
args = args[2:]


def locked(code):
    try:
        lock = open(os.path.join(state_dir, "lock"), "a")
    except OSError as error:
        die("cannot open %s/lock: %s" % (state_dir, error.strerror))
    try:
        fcntl.flock(lock, fcntl.LOCK_EX)
        return code()
    finally:
        lock.close()


def alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except OSError as error:
        return error.errno == errno.EPERM


def load():
    held, asked = [], []
    try:
        with open(os.path.join(state_dir, "state")) as handle:
            for line in handle:
                found = re.match(r"^H ([0-9]+)$", line)
                if found:
                    held.append(int(found.group(1)))
                found = re.match(r"^W ([0-9]+)$", line)
                if found:
                    asked.append(int(found.group(1)))
    except OSError:
        pass
    return [pid for pid in held if alive(pid)], [pid for pid in asked if alive(pid)]


def save(held, asked):
    temporary = os.path.join(state_dir, "state.%d" % os.getpid())
    try:
        with open(temporary, "w") as out:
            out.write("".join("H %d\n" % pid for pid in held) + "".join("W %d\n" % pid for pid in asked))
        os.rename(temporary, os.path.join(state_dir, "state"))
    except OSError as error:
        die("cannot write %s: %s" % (temporary, error.strerror))


if mode == "give":
    give_pid = int(args[0])

    def give():
        held, asked = load()
        save([pid for pid in held if pid != give_pid], [pid for pid in asked if pid != give_pid])

    locked(give)
    sys.exit(0)

if mode != "take" or len(args) < 8:
    die("the slot keeper takes `take` with its arguments, or `give`")
default, say, said, started, hand, own, timeout = args[0], int(args[1]), args[2], args[3], args[4], args[5], int(args[6])
command = args[7:]
me = os.getpid()


def held_by_another():
    """The hand lock, where another session holds it: what that session wrote in it, on one line. Empty where no other holds it."""
    if own == "" or not os.path.isdir(hand):
        return ""
    note = ""
    for name in sorted(glob.glob(os.path.join(hand, "*"))):
        try:
            with open(name, errors="replace") as handle:
                note += " " + handle.read()
        except OSError:
            pass
    note = re.sub(r"\s+", " ", note)
    note = re.sub(r"^ | $", "", note)
    if own in re.split(r"[^A-Za-z0-9._-]+", note):
        return ""
    return "(no owner written in it)" if note == "" else note[:200]


def ask():
    held, asked = load()
    budget = int(default)
    try:
        with open(os.path.join(state_dir, "budget")) as handle:
            text = handle.readline().rstrip()
            if re.match(r"^[1-9][0-9]*$", text):
                budget = int(text)
    except OSError:
        pass
    if me not in asked:
        asked.append(me)
    place = asked.index(me)
    got, tell = 0, 0
    other = held_by_another()
    if other == "" and place < budget - len(held):
        asked.pop(place)
        held.append(me)
        got = 1
    else:
        # said once a minute at most for a whole run, whichever of its tests waits
        try:
            quiet = time.time() - os.stat(said).st_mtime < 60
        except OSError:
            quiet = False
        if not quiet:
            try:
                open(said, "w").close()
            except OSError:
                pass
            tell = 1
    save(held, asked)
    return got, len(held), budget, tell, other


while True:
    got, used, budget, tell, other = locked(ask)
    if got:
        break
    if tell:
        try:
            out = os.fdopen(os.dup(say), "w")
            if other != "":
                out.write("# AgentsRunTests.sh: a test waits: another session holds %s by hand (%s), and no test starts beside a run that holds it\n" % (hand, other))
            else:
                out.write("# AgentsRunTests.sh: a test waits for a worker slot: %d of %d in use on this machine, the one budget every runner shares (%s)\n" % (used, budget, state_dir))
            out.close()
        except OSError:
            pass
    time.sleep(0.2)

try:
    with open(started, "w") as out:
        out.write("%d\n" % int(time.time()))
except OSError:
    pass
try:
    os.close(say)
except OSError:
    pass
try:
    if os.getpriority(os.PRIO_PROCESS, 0) < 10:
        os.setpriority(os.PRIO_PROCESS, 0, 10)
except OSError:
    pass
## THE TEST'S WHOLE PROCESS GROUP ENDS WITH IT. The test runs as a child of this keeper, the leader of a group of its own;
## the keeper waits for it, ends it at its time limit, at a signal to the keeper, or once the runner is gone, and then ends
## whatever the test left in its group. The leader is waited for without being reaped, so the group id stays
## this test's own, never another's, until the group has been signalled.
try:
    child = os.fork()
except OSError as error:
    die("cannot start %s: %s" % (" ".join(command), error.strerror))
if child == 0:
    os.setpgid(0, 0)
    try:
        os.execvp(command[0], command)
    except OSError as error:
        sys.stderr.write("AgentsRunTests.sh: cannot start %s: %s\n" % (" ".join(command), error.strerror))
        os._exit(127)
try:
    os.setpgid(child, child)
except OSError:
    pass
def end_group(group_signal):
    ## The group is signalled only while its leader is this keeper's own child, alive or not yet reaped.
    try:
        os.killpg(child, group_signal)
    except OSError:
        pass


## The command line of each pid given, read once: a name a reader can check, never a count.
def command_of(pids):
    """The command line of each pid given, read once: a name a reader can check, never a count."""
    wanted = set(str(pid) for pid in pids)
    found = {}
    for line in os.popen("ps -A -o pid= -o stat= -o command=").read().splitlines():
        parts = line.split(None, 2)
        if len(parts) < 3 or parts[0] not in wanted:
            continue
        if parts[1].startswith("Z"):
            continue
        found[parts[0]] = parts[2].strip()
    return found


## Every process whose ancestor is the test's leader: a stand-in the test gave a group of its own (`set -m`) is in no other net.
def test_tree(root):
    rows = [line.split() for line in os.popen("ps -A -o pid= -o ppid=").read().splitlines() if len(line.split()) == 2]
    parent = {pid: ppid for pid, ppid in rows}
    found = []
    for pid in parent:
        walk, hops = pid, 0
        while walk in parent and hops < 64:
            if parent[walk] == str(root):
                found.append(pid)
                break
            walk = parent[walk]
            hops += 1
    return [pid for pid in found if pid != str(root)]

def end_tree(group_signal, pids=None):
    for tree_pid in (test_tree(child) if pids is None else pids):
        try:
            os.kill(int(tree_pid), group_signal)
        except OSError:
            pass

stop_reason = []
for stop_signal in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
    signal.signal(stop_signal, lambda signum, frame: stop_reason.append(signum))
runner_pid = os.getppid()
deadline = time.time() + timeout if timeout > 0 else None


## Whether the leader has ended, and it is not yet reaped, so its process group id is still this test's own.
## Three ways were tried and only this one is portable. The os module of the python 3.9 this machine runs
## (/usr/bin/python3, 3.9.6) has no os.waitid, and it raised AttributeError on every test, so a passing test reported
## FAIL. os.waitpid's WNOWAIT is a Linux extension: Darwin refuses it with EINVAL. A leader that has ended and is not
## reaped is in the process table in state Z, on every one of the three systems, and that is what this reads.
def ended_unreaped():
    for line in os.popen("ps -A -o pid= -o stat=").read().splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[0] == str(child):
            return parts[1].startswith("Z")
    return True


## What the test left is named before it is ended: a pid written after the signal would be a number nobody can check.
left_behind = {}
while True:
    if ended_unreaped():
        break
    if stop_reason or (deadline is not None and time.time() >= deadline) or os.getppid() != runner_pid:
        if not stop_reason and deadline is not None and time.time() >= deadline:
            stop_reason.append(signal.SIGALRM)
            ## A TEST ENDED AT ITS TIME LIMIT SAYS SO (S6.47). The marker beside its start stamp is what its runner
            ## reads, and the line in its own log is what a person reading the test's output sees. Without them a test
            ## that printed "ok" and then hung reads as a failure whose last word was "ok".
            try:
                with open(started + ".limit", "w") as limit_out:
                    limit_out.write("ended at its time limit of %d seconds\n" % timeout)
            except OSError:
                pass
            sys.stdout.write("# AgentsRunTests.sh: this test was ended at its time limit of %d seconds, so its output stops there and the test did not finish\n" % timeout)
            sys.stdout.flush()
        ## Read the tree BEFORE any signal: the first signal ends the processes it was aimed at, and a stand-in under `set -m` is then no
        ## descendant of the leader any more, so a later read would miss it and it would live its whole sleep out under launchd.
        tree_before = test_tree(child)
        end_group(signal.SIGTERM)
        end_tree(signal.SIGTERM, tree_before)
        for leader_wait in range(50):
            if ended_unreaped():
                break
            time.sleep(0.1)
        else:
            end_group(signal.SIGKILL)
            end_tree(signal.SIGKILL, tree_before)
        ended_unreaped()
        break
    time.sleep(0.2)
## The leader has ended and is not yet reaped: what is left of this test ends now -- its process group and every process whose ancestor is the
## leader, so a stand-in the test gave a group of its own (`set -m`) is ended too, never left to outlive it.
left_over = [line.split()[0] for line in os.popen("ps -A -o pid= -o pgid=").read().splitlines() if line.split()[1:2] == [str(child)] and line.split()[0] != str(child)]
left_tree = test_tree(child)
for named_pid, named_line in command_of(left_over).items():
    left_behind.setdefault(named_pid, named_line)
for named_pid, named_line in command_of(left_tree).items():
    left_behind.setdefault(named_pid, named_line)
## A child the test gave a group of its own and left, init its parent, is in neither net: a process whose command names a rig the test
## listed (MDAT_SUITE_RIG_LIST, under the workspace's sh-test scratch alone) is the test's own too.
rig_root = os.environ.get("MMDAPP", "").rstrip("/") + "/.local/agents/scratch/sh-test/"
rig_folders = []
try:
    with open(os.environ.get("MDAT_SUITE_RIG_LIST") or "/nonexistent", encoding="utf-8", errors="replace") as rig_list:
        rig_folders = [line.strip().rstrip("/") for line in rig_list if line.strip().startswith(rig_root) and len(line.strip().rstrip("/")) > len(rig_root)]
except OSError:
    pass
## A tooling thread a rig lock names (`<pid> <start>` in a file named lock or thread.lock) is the threads-end step's to end, never the test's leak.
rig_locked = set()
for rig_folder in rig_folders:
    for lock_dir, lock_subdirs, lock_names in os.walk(rig_folder):
        for lock_name in lock_names:
            if lock_name not in ("lock", "thread.lock"):
                continue
            try:
                with open(os.path.join(lock_dir, lock_name), encoding="utf-8", errors="replace") as lock_file:
                    lock_words = lock_file.readline().split()
            except OSError:
                continue
            if lock_words and lock_words[0].isdigit():
                rig_locked.add(lock_words[0])
rig_named = []
for rig_line in (os.popen("ps -A -o pid= -o stat= -o command=").read().splitlines() if rig_folders else []):
    rig_parts = rig_line.split(None, 2)
    if len(rig_parts) < 3 or rig_parts[1].startswith("Z") or rig_parts[0] in (str(child), str(os.getpid())) or rig_parts[0] in rig_locked:
        continue
    for rig_folder in rig_folders:
        rig_at = rig_parts[2].find(rig_folder)
        if rig_at >= 0 and rig_parts[2][rig_at + len(rig_folder):rig_at + len(rig_folder) + 1] in ("", "/", " "):
            rig_named.append(rig_parts[0])
            left_behind.setdefault(rig_parts[0], rig_parts[2].strip())
            break
left_behind = {pid: line for pid, line in left_behind.items() if int(pid) != child and not line.startswith("[")}
if left_behind or left_over or left_tree:
    end_group(signal.SIGTERM)
    end_tree(signal.SIGTERM, left_tree + rig_named)
    time.sleep(1)
    end_group(signal.SIGKILL)
    end_tree(signal.SIGKILL, left_tree + rig_named)
    time.sleep(0.2)
    ## Read back: a process still there after the kill is named, never reported as ended.
    for named_pid, named_line in command_of(left_behind).items():
        sys.stdout.write("leak-survivor: %s %s\n" % (named_pid, named_line))
    if left_behind:
        sys.stdout.write("leak-pids: %s\n" % " ".join(sorted(left_behind, key=int)))
        for named_pid in sorted(left_behind, key=int):
            sys.stdout.write("leak-pid: %s %s\n" % (named_pid, left_behind[named_pid]))
        sys.stdout.write("# AgentsRunTests.sh: the test left %d process(es) running, named above, ended at its end -- the test fails for it\n" % len(left_behind))
    else:
        sys.stdout.write("# AgentsRunTests.sh: the test left %d process(es) in its process group and %d beside it, ended at its end\n" % (len(left_over), len(left_tree)))
    sys.stdout.flush()
status = os.waitpid(child, 0)[1]
if stop_reason and stop_reason[0] == signal.SIGALRM:
    sys.exit(128 + signal.SIGALRM)
if left_behind:
    sys.exit(1)
if os.WIFSIGNALED(status):
    sys.exit(128 + os.WTERMSIG(status))
sys.exit(os.WEXITSTATUS(status))
