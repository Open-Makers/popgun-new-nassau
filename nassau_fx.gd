class_name PopgunNassauFx
extends RefCounted

## Visual & audio effects helper for PopGun — New Nassau:
## - Valheim-style structural stability highlight box
## - Lightweight tumbling voxel chip bursts on block break
## - Procedural material footsteps (sand/grass/wood/stone/water) & collapse rumble SFX

const VoxelMesher = preload("res://voxel_mesher.gd")

const SAMPLE_RATE := 22050
const MAX_ACTIVE_CHIPS := 72

var _chips: Array[Dictionary] = []
var _chip_mesh: BoxMesh


func _init() -> void:
	_chip_mesh = BoxMesh.new()
	_chip_mesh.size = Vector3(0.14, 0.14, 0.14)


static func stability_color(dist: int) -> Color:
	if dist == 0:
		return Color(0.22, 0.62, 1.0, 0.36) # Blue: grounded
	if dist >= 1 and dist <= 2:
		return Color(0.20, 0.88, 0.34, 0.38) # Green: sturdy
	if dist >= 3 and dist <= 4:
		return Color(0.98, 0.74, 0.14, 0.42) # Yellow/Amber: strained
	if dist >= 5:
		return Color(0.96, 0.22, 0.18, 0.48) # Red: critical
	return Color(0.75, 0.12, 0.12, 0.44) # Unsupported


static func stability_label(dist: int) -> String:
	if dist == 0:
		return "Foundation (Grounded)"
	if dist >= 1 and dist <= 2:
		return "Sturdy (%d/6)" % dist
	if dist >= 3 and dist <= 4:
		return "Strained (%d/6)" % dist
	if dist >= 5:
		return "Critical (%d/6)" % dist
	return "Unsupported"


static func build_stability_box() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "StabilityHighlight"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.03, 1.03, 1.03)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	mat.albedo_color = Color(0.22, 0.62, 1.0, 0.35)
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


static func update_stability_box(
	box: MeshInstance3D,
	client: Object,
	hit: Dictionary,
	holding_build_block: bool,
) -> String:
	if box == null or client == null or not bool(hit.get("hit", false)):
		if box != null:
			box.visible = false
		return ""
	var pos: Vector3i = hit["pos"]
	var show_pos := pos
	var dist := -1
	if bool(client.call("is_block_placed", pos.x, pos.y, pos.z)):
		dist = int(client.call("get_support_distance", pos.x, pos.y, pos.z))
	elif holding_build_block:
		var norm: Vector3i = hit.get("normal", Vector3i.UP)
		show_pos = pos + norm
		var below_dist: int = int(client.call("get_support_distance", show_pos.x, show_pos.y - 1, show_pos.z))
		if below_dist >= 0:
			dist = mini(below_dist + 1, 6)
		else:
			var parent_dist: int = int(client.call("get_support_distance", pos.x, pos.y, pos.z))
			dist = mini(parent_dist + 1, 6) if parent_dist >= 0 else 0
	else:
		box.visible = false
		return ""

	box.position = Vector3(float(show_pos.x) + 0.5, float(show_pos.y) + 0.5, float(show_pos.z) + 0.5)
	var bm := box.mesh as BoxMesh
	if bm != null and bm.material is StandardMaterial3D:
		(bm.material as StandardMaterial3D).albedo_color = stability_color(dist)
	box.visible = true
	return stability_label(dist)


func spawn_break_burst(parent: Node3D, block_pos: Vector3i, color: Color) -> void:
	if parent == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	var rng := RandomNumberGenerator.new()
	rng.seed = (block_pos.x * 73856093) ^ (block_pos.y * 19349663) ^ (block_pos.z * 83492791) ^ Time.get_ticks_msec()
	var origin := Vector3(float(block_pos.x) + 0.5, float(block_pos.y) + 0.5, float(block_pos.z) + 0.5)
	for i in range(9):
		if _chips.size() >= MAX_ACTIVE_CHIPS:
			var old: Dictionary = _chips.pop_front()
			var old_n: Node = old.get("node")
			if is_instance_valid(old_n):
				old_n.queue_free()
		var mi := MeshInstance3D.new()
		mi.mesh = _chip_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = origin + Vector3(
			rng.randf_range(-0.32, 0.32),
			rng.randf_range(-0.28, 0.32),
			rng.randf_range(-0.32, 0.32),
		)
		mi.scale = Vector3.ONE * rng.randf_range(0.65, 1.15)
		parent.add_child(mi)
		_chips.append({
			"node": mi,
			"vel": Vector3(
				rng.randf_range(-2.6, 2.6),
				rng.randf_range(1.6, 4.4),
				rng.randf_range(-2.6, 2.6),
			),
			"spin": Vector3(
				rng.randf_range(-8.0, 8.0),
				rng.randf_range(-8.0, 8.0),
				rng.randf_range(-8.0, 8.0),
			),
			"ttl": rng.randf_range(0.32, 0.52),
		})


func update_bursts(delta: float) -> void:
	var i := _chips.size() - 1
	while i >= 0:
		var c: Dictionary = _chips[i]
		var ttl: float = float(c["ttl"]) - delta
		var mi: MeshInstance3D = c["node"]
		if ttl <= 0.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_chips.remove_at(i)
		else:
			var v: Vector3 = c["vel"]
			v.y -= 14.5 * delta
			mi.position += v * delta
			mi.rotation += (c["spin"] as Vector3) * delta
			var s := clampf(ttl / 0.45, 0.15, 1.0)
			mi.scale = Vector3.ONE * s
			c["vel"] = v
			c["ttl"] = ttl
		i -= 1


func clear_bursts() -> void:
	for c in _chips:
		var mi: Node = c.get("node")
		if is_instance_valid(mi):
			mi.queue_free()
	_chips.clear()


static func surface_kind_for_block(block_id: int) -> String:
	match block_id:
		VoxelMesher.BLOCK_WATER:
			return "water"
		VoxelMesher.BLOCK_SAND:
			return "sand"
		VoxelMesher.BLOCK_GRASS, VoxelMesher.BLOCK_DIRT, VoxelMesher.BLOCK_LEAVES, VoxelMesher.BLOCK_THATCH:
			return "grass"
		VoxelMesher.BLOCK_WOOD, VoxelMesher.BLOCK_PLANKS, VoxelMesher.BLOCK_WALL, VoxelMesher.BLOCK_WORKBENCH, VoxelMesher.BLOCK_CHEST, VoxelMesher.BLOCK_DOOR_CLOSED, VoxelMesher.BLOCK_DOOR_OPEN, VoxelMesher.BLOCK_BED:
			return "wood"
		_:
			return "stone"


static func _make_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav


static func build_footstep_wavs() -> Dictionary:
	return {
		"sand": _gen_footstep_wav(0, 0.11, 101),
		"grass": _gen_footstep_wav(1, 0.10, 202),
		"wood": _gen_footstep_wav(2, 0.09, 303),
		"stone": _gen_footstep_wav(3, 0.08, 404),
		"water": _gen_footstep_wav(4, 0.16, 505),
	}


static func _gen_footstep_wav(kind: int, dur: float, seed_val: int) -> AudioStreamWAV:
	var n := int(dur * float(SAMPLE_RATE))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - float(i) / float(maxi(n, 1)), 2.2)
		var raw := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		match kind:
			0: # sand: low-pass soft granular crunch
				lp = lp * 0.72 + raw * 0.28
				s = lp * env * 0.42
			1: # grass: higher airy brush
				lp = lp * 0.45 + raw * 0.55
				s = (raw - lp * 0.5) * env * 0.30
			2: # wood: resonant hollow knock
				var knock := sin(TAU * 165.0 * t) * exp(-t * 42.0) + sin(TAU * 310.0 * t) * exp(-t * 58.0) * 0.45
				s = (knock * 0.52 + raw * 0.08 * env)
			3: # stone: crisp mineral tap
				var tap := sin(TAU * 520.0 * t) * exp(-t * 68.0) + sin(TAU * 980.0 * t) * exp(-t * 95.0) * 0.35
				s = (tap * 0.40 + raw * 0.16 * env)
			4: # water: splashy band-pass swish
				lp = lp * 0.62 + raw * 0.38
				var burble := sin(TAU * (240.0 + 180.0 * sin(t * 28.0)) * t) * 0.18
				s = (lp * 0.46 + burble) * sin(PI * float(i) / float(maxi(n, 1)))
		var iv := clampi(int(s * 32767.0), -32768, 32767)
		pcm[i * 2] = iv & 0xFF
		pcm[i * 2 + 1] = (iv >> 8) & 0xFF
	return _make_wav(pcm)


static func build_collapse_wav() -> AudioStreamWAV:
	var dur := 0.68
	var n := int(dur * float(SAMPLE_RATE))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xC011A95E
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 3.8)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.88 + raw * 0.12
		var rumble := sin(TAU * (64.0 - 26.0 * t) * t) * 0.45 + lp * 0.65
		var crack := raw * 0.55 if (absf(t - 0.06) < 0.015 or absf(t - 0.19) < 0.018 or absf(t - 0.34) < 0.012) else 0.0
		var s := (rumble + crack) * env * 0.72
		var iv := clampi(int(s * 32767.0), -32768, 32767)
		pcm[i * 2] = iv & 0xFF
		pcm[i * 2 + 1] = (iv >> 8) & 0xFF
	return _make_wav(pcm)
