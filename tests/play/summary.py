#!/usr/bin/env python3
"""Reads the reports of play.sh and prints one list: errors first, then notes, results, times."""
import json, pathlib, sys

out = pathlib.Path(sys.argv[1])
reports = [json.loads(p.read_text()) for p in sorted(out.glob("*.json"))]
errors, notes, bad = {}, {}, 0
for r in reports:
    name = f"{r['run']}/{r['seed']}/{r['part']}"
    for e in r["errors"]:
        k = (e["kind"], e["text"][:90], e["where"].split(" < ")[0])
        m = errors.setdefault(k, {**e, "count": 0, "runs": []})
        m["count"] += e["count"]
        m["runs"].append(f"{name}@{e['first']}s")
    for n in r["notes"]:
        m = notes.setdefault(n["what"], {"count": 0, "places": []})
        m["count"] += n["count"]
        m["places"].append(f"({n['at'][0]}, {n['at'][1]}, {n['at'][2]}) {name}@{n['t']}s {n['more']}")

order = {"script": 0, "error": 1, "shader": 2, "warning": 3}
print(f"\n=== ERRORS AND WARNINGS: {len(errors)} kinds")
for k, e in sorted(errors.items(), key=lambda x: (order.get(x[0][0], 9), -x[1]["count"])):
    bad += k[0] != "warning"
    print(f"[{e['kind']}] x{e['count']}  {e['text'][:220]}\n      {e['where'][:420]}\n      {', '.join(e['runs'][:4])}")
print(f"\n=== NOTES: {len(notes)} kinds")
for what, n in sorted(notes.items(), key=lambda x: -len(x[1]["places"])):
    bad += 1
    print(f"x{n['count']} in {len(n['places'])} places  {what}")
    for p in n["places"][:5]:
        print("      " + p)
print("\n=== RESULTS")
for r in reports:
    for x in r["results"]:
        more = {k: v for k, v in x.items() if k not in ("ok", "what")}
        bad += not x["ok"]
        print(("PASS  " if x["ok"] else "FAIL  ") + x["what"] + "  " + json.dumps(more)[:420])
print("\n=== TIMES (ms on this machine: usual / one in a hundred / worst)")
for r in reports:
    c = r["clock"]
    def s(x): return f"{x['mid']}/{x['p99']}/{x['worst']}"
    print(f"{r['run']:6} seed {r['seed']} part {r['part']}: played {r['played']} s | scripts {s(c['scripts'])} | physics {s(c['physics'])} | frame {s(c['frame'])}"
          f" | awake {c['awake_most']} | loose {r['loose_most']} | nodes {r['nodes_most']} | {r['memory_mb']} MB | load {r['numbers'].get('load_ms', '?')} ms")
    extra = {k: v for k, v in r["numbers"].items() if k != "load_ms"}
    if extra:
        print("       " + json.dumps(extra)[:400])
for p in sorted(out.glob("*.dead")):
    bad += 1
    print(p.read_text().strip())
    print("   " + "\n   ".join(p.with_suffix(".log").read_text(errors="replace").splitlines()[-8:]))
print(f"\n{len(reports)} reports in {out}, {bad} things to look at")
sys.exit(1 if bad else 0)
