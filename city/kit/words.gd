class_name CityWords extends RefCounted
## Letters and pictures for signs, built from flat bars: no fonts, no textures.

# each letter on a grid 4 wide, 6 high: lines from (x, y) to (x, y), y up
const LETTERS := {
	"A": [[0,0,0,5],[0,5,1,6],[1,6,3,6],[3,6,4,5],[4,5,4,0],[0,3,4,3]], "B": [[0,0,0,6],[0,6,3,6],[3,6,4,5],[4,5,4,4],[4,4,3,3],[3,3,0,3],[3,3,4,2],[4,2,4,1],[4,1,3,0],[3,0,0,0]],
	"C": [[4,5,3,6],[3,6,1,6],[1,6,0,5],[0,5,0,1],[0,1,1,0],[1,0,3,0],[3,0,4,1]], "D": [[0,0,0,6],[0,6,3,6],[3,6,4,5],[4,5,4,1],[4,1,3,0],[3,0,0,0]], "E": [[4,6,0,6],[0,6,0,0],[0,0,4,0],[0,3,3,3]],
	"F": [[4,6,0,6],[0,6,0,0],[0,3,3,3]], "G": [[4,5,3,6],[3,6,1,6],[1,6,0,5],[0,5,0,1],[0,1,1,0],[1,0,3,0],[3,0,4,1],[4,1,4,3],[4,3,2,3]], "H": [[0,0,0,6],[4,0,4,6],[0,3,4,3]], "I": [[2,0,2,6]],
	"J": [[4,6,4,1],[4,1,3,0],[3,0,1,0],[1,0,0,1]], "K": [[0,0,0,6],[4,6,0,3],[0,3,4,0]], "L": [[0,6,0,0],[0,0,4,0]], "M": [[0,0,0,6],[0,6,2,3],[2,3,4,6],[4,6,4,0]], "N": [[0,0,0,6],[0,6,4,0],[4,0,4,6]],
	"O": [[1,0,0,1],[0,1,0,5],[0,5,1,6],[1,6,3,6],[3,6,4,5],[4,5,4,1],[4,1,3,0],[3,0,1,0]], "P": [[0,0,0,6],[0,6,3,6],[3,6,4,5],[4,5,4,4],[4,4,3,3],[3,3,0,3]], "Q": [[1,0,0,1],[0,1,0,5],[0,5,1,6],[1,6,3,6],[3,6,4,5],[4,5,4,1],[4,1,3,0],[3,0,1,0],[2,2,4,0]],
	"R": [[0,0,0,6],[0,6,3,6],[3,6,4,5],[4,5,4,4],[4,4,3,3],[3,3,0,3],[2,3,4,0]], "S": [[4,5,3,6],[3,6,1,6],[1,6,0,5],[0,5,0,4],[0,4,1,3],[1,3,3,3],[3,3,4,2],[4,2,4,1],[4,1,3,0],[3,0,1,0],[1,0,0,1]], "T": [[0,6,4,6],[2,6,2,0]],
	"U": [[0,6,0,1],[0,1,1,0],[1,0,3,0],[3,0,4,1],[4,1,4,6]], "V": [[0,6,2,0],[2,0,4,6]], "W": [[0,6,1,0],[1,0,2,3],[2,3,3,0],[3,0,4,6]], "X": [[0,0,4,6],[0,6,4,0]], "Y": [[0,6,2,3],[4,6,2,3],[2,3,2,0]], "Z": [[0,6,4,6],[4,6,0,0],[0,0,4,0]],
	"0": [[1,0,0,1],[0,1,0,5],[0,5,1,6],[1,6,3,6],[3,6,4,5],[4,5,4,1],[4,1,3,0],[3,0,1,0]], "1": [[1,5,2,6],[2,6,2,0]], "2": [[0,5,1,6],[1,6,3,6],[3,6,4,5],[4,5,4,4],[4,4,0,0],[0,0,4,0]], "3": [[0,6,4,6],[4,6,2,3],[2,3,4,2],[4,2,4,1],[4,1,3,0],[3,0,0,0]],
	"4": [[3,0,3,6],[3,6,0,2],[0,2,4,2]], "5": [[4,6,0,6],[0,6,0,3],[0,3,3,3],[3,3,4,2],[4,2,4,1],[4,1,3,0],[3,0,0,0]], "6": [[3,6,1,6],[1,6,0,5],[0,5,0,1],[0,1,1,0],[1,0,3,0],[3,0,4,1],[4,1,4,2],[4,2,3,3],[3,3,0,3]],
	"7": [[0,6,4,6],[4,6,1,0]], "8": [[1,3,0,4],[0,4,0,5],[0,5,1,6],[1,6,3,6],[3,6,4,5],[4,5,4,4],[4,4,3,3],[3,3,1,3],[1,3,0,2],[0,2,0,1],[0,1,1,0],[1,0,3,0],[3,0,4,1],[4,1,4,2],[4,2,3,3]], "9": [[1,0,3,0],[3,0,4,1],[4,1,4,5],[4,5,3,6],[3,6,1,6],[1,6,0,5],[0,5,0,4],[0,4,1,3],[1,3,4,3]],
	"-": [[1,3,3,3]], ".": [[2,0,2,0.6]], "&": [[4,0,1,4],[1,4,1,5],[1,5,2,6],[2,6,3,5],[3,5,0,2],[0,2,0,1],[0,1,1,0],[1,0,2,0],[2,0,4,2]], "+": [[2,1,2,5],[0,3,4,3]],
}

static func width(text: String, h: float, wide := 1.0) -> float: return (text.length() * 5.6 - 1.6) * h / 6.0 * wide

## Text in the x-y plane, front towards +z, centred on `at`. `thick`: stroke in letter heights; `deep`: how far it stands out.
## `edge` paints the sides and gives it a back, for letters that stand free.
static func write(m: CityMesher, text: String, at: Vector3, h: float, thick := 0.16, deep := 0.0, wide := 1.0, edge := Color(0, 0, 0, 0)) -> void:
	var front := [m._layer, m._col, m._glow]
	var u := h / 6.0; var x0 := at.x - width(text, h, wide) / 2; var t := thick * h / 2
	for ch in text.to_upper():
		for l in LETTERS.get(ch, []):
			var a := Vector2(l[0] * wide, l[1]) * u; var b := Vector2(l[2] * wide, l[3]) * u; var d := (b - a).normalized() if a != b else Vector2.UP; var s := Vector2(-d.y, d.x) * t
			a -= d * t * 0.75; b += d * t * 0.75
			var o := Vector3(x0, at.y - h / 2, at.z + deep); var q := [o + Vector3(a.x + s.x, a.y + s.y, 0), o + Vector3(b.x + s.x, b.y + s.y, 0), o + Vector3(b.x - s.x, b.y - s.y, 0), o + Vector3(a.x - s.x, a.y - s.y, 0)]
			m.quad(q[0], q[1], q[2], q[3])
			if deep > 0.0:
				var k := Vector3(0, 0, -deep)
				if edge.a > 0.0: m.mat(&"metal", edge); m.quad(q[1] + k, q[0] + k, q[3] + k, q[2] + k); m.sun((q[0] + q[2] + k) * 0.5, Vector3((b - a).length(), t * 2.0, deep), Basis(Vector3.BACK, d.angle()))
				for i in 4: m.quad(q[(i + 1) % 4], q[i], q[i] + k, q[(i + 1) % 4] + k)
				m._layer = front[0]; m._col = front[1]; m._glow = front[2]
		x0 += 5.6 * u * wide

static func _rect(m: CityMesher, x0: float, y0: float, x1: float, y1: float, z: float) -> void:
	m.quad(Vector3(x0, y1, z), Vector3(x1, y1, z), Vector3(x1, y0, z), Vector3(x0, y0, z))

## A painted picture `size` big round `at`: 0 a sunset over towers, 1 a hand and a tool, 2 a train.
static func picture(m: CityMesher, kind: int, at: Vector3, size: Vector2) -> void:
	m.push(Transform3D(Basis.IDENTITY, at)); var w := size.x / 2; var h := size.y / 2
	match kind:
		0:
			var sky := [Color(0.93, 0.55, 0.25), Color(0.86, 0.45, 0.25), Color(0.62, 0.36, 0.32), Color(0.34, 0.30, 0.36), Color(0.20, 0.24, 0.33)]
			for i in 5: m.mat(&"plaster", sky[i], 0.25); _rect(m, -w, -h + i * size.y / 5, w, -h + (i + 1) * size.y / 5, 0.0)
			m.mat(&"plaster", Color(1.0, 0.86, 0.55), 1.0); m.tube(Vector3(1.9, -0.5, 0.0), Vector3(1.9, -0.5, 0.02), 1.15, 1.15, 28)
			m.mat(&"plaster", Color(0.10, 0.11, 0.14)); var hs := [1.4, 2.3, 1.7, 3.1, 2.0, 2.6, 1.2, 1.9, 2.9, 1.5]
			for i in hs.size(): _rect(m, -w + i * size.x / 10, -h, -w + (i + 0.86) * size.x / 10, -h + hs[i], 0.03)
			m.mat(&"plaster", Color(0.97, 0.94, 0.88), 0.4); write(m, "MERIDIAN", Vector3(-1.2, 1.35, 0.04), 0.95, 0.17); write(m, "LIVE ABOVE IT", Vector3(-1.2, 0.5, 0.04), 0.36, 0.15)
		1:
			m.mat(&"plaster", Color(0.90, 0.87, 0.80), 0.25); _rect(m, -w, -h, w, h, 0.0); m.mat(&"plaster", CityKit.SIGNAL, 0.3); _rect(m, -w, -h, w, -h + 1.15, 0.01)
			for i in 6: m.quad(Vector3(-w + 0.4 + i * 1.5, h, 0.01), Vector3(-w + 1.1 + i * 1.5, h, 0.01), Vector3(-w + 0.6 + i * 1.5, h - 0.55, 0.01), Vector3(-w - 0.1 + i * 1.5, h - 0.55, 0.01))
			m.mat(&"plaster", Color(0.13, 0.14, 0.16)); write(m, "HALDEN", Vector3(-0.6, 0.62, 0.03), 1.35, 0.20); write(m, "TOOLS AND CRANES", Vector3(0, -0.62, 0.03), 0.42, 0.17); m.mat(&"plaster", Color(0.95, 0.94, 0.9), 0.3); write(m, "WE LIFT ANYTHING", Vector3(0, -h + 0.57, 0.03), 0.5, 0.17)
		2:
			m.mat(&"plaster", Color(0.13, 0.27, 0.30), 0.25); _rect(m, -w, -h, w, h, 0.0); m.mat(&"plaster", Color(0.93, 0.62, 0.24), 0.35)
			for i in 4: _rect(m, -w, -h + 0.3 + i * 0.34, w, -h + 0.44 + i * 0.34, 0.01)
			m.mat(&"plaster", Color(0.95, 0.93, 0.88), 0.3); m.quad(Vector3(-2.4, 0.2, 0.02), Vector3(w, 0.2, 0.02), Vector3(w, -1.05, 0.02), Vector3(-3.9, -1.05, 0.02)); m.mat(&"plaster", Color(0.10, 0.13, 0.15))
			m.quad(Vector3(-2.3, 0.0, 0.03), Vector3(-1.2, 0.0, 0.03), Vector3(-1.2, -0.45, 0.03), Vector3(-2.85, -0.45, 0.03))
			for i in 4: _rect(m, -0.7 + i * 1.25, -0.45, 0.2 + i * 1.25, 0.0, 0.03)
			m.mat(&"plaster", Color(0.95, 0.93, 0.88), 0.4); write(m, "UNION LINE", Vector3(0, 1.25, 0.03), 1.0, 0.17)
	m.pop()
