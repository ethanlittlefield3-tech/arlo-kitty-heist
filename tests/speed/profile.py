#!/usr/bin/env python3
"""Which script functions cost the time, over a whole run and in its slowest pictures.

    python3 tests/speed/profile.py res://tests/speed/worst.tscn --only=half
    python3 tests/speed/profile.py --top=30 --worst=5 res://flow/main.tscn --free --quit=20

Starts the game without a window, listens to what Godot tells its editor's profiler, and adds it
up. The game switches the profiler on by itself: the autoload `Quality` does when it sees
--measure. Times are higher than in a normal run (counting costs time): compare, don't quote.
`self` is a function without the ones it calls; engine calls are listed by themselves, all
scripts together. A call by name (`x.call("y")`) counts what it calls once more, so those are
left out.
"""
import socket, struct, subprocess, sys, os, threading

BY_NAME = ("Object.call", "Object.callv", "Object.call_deferred", "Callable.call", "Object.emit_signal", "Node.call")
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GODOT = os.environ.get("GODOT", os.path.join(ROOT, "tools/godot/godot"))


def value(b, o):
    """One value in Godot's own format: (value, where the next one starts)."""
    head = struct.unpack_from("<I", b, o)[0]
    o += 4
    kind, wide = head & 0xFF, head & 0x10000
    if kind == 0:
        return None, o
    if kind == 1:
        return struct.unpack_from("<I", b, o)[0] != 0, o + 4
    if kind == 2:
        return (struct.unpack_from("<q", b, o)[0], o + 8) if wide else (struct.unpack_from("<i", b, o)[0], o + 4)
    if kind == 3:
        return (struct.unpack_from("<d", b, o)[0], o + 8) if wide else (struct.unpack_from("<f", b, o)[0], o + 4)
    if kind in (4, 21):
        n = struct.unpack_from("<I", b, o)[0]
        return b[o + 4:o + 4 + n].decode("utf8", "replace"), o + 4 + (n + 3 & ~3)
    if kind == 28:
        n = struct.unpack_from("<I", b, o)[0] & 0x7FFFFFFF
        o += 4
        out = []
        for _ in range(n):
            v, o = value(b, o)
            out.append(v)
        return out, o
    raise ValueError(f"kind {kind}")


def pack(v):
    if isinstance(v, bool):
        return struct.pack("<II", 1, int(v))
    if isinstance(v, int):
        return struct.pack("<Iq", 2 | 0x10000, v)
    if isinstance(v, str):
        e = v.encode()
        return struct.pack("<II", 4, len(e)) + e + b"\0" * (-len(e) % 4)
    return struct.pack("<II", 28, len(v)) + b"".join(pack(x) for x in v)


def main():
    top, worst, rest = 25, 3, []
    for a in sys.argv[1:]:
        if a.startswith("--top="):
            top = int(a[6:])
        elif a.startswith("--worst="):
            worst = int(a[8:])
        else:
            rest.append(a)
    scene = rest.pop(0)
    srv = socket.create_server(("127.0.0.1", 0))
    port = srv.getsockname()[1]
    game = subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--fixed-fps", "60", "--remote-debug", f"tcp://127.0.0.1:{port}", scene, "--", "--measure", *rest],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    said = []
    threading.Thread(target=lambda: said.extend(game.stdout), daemon=True).start()
    srv.settimeout(30)
    conn, _ = srv.accept()
    conn.settimeout(240)
    names, frames, steps, buf = {}, [], [], b""
    while True:
        try:
            more = conn.recv(1 << 20)
        except (TimeoutError, ConnectionResetError):
            break
        if not more:
            break
        buf += more
        o = 0
        while len(buf) - o >= 4:
            n = struct.unpack_from("<I", buf, o)[0]
            if len(buf) - o - 4 < n:
                break
            msg = buf[o + 4:o + 4 + n]
            o += 4 + n
            try:
                (what, thread, data), _ = value(msg, 0)
            except (ValueError, struct.error, TypeError):
                continue
            if what == "servers:function_signature":
                names[data[1]] = data[0]
            elif what in ("servers:profile_frame", "servers:profile_total"):
                if what.endswith("total"):
                    continue
                i = 7
                for _ in range(data[6]):
                    i += 2 + data[i + 1]
                k = data[i]
                i += 1
                rows = [[names.get(data[j], "?")] + data[j + 1:j + 5] for j in range(i, i + k, 5)]
                frames.append((data[0], data[1:6], [r for r in rows if not r[0].endswith(BY_NAME)]))
            elif what == "speed:step":        # worst.gd: from here on something else is measured
                if data[0] == "":
                    frames.clear()
                else:
                    steps.append((data[0], len(frames)))
            elif what == "debug_enter":
                print("SCRIPT ERROR:", data)
                r = pack(["continue", thread, []])
                conn.sendall(struct.pack("<I", len(r)) + r)
        buf = buf[o:]
    game.wait(30)
    print("".join(l for l in said if not l.startswith("Godot Engine") and l.strip()))
    if not frames:
        sys.exit("nothing was measured")

    def show(rows, n):
        for name, (calls, own, whole) in sorted(rows.items(), key=lambda r: -r[1][1])[:n]:
            name = name.replace("res://", "").replace("::", ":")
            if ":0:" in name:
                name = "(engine) " + name.split(":0:")[1]
            print(f"  {own * 1000:9.2f} ms self {whole * 1000:9.2f} ms whole {calls:8d} calls  {name}")

    steps = steps or [("", 0)]
    for k, (step, first) in enumerate(steps):
        part = frames[first:steps[k + 1][1] if k + 1 < len(steps) else None]
        total = {}
        for _, _, fs in part:
            for name, calls, own, whole, inner in fs:
                t = total.setdefault(name, [0, 0.0, 0.0])
                t[0] += calls
                t[1] += own
                t[2] += whole
        print(f"\n=== {step or 'everything'}: {len(part)} pictures, added up, by a function's own time")
        show(total, top)
        for no, times, fs in sorted(part, key=lambda f: -(f[1][1] + f[1][2]))[:worst]:
            print(f"\n  slow picture {no}: _process {times[1] * 1000:.1f} ms, a tick {times[2] * 1000:.1f} ms, of that Jolt {times[3] * 1000:.1f}")
            show({f[0]: (f[1], f[2], f[3]) for f in fs}, 14)


main()
