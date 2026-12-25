"""Makes the sound files: python3 audio/studio/build.py [--all] [names that start with these]"""
import fcntl
import importlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import maker  # noqa: E402

GROUPS = ["exo", "hits", "gadgets", "breaking", "robots", "city", "ui", "scenes", "taken"]   # taken stays last


def load():
    for g in GROUPS:
        if os.path.exists(os.path.join(HERE, g + ".py")):
            importlib.import_module(g)


def job(a):
    load()
    try:
        return maker.write(*a)
    except Exception as e:  # one bad recipe must not stop the rest
        import traceback
        traceback.print_exc()
        return a[0], a[1], str(e)


def main():
    load()
    words = [a for a in sys.argv[1:] if not a.startswith("--")]
    everything = "--all" in sys.argv
    old = maker.notes()
    todo = []
    for name, s in maker.SOUNDS.items():
        if words and not any(name.startswith(w) or w in name for w in words):
            continue
        st = maker.stamp(name)
        there = all(os.path.exists(maker.path_of(name, i)) for i in range(s["n"]))
        if everything or words or not there or old.get(name, {}).get("stamp") != st:
            todo += [(name, i) for i in range(s["n"])]
    t0 = time.time()
    bad = 0
    rows = {}
    lines = []
    into = tempfile.mkdtemp(prefix="breach_sounds_")
    todo = [(name, i, into) for name, i in todo]
    with ProcessPoolExecutor(int(os.environ.get("JOBS", os.cpu_count()))) as ex:
        for r in ex.map(job, todo, chunksize=2):
            if len(r) == 3:
                bad += 1
                print("BAD ", r[0], r[1], r[2])
                continue
            rows.setdefault(r[0], []).append(r[2:])
            lines.append(r[6])
    bad += pack(lines, into)
    shutil.rmtree(into)
    # Several people may build at once: the list is read again under a lock and only our rows change.
    lock = open(os.path.join(HERE, ".lock"), "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    old = maker.notes()
    for name, takes in rows.items():
        old[name] = dict(stamp=maker.stamp(name), n=maker.SOUNDS[name]["n"], loop=maker.SOUNDS[name]["loop"],
                         seconds=round(max(t[0] for t in takes), 3), lufs=round(sum(t[1] for t in takes) / len(takes), 1), ch=takes[0][3])
    if not words:
        for gone in [k for k in old if k not in maker.SOUNDS]:
            del old[gone]
        keep = {os.path.abspath(maker.path_of(n, i)) for n, s in maker.SOUNDS.items() for i in range(s["n"])}
        for d, _, fs in os.walk(maker.OUT):
            for f in fs:
                p = os.path.abspath(os.path.join(d, f))
                if p not in keep:
                    os.remove(p)
    json.dump(dict(sorted(old.items())), open(maker.NOTES, "w"), indent=0)
    write_bank(old)
    print("%d files, %d bad, %.0f s" % (len(todo) - bad, bad, time.time() - t0))
    return 1 if bad else 0


def pack(lines, into):
    """Godot itself writes the game's files."""
    if not lines:
        return 0
    root = os.path.abspath(os.path.join(HERE, "..", ".."))
    godot = os.environ.get("GODOT", os.path.join(root, "tools", "godot", "godot"))
    k = max(1, min(4, len(lines) // 60))
    jobs = []
    for j in range(k):
        list_ = os.path.join(into, "list%d.txt" % j)
        open(list_, "w").write("\n".join(lines[j::k]))
        jobs.append(subprocess.Popen([godot, "--headless", "--path", root, "--script", os.path.join(HERE, "pack.gd"), "--", "--list=" + list_], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True))
    bad = 0
    for p in jobs:
        out = p.communicate()[0]
        if p.returncode or "BAD" in out or "ERROR" in out:
            bad += 1
            print(out)
    return bad


def write_bank(old):
    """The list the game reads: an exported game cannot look into its own folders."""
    lines = ["class_name SfxBank", "extends RefCounted", "## Made by audio/studio/build.py: every sound file, how many takes, and whether it goes round.", "",
             "const FILES := {"]
    for name, o in sorted(old.items()):
        if name in maker.SOUNDS:
            lines.append('\t&"%s": [%d, %s, %.2f],' % (name, o["n"], "true" if o["loop"] else "false", o["seconds"]))
    lines += ["}", ""]
    open(os.path.join(HERE, "..", "bank.gd"), "w").write("\n".join(lines))


if __name__ == "__main__":
    sys.exit(main())
