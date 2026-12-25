extends Node
## Which moves make the graphics card build something new in the middle of play. Prints, for each
## move, how many pipelines were built while it was drawn (needs a window, any size will do).
var d: Node
const KINDS := {
	"canvas": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	"mesh": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	"surface": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	"draw": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	"special": RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION}
var last := {}

func count(what: String) -> void:
	var line := ""
	for k: String in KINDS:
		var n := RenderingServer.get_rendering_info(KINDS[k])
		if n > int(last.get(k, 0)):
			line += "  %s +%d" % [k, n - int(last.get(k, 0))]
		last[k] = n
	d.say("%s:%s" % [what, line if line != "" else "  nothing"])

## Lets the game run with its pictures for some ticks.
func shown(n: int) -> void:
	RenderingServer.render_loop_enabled = true
	await d.ticks(n)
	RenderingServer.render_loop_enabled = false

func run() -> void:
	var exo: Exo = d.exo
	d.look(0.0, 0.0)
	await shown(4)
	count("standing")
	d.look(120.0, -20.0)
	await shown(2)
	count("looking round")
	await d.tap(&"jump")
	await shown(3)
	await d.tap(&"thrust")
	await shown(4)
	count("jump and thrust")
	d.want.plate = true
	await d.ticks(10)
	await shown(4)
	count("plate up")
	d.want.plate = false
	await d.ticks(40)
	d.look(100.0, 10.0)
	d.want.grapple = true
	await d.ticks(4)
	await shown(3)
	await d.ticks(14)
	await shown(3)
	count("hook")
	d.want.grapple = false
	await d.ticks(60)
	d.look(0.0, -80.0)
	await d.ticks(4)
	d.want.pile = true
	await d.ticks(2)
	d.want.pile = false
	await shown(8)
	count("jab at the ground")
	await d.ticks(40)
	d.want.pile = true
	await d.ticks(70)
	await shown(2)
	d.want.pile = false
	await shown(12)
	count("full charge at the ground, a spike")
