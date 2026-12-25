class_name ExoSuit
extends Node3D
## The suit's own body in play: legs that walk on the ground, and a shadow that is a whole suit.
## The pilot sees the legs when looking down. Chest, head and upper arms are only a shadow; the
## arms in front of the eye throw theirs themselves (exo_arms.gd).
## It only follows: nothing here moves the exo. The feet go by `exo.stride()`, so a step is heard
## when that foot comes down, and a foot that is down stays where it is in the world.
## A scene that shows the exo with a camera of its own sets `outside`; otherwise this body is gone
## while another camera looks, so there are never two.

const THIGH := 0.4604                    ## hip to knee
const SHIN := 0.4707                     ## knee to ankle
const REACH := 0.925                     ## as far as a leg goes: never quite straight
const HIP := Vector3(0.235, -0.04, 0.0)  ## a leg's joint in the hips, right side
const ANKLE := 0.15                      ## over the sole
const BALL := Vector3(0.0, -ANKLE, -0.16)     ## what a foot rolls over, in the foot
const NECK := 0.88                       ## hips to helmet, along the spine
const HEAD := 2.0                        ## the helmet's joint over the ground
const STAND := 0.25                      ## half as wide as it stands
const APART := 2.2                       ## metres along the sun's rays, see `aside`
const WAIST := "res://exo/model/exo_lap" ## made by exo/model/src/lap.py
const LIT := "res://look/look_paint.gd"  ## gives a paint the light of the place it is in
const NEARER := 0.42                     ## how near the pilot's own arms are drawn (`ExoArms.paint`)

enum Go { STAND, WALK, SKID, AIR }

var exo: Exo
var outside := false                     ## a scene shows the suit with its own camera
var aside := Vector3.ZERO                ## how far down the sun's rays the upper body throws its shadow from

var lap: MeshInstance3D                  ## the waist as the pilot sees it, at its true place
var hips: MeshInstance3D                 ## the waist as it is, with a chest on it
var trunk: MeshInstance3D
var helmet: MeshInstance3D
var thighs: Array[MeshInstance3D] = []   ## 0 left, 1 right, and so are the rest
var shins: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var arms: Array[MeshInstance3D] = []
var upper: Array[MeshInstance3D] = []    ## what the pilot never sees
var legs: Array[MeshInstance3D] = []

var _go := Go.STAND
var _yaw := 0.0                          ## chest
var _hip_yaw := 0.0
var _lean := ExoSpring.new(2.4, 0.85)    ## x forward, z to the right, radians
var _give := 0.0                         ## metres the hips are lower than standing
var _low := 0.0                       ## and how far more the hips are down, so that both legs reach
var _body := Transform3D.IDENTITY        ## the spine from the hips up, before the legs pull it down
var _down: Array[bool] = [true, true]
var _at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      ## the ball of each foot, in the world
var _face: Array[float] = [0.0, 0.0]                        ## the way each foot points
var _tip: Array[float] = [0.0, 0.0]                         ## toes up, radians
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_face: Array[float] = [0.0, 0.0]
var _to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _since: Array[float] = [0.0, 0.0]                       ## the stride's phase at which it left
var _phase: Array[float] = [0.0, 0.0]
var _step_t: Array[float] = [-1.0, -1.0]                    ## a step on the spot: seconds, or -1
var _hang: Array[ExoSpring] = [ExoSpring.new(5.0, 0.62), ExoSpring.new(5.0, 0.62)]
var _s_was := 0.0
var _s_now := 0.0
var _v_was := Vector3.ZERO
var _seen_at := Vector3.ZERO
var _kick := 0.0                         ## seconds the foot is still on the wall it kicked
var _kick_at := Vector3.ZERO
var _kick_foot := 0
var _time := 0.0
var _sun: Node3D
var _apart := 0.0
var _thigh_rest: Array[Basis] = []
var _shin_rest: Array[Basis] = []

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build()
	exo.jumped.connect(_on_jump)
	exo.landed.connect(func(_v: float) -> void: _touch_down())
	exo.respawned.connect(stand)
	stand()
	_show_as(false)

# --- building -------------------------------------------------------------------

func _build() -> void:
	var s := SuitModel.suit(false)
	lap = _take_mesh(_waist(), "lap")
	lap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hips = _take(s, "hips")
	helmet = _take(s, "helmet")
	for tag: String in ["l", "r"]:
		thighs.append(_take(s, "thigh_" + tag))
		shins.append(_take(s, "shin_" + tag))
		feet.append(_take(s, "foot_" + tag))
		arms.append(_take_mesh(ExoParts.mesh(StringName("upperarm_" + tag)), "arm_" + tag))
	trunk = _take_mesh(_chest(s), "trunk")
	s.free()
	for f in 2:
		var side := -1.0 if f == 0 else 1.0
		_thigh_rest.append(_along(Vector3(0.01 * side, -0.46, -0.015).normalized(), Vector3.FORWARD).inverse())
		_shin_rest.append(_along(Vector3(0.0, -0.47, 0.025).normalized(), Vector3.FORWARD).inverse())
	upper = [hips, trunk, helmet, arms[0], arms[1]]
	legs = [thighs[0], thighs[1], shins[0], shins[1], feet[0], feet[1]]

func _take(from: Node3D, called: String) -> MeshInstance3D:
	var n := from.find_child(called, true, false) as MeshInstance3D
	if n == null and from.name == called:
		n = from as MeshInstance3D
	return _take_mesh(n.mesh if n else null, called)

func _take_mesh(m: Mesh, called: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = called
	n.mesh = m
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n

## The chest stands on a wide, flat plate; from the eye that would lie over both legs.
static func _waist() -> Mesh:
	if not ResourceLoader.exists(WAIST + ".glb"):
		return null
	var s := (load(WAIST + ".glb") as PackedScene).instantiate()
	var m := (s.find_child("lap", true, false) as MeshInstance3D).mesh
	s.free()
	var paint := ExoParts.hull().duplicate() as StandardMaterial3D
	paint.resource_name = "ExoLap"
	paint.albedo_texture = load(WAIST + "_color.png")
	var orm := load(WAIST + "_orm.png") as Texture2D
	paint.ao_texture = orm
	paint.roughness_texture = orm
	paint.metallic_texture = orm
	m.surface_set_material(0, _lit(paint))
	return m

## In the light of the place it is in, where there is a paint for that (look/look_paint.gd).
static func _lit(m: Material) -> Material:
	return (load(LIT) as GDScript).call(&"like", m) if ResourceLoader.exists(LIT) else m

## Chest, back and shoulders in one piece: nothing of it moves by itself.
func _chest(s: Node3D) -> Mesh:
	var st := SurfaceTool.new()
	var any := false
	for called: String in ["torso", "door_l", "door_r", "pauldron_l", "pauldron_r"]:
		var n := s.find_child(called, true, false) as MeshInstance3D
		if n == null or n.mesh == null:
			continue
		st.append_from(n.mesh, 0, Transform3D.IDENTITY if called == "torso" else n.transform)
		any = true
	if not any:
		return null
	st.set_material(_lit(SuitModel.paint("suit")))
	return st.commit()

# --- what others may ask ----------------------------------------------------------

## The ball of a foot, where it is drawn. 0 left, 1 right.
func sole(foot: int) -> Vector3:
	return feet[foot].global_transform * BALL

## Is this foot on the ground and stays there?
func down(foot: int) -> bool:
	return _down[foot]

func knee_at(foot: int) -> Vector3:
	return Vector3(-0.01 if foot == 0 else 0.01, -0.46, -0.015)

func ankle_at(_foot: int) -> Vector3:
	return Vector3(0.0, -0.47, 0.025)

## Both feet under the suit, at once.
func stand() -> void:
	_go = Go.STAND
	_yaw = exo.eye.yaw
	_hip_yaw = _yaw
	_lean.rest()
	_give = 0.0
	_low = 0.0
	_v_was = exo.velocity
	_seen_at = exo.feet_now
	_s_was = exo.stride()
	_s_now = _s_was
	for f in 2:
		_at[f] = _on_ground(_home(f, exo.feet_now), exo.feet_now.y)
		_face[f] = _toe_way(f)
		_tip[f] = 0.0
		_down[f] = true
		_step_t[f] = -1.0

# --- every frame ------------------------------------------------------------------

func _physics_process(_dt: float) -> void:
	_s_was = _s_now
	_s_now = exo.stride()
	_find_sun()

func _process(dt: float) -> void:
	var mine := exo.cam.current
	if visible != (mine or outside):
		visible = mine or outside
		if visible:
			stand()
	if not visible or dt <= 0.0:
		return
	if (upper[0].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON) == mine:
		_show_as(not mine)
	dt = minf(dt, 0.05)
	_time += dt
	var k := Engine.get_physics_interpolation_fraction()
	var at := exo.feet_was.lerp(exo.feet_now, k)
	if at.distance_to(_seen_at) > 2.0 + exo.velocity.length() * dt * 2.0:
		stand()
	_seen_at = at
	var v := exo.velocity
	var dv := (v - _v_was).limit_length(30.0)
	_v_was = v
	_yaw = wrapf(_yaw + wrapf(exo.eye.yaw - _yaw, -PI, PI) * (1.0 - exp(-16.0 * dt)), -PI, PI)
	var floor_v := exo.get_platform_velocity() if exo.on_foot else Vector3.ZERO
	var flat := Vector2(v.x, v.z).length()
	_choose(flat)
	_turn_hips(v, flat, dt)
	# Over a kerb the feet are quicker than the rest: the body comes up with the eye.
	_body = _pose_body(at + exo.eye.over.x, v, flat, dt)
	if _go == Go.AIR:
		_in_air(_body, dv, dt)
	else:
		_on_foot_now(at, _body, v, flat, floor_v, dt)
	_draw_body(_body, dt)

func _choose(flat: float) -> void:
	var was := _go
	if exo.mantling or not exo.on_foot:
		_go = Go.AIR
	elif exo.skidding():
		_go = Go.SKID
	elif flat > 0.8 and exo.alive:
		_go = Go.WALK
	else:
		_go = Go.STAND
	if _go == was:
		return
	if _go == Go.AIR:
		for f in 2:
			_down[f] = false
			_step_t[f] = -1.0
			_hang[f].x = feet[f].position - thighs[f].position
			_hang[f].v = Vector3.ZERO
	elif was == Go.AIR:
		_touch_down()
	if _go == Go.WALK:
		for f in 2:
			_step_t[f] = -1.0
			_phase[f] = _phase_of(f, _stride_now())
			if not _down[f]:
				_leave(f)

func _stride_now() -> float:
	var d := wrapf(_s_now - _s_was, -1.0, 1.0)
	return _s_was + d * Engine.get_physics_interpolation_fraction()

## 0 when this foot comes down, 1 when it comes down again.
func _phase_of(f: int, s: float) -> float:
	return fposmod(s - f, 2.0) * 0.5

func _turn_hips(v: Vector3, flat: float, dt: float) -> void:
	var goal := _yaw
	if _go == Go.WALK or _go == Go.SKID:
		var a := wrapf(atan2(-v.x, -v.z) - _yaw, -PI, PI)
		if absf(a) > 1.8:
			a = wrapf(a + PI, -PI, PI)
		goal = _yaw + clampf(a, -1.0, 1.0) * clampf(flat / 3.0, 0.0, 1.0)
	elif _go == Go.STAND:
		goal = _yaw + (wrapf(_face[0] - _yaw, -PI, PI) + wrapf(_face[1] - _yaw, -PI, PI)) * 0.5 * 0.8
	_hip_yaw = wrapf(_hip_yaw + wrapf(goal - _hip_yaw, -PI, PI) * (1.0 - exp(-13.0 * dt)), -PI, PI)

# --- hips and spine ---------------------------------------------------------------

## Where the hips are and how the spine leans. The head stays where the eye is.
func _pose_body(at: Vector3, v: Vector3, flat: float, dt: float) -> Transform3D:
	var look := Basis(Vector3.UP, _yaw)
	var l := look.inverse() * v
	var run := clampf(flat / exo.tune.run, 0.0, 1.0)
	var give := 0.03
	var lean := Vector3.ZERO
	match _go:
		Go.WALK:
			var s := _stride_now()
			give = lerpf(0.05, 0.11, run) + 0.03 * run * cos(TAU * (fposmod(s, 1.0) - 0.16))
			lean = Vector3(-l.z / exo.tune.run * 0.17, 0.0, l.x / exo.tune.run * 0.12)
		Go.SKID:
			give = 0.17
			lean = Vector3(l.z / maxf(flat, 1.0) * 0.16, 0.0, -l.x / maxf(flat, 1.0) * 0.16)
		Go.AIR:
			give = 0.0
			lean = _lean_in_air(l, look)
	if not exo.alive and _go != Go.AIR:
		var k := clampf(-exo.eye.down.x.y, 0.0, 1.0)
		give = lerpf(give, 0.65, k)
		lean = Vector3(0.55 * k, 0.0, 0.05 * k)
	else:
		lean.x += clampf(-exo.eye.pitch, -0.5, 1.2) * 0.16
	_lean.hz = 3.2 if _go == Go.AIR else 2.6
	_lean.goal = lean
	_lean.step(dt)
	_give = lerpf(_give, give, 1.0 - exp(-14.0 * dt))
	var spine := look * Basis.from_euler(Vector3(-_lean.x.x, 0.0, -_lean.x.z))
	var knees := minf(exo.eye.legs.x.y, 0.0) * 0.9
	var neck := at + Vector3.UP * (HEAD - _give + knees)
	return Transform3D(spine, neck - spine.y * NECK)

func _lean_in_air(l: Vector3, look: Basis) -> Vector3:
	if exo.bursting > 0.0 or exo.burning:
		var way := look.inverse() * exo.burst_dir
		return Vector3(-way.z, 0.0, way.x) * (0.95 * (1.0 - absf(way.y) * 0.8))
	if exo.grapple.holding():
		# It hangs on the cable: the body lies along it a little.
		var to := look.inverse() * (exo.grapple.anchor() - exo.eye.eye_now()).normalized()
		return Vector3(-to.z, 0.0, to.x) * 0.55
	var fast := clampf((l.length() - 8.0) / 20.0, 0.0, 1.0)
	return Vector3(-l.z * 0.014, 0.0, l.x * 0.012) * (1.0 + fast)

# --- feet on the ground -------------------------------------------------------------

## Where a foot belongs when the suit stands. Switched off it kneels: the feet are behind it.
func _home(f: int, at: Vector3) -> Vector3:
	var b := Basis(Vector3.UP, exo.eye.yaw)
	return at + b * Vector3(-STAND if f == 0 else STAND, 0.0, -0.10 if exo.alive else 0.92)

func _toe_way(f: int) -> float:
	return exo.eye.yaw + (0.13 if f == 0 else -0.13)

func _touch_down() -> void:
	if _go == Go.AIR:
		_go = Go.STAND
	var at := exo.feet_now
	for f in 2:
		if _down[f]:
			continue
		var p := _at[f]
		var home := _home(f, at)
		var off := Vector3(p.x - home.x, 0.0, p.z - home.z).limit_length(0.30)
		_at[f] = _on_ground(home + off, at.y)
		_tip[f] = 0.0
		_down[f] = true
		_step_t[f] = -1.0

## The ground under a place, near the height the suit stands at. Over an edge it is that height.
func _on_ground(p: Vector3, y: float) -> Vector3:
	var r := exo.ray(Vector3(p.x, y + 0.7, p.z), Vector3(p.x, y - 0.6, p.z))
	if r.is_empty() or r.normal.y < 0.6:
		return Vector3(p.x, y, p.z)
	return Vector3(p.x, r.position.y, p.z)

func _leave(f: int) -> void:
	_down[f] = false
	_from[f] = _at[f]
	_from_face[f] = _face[f]
	_to[f] = Vector3.INF
	_since[f] = minf(_phase[f], 0.9)

func _on_foot_now(at: Vector3, body: Transform3D, v: Vector3, flat: float, floor_v: Vector3, dt: float) -> void:
	for f in 2:
		if _down[f]:
			_at[f] += floor_v * dt
	match _go:
		Go.WALK:
			_walk(at, body, v, flat, dt)
		Go.SKID:
			_skid(at, v, flat, dt)
		_:
			_stay(at, dt)

func _joint(f: int, body: Transform3D) -> Vector3:
	return body.origin + Basis(Vector3.UP, _hip_yaw) * Vector3(-HIP.x if f == 0 else HIP.x, HIP.y, HIP.z)

func _walk(at: Vector3, body: Transform3D, v: Vector3, flat: float, dt: float) -> void:
	var s := _stride_now()
	var run := clampf(flat / exo.tune.run, 0.0, 1.0)
	var way := Vector3(v.x, 0.0, v.z) / flat
	var cycle := 2.0 * lerpf(1.25, 2.35, run)
	var ahead := lerpf(0.30, 0.38, run)
	var stays := (ahead + lerpf(0.34, 0.56, run)) / cycle
	var forth := way.dot(-Basis(Vector3.UP, _hip_yaw).z)
	for f in 2:
		var p := _phase_of(f, s)
		var landed := p < _phase[f] - 0.5
		_phase[f] = p
		var hip := _joint(f, body)
		if _down[f]:
			var gone := Vector2(hip.x - _at[f].x, hip.z - _at[f].z).length()
			var roll := smoothstep(0.45, 1.0, p / stays)
			_tip[f] = lerpf(0.0, -0.62 * forth, roll) if p < 0.9 else 0.0
			if (p >= stays and p < 0.92) or gone > 0.86:
				_leave(f)
		if _down[f]:
			continue
		var left := (1.0 - p) * cycle / flat
		var spot := hip + Vector3(v.x, 0.0, v.z) * left + way * ahead
		spot -= Basis(Vector3.UP, _hip_yaw).x * ((-1.0 if f == 0 else 1.0) * 0.07 * run)
		if _to[f] == Vector3.INF or Vector2(_to[f].x - spot.x, _to[f].z - spot.z).length() > 0.3:
			_to[f] = _on_ground(spot, at.y)
		_to[f] = Vector3(spot.x, _to[f].y, spot.z)
		if landed:
			_at[f] = _on_ground(hip + way * ahead, at.y)
			_tip[f] = 0.0
			_down[f] = true
			continue
		var u := clampf((p - _since[f]) / (1.0 - _since[f]), 0.0, 1.0)
		var e := lerpf(u, smoothstep(0.0, 1.0, u), 0.5)
		var high := lerpf(0.16, 0.36, run) * sin(PI * pow(u, 0.75))
		_at[f] = _from[f].lerp(_to[f], e) + Vector3.UP * high
		_face[f] = lerp_angle(_from_face[f], _hip_yaw + (0.08 if f == 0 else -0.08), smoothstep(0.1, 0.8, u))
		var tip := lerpf(-0.62, -0.75, minf(u * 4.0, 1.0)) * (1.0 - smoothstep(0.25, 0.72, u)) + 0.22 * sin(PI * smoothstep(0.55, 1.0, u))
		_tip[f] = tip * forth

## Faster than the legs can go: both feet slide along, one ahead.
func _skid(at: Vector3, v: Vector3, flat: float, dt: float) -> void:
	var way := Vector3(v.x, 0.0, v.z) / maxf(flat, 0.1)
	for f in 2:
		_down[f] = false
		var home := _home(f, at) + way * (0.42 if f == 0 else -0.02)
		var p := Vector3(home.x, at.y, home.z)
		if Engine.get_process_frames() % 4 == f * 2:
			_to[f] = _on_ground(p, at.y)
		_at[f] = _at[f].lerp(Vector3(p.x, _to[f].y if _to[f] != Vector3.INF else at.y, p.z), 1.0 - exp(-22.0 * dt)) + v * dt * exp(-22.0 * dt)
		_face[f] = lerp_angle(_face[f], atan2(-way.x, -way.z) + (0.55 if f == 0 else -0.35), 1.0 - exp(-14.0 * dt))
		_tip[f] = lerpf(_tip[f], 0.10, 1.0 - exp(-14.0 * dt))

const STEP_TIME := 0.24

## Standing: the feet stay, and step round one after the other when the suit has turned away.
func _stay(at: Vector3, dt: float) -> void:
	for f in 2:
		if not _down[f] and _step_t[f] < 0.0:       # it was in the middle of a stride
			_leave(f)
			_step_t[f] = 0.0
	for f in 2:
		var home := _home(f, at)
		if _step_t[f] >= 0.0:
			if _step_t[f] == 0.0 or _to[f] == Vector3.INF:
				_to[f] = _on_ground(home, at.y)
			_step_t[f] += dt
			var u := clampf(_step_t[f] / STEP_TIME, 0.0, 1.0)
			_at[f] = _from[f].lerp(_to[f], smoothstep(0.0, 1.0, u)) + Vector3.UP * (0.11 * sin(PI * u))
			_face[f] = lerp_angle(_from_face[f], _toe_way(f), smoothstep(0.0, 1.0, u))
			_tip[f] = -0.25 * sin(PI * u)
			if u >= 1.0:
				_step_t[f] = -1.0
				_at[f] = _to[f]
				_tip[f] = 0.0
				_down[f] = true
			continue
		_tip[f] = lerpf(_tip[f], 0.0 if exo.alive else -1.0, 1.0 - exp(-8.0 * dt))
		if not _down[1 - f]:
			continue
		var off := Vector2(home.x - _at[f].x, home.z - _at[f].z).length()
		var turned := absf(wrapf(_toe_way(f) - _face[f], -PI, PI))
		if off > 0.24 or turned > 0.72 or _gave_way(f, at.y):
			_leave(f)
			_step_t[f] = 0.0

## Is the ground gone from under a standing foot, or has something come up there? Looked at three
## times a second.
func _gave_way(f: int, y: float) -> bool:
	if Engine.get_process_frames() % 20 != f * 10:
		return false
	return absf(_on_ground(_at[f], y).y - _at[f].y) > 0.06

# --- feet in the air ----------------------------------------------------------------

func _on_jump(kind: StringName) -> void:
	if kind == &"wall" and not exo.wall.is_empty():
		_kick = 0.15
		_kick_at = exo.wall.at
		_kick_foot = 0 if (exo.wall.normal as Vector3).dot(Basis(Vector3.UP, exo.eye.yaw).x) > 0.0 else 1
	elif kind == &"double":
		for f in 2:
			_hang[f].v += Vector3.DOWN * 3.0

## How a leg hangs: forward angle, how long it is (1 is straight), how far apart, toes up.
func _hanging(f: int) -> Vector4:
	var lead := f == 0
	var vy := exo.velocity.y
	if exo.mantling:
		return Vector4(0.9, 0.62, 0.05, 0.1) if lead else Vector4(-0.1, 0.92, 0.02, -0.5)
	if exo.bursting > 0.0 or exo.burning:
		return Vector4(-0.10, 0.97, 0.0, -0.75) if lead else Vector4(-0.28, 0.86, 0.02, -0.75)
	if exo.pile.state == PileDriver.State.SLAM:
		return Vector4(1.05, 0.62, 0.10, 0.1) if lead else Vector4(0.55, 0.60, 0.10, -0.3)
	if exo.grapple.holding():
		return Vector4(0.42, 0.80, 0.03, -0.35) if lead else Vector4(0.05, 0.93, 0.02, -0.55)
	var drift := sin(_time * 2.3 + f * 2.0) * 0.10
	var up := Vector4(0.80, 0.72, 0.02, -0.25) if lead else Vector4(-0.34, 0.93, 0.02, -0.70)
	var fall := Vector4(0.42 + drift, 0.80, 0.07, -0.20) if lead else Vector4(0.06 - drift, 0.84, 0.07, -0.35)
	return up.lerp(fall, smoothstep(3.0, -7.0, vy))

func _in_air(body: Transform3D, dv: Vector3, dt: float) -> void:
	_kick -= dt
	var land := _landing_in()
	var ready := 1.0 - smoothstep(0.08, 0.34, land) if land < 9.0 else 0.0
	var turn := Basis(Vector3.UP, _hip_yaw)
	for f in 2:
		var side := -1.0 if f == 0 else 1.0
		var hip := body * Vector3(HIP.x * side, HIP.y, HIP.z)
		var h := _hanging(f)
		var goal := body.basis * (Vector3(h.z * side, -cos(h.x), -sin(h.x)) * (h.y * REACH))
		var tip := h.w + _lean.x.x * -0.5
		if ready > 0.0:
			var reach := turn * Vector3(0.05 * side, -REACH * 0.985, (-0.16 if f == 0 else 0.02))
			goal = goal.lerp(reach, ready)
			tip = lerpf(tip, 0.06, ready)
		_hang[f].hz = lerpf(4.2, 8.0, ready)
		_hang[f].goal = goal
		_hang[f].v -= dv * 0.22
		_hang[f].step(dt)
		_hang[f].x = _hang[f].x.limit_length(REACH)
		var ankle := hip + _hang[f].x
		if _kick > 0.0 and f == _kick_foot:
			ankle = ankle.lerp(_kick_at + Vector3.DOWN * 0.35, 0.9)
			tip = 0.9
		_face[f] = lerp_angle(_face[f], _hip_yaw, 1.0 - exp(-12.0 * dt))
		_tip[f] = lerpf(_tip[f], tip, 1.0 - exp(-14.0 * dt))
		_at[f] = ankle + _foot_basis(f) * BALL
		if land < 0.4:
			_at[f].y = maxf(_at[f].y, _seen_at.y)

## Seconds until the feet touch the ground: 99 when there is none near.
func _landing_in() -> float:
	var vy := exo.velocity.y
	if vy > -1.0:
		return 99.0
	var far := minf(-vy * 0.4 + 0.3, 12.0)
	var r := exo.ray(exo.feet_now + Vector3.UP * 0.3, exo.feet_now + Vector3.DOWN * far)
	return 99.0 if r.is_empty() else maxf(0.0, (r.distance - 0.3) / -vy)

# --- drawing -----------------------------------------------------------------------

func _foot_basis(f: int) -> Basis:
	return Basis(Vector3.UP, _face[f]) * Basis(Vector3.RIGHT, _tip[f])

func _draw_body(body: Transform3D, dt: float) -> void:
	var ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for f in 2:
		ankle[f] = _at[f] - _foot_basis(f) * BALL
	# Hips no higher than the legs reach. They never go there at once: over an edge a leg hangs for a
	# moment instead.
	var low := 0.0
	if _go != Go.AIR:
		for f in 2:
			var j := _joint(f, body)
			var d := Vector2(j.x - ankle[f].x, j.z - ankle[f].z).length()
			var high := sqrt(maxf(0.04, REACH * REACH - d * d))
			if _down[f] or _go == Go.SKID or _step_t[f] >= 0.0:
				low = maxf(low, j.y - ankle[f].y - high)
	_low = move_toward(_low, minf(low, 0.5), dt * (2.6 if low > _low else 1.6))
	body.origin.y -= _low
	var turn := Basis(Vector3.UP, _hip_yaw)
	var tilt := body.basis if _go == Go.AIR else turn * Basis.from_euler(Vector3(-_lean.x.x * 0.4, 0.0, -_lean.x.z * 0.4))
	lap.transform = Transform3D(tilt, body.origin)
	hips.transform = Transform3D(tilt, body.origin + aside)
	for f in 2:
		var side := -1.0 if f == 0 else 1.0
		var hip: Vector3 = lap.transform * Vector3(HIP.x * side, HIP.y, HIP.z)
		_leg(f, hip, ankle[f], turn * Vector3(0.10 * side, 0.0, -1.0))
	var chest := Transform3D(body.basis, body.origin + body.basis.y * 0.18 + aside)
	trunk.transform = chest
	var look := Basis(Vector3.UP, exo.eye.yaw) * Basis(Vector3.RIGHT, clampf(exo.eye.pitch, -0.9, 0.9))
	helmet.transform = Transform3D(look, chest * Vector3(0.0, 0.70, -0.02))
	for f in 2:
		var side := -1.0 if f == 0 else 1.0
		var from := chest * Vector3(SuitModel.SHOULDER.x * side, SuitModel.SHOULDER.y, SuitModel.SHOULDER.z)
		var arm: ExoArm = exo.arms.l if f == 0 else exo.arms.r
		var to := arm.fore.global_position + aside
		var long := maxf(from.distance_to(to), 0.05)
		var b := _along((to - from) / long, body.basis.y)
		arms[f].transform = Transform3D(Basis(b.x, -b.z, b.y).scaled_local(Vector3(1, 1, clampf(long / ExoArm.UPPER, 0.4, 2.2))), from)

## A leg from its hip to its ankle, the knee toward `knee_way`.
func _leg(f: int, hip: Vector3, ankle: Vector3, knee_way: Vector3) -> void:
	var d := ankle - hip
	var r := clampf(d.length(), 0.2, REACH)
	d = d.normalized() if d.length_squared() > 0.0001 else Vector3.DOWN
	ankle = hip + d * r
	var a := (THIGH * THIGH - SHIN * SHIN + r * r) / (2.0 * r)
	var h := sqrt(maxf(0.0, THIGH * THIGH - a * a))
	var out := knee_way - d * knee_way.dot(d)
	out = out.normalized() if out.length_squared() > 0.0001 else -lap.basis.z
	var knee := hip + d * a + out * h
	thighs[f].transform = Transform3D(_along((knee - hip) / THIGH, out) * _thigh_rest[f], hip)
	shins[f].transform = Transform3D(_along((ankle - knee) / SHIN, out) * _shin_rest[f], knee)
	feet[f].transform = Transform3D(_foot_basis(f), ankle)

## Axes with -Y along `way` and -Z as near `front` as that allows.
static func _along(way: Vector3, front: Vector3) -> Basis:
	var y := -way.normalized()
	var z := -(front - y * front.dot(y))
	z = z.normalized() if z.length_squared() > 0.000001 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z), y, z)

# --- the shadow ----------------------------------------------------------------------

## Who sees what: the pilot only the legs, a scene's camera all of it.
func _show_as(all: bool) -> void:
	for m in upper:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if all else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	lap.visible = not all
	for arm: ExoArm in [exo.arms.l, exo.arms.r]:
		_no_shadow(arm.upper)
		arm.upper.visible = not all          # the one from the shoulder is the one to be seen
		_draw_nearer(arm.skin, not all)      # nor may the arms be drawn through the chest
	if all:
		aside = Vector3.ZERO

## The arms are drawn nearer to the eye than they are, so that they never go into a wall. A plain
## material and the paint that stands in the light volume (look/paint_near) each have their own way.
static func _draw_nearer(m: Material, on: bool) -> void:
	if m is ShaderMaterial:
		m.set_shader_parameter(&"nearer", NEARER if on else 1.0)
	elif m is StandardMaterial3D:
		m.use_z_clip_scale = on

func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)

## Hips, chest and head throw their shadow from a place further along the sun's rays: on the ground
## it is the same shadow, and what the pilot sees of the suit, which is nearer, never stands in it.
func _find_sun() -> void:
	if outside and not exo.cam.current:
		aside = Vector3.ZERO
		return
	if not is_instance_valid(_sun) or not _sun.is_in_group(&"sun"):
		_sun = get_tree().get_first_node_in_group(&"sun") as Node3D
	if _sun == null:
		_apart = 0.0
		aside = Vector3.ZERO
		return
	var rays := -_sun.global_basis.z
	if Engine.get_physics_frames() % 4 == 0:
		var most := APART
		if rays.y < -0.05:
			most = minf(most, 0.75 / -rays.y)
		var from := exo.chest()
		var r := exo.ray(from, from + rays * (most + 0.4), Layers.WORLD)
		_apart = most if r.is_empty() else maxf(0.0, minf(most, r.distance - 0.4))
	aside = rays * _apart
