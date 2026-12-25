class_name LandlordSeat
extends Node3D
## The place in the deck a support stands in. It shows how far out the support is: the steel it has
## scraped over glows, with a tick for each notch it cannot slide back past, and steam comes out of
## the shoe, more the looser it is.

const PUFFS := 12

static var _strip: PlaneMesh
static var _card: QuadMesh
static var _hot: ShaderMaterial
static var _white: ShaderMaterial

var _scar := MeshInstance3D.new()
var _steam := MultiMeshInstance3D.new()
var _far := 0.0           ## the furthest it was out
var _heat := 0.0
var _last := 0.0


func _init() -> void:
	if _strip == null:
		_strip = PlaneMesh.new()
		_strip.size = Vector2(0.96, LandlordSupport.TRAVEL + 0.5)
		_strip.center_offset = Vector3(0, 0, _strip.size.y * 0.5)
		_hot = ShaderMaterial.new()
		_hot.shader = preload("res://robots/landlord/seat.gdshader")
		_card = QuadMesh.new()
		_card.size = Vector2(2, 2)
		_white = ShaderMaterial.new()
		_white.shader = preload("res://robots/landlord/steam.gdshader")
	_scar.mesh = _strip
	_scar.material_override = _hot
	_scar.position = Vector3(0, 0.15, -0.5)
	_scar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scar.visibility_range_end = 70.0
	_scar.visible = false
	add_child(_scar)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _card
	mm.instance_count = PUFFS
	for i in PUFFS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color((i + 0.5) / PUFFS, fmod(i * 0.618, 1.0), fmod(i * 0.377, 1.0), 0.0))
	_steam.multimesh = mm
	_steam.material_override = _white
	_steam.custom_aabb = AABB(Vector3(-2.5, 0, -2.5), Vector3(5, 5, 5))
	_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steam.visibility_range_end = 90.0
	_steam.visible = false
	add_child(_steam)


## Every tick: how far out the support is, 1 once it is gone.
func show_slid(slid: float, dt: float) -> void:
	slid = clampf(slid, 0.0, 1.0)
	if slid > _last + 0.0005:
		_heat = minf(_heat + (slid - _last) * 6.0, 1.0)
	_last = slid
	if slid < 0.02 and _far <= 0.0:
		return
	_far = maxf(_far, slid)
	# Hot from the last pull, and never quite cold while it stands half out.
	_heat = move_toward(_heat, 0.5 if _far < 1.0 else 0.0, dt * 0.22)
	_scar.visible = true
	_scar.set_instance_shader_parameter(&"far", _far)
	_scar.set_instance_shader_parameter(&"heat", _heat)
	_steam.visible = _far > 0.15
	_steam.set_instance_shader_parameter(&"much", clampf(0.25 + 0.75 * _far + 0.3 * _heat, 0.0, 1.0))
