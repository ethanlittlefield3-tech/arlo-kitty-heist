extends Node
## What the Landlord costs to draw: draw calls and triangles with it in the yard and without.
## Needs a screen: --rendering-driver vulkan ... res://tests/landlord/cost.tscn

func _ready() -> void:
	var s := (load("res://tests/landlord/stage.tscn") as PackedScene).instantiate()
	add_child(s)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = Vector3(-22, 6, -26)
	cam.look_at(Vector3(0, 12, 0))
	cam.make_current()
	var with := await _count()
	var r: Landlord = s.r
	r.house.live.visible = false
	var no_house := await _count()
	r.queue_free()
	var without := await _count()
	print("COST whole %d calls %d triangles, its house %d calls %d triangles" % [with.x - without.x, with.y - without.y, with.x - no_house.x, with.y - no_house.y])
	get_tree().quit()


func _count() -> Vector2i:
	for i in 6:
		await RenderingServer.frame_post_draw
	var rid := get_viewport().get_viewport_rid()
	var out := Vector2i.ZERO
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		out.x += RenderingServer.viewport_get_render_info(rid, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		out.y += RenderingServer.viewport_get_render_info(rid, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	return out
