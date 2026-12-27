class_name StreetHazards
extends Node3D

signal hazard_triggered(kind: String, msg: String, world_pos: Vector3)

const KNOCK_QUOTES := [
	"哎哟！顺路带我去骨科！",
	"大哥等等我一起滚进ICU！",
	"我招谁惹谁了啊！！",
	"救命！我怎么也起飞了！",
	"这波算工伤还是医保？！",
	"别滚了！头好晕啊！！",
]

const TACKLE_WARN_QUOTES := [
	"⚠ 别跑！我来拦住他！",
	"⚠ 保安在此！站住！！",
	"⚠ 病号服站住别溜！",
	"⚠ 热心市民准备拦截！",
]

const TACKLE_FAIL_QUOTES := [
	"拦不住啊！我也被撞飞了！",
	"主任救命！他把我带跑了！",
	"失算了！我也一起滚下去了！",
	"保安已阵亡，请求增援！！",
]

var _samples: Array[Dictionary] = []
var _total_length: float = 1.0

var _puddles: Array[Dictionary] = []
var _bounce_pads: Array[Dictionary] = []
var _barrel_stacks: Array[Dictionary] = []
var _fans: Array[Dictionary] = []
var _cannons: Array[Dictionary] = []
var _cannonballs: Array[Dictionary] = []
var _arrows: Array[Dictionary] = []
var _pendulums: Array[Dictionary] = []
var _traffic_cars: Array[Dictionary] = []
var _street_peds: Array[Dictionary] = []
var _fx_particles: Array[Dictionary] = []
var _firework_shooters: Array[Dictionary] = [] # Apartment window TABS-style Firework Rocket Archers!
var _firework_rockets: Array[Dictionary] = []  # Flying & stuck-to-limb thrusting firework rockets!
var _crosswalks: Array[Dictionary] = []        # Zebra crosswalks + live red/yellow/green traffic lights!
var _redlight_trucks: Array[Dictionary] = []   # High-speed cross-traffic trucks punishing red-light runners!
var _manholes: Array[Dictionary] = []          # Open municipal roadwork manholes -> drop in & geyser blast!

var _time_acc: float = 0.0
var _ped_knocked_count: int = 0

func build_hazards(samples: Array[Dictionary], total_len: float, route_id: int) -> void:
	for c in get_children():
		c.queue_free()
	_samples = samples
	_total_length = maxf(total_len, 1.0)
	_puddles.clear()
	_bounce_pads.clear()
	_barrel_stacks.clear()
	_fans.clear()
	_cannons.clear()
	_cannonballs.clear()
	_arrows.clear()
	_pendulums.clear()
	_traffic_cars.clear()
	_street_peds.clear()
	_fx_particles.clear()
	_firework_shooters.clear()
	_firework_rockets.clear()
	_crosswalks.clear()
	_redlight_trucks.clear()
	_manholes.clear()
	_time_acc = 0.0
	_ped_knocked_count = 0

	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + route_id * 313

	_spawn_moving_traffic(rng)
	_spawn_contraptions(rng, route_id)
	_spawn_interactive_pedestrians(rng)
	_spawn_apartment_firework_shooters(rng)
	_spawn_crosswalks_and_lights(rng)
	_spawn_open_manholes(rng)

func get_knocked_ped_count() -> int:
	return _ped_knocked_count

# =========================================================================
# 1. DENSE TWO-WAY MOVING TRAFFIC CARS (28 vehicles, FULL-HULL collisions!)
# =========================================================================
func _spawn_moving_traffic(rng: RandomNumberGenerator) -> void:
	var car_cols := [
		Color(0.94, 0.74, 0.12), # Yellow taxi
		Color(0.14, 0.56, 0.36), # Green taxi
		Color(0.84, 0.16, 0.14), # Red hatchback
		Color(0.18, 0.32, 0.58), # Blue sedan
		Color(0.92, 0.93, 0.96), # White SUV
		Color(0.22, 0.50, 0.84), # City bus blue
	]
	var count := 38
	for i in range(count):
		var frac := 0.05 + (float(i) / float(count)) * 0.88
		var s_pos := frac * _total_length
		var going_down := (i % 2 == 0)
		var lane_x := 3.20 if going_down else -3.20
		var is_bus := (i % 6 == 0)
		var col: Color = car_cols[i % car_cols.size()]

		var body := AnimatableBody3D.new()
		body.sync_to_physics = true
		body.collision_layer = 1
		body.collision_mask = 0
		var pm := PhysicsMaterial.new()
		pm.friction = 0.12
		pm.bounce = 0.52 # Juicy comedic car-impact rebound!
		body.physics_material_override = pm
		add_child(body)

		if is_bus:
			_add_box_col(body, Vector3(2.38, 2.55, 6.80), Vector3(0, 1.48, 0))
			var bm := MaterialLibrary.get_car_paint_mat("bus_cc_%d" % (i % 3), col)
			var wm := MaterialLibrary.get_car_glass_mat()
			var chr := MaterialLibrary.get_chrome_mat()
			var stripe := MaterialLibrary.get_mat("bus_str", Color(0.96, 0.96, 0.98), 0.35)
			_add_box(body, Vector3(2.35, 2.35, 6.75), Vector3(0, 1.52, 0), bm)
			_add_box(body, Vector3(2.38, 0.34, 6.78), Vector3(0, 1.02, 0), stripe)
			_add_box(body, Vector3(2.39, 0.82, 5.80), Vector3(0, 1.92, -0.10), wm)
			_add_box(body, Vector3(2.40, 0.20, 0.30), Vector3(0, 0.42, -3.32), chr)
			_add_box(body, Vector3(1.90, 0.22, 0.10), Vector3(0, 0.80, -3.40), MaterialLibrary.get_mat("car_hl", Color(1, 0.98, 0.85), 0.15, 0.0, Color(1, 0.96, 0.8), 2.5))
			_add_box(body, Vector3(1.90, 0.22, 0.10), Vector3(0, 0.80, 3.40), MaterialLibrary.get_mat("car_tl", Color(0.95, 0.12, 0.10), 0.15, 0.0, Color(0.95, 0.12, 0.10), 2.0))
			var bus_lbl := _make_lbl("120路 · 城市快线", 30, Color(1, 1, 1), Vector3(1.21, 1.05, 0), Vector3(0, PI * 0.5, 0))
			body.add_child(bus_lbl)
			for wx: float in [-1.14, 1.14]:
				for wz: float in [-2.1, 2.1]:
					_add_wheel(body, 0.46, 0.28, Vector3(wx, 0.46, wz))
		else:
			# GENUINE HIGH-POLY AAA REALISTIC 3D CAR (BMW M4 Competition / Sculpted Street Fleet / Truck!) with FULL-HULL collision!
			_add_box_col(body, Vector3(2.08, 1.42, 4.48), Vector3(0, 0.74, 0))
			var car_vis := AssetLibrary.spawn_realistic_car(i)
			body.add_child(car_vis)
			if i % 4 == 2:
				_add_box(body, Vector3(0.55, 0.18, 0.22), Vector3(0, 1.45, 0.05), MaterialLibrary.get_mat("taxi_top", Color(1.0, 0.92, 0.2), 0.2, 0.0, Color(1.0, 0.88, 0.15), 2.2))

		var spd := rng.randf_range(13.0, 20.0) if not is_bus else rng.randf_range(11.0, 14.5)
		var tc := {
			"body": body,
			"s_pos": s_pos,
			"speed": spd,
			"lane_x": lane_x,
			"going_down": going_down,
			"honk_cd": 0.0,
		}
		_position_on_spline(body, s_pos, lane_x, going_down)
		_traffic_cars.append(tc)

# =========================================================================
# 2. DENSE HIGH-OCTANE CONTRAPTIONS (Every 7 segments — Non-Stop Action!)
#    - 5.3m Giant Spiked Iron Wrecking Ball Pendulum
#    - Auto-Aiming Laser-Tracking Cannons + Booster Cannons
#    - Turbo Water Puddles + Stunt Ramps
#    - Giant Industrial Wind Fans
#    - Emergency Bounce Trampolines
#    - Explosive Oxygen Tank / Barrel Stacks!
# =========================================================================
func _spawn_contraptions(rng: RandomNumberGenerator, route_id: int) -> void:
	var n := _samples.size()
	var idx := 9
	var cycle := 0
	while idx < n - 14:
		var smp: Dictionary = _samples[idx]
		var pos: Vector3 = smp["pos"]
		var tan_v: Vector3 = smp["tangent"]
		var right: Vector3 = smp["right"]
		var up: Vector3 = smp["up"]
		var kind := (cycle + route_id) % 7
		cycle += 1

		if kind == 0:
			# Turbo Water Puddle -> Stunt Ramp Combo!
			var lane := rng.randf_range(-2.2, 2.2)
			_build_water_puddle(pos + right * lane + up * 0.05, tan_v, right, up)
			if idx + 3 < n - 12:
				var s2: Dictionary = _samples[idx + 3]
				_build_stunt_ramp(s2["pos"] + s2["right"] * lane + s2["up"] * 0.02, s2["tangent"], s2["right"], s2["up"])
		elif kind == 1:
			# SUPER GIANT 5.3m SPIKED IRON WRECKING BALL PENDULUM!
			_build_giant_pendulum(pos, tan_v, right, up, rng.randf_range(0.0, TAU))
		elif kind == 2:
			# Mix: Auto-Aiming Archery Ballista Turret (8 arrows) / Auto-Aiming Cannon (4 shells) / Player Booster Cannon!
			var sub := (cycle / 2) % 3
			if sub == 0:
				var side := 1.0 if (cycle % 2 == 0) else -1.0
				_build_cannon(pos + right * (side * 6.4) + up * 0.25, (-right * side + tan_v * 0.35).normalized(), right, up, 2) # Archery Ballista!
			elif sub == 1:
				var side := -1.0 if (cycle % 2 == 0) else 1.0
				_build_cannon(pos + right * (side * 6.4) + up * 0.25, (-right * side + tan_v * 0.35).normalized(), right, up, 1) # Limited-Ammo Cannon!
			else:
				var lane := rng.randf_range(-2.2, 2.2)
				_build_cannon(pos + right * lane + up * 0.05, tan_v, right, up, 0) # Player Booster Cannon!
		elif kind == 3:
			# Explosive Red Medical Oxygen Tank / Fuel Barrel Cluster!
			var lane := rng.randf_range(-3.0, 3.0)
			_build_explosive_barrel_stack(pos + right * lane + up * 0.05, tan_v, right, up)
		elif kind == 4:
			# Giant Industrial Wind Fan!
			var side := -1.0 if (cycle % 2 == 0) else 1.0
			_build_giant_fan(pos + right * (side * 7.6) + up * 0.22, -right * side, tan_v, up)
		elif kind == 5:
			# Giant Pneumatic Emergency Bounce Pad Trampoline!
			var lane := rng.randf_range(-2.5, 2.5)
			_build_bounce_pad(pos + right * lane + up * 0.06, tan_v, right, up)
		else:
			# Double Wide Turbo Water Boost + Ramp!
			_build_water_puddle(pos + right * (-2.6) + up * 0.05, tan_v, right, up)
			_build_water_puddle(pos + right * (2.6) + up * 0.05, tan_v, right, up)

		idx += 9

func _build_water_puddle(pos: Vector3, tan_v: Vector3, right: Vector3, up: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.basis = Basis(right, up, -tan_v).orthonormalized()
	add_child(n)

	var water_m := MaterialLibrary.get_mat("boost_puddle", Color(0.10, 0.72, 0.98, 0.70), 0.04, 0.22, Color(0.08, 0.62, 0.95), 0.65)
	water_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_m.clearcoat_enabled = true
	water_m.clearcoat = 0.95
	var foam_m := MaterialLibrary.get_mat("boost_foam", Color(0.84, 0.98, 1.0, 0.80), 0.15, 0.0, Color(0.68, 0.94, 1.0), 0.95)
	foam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var main_disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.95
	cm.bottom_radius = 2.95
	cm.height = 0.05
	main_disc.mesh = cm
	main_disc.scale = Vector3(1.0, 1.0, 1.75)
	main_disc.material_override = water_m
	n.add_child(main_disc)

	for cz: float in [-2.0, 0.0, 2.0]:
		_add_box(n, Vector3(2.1, 0.06, 0.34), Vector3(0, 0.03, cz), foam_m)

	var wsign := AssetLibrary.spawn_model("wet_sign", 1.55)
	if wsign:
		wsign.position = Vector3(2.65, 0.0, 2.2)
		n.add_child(wsign)

	var lbl := _make_lbl("💦 涡轮滑水加速！", 22, Color(0.55, 0.96, 1.0), Vector3(0, 1.45, 0), Vector3.ZERO)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0068
	n.add_child(lbl)

	_puddles.append({
		"pos": pos,
		"tan": tan_v,
		"radius": 4.0,
		"cooldown": 0.0,
	})

func _build_bounce_pad(pos: Vector3, tan_v: Vector3, right: Vector3, up: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.basis = Basis(right, up, -tan_v).orthonormalized()
	add_child(n)

	var base_m := MaterialLibrary.get_mat("bpad_base", Color(0.18, 0.20, 0.24), 0.5, 0.6)
	var pad_m := MaterialLibrary.get_mat("bpad_glow", Color(1.0, 0.52, 0.08), 0.3, 0.1, Color(1.0, 0.45, 0.06), 1.4)
	var ring_m := MaterialLibrary.get_mat("bpad_ring", Color(1.0, 0.92, 0.20), 0.25, 0.2, Color(1.0, 0.90, 0.15), 1.8)

	_add_box(n, Vector3(4.8, 0.28, 4.8), Vector3(0, 0.14, 0), base_m)
	var top_pad := _add_box(n, Vector3(4.2, 0.22, 4.2), Vector3(0, 0.38, 0), pad_m)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.4
	tm.outer_radius = 1.75
	ring.mesh = tm
	ring.position = Vector3(0, 0.52, 0)
	ring.material_override = ring_m
	n.add_child(ring)

	var lbl := _make_lbl("🟢 超级弹射蹦床！", 24, Color(1.0, 0.90, 0.25), Vector3(0, 1.85, 0), Vector3.ZERO)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0074
	n.add_child(lbl)

	_bounce_pads.append({
		"pos": pos,
		"tan": tan_v,
		"top_pad": top_pad,
		"anim": 0.0,
		"cooldown": 0.0,
	})

func _build_explosive_barrel_stack(pos: Vector3, tan_v: Vector3, right: Vector3, up: Vector3) -> void:
	var red_m := MaterialLibrary.get_car_paint_mat("exp_barrel_red", Color(0.92, 0.12, 0.10))
	var yel_m := MaterialLibrary.get_mat("exp_stripe", Color(1.0, 0.85, 0.10), 0.35, 0.1, Color(1.0, 0.80, 0.10), 0.9)
	var barrels: Array[RigidBody3D] = []
	var offsets := [Vector3(-0.75, 0.65, 0), Vector3(0.75, 0.65, 0), Vector3(0, 0.65, -0.75), Vector3(0, 1.75, -0.25)]
	var base_b := Basis(right, up, -tan_v).orthonormalized()

	for off in offsets:
		var rb := RigidBody3D.new()
		rb.position = pos + base_b * off
		rb.mass = 8.0
		rb.collision_layer = 4
		rb.collision_mask = 1 | 2 | 4
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.34
		cyl.height = 1.15
		cs.shape = cyl
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.34
		cm.bottom_radius = 0.34
		cm.height = 1.15
		mi.mesh = cm
		mi.material_override = red_m
		rb.add_child(mi)
		var st := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.355
		sm.bottom_radius = 0.355
		sm.height = 0.24
		st.mesh = sm
		st.material_override = yel_m
		rb.add_child(st)
		add_child(rb)
		barrels.append(rb)

	var lbl := _make_lbl("🔥 易爆氧气罐堆！", 24, Color(1.0, 0.38, 0.18), pos + up * 2.85, Vector3.ZERO)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0074
	add_child(lbl)

	_barrel_stacks.append({
		"pos": pos + up * 1.0,
		"tan": tan_v,
		"barrels": barrels,
		"label": lbl,
		"exploded": false,
	})

func _build_stunt_ramp(pos: Vector3, tan_v: Vector3, right: Vector3, up: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.basis = Basis(right, up, -tan_v).orthonormalized()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.05
	pm.bounce = 0.25
	sb.physics_material_override = pm
	add_child(sb)

	var hw := 2.6
	var hl := 3.4
	var hh := 2.05
	var verts := PackedVector3Array([
		Vector3(-hw, 0, hl), Vector3(hw, 0, hl),
		Vector3(-hw, 0, -hl), Vector3(hw, 0, -hl),
		Vector3(-hw, hh, -hl), Vector3(hw, hh, -hl),
	])
	var col := CollisionShape3D.new()
	var cshape := ConvexPolygonShape3D.new()
	cshape.points = verts
	col.shape = cshape
	sb.add_child(col)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_tri(st, verts[0], verts[5], verts[1])
	_st_tri(st, verts[0], verts[4], verts[5])
	_st_tri(st, verts[2], verts[3], verts[5])
	_st_tri(st, verts[2], verts[5], verts[4])
	_st_tri(st, verts[0], verts[2], verts[4])
	_st_tri(st, verts[1], verts[5], verts[3])
	st.generate_normals()

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var ramp_m := MaterialLibrary.get_mat("stunt_ramp", Color(0.95, 0.72, 0.10), 0.45, 0.15)
	ramp_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = ramp_m
	sb.add_child(mi)

	var blk := MaterialLibrary.get_mat("barrier_blk", Color(0.14, 0.14, 0.16), 0.6)
	var glow_g := MaterialLibrary.get_mat("ramp_glow", Color(0.22, 0.96, 0.48), 0.2, 0.0, Color(0.22, 0.96, 0.48), 2.4)
	_add_box(sb, Vector3(5.25, 0.20, 0.28), Vector3(0, hh, -hl), glow_g)
	_add_box(sb, Vector3(0.24, 0.26, 6.8), Vector3(-hw, hh * 0.5, 0), blk).rotation.x = atan2(hh, hl * 2.0)
	_add_box(sb, Vector3(0.24, 0.26, 6.8), Vector3(hw, hh * 0.5, 0), blk).rotation.x = atan2(hh, hl * 2.0)

func _build_giant_pendulum(pos: Vector3, tan_v: Vector3, right: Vector3, up: Vector3, phase: float) -> void:
	# SUPER GIANT 5.3-METER SPIKED CAST-IRON WRECKING BALL PENDULUM!
	var arch := Node3D.new()
	arch.position = pos
	arch.basis = Basis(right, up, -tan_v).orthonormalized()
	add_child(arch)

	var steel_y := MaterialLibrary.get_mat("gantry_y", Color(0.94, 0.68, 0.08), 0.40, 0.45)
	var dark_iron := MaterialLibrary.get_mat("giant_iron_ball", Color(0.16, 0.18, 0.22), 0.26, 0.88)
	var spike_chr := MaterialLibrary.get_chrome_mat()
	var warn_red := MaterialLibrary.get_mat("pend_glow", Color(0.98, 0.18, 0.12), 0.28, 0.35, Color(0.95, 0.16, 0.10), 1.2)

	# Massive steel gantry spanning the entire boulevard (WITH 100% SOLID PILLAR COLLISION BOXES!)
	var gantry_sb := StaticBody3D.new()
	gantry_sb.collision_layer = 1
	gantry_sb.collision_mask = 0
	arch.add_child(gantry_sb)
	_add_box_col(gantry_sb, Vector3(0.95, 12.2, 0.95), Vector3(-9.2, 6.1, 0))
	_add_box_col(gantry_sb, Vector3(0.95, 12.2, 0.95), Vector3(9.2, 6.1, 0))
	_add_box_col(gantry_sb, Vector3(19.6, 1.05, 1.10), Vector3(0, 11.8, 0))
	_add_box(gantry_sb, Vector3(0.85, 12.2, 0.85), Vector3(-9.2, 6.1, 0), steel_y)
	_add_box(gantry_sb, Vector3(0.85, 12.2, 0.85), Vector3(9.2, 6.1, 0), steel_y)
	_add_box(gantry_sb, Vector3(19.6, 1.0, 1.05), Vector3(0, 11.8, 0), steel_y)

	var pivot := Node3D.new()
	pivot.position = Vector3(0, 11.3, 0)
	arch.add_child(pivot)

	var arm_len := 8.1 # Ball radius 2.65m -> sweeps down to y=0.55m right across the road!
	var arm := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.22
	am.bottom_radius = 0.28
	am.height = arm_len
	arm.mesh = am
	arm.position = Vector3(0, -arm_len * 0.5, 0)
	arm.material_override = dark_iron
	pivot.add_child(arm)

	# Attach the HUGE 5.3m-diameter Spiked Iron Ball DIRECTLY to pivot so visual NEVER desyncs from the rod!
	var ball_vis := Node3D.new()
	ball_vis.position = Vector3(0, -arm_len, 0)
	pivot.add_child(ball_vis)

	var sm := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 2.65
	sph.height = 5.30
	sph.radial_segments = 24
	sph.rings = 14
	sm.mesh = sph
	sm.material_override = dark_iron
	ball_vis.add_child(sm)

	# Glowing warning equatorial band + heavy metallic spikes all around the 5.3m wrecking ball!
	var band := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 2.48
	bm.outer_radius = 2.74
	band.mesh = bm
	band.material_override = warn_red
	ball_vis.add_child(band)

	var spike_dirs := [
		Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1),
		Vector3(0.7, 0.3, 0.7), Vector3(-0.7, 0.3, 0.7), Vector3(0.7, 0.3, -0.7), Vector3(-0.7, 0.3, -0.7),
		Vector3(0.7, -0.4, 0.7), Vector3(-0.7, -0.4, 0.7), Vector3(0.7, -0.4, -0.7), Vector3(-0.7, -0.4, -0.7),
	]
	for sd: Vector3 in spike_dirs:
		var dir_n := sd.normalized()
		var spk := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.28
		cm.height = 0.85
		spk.mesh = cm
		spk.position = dir_n * 2.85
		spk.basis = Basis(Quaternion(Vector3.UP, dir_n))
		spk.material_override = spike_chr
		ball_vis.add_child(spk)

	# Synced Jolt physics collider AnimatableBody3D matching the exact 2.65m giant iron ball!
	var ball_body := AnimatableBody3D.new()
	ball_body.sync_to_physics = true
	ball_body.collision_layer = 1
	ball_body.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.10
	pm.bounce = 0.80
	ball_body.physics_material_override = pm
	add_child(ball_body)
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 2.65
	cs.shape = sp
	ball_body.add_child(cs)

	_pendulums.append({
		"pivot": pivot,
		"ball_vis": ball_vis,
		"body": ball_body,
		"phase": phase,
		"speed": 2.25,
		"max_ang": deg_to_rad(50.0),
		"arm_len": arm_len,
		"hit_cd": 0.0,
	})

func _build_giant_fan(pos: Vector3, blow_dir: Vector3, tan_v: Vector3, up: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	var b_right := blow_dir.cross(up).normalized()
	n.basis = Basis(b_right, up, -blow_dir).orthonormalized()
	add_child(n)

	var housing_m := MaterialLibrary.get_mat("fan_house", Color(0.24, 0.28, 0.34), 0.40, 0.60)
	var blade_m := MaterialLibrary.get_mat("fan_blade", Color(0.96, 0.56, 0.10), 0.30, 0.50)
	var wind_m := MaterialLibrary.get_mat("wind_streak", Color(0.84, 0.96, 1.0, 0.42), 0.2, 0.0, Color(0.75, 0.94, 1.0), 1.0)
	wind_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# SOLID StaticBody3D housing frame on Giant Industrial Fan!
	var fan_sb := StaticBody3D.new()
	fan_sb.collision_layer = 1
	fan_sb.collision_mask = 0
	n.add_child(fan_sb)
	_add_box_col(fan_sb, Vector3(4.8, 4.8, 1.4), Vector3(0, 2.4, 0))
	_add_box(fan_sb, Vector3(4.8, 0.55, 1.4), Vector3(0, 0.28, 0), housing_m)
	_add_box(fan_sb, Vector3(0.45, 4.6, 1.2), Vector3(-2.2, 2.5, 0), housing_m)
	_add_box(fan_sb, Vector3(0.45, 4.6, 1.2), Vector3(2.2, 2.5, 0), housing_m)
	_add_box(fan_sb, Vector3(4.8, 0.45, 1.2), Vector3(0, 4.6, 0), housing_m)

	var rotor := Node3D.new()
	rotor.position = Vector3(0, 2.45, -0.15)
	n.add_child(rotor)
	for b in range(6):
		var bl := _add_box(rotor, Vector3(0.44, 1.95, 0.12), Vector3.ZERO, blade_m)
		var ang := float(b) / 6.0 * TAU
		bl.rotation = Vector3(0, 0.25, ang)
		bl.position = Vector3(cos(ang) * 0.98, sin(ang) * 0.98, 0)

	var streaks: Array[MeshInstance3D] = []
	for s in range(6):
		var st_m := _add_box(n, Vector3(0.14, 0.14, 2.8), Vector3(randf_range(-1.5, 1.5), randf_range(0.8, 3.8), -2.2 - s * 2.0), wind_m)
		streaks.append(st_m)

	var lbl := _make_lbl("🌀 巨型飓风风扇", 24, Color(0.80, 0.96, 1.0), Vector3(0, 5.3, 0), Vector3.ZERO)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0074
	n.add_child(lbl)

	_fans.append({
		"pos": pos + up * 1.9,
		"dir": (blow_dir + tan_v * 0.40 + up * 0.42).normalized(),
		"rotor": rotor,
		"streaks": streaks,
		"cooldown": 0.0,
	})

func _build_cannon(pos: Vector3, aim_dir: Vector3, right: Vector3, up: Vector3, turret_type: int) -> void:
	# turret_type: 0=Player Booster Cannon, 1=Limited-Ammo Tracking Cannon (4 shells), 2=Auto-Aiming Archery Ballista (8 giant arrows!)
	var base := StaticBody3D.new()
	base.position = pos
	var c_right := aim_dir.cross(up).normalized()
	if c_right.length_squared() < 0.01:
		c_right = right
	base.basis = Basis(c_right, up, -aim_dir).orthonormalized()
	base.collision_layer = 1
	base.collision_mask = 0
	add_child(base)

	var iron_m := MaterialLibrary.get_mat("cannon_iron", Color(0.16, 0.18, 0.22), 0.30, 0.85)
	var wood_m := MaterialLibrary.get_mat("ballista_wood", Color(0.52, 0.30, 0.14), 0.72)
	var accent_m := MaterialLibrary.get_mat(
		"cannon_boost" if turret_type == 0 else ("cannon_turret" if turret_type == 1 else "ballista_acc"),
		Color(0.98, 0.52, 0.08) if turret_type == 0 else (Color(0.92, 0.12, 0.12) if turret_type == 1 else Color(0.16, 0.84, 0.42)),
		0.30, 0.25,
		Color(0.98, 0.48, 0.06) if turret_type == 0 else (Color(0.95, 0.12, 0.12) if turret_type == 1 else Color(0.16, 0.88, 0.42)),
		1.4
	)

	# Solid Pedestal Base Collision
	_add_box_col(base, Vector3(2.1, 1.2, 2.3), Vector3(0, 0.6, 0))
	_add_box(base, Vector3(2.1, 0.85, 2.3), Vector3(0, 0.42, 0), wood_m if turret_type == 2 else iron_m)

	var head := Node3D.new()
	head.position = Vector3(0, 1.35, 0)
	base.add_child(head)

	var laser: MeshInstance3D = null
	if turret_type == 2:
		# Detailed 3D Giant Crossbow / Archery Ballista!
		_add_box(head, Vector3(0.42, 0.34, 3.4), Vector3(0, 0.2, -1.1), wood_m)
		var arm_l := _add_box(head, Vector3(2.4, 0.20, 0.26), Vector3(-1.15, 0.28, -2.1), wood_m)
		arm_l.rotation.y = deg_to_rad(22.0)
		var arm_r := _add_box(head, Vector3(2.4, 0.20, 0.26), Vector3(1.15, 0.28, -2.1), wood_m)
		arm_r.rotation.y = deg_to_rad(-22.0)
		_add_box(head, Vector3(4.3, 0.05, 0.05), Vector3(0, 0.28, -1.15), accent_m) # Glowing bowstring
		var lmat := MaterialLibrary.get_mat("bow_laser", Color(0.18, 0.96, 0.48, 0.60), 0.1, 0.0, Color(0.18, 0.96, 0.48), 2.8)
		lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		laser = _add_box(head, Vector3(0.06, 0.06, 28.0), Vector3(0, 0.35, -16.5), lmat)
		laser.visible = false
	else:
		var barrel := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.58; cm.bottom_radius = 0.78; cm.height = 3.8
		barrel.mesh = cm
		barrel.position = Vector3(0, 0.2, -1.2)
		barrel.rotation = Vector3(deg_to_rad(-82.0 if turret_type == 1 else -65.0), 0, 0)
		barrel.material_override = iron_m
		head.add_child(barrel)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 0.54; tm.outer_radius = 0.76
		ring.mesh = tm
		ring.position = Vector3(0, 0.48 if turret_type == 1 else 0.95, -2.95)
		ring.rotation = Vector3(deg_to_rad(8.0 if turret_type == 1 else 25.0), 0, 0)
		ring.material_override = accent_m
		head.add_child(ring)
		if turret_type == 1:
			var lmat := MaterialLibrary.get_mat("cannon_laser", Color(1.0, 0.12, 0.10, 0.65), 0.1, 0.0, Color(1.0, 0.10, 0.08), 3.2)
			lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			laser = _add_box(head, Vector3(0.08, 0.08, 28.0), Vector3(0, 0.48, -17.0), lmat)
			laser.visible = false

	var max_ammo := 4 if turret_type == 1 else (8 if turret_type == 2 else 99)
	var lbl_txt := "💥 人体弹射大炮！" if turret_type == 0 else ("🎯 火炮台 [炮弹 4/4]" if turret_type == 1 else "🚀 自动追踪火箭弩 [火箭箭 8/8]")
	var lbl_col := Color(1.0, 0.85, 0.25) if turret_type == 0 else (Color(1.0, 0.35, 0.25) if turret_type == 1 else Color(1.0, 0.52, 0.22))
	var lbl := _make_lbl(lbl_txt, 23, lbl_col, Vector3(0, 3.4, 0), Vector3.ZERO)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0074
	base.add_child(lbl)

	_cannons.append({
		"base": base,
		"head": head,
		"laser": laser,
		"label": lbl,
		"pos": pos + up * 1.2,
		"dir": (aim_dir + Vector3(0, 0.42, 0)).normalized(),
		"turret_type": turret_type,
		"ammo": max_ammo,
		"max_ammo": max_ammo,
		"fire_cd": 0.35,
		"cooldown": 0.0,
	})

# =========================================================================
# 3. 55+ KNOCKABLE & DIVE-TACKLING SQUAD STREET PEDESTRIANS!
# =========================================================================
func _spawn_interactive_pedestrians(rng: RandomNumberGenerator) -> void:
	var shirt_cols := [
		Color(0.86, 0.24, 0.24), Color(0.18, 0.46, 0.80), Color(0.22, 0.66, 0.40),
		Color(0.90, 0.68, 0.14), Color(0.58, 0.30, 0.72), Color(0.92, 0.44, 0.16),
	]
	var skin_m := MaterialLibrary.get_mat("skin", Color(0.91, 0.75, 0.64), 0.62)
	var hair_m := MaterialLibrary.get_mat("hair", Color(0.11, 0.09, 0.08), 0.78)
	var pants_m := MaterialLibrary.get_mat("ped_pants", Color(0.18, 0.22, 0.30), 0.82)
	var guard_vest := MaterialLibrary.get_mat("tackler_vest", Color(0.98, 0.42, 0.06), 0.45, 0.0, Color(0.98, 0.40, 0.05), 0.40)
	var guard_navy := MaterialLibrary.get_mat("tackler_navy", Color(0.12, 0.20, 0.38), 0.65)

	var n := _samples.size()
	var idx := 8
	var pcount := 0
	while idx < n - 12:
		var smp: Dictionary = _samples[idx]
		# Spawn single pedestrian or a 2-man security tackle squad!
		var squad_size := 2 if (pcount % 4 == 2) else 1
		for sq in range(squad_size):
			var is_tackler := (squad_size == 2) or (pcount % 3 == 1)
			var lane_x := (-2.2 + float(sq) * 4.4) if squad_size == 2 else rng.randf_range(-5.0, 5.0)
			var ppos: Vector3 = smp["pos"] + smp["right"] * lane_x + smp["up"] * 0.92

			var rb := RigidBody3D.new()
			rb.position = ppos
			rb.mass = 24.0
			rb.collision_layer = 4
			rb.collision_mask = 1 | 2 | 4
			rb.linear_damp = 0.05
			rb.angular_damp = 0.20
			rb.freeze = true
			var pm := PhysicsMaterial.new()
			pm.friction = 0.12
			pm.bounce = 0.32
			rb.physics_material_override = pm
			add_child(rb)

			var cs := CollisionShape3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.32
			cap.height = 1.64
			cs.shape = cap
			rb.add_child(cs)

			var vis := Node3D.new()
			vis.position = Vector3(0, -0.82, 0)
			rb.add_child(vis)

			# REAL HIGH-POLY ANIMATED 3D HUMAN CHARACTERS (Mixamo Soldier for tacklers, CesiumMan for street pedestrians!)
			var anim_p: AnimationPlayer = null
			var char_model := AssetLibrary.spawn_model("char_tackler" if is_tackler else "char_civilian", 1.0 if is_tackler else 1.18)
			if char_model:
				vis.add_child(char_model)
				anim_p = AssetLibrary.find_anim_player(char_model)
				if anim_p:
					var idle_name := "Idle" if anim_p.has_animation("Idle") else ("Animation" if anim_p.has_animation("Animation") else "")
					if idle_name != "":
						var an := anim_p.get_animation(idle_name)
						if an:
							an.loop_mode = Animation.LOOP_LINEAR
						anim_p.play(idle_name)

			var warn_txt: String = str(TACKLE_WARN_QUOTES[pcount % TACKLE_WARN_QUOTES.size()]) if is_tackler else ""
			var bubble := _make_lbl(warn_txt, 22, Color(1.0, 0.45, 0.20) if is_tackler else Color(1.0, 0.96, 0.72), Vector3(0, 1.32, 0), Vector3.ZERO)
			bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			bubble.pixel_size = 0.0074
			bubble.visible = is_tackler
			rb.add_child(bubble)

			_street_peds.append({
				"body": rb,
				"anim": anim_p,
				"bubble": bubble,
				"is_tackler": is_tackler,
				"running": false,
				"knocked": false,
				"diving": false,
				"base_pos": ppos,
				"right_axis": smp["right"],
				"tan_axis": smp["tangent"],
				"walk_phase": rng.randf_range(0.0, TAU),
				"quote_idx": pcount,
			})
			pcount += 1
		idx += 9

# =========================================================================
# PER-PHYSICS-TICK UPDATE OF ALL TRAFFIC, HAZARDS & PEDESTRIANS!
# =========================================================================
func update_hazards(delta: float, patient: RagdollPatient, player_pos: Vector3, player_vel: Vector3, launched: bool) -> void:
	_time_acc += delta

	# 1. Moving Traffic Cars
	for tc in _traffic_cars:
		if tc["honk_cd"] > 0.0:
			tc["honk_cd"] = maxf(0.0, tc["honk_cd"] - delta)
		var dir_sign := 1.0 if tc["going_down"] else -1.0
		tc["s_pos"] += dir_sign * (tc["speed"] as float) * delta
		if tc["s_pos"] > _total_length * 0.94:
			tc["s_pos"] = _total_length * 0.04
		elif tc["s_pos"] < _total_length * 0.03:
			tc["s_pos"] = _total_length * 0.93
		var body: AnimatableBody3D = tc["body"]
		_position_on_spline(body, tc["s_pos"], tc["lane_x"], tc["going_down"])

		if launched and tc["honk_cd"] <= 0.0:
			var d := body.global_position.distance_to(player_pos)
			if d < 22.0:
				tc["honk_cd"] = 3.2
				hazard_triggered.emit("car_honk", "🚗 滴滴滴！！迎面飞车撞过来了！", body.global_position)

	# 2. Super Giant 5.3m Spiked Iron Wrecking Ball Pendulums!
	for p in _pendulums:
		if p["hit_cd"] > 0.0:
			p["hit_cd"] = maxf(0.0, p["hit_cd"] - delta)
		var pivot: Node3D = p["pivot"]
		var ang := sin(_time_acc * (p["speed"] as float) + (p["phase"] as float)) * (p["max_ang"] as float)
		pivot.rotation.z = ang
		var ball_vis: Node3D = p["ball_vis"]
		var ball_world := ball_vis.global_position
		var ball_body: AnimatableBody3D = p["body"]
		ball_body.global_position = ball_world
		ball_body.global_rotation = pivot.global_rotation

		if launched and p["hit_cd"] <= 0.0 and ball_world.distance_to(player_pos) < 3.45:
			p["hit_cd"] = 1.2
			var swing_vel_dir := pivot.global_basis.x * cos(_time_acc * (p["speed"] as float) + (p["phase"] as float))
			var blast := swing_vel_dir.normalized() * 22.0 + Vector3(0, 9.5, 0)
			if patient.gripping_vehicle:
				patient.release_vehicle_grip(blast * 0.4, true, 16.0)
			patient.apply_instant_velocity_bump(blast)
			_spawn_splash_fx(ball_world, Color(1.0, 0.72, 0.20, 0.95), 22)
			hazard_triggered.emit("pendulum", "🔨 轰！！被 5 米超级大铁球抽飞！！", ball_world)

	# 3. Turbo Water Puddles
	for wd in _puddles:
		if wd["cooldown"] > 0.0:
			wd["cooldown"] = maxf(0.0, wd["cooldown"] - delta)
		if launched and wd["cooldown"] <= 0.0 and player_pos.distance_to(wd["pos"]) < (wd["radius"] as float):
			wd["cooldown"] = 1.4
			var boost: Vector3 = (wd["tan"] as Vector3) * 15.5 + Vector3(0, 2.2, 0)
			patient.apply_instant_velocity_bump(boost)
			_spawn_splash_fx(player_pos, Color(0.45, 0.90, 1.0, 0.88), 22)
			hazard_triggered.emit("water_boost", "💦 踩中肥皂水渍！狂飙涡轮加速！！", player_pos)

	# 4. Giant Emergency Bounce Trampolines!
	for bp in _bounce_pads:
		if bp["cooldown"] > 0.0:
			bp["cooldown"] = maxf(0.0, bp["cooldown"] - delta)
		if bp["anim"] > 0.0:
			bp["anim"] = maxf(0.0, bp["anim"] - delta * 4.0)
			(bp["top_pad"] as Node3D).position.y = 0.38 + sin(bp["anim"] * PI) * 0.55
		if launched and bp["cooldown"] <= 0.0 and player_pos.distance_to(bp["pos"]) < 3.4:
			bp["cooldown"] = 1.5
			bp["anim"] = 1.0
			var launch_v: Vector3 = (bp["tan"] as Vector3) * 14.5 + Vector3(0, 16.5, 0)
			patient.apply_instant_velocity_bump(launch_v)
			_spawn_splash_fx(bp["pos"], Color(1.0, 0.88, 0.20, 0.92), 18)
			hazard_triggered.emit("boing_pad", "🟢 弹簧蹦床超级起飞！！直冲云霄！", bp["pos"])

	# 5. Explosive Red Medical Oxygen Tank Stacks!
	for bs in _barrel_stacks:
		if bs["exploded"]:
			continue
		if launched and player_pos.distance_to(bs["pos"]) < 3.6:
			bs["exploded"] = true
			if is_instance_valid(bs["label"]):
				(bs["label"] as Node3D).visible = false
			var blast_v: Vector3 = (bs["tan"] as Vector3) * 16.5 + Vector3(0, 12.5, 0)
			if patient.gripping_vehicle:
				patient.release_vehicle_grip(blast_v * 0.5, true, 18.0)
			patient.apply_instant_velocity_bump(blast_v)
			for b_rb in bs["barrels"]:
				if is_instance_valid(b_rb):
					var dir: Vector3 = ((b_rb as RigidBody3D).global_position - (bs["pos"] as Vector3) + Vector3(0, 1.5, 0)).normalized()
					(b_rb as RigidBody3D).apply_central_impulse(dir * 180.0)
					(b_rb as RigidBody3D).angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
			_spawn_splash_fx(bs["pos"], Color(1.0, 0.42, 0.08, 0.96), 30)
			hazard_triggered.emit("boom_barrel", "🔥 轰隆！！连环引爆医疗氧气罐堆！！", bs["pos"])

	# 6. Giant Industrial Fans
	for f in _fans:
		if f["cooldown"] > 0.0:
			f["cooldown"] = maxf(0.0, f["cooldown"] - delta)
		(f["rotor"] as Node3D).rotate_z(delta * 18.0)
		for s in f["streaks"]:
			var sm: MeshInstance3D = s
			sm.position.z -= delta * 24.0
			if sm.position.z < -13.5:
				sm.position.z = -1.2

		if launched:
			var rel: Vector3 = player_pos - (f["pos"] as Vector3)
			var dist := rel.length()
			if dist < 13.5 and rel.normalized().dot(f["dir"]) > 0.22:
				patient.apply_gentle_nudge((f["dir"] as Vector3) * 2200.0)
				if f["cooldown"] <= 0.0:
					f["cooldown"] = 1.6
					hazard_triggered.emit("fan_blast", "🌀 卷入巨型工业飓风！强风吹飞！", player_pos)

	# 7. Auto-Aiming Limited-Ammo Cannons (4 shells), Archery Ballistas (8 arrows) & Booster Cannons!
	for c in _cannons:
		if c["cooldown"] > 0.0:
			c["cooldown"] = maxf(0.0, c["cooldown"] - delta)
		if c["fire_cd"] > 0.0:
			c["fire_cd"] = maxf(0.0, c["fire_cd"] - delta)

		var head: Node3D = c["head"]
		var ttype: int = c["turret_type"]
		var d_player := player_pos.distance_to(c["pos"])
		if launched and ttype == 0 and c["cooldown"] <= 0.0 and d_player < 4.8:
			c["cooldown"] = 2.6
			var blast: Vector3 = (c["dir"] as Vector3) * 34.0 + Vector3(0, 9.5, 0)
			patient.apply_instant_velocity_bump(blast - player_vel * 0.35)
			var mpos := head.to_global(Vector3(0, 0.8, -3.0))
			_spawn_splash_fx(mpos, Color(1.0, 0.58, 0.12, 0.94), 24)
			hazard_triggered.emit("cannon_boost", "💥 人体弹射大炮发射！高空狂飙起飞！", mpos)
		elif launched and (ttype == 1 or ttype == 2):
			var laser: MeshInstance3D = c["laser"]
			if c["ammo"] <= 0:
				if laser:
					laser.visible = false
				continue
			if d_player < 68.0 and d_player > 4.5:
				var proj_spd := 38.0 if ttype == 1 else 45.0
				var lead_time := clampf(d_player / proj_spd, 0.06, 0.80)
				var aim_target := player_pos + player_vel * lead_time + Vector3(0, 0.8, 0)
				head.look_at(aim_target, Vector3.UP)
				if laser:
					laser.visible = true
				if c["fire_cd"] <= 0.0:
					c["ammo"] -= 1
					var lbl: Label3D = c["label"]
					if ttype == 1:
						c["fire_cd"] = 1.45
						var muzzle := head.to_global(Vector3(0, 0.45, -3.1))
						_fire_cannonball(muzzle, (aim_target - muzzle).normalized())
						_spawn_splash_fx(muzzle, Color(1.0, 0.42, 0.08, 0.92), 16)
						lbl.text = "💨 弹药耗尽！" if c["ammo"] <= 0 else "🎯 火炮台 [炮弹 %d/%d]" % [c["ammo"], c["max_ammo"]]
						hazard_triggered.emit("cannon_fire", "🎯 火炮台激光锁定开火！（剩余 %d 发）" % c["ammo"], muzzle)
					else:
						c["fire_cd"] = 0.88
						var muzzle := head.to_global(Vector3(0, 0.35, -2.8))
						_fire_giant_arrow(muzzle, (aim_target - muzzle).normalized())
						_spawn_splash_fx(muzzle, Color(1.0, 0.60, 0.16, 0.92), 6)
						lbl.text = "💨 火箭箭耗尽！" if c["ammo"] <= 0 else "🚀 自动追踪火箭弩 [火箭箭 %d/%d]" % [c["ammo"], c["max_ammo"]]
						hazard_triggered.emit("firework_launch", "🚀 火箭弩炮台发射烟花火箭箭！（剩余 %d 支）" % c["ammo"], muzzle)
			else:
				if laser:
					laser.visible = false

	# Update live giant arrows (fly fast & STICK right into the patient's body on hit!)
	for i in range(_arrows.size() - 1, -1, -1):
		var ar: Dictionary = _arrows[i]
		ar["life"] -= delta
		var an: Node3D = ar["node"]
		if ar["life"] <= 0.0 or not is_instance_valid(an):
			if is_instance_valid(an):
				an.queue_free()
			_arrows.remove_at(i)
			continue
		if not ar["stuck"]:
			ar["vel"].y -= 6.5 * delta
			an.global_position += (ar["vel"] as Vector3) * delta
			if (ar["vel"] as Vector3).length_squared() > 1.0:
				an.look_at(an.global_position + (ar["vel"] as Vector3), Vector3.UP)
			if launched and an.global_position.distance_to(player_pos) < 1.55:
				ar["stuck"] = true
				ar["life"] = 18.0 # Stay stuck in patient for hilarious pincushion comedy!
				patient.stick_arrow_to_nearest_part(an, an.global_position)
				var av: Vector3 = (ar["vel"] as Vector3).normalized() * 11.5 + Vector3(0, 4.0, 0)
				patient.apply_instant_velocity_bump(av)
				hazard_triggered.emit("arrow_hit", "🏹 噗嗤！被巨弩重箭射中插在身上！", an.global_position)

	# Update live tracking cannonballs (with direct proximity impact explosion!)
	for i in range(_cannonballs.size() - 1, -1, -1):
		var cb: Dictionary = _cannonballs[i]
		cb["life"] -= delta
		var rb: RigidBody3D = cb["body"]
		if cb["life"] <= 0.0 or not is_instance_valid(rb):
			if is_instance_valid(rb):
				rb.queue_free()
			_cannonballs.remove_at(i)
			continue
		if launched and not cb["hit_player"] and rb.global_position.distance_to(player_pos) < 1.95:
			cb["hit_player"] = true
			var hit_v := rb.linear_velocity.normalized() * 19.0 + Vector3(0, 8.5, 0)
			if patient.gripping_vehicle:
				patient.release_vehicle_grip(hit_v * 0.45, true, 16.0)
			patient.apply_instant_velocity_bump(hit_v)
			_spawn_splash_fx(rb.global_position, Color(1.0, 0.48, 0.10, 0.96), 24)
			hazard_triggered.emit("cannon_hit", "💣 精准命中！！被大炮炮弹正面轰飞！！", rb.global_position)

	# 8. 55+ Interactive Street Pedestrians & Dive-Tackling Security Squads!
	for ped in _street_peds:
		var rb: RigidBody3D = ped["body"]
		if not is_instance_valid(rb):
			continue
		var d := rb.global_position.distance_to(player_pos)
		if not ped["knocked"]:
			if d > 95.0:
				continue
			if ped["is_tackler"] and launched and d < 28.0:
				var to_p := player_pos - rb.global_position
				var horiz := Vector3(to_p.x, 0.0, to_p.z)
				if horiz.length_squared() > 0.05:
					var sdir := horiz.normalized()
					rb.global_position += sdir * (delta * 10.5)
					rb.rotation.y = lerp_angle(rb.rotation.y, atan2(sdir.x, sdir.z), minf(1.0, delta * 14.0))
					if not ped["running"] and ped["anim"] != null:
						ped["running"] = true
						var ap: AnimationPlayer = ped["anim"]
						if ap.has_animation("Run"):
							var an := ap.get_animation("Run")
							if an:
								an.loop_mode = Animation.LOOP_LINEAR
							ap.play("Run")
					if d < 6.5 and not ped["diving"]:
						ped["diving"] = true
						(ped["bubble"] as Label3D).text = "我扑过来按住你了！！"
						rb.rotation.x = deg_to_rad(44.0)
			else:
				ped["walk_phase"] += delta * 1.5
				var offset_x := sin(ped["walk_phase"]) * 2.4
				rb.global_position = ped["base_pos"] + (ped["right_axis"] as Vector3) * offset_x

			if launched and d < 2.25:
				ped["knocked"] = true
				_ped_knocked_count += 1
				rb.freeze = false
				rb.sleeping = false
				var knock_dir := (player_vel.normalized() + (ped["tan_axis"] as Vector3) * 0.85 + Vector3(0, 0.55, 0)).normalized()
				var knock_spd := clampf(player_vel.length() * 1.18 + 8.5, 13.0, 34.0)
				rb.linear_velocity = knock_dir * knock_spd
				rb.angular_velocity = Vector3(randf_range(-11, 11), randf_range(-11, 11), randf_range(-11, 11))

				var lbl: Label3D = ped["bubble"]
				lbl.visible = true
				if ped["is_tackler"]:
					patient.apply_instant_velocity_bump(Vector3(randf_range(-2.0, 2.0), 1.5, 0.0))
					lbl.text = str(TACKLE_FAIL_QUOTES[(ped["quote_idx"] as int) % TACKLE_FAIL_QUOTES.size()])
					lbl.modulate = Color(1.0, 0.82, 0.24)
					hazard_triggered.emit("ped_tackler", "🤼 飞扑保安没拦住！被撞飞一起往下滚！(#%d)" % _ped_knocked_count, rb.global_position)
				else:
					lbl.text = str(KNOCK_QUOTES[(ped["quote_idx"] as int) % KNOCK_QUOTES.size()])
					hazard_triggered.emit("ped_knock", "🏃 撞飞热心路人！一起狂飙下山！(#%d)" % _ped_knocked_count, rb.global_position)
		else:
			(ped["bubble"] as Label3D).visible = d < 30.0
			if rb.linear_velocity.length() > 38.0:
				rb.linear_velocity = rb.linear_velocity.normalized() * 38.0

	# 9. Textured Kenney Billboard VFX Particles (Smooth expansion, spin & soft fade — ZERO primitive balls!)
	for i in range(_fx_particles.size() - 1, -1, -1):
		var fx: Dictionary = _fx_particles[i]
		fx["life"] -= delta
		var mi: MeshInstance3D = fx["mesh"]
		if fx["life"] <= 0.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_fx_particles.remove_at(i)
			continue
		var grav: float = fx.get("grav", 9.0)
		fx["vel"].y -= grav * delta
		fx["vel"] *= (1.0 - minf(delta * float(fx.get("drag", 1.8)), 0.85))
		mi.global_position += (fx["vel"] as Vector3) * delta
		var u := 1.0 - clampf(float(fx["life"]) / maxf(float(fx.get("max_life", 0.6)), 0.01), 0.0, 1.0)
		var sc0: float = fx.get("sc0", 0.6)
		var sc1: float = fx.get("sc1", 2.0)
		var sc := lerpf(sc0, sc1, u) * (1.0 - smoothstep(0.65, 1.0, u))
		mi.scale = Vector3(sc, sc, sc)

	# 10. Apartment Window TABS-Style Firework Rocket Archers!
	for fs in _firework_shooters:
		if fs["cd"] > 0.0:
			fs["cd"] -= delta
		if launched and int(fs["ammo"]) > 0 and fs["cd"] <= 0.0:
			var fpos: Vector3 = fs["pos"]
			var dist := fpos.distance_to(player_pos)
			if dist < 48.0 and dist > 5.0:
				# Pick a random limb target so rockets stick into arms, legs, head, or torso at crazy angles!
				var part_keys := patient.parts.keys()
				var target_pos := player_pos
				if not part_keys.is_empty():
					var rk: String = part_keys[randi() % part_keys.size()]
					target_pos = (patient.parts[rk] as RigidBody3D).global_position
				var lead_t := clampf(dist / 30.0, 0.08, 0.85)
				var aim_pt := target_pos + player_vel * (lead_t * 0.65) + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.7), randf_range(-0.6, 0.6))
				var dir := (aim_pt - fpos).normalized()
				_fire_firework_rocket(fpos, dir)
				fs["ammo"] = int(fs["ammo"]) - 1
				fs["cd"] = 1.65
				hazard_triggered.emit("firework_launch", "🎆 楼上居民发射烟花火箭！快躲开！！", fpos)

	# 11. Active Firework Rockets (Flight -> Stick to Limb -> TABS Directional Thrust -> Colorful Skyburst!)
	for i in range(_firework_rockets.size() - 1, -1, -1):
		var fw: Dictionary = _firework_rockets[i]
		var rnode: Node3D = fw["node"]
		if not is_instance_valid(rnode):
			_firework_rockets.remove_at(i)
			continue
		var fw_col: Color = fw["color"]
		if not fw["stuck"]:
			fw["flight_life"] -= delta
			if fw["flight_life"] <= 0.0:
				rnode.queue_free()
				_firework_rockets.remove_at(i)
				continue
			var rvel: Vector3 = fw["vel"]
			rnode.global_position += rvel * delta
			# Spark trail while flying
			fw["spark_t"] += delta
			if fw["spark_t"] >= 0.04:
				fw["spark_t"] = 0.0
				_spawn_splash_fx(rnode.global_position + rnode.global_basis.z * 0.75, fw_col, 1)
			# Check impact against ANY ragdoll limb!
			if launched:
				var hit_rb: RigidBody3D = null
				var best_d := 1.95
				for pname in patient.parts.keys():
					var rb: RigidBody3D = patient.parts[pname]
					var d := rnode.global_position.distance_to(rb.global_position)
					if d < best_d:
						best_d = d
						hit_rb = rb
				if hit_rb != null:
					# Stick right onto that exact limb preserving arrow impact angle!
					var stuck_rb := patient.stick_arrow_to_nearest_part(rnode, rnode.global_position)
					fw["stuck"] = true
					fw["limb"] = stuck_rb
					fw["burn_life"] = randf_range(1.65, 2.15)
					if patient.gripping_vehicle:
						patient.release_vehicle_grip(Vector3(0, 3.0, 0), true, 10.0)
					var zname: String = RagdollPatient.ZONE_NAMES.get(patient.part_to_zone.get(stuck_rb.name, "chest"), "身体")
					hazard_triggered.emit("firework_stick", "🧨 烟花火箭死死插在「%s」上！按箭尾朝向满天乱窜！！" % zname, stuck_rb.global_position)
		else:
			# STUCK TO LIMB: Apply continuous TABS-style directional rocket thrust along arrow nose (-global_basis.z)!
			fw["burn_life"] -= delta
			var limb_rb: RigidBody3D = fw["limb"]
			if not is_instance_valid(limb_rb):
				rnode.queue_free()
				_firework_rockets.remove_at(i)
				continue
			var nose_dir := (-rnode.global_basis.z).normalized()
			# Push the stuck limb & whole body right along the live arrow orientation (up, sideways, backwards, spinning!)
			limb_rb.apply_central_force(nose_dir * 480.0)
			limb_rb.apply_torque(Vector3(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0), randf_range(-16.0, 16.0)))
			var pelv := patient.get_pelvis()
			if is_instance_valid(pelv) and pelv != limb_rb:
				pelv.apply_central_force(nose_dir * 260.0)
			fw["spark_t"] += delta
			if fw["spark_t"] >= 0.035:
				fw["spark_t"] = 0.0
				_spawn_splash_fx(rnode.global_position + rnode.global_basis.z * 0.7, fw_col, 2)
			if fw["burn_life"] <= 0.0:
				var boom_pos := rnode.global_position
				# Dazzling multi-layered Kenney textured 3D firework skyburst!
				_spawn_firework_burst(boom_pos, fw_col)
				patient.apply_instant_velocity_bump(nose_dir * 9.0 + Vector3(randf_range(-4.0, 4.0), 7.5, randf_range(-4.0, 4.0)))
				hazard_triggered.emit("firework_boom", "🎇 砰！！身上的烟花火箭在半空炸成大花球！！", boom_pos)
				rnode.queue_free()
				_firework_rockets.remove_at(i)

	# 12. Crosswalks + Dynamic Red/Yellow/Green Traffic Lights (Red-Light Runners Get Smashed!)
	for cw in _crosswalks:
		# Cycle: 0..3.6s RED (0), 3.6..4.4s YELLOW (1), 4.4..7.6s GREEN (2)
		var cyc := fmod(_time_acc + float(cw["phase"]), 7.6)
		var lstate := 0
		if cyc >= 4.4:
			lstate = 2
		elif cyc >= 3.6:
			lstate = 1
		if lstate != int(cw["state"]):
			cw["state"] = lstate
			(cw["red_m"] as StandardMaterial3D).emission_energy_multiplier = 4.5 if lstate == 0 else 0.12
			(cw["yel_m"] as StandardMaterial3D).emission_energy_multiplier = 4.5 if lstate == 1 else 0.12
			(cw["grn_m"] as StandardMaterial3D).emission_energy_multiplier = 4.5 if lstate == 2 else 0.12
			var slbl: Label3D = cw["label"]
			if lstate == 0:
				slbl.text = "🔴 红灯停！闯红灯必被泥头车创飞！"
				slbl.modulate = Color(1.0, 0.25, 0.22)
			elif lstate == 1:
				slbl.text = "🟡 黄灯闪烁 · 即将变绿！"
				slbl.modulate = Color(1.0, 0.88, 0.22)
			else:
				slbl.text = "🟢 绿灯通行 · 安全通过斑马线"
				slbl.modulate = Color(0.28, 1.0, 0.48)

		if launched and not cw["triggered"]:
			var cw_pos: Vector3 = cw["pos"]
			var rel := player_pos - cw_pos
			var along := absf(rel.dot(cw["tan"] as Vector3))
			var lat := absf(rel.dot(cw["right"] as Vector3))
			var vert := absf(rel.y)
			if along < 4.8 and lat < 9.2 and vert < 5.5:
				cw["triggered"] = true
				if lstate == 0:
					# RED LIGHT VIOLATION!! Spawn roaring cross-traffic interceptor dump truck!
					_spawn_redlight_truck(cw_pos, cw["right"], cw["tan"], cw["up"], player_pos)
					hazard_triggered.emit("redlight_run", "🚦 违章闯红灯！！横向重型泥头车按喇叭冲出来了！！", cw_pos)
				else:
					hazard_triggered.emit("greenlight_pass", "🟢 遵守交规！绿灯安全滚过斑马线！", cw_pos)

	# 13. High-Speed Red-Light Interceptor Dump Trucks!
	for i in range(_redlight_trucks.size() - 1, -1, -1):
		var rt: Dictionary = _redlight_trucks[i]
		var tnode: Node3D = rt["node"]
		rt["life"] -= delta
		if rt["life"] <= 0.0 or not is_instance_valid(tnode):
			if is_instance_valid(tnode):
				tnode.queue_free()
			_redlight_trucks.remove_at(i)
			continue
		var dir: Vector3 = rt["dir"]
		tnode.global_position += dir * (36.0 * delta)
		if launched and not rt["hit"]:
			if tnode.global_position.distance_to(player_pos) < 4.8:
				rt["hit"] = true
				if patient.gripping_vehicle:
					patient.release_vehicle_grip(Vector3(0, 5.0, 0), true, 16.0)
				var smash_v := dir * 18.0 + (rt["tan"] as Vector3) * 14.0 + Vector3(0, 16.5, 0)
				patient.apply_instant_velocity_bump(smash_v)
				_spawn_splash_fx(player_pos, Color(1.0, 0.32, 0.16), 14)
				hazard_triggered.emit("redlight_hit", "🚛 砰！！闯红灯被泥头车一头撞飞 18 米！！", player_pos)

	# 14. Open Under-Repair Manholes (Drop into Sewer -> High-Pressure Geyser Blast!)
	for mh in _manholes:
		var mpos: Vector3 = mh["pos"]
		var m_up: Vector3 = mh["up"]
		var m_tan: Vector3 = mh["tan"]
		var geyser_mesh: MeshInstance3D = mh["geyser"]
		var mstate: int = mh["state"] # 0=ready, 1=dropped_in_sewer, 2=erupting, 3=done
		if mstate == 0 and launched:
			var d_xz := Vector2(player_pos.x - mpos.x, player_pos.z - mpos.z).length()
			var d_y := player_pos.y - mpos.y
			if d_xz < 2.35 and d_y > -1.0 and d_y < 2.4:
				mh["state"] = 1
				mh["timer"] = 0.48
				if patient.gripping_vehicle:
					patient.release_vehicle_grip(Vector3.ZERO, true, 9.0)
				# Drop straight into the dark open sewer hole!
				patient.teleport_all_parts(mpos - m_up * 1.75, Vector3(0, -1.5, 0))
				_spawn_splash_fx(mpos + m_up * 0.3, Color(0.50, 0.88, 1.0, 0.85), 10)
				hazard_triggered.emit("manhole_fall", "🕳️ 卧槽！！一头栽进施工敞开的下水道井盖里了！！", mpos)
		elif mstate == 1:
			mh["timer"] -= delta
			# Keep player down inside the manhole briefly while water pressure builds!
			patient.teleport_all_parts(mpos - m_up * 1.65, Vector3.ZERO)
			if randf() < delta * 18.0:
				_spawn_splash_fx(mpos + m_up * 0.25, Color(0.75, 0.96, 1.0, 0.85), 2)
			if mh["timer"] <= 0.0:
				mh["state"] = 2
				mh["timer"] = 1.6
				geyser_mesh.visible = true
				(mh["geyser_gpu"] as GPUParticles3D).emitting = true
				# BLAST PLAYER SKY-HIGH ON A 20m PRESSURIZED WATER GEYSER!!
				patient.teleport_all_parts(mpos + m_up * 1.6, m_up * 26.5 + m_tan * 14.0 + Vector3(randf_range(-2.5, 2.5), 0, 0))
				_spawn_splash_fx(mpos + m_up * 1.0, Color(0.45, 0.92, 1.0, 0.90), 16)
				hazard_triggered.emit("manhole_geyser", "⛲ 下水道主水管爆裂！！高压水柱把你冲上 20 米高空！！", mpos)
		elif mstate == 2:
			mh["timer"] -= delta
			var pulse := 0.85 + 0.25 * sin(_time_acc * 26.0)
			geyser_mesh.scale = Vector3(pulse, clampf(mh["timer"] / 0.8, 0.1, 1.15), pulse)
			if randf() < delta * 24.0:
				_spawn_splash_fx(mpos + m_up * randf_range(4.0, 14.0), Color(0.65, 0.95, 1.0, 0.85), 2)
			if mh["timer"] <= 0.0:
				mh["state"] = 3
				geyser_mesh.visible = false
				(mh["geyser_gpu"] as GPUParticles3D).emitting = false

func _spawn_apartment_firework_shooters(rng: RandomNumberGenerator) -> void:
	# 22 Balcony/Window Firework Rocket Archers perched on residential buildings along both sides!
	var n := _samples.size()
	var idx := 14
	var cnt := 0
	var tube_m := MaterialLibrary.get_mat("fw_tube", Color(0.92, 0.14, 0.16), 0.35, 0.1, Color(0.95, 0.18, 0.12), 0.5)
	var gold_m := MaterialLibrary.get_mat("fw_gold", Color(1.0, 0.84, 0.18), 0.25, 0.7, Color(1.0, 0.80, 0.12), 0.8)
	while idx < n - 18:
		var smp: Dictionary = _samples[idx]
		var side := -1.0 if (cnt % 2 == 0) else 1.0
		if smp["is_bridge"]:
			# On spiral canyon, mount on outer residential wall
			side = -1.0 if (smp["pos"] as Vector3).z > -150.0 else 1.0
		var pos: Vector3 = (smp["pos"] as Vector3) + (smp["right"] as Vector3) * (side * 9.2) + Vector3(0, rng.randf_range(4.2, 8.2), 0)
		var holder := Node3D.new()
		holder.position = pos
		add_child(holder)
		# Red festive firework mortar launcher jutting from apartment window
		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.24; cm.bottom_radius = 0.28; cm.height = 1.4
		tube.mesh = cm; tube.rotation = Vector3(0, 0, side * deg_to_rad(68.0))
		tube.material_override = tube_m
		holder.add_child(tube)
		_add_sphere(holder, 0.28, Vector3(-side * 0.4, 0.25, 0), gold_m)
		var lbl := _make_lbl("🎆 居民楼烟花射手！", 20, Color(1.0, 0.58, 0.92), Vector3(-side * 0.5, 1.35, 0), Vector3.ZERO)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.0068
		lbl.visibility_range_end = 180.0
		holder.add_child(lbl)
		_firework_shooters.append({
			"pos": pos + Vector3(-side * 0.8, 0.0, 0.0),
			"ammo": 3,
			"cd": 0.2,
		})
		cnt += 1
		idx += 16

func _fire_firework_rocket(origin: Vector3, dir: Vector3, launch_spd: float = 31.0) -> void:
	var cols := [
		Color(1.0, 0.22, 0.42),
		Color(1.0, 0.80, 0.14),
		Color(0.20, 0.94, 1.0),
		Color(0.86, 0.30, 1.0),
		Color(0.32, 1.0, 0.48),
	]
	var col: Color = cols[randi() % cols.size()]
	var n := Node3D.new()
	n.position = origin
	add_child(n)
	n.look_at(origin + dir, Vector3.UP)

	# UNMISTAKABLE TABS-STYLE GIANT ROCKET ARROW:
	# 1.9m arrow shaft + gleaming broadhead + red feather fletching + strapped red-gold firework rocket booster + live GPUParticles3D fire & smoke jet!
	var body_m := MaterialLibrary.get_mat("fw_b_%s" % col.to_html(), col, 0.28, 0.18, col, 0.90)
	var nose_m := MaterialLibrary.get_mat("fw_nose", Color(1.0, 0.92, 0.22), 0.25, 0.2, Color(1.0, 0.85, 0.15), 1.1)
	var stick_m := MaterialLibrary.get_mat("arrow_wood", Color(0.62, 0.40, 0.18), 0.72)
	var fletch_m := MaterialLibrary.get_mat("arrow_fletch", Color(0.96, 0.16, 0.14), 0.5, 0.0, Color(0.96, 0.16, 0.14), 0.6)
	var noz_m := MaterialLibrary.get_chrome_mat()

	# Long arrow shaft + steel broadhead + cross tail feathers
	var stick := MeshInstance3D.new()
	var sm := CylinderMesh.new(); sm.top_radius = 0.032; sm.bottom_radius = 0.032; sm.height = 1.95
	stick.mesh = sm; stick.rotation.x = PI * 0.5; stick.material_override = stick_m
	n.add_child(stick)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new(); tm.top_radius = 0.006; tm.bottom_radius = 0.095; tm.height = 0.34
	tip.mesh = tm; tip.rotation.x = -PI * 0.5; tip.position = Vector3(0, 0, -1.08); tip.material_override = noz_m
	n.add_child(tip)
	_add_box(n, Vector3(0.28, 0.02, 0.36), Vector3(0, 0, 0.80), fletch_m)
	_add_box(n, Vector3(0.02, 0.28, 0.36), Vector3(0, 0, 0.80), fletch_m)

	# Strapped chunky Firework Rocket Propellant Tube right on top of the arrow shaft!
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.12; cm.height = 0.92
	body.mesh = cm; body.rotation.x = PI * 0.5; body.position = Vector3(0, 0.12, -0.08); body.material_override = body_m
	n.add_child(body)
	var nose := MeshInstance3D.new()
	var nm := CylinderMesh.new(); nm.top_radius = 0.01; nm.bottom_radius = 0.15; nm.height = 0.34
	nose.mesh = nm; nose.rotation.x = -PI * 0.5; nose.position = Vector3(0, 0.12, -0.68); nose.material_override = nose_m
	n.add_child(nose)
	var noz := MeshInstance3D.new()
	var nzm := CylinderMesh.new(); nzm.top_radius = 0.07; nzm.bottom_radius = 0.11; nzm.height = 0.18
	noz.mesh = nzm; noz.rotation.x = PI * 0.5; noz.position = Vector3(0, 0.12, 0.46); noz.material_override = noz_m
	n.add_child(noz)

	# Glowing Kenney textured additive flame flare right at the rocket tail nozzle!
	var flare_mi := MeshInstance3D.new()
	var fq := QuadMesh.new(); fq.size = Vector2(0.95, 0.95)
	flare_mi.mesh = fq; flare_mi.position = Vector3(0, 0.12, 0.62)
	flare_mi.material_override = MaterialLibrary.get_vfx_sprite_mat("flare_01", Color(1.0, 0.74, 0.24, 0.95), true)
	flare_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(flare_mi)

	# Real GPU Particle Fire & Smoke Exhaust Plume attached directly to the rocket arrow tail!
	var gpu_fire := _make_rocket_gpu_particles(col)
	gpu_fire.position = Vector3(0, 0.12, 0.56)
	n.add_child(gpu_fire)

	_firework_rockets.append({
		"node": n,
		"vel": dir * launch_spd,
		"color": col,
		"stuck": false,
		"limb": null,
		"flight_life": 3.8,
		"burn_life": 1.85,
		"spark_t": 0.0,
	})

func _make_rocket_gpu_particles(col: Color) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = 28
	gp.lifetime = 0.42
	gp.explosiveness = 0.0
	gp.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 16.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(0, 1.5, 0)
	pm.scale_min = 0.45
	pm.scale_max = 1.15
	pm.color = col.lerp(Color(1.0, 0.72, 0.18), 0.55)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.75, 0.75)
	qm.material = MaterialLibrary.get_vfx_gpu_mat("fire_02", Color(1.0, 0.85, 0.55, 0.92), true)
	gp.draw_pass_1 = qm
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.emitting = true
	return gp

func _spawn_crosswalks_and_lights(rng: RandomNumberGenerator) -> void:
	# 9 Iconic Zebra Crosswalks + Dynamic Red/Yellow/Green Traffic Light Gantries!
	var n := _samples.size()
	var idx := 26
	var cw_cnt := 0
	var stripe_m := MaterialLibrary.get_mat("zebra_white", Color(0.96, 0.97, 0.98), 0.72)
	var pole_m := MaterialLibrary.get_mat("tl_pole", Color(0.24, 0.26, 0.30), 0.40, 0.70)
	var box_m := MaterialLibrary.get_mat("tl_box", Color(0.10, 0.11, 0.13), 0.45, 0.35)

	while idx < n - 24:
		var smp: Dictionary = _samples[idx]
		if smp["is_bridge"]:
			idx += 10
			continue
		var pos: Vector3 = smp["pos"]
		var tan_v: Vector3 = smp["tangent"]
		var right: Vector3 = smp["right"]
		var up: Vector3 = smp["up"]

		var root := Node3D.new()
		root.position = pos
		root.basis = Basis(right, up, -tan_v).orthonormalized()
		add_child(root)

		# 7 Crisp White Zebra Crosswalk Stripes across the 13m road + white stop line!
		for sx: float in [-5.1, -3.4, -1.7, 0.0, 1.7, 3.4, 5.1]:
			var st := _add_box(root, Vector3(0.92, 0.04, 4.4), Vector3(sx, 0.03, 0.0), stripe_m)
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var stop_l := _add_box(root, Vector3(12.6, 0.04, 0.42), Vector3(0, 0.03, 3.0), stripe_m)
		stop_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Solid Traffic Light Gantry Pillars (with real collision!)
		var gantry := StaticBody3D.new()
		gantry.collision_layer = 1
		gantry.collision_mask = 0
		root.add_child(gantry)
		for side: float in [-1.0, 1.0]:
			_add_box_col(gantry, Vector3(0.55, 7.2, 0.55), Vector3(side * 7.8, 3.6, -2.5))
			_add_box(gantry, Vector3(0.45, 7.2, 0.45), Vector3(side * 7.8, 3.6, -2.5), pole_m)
		_add_box(gantry, Vector3(16.2, 0.42, 0.42), Vector3(0, 7.1, -2.5), pole_m)

		# Unique emissive materials per intersection so each light switches independently!
		var red_m := StandardMaterial3D.new()
		red_m.albedo_color = Color(1.0, 0.14, 0.12); red_m.emission_enabled = true; red_m.emission = Color(1.0, 0.12, 0.10); red_m.emission_energy_multiplier = 4.5
		var yel_m := StandardMaterial3D.new()
		yel_m.albedo_color = Color(1.0, 0.84, 0.12); yel_m.emission_enabled = true; yel_m.emission = Color(1.0, 0.82, 0.10); yel_m.emission_energy_multiplier = 0.12
		var grn_m := StandardMaterial3D.new()
		grn_m.albedo_color = Color(0.18, 0.96, 0.40); grn_m.emission_enabled = true; grn_m.emission = Color(0.16, 0.96, 0.38); grn_m.emission_energy_multiplier = 0.12

		for hx: float in [-2.4, 2.4]:
			_add_box(gantry, Vector3(2.4, 0.92, 0.50), Vector3(hx, 6.85, -2.2), box_m)
			_add_sphere(gantry, 0.30, Vector3(hx - 0.72, 6.85, -1.94), red_m)
			_add_sphere(gantry, 0.30, Vector3(hx, 6.85, -1.94), yel_m)
			_add_sphere(gantry, 0.30, Vector3(hx + 0.72, 6.85, -1.94), grn_m)

		var lbl := _make_lbl("🔴 红灯停！闯红灯必被泥头车创飞！", 30, Color(1.0, 0.25, 0.22), Vector3(0, 8.2, -2.2), Vector3.ZERO)
		lbl.pixel_size = 0.011
		lbl.visibility_range_end = 220.0
		root.add_child(lbl)

		_crosswalks.append({
			"pos": pos,
			"tan": tan_v,
			"right": right,
			"up": up,
			"red_m": red_m,
			"yel_m": yel_m,
			"grn_m": grn_m,
			"label": lbl,
			"phase": float(cw_cnt) * 2.1 + rng.randf_range(0.0, 1.2),
			"state": -1,
			"triggered": false,
		})
		cw_cnt += 1
		idx += 38

func _spawn_redlight_truck(cw_pos: Vector3, right: Vector3, tan_v: Vector3, up: Vector3, player_pos: Vector3) -> void:
	# Spawn a giant roaring heavy dump truck hurtling laterally right across the crosswalk!
	var from_side := -1.0 if randf() < 0.5 else 1.0
	var cross_dir := (-right * from_side).normalized()
	var spawn_p := cw_pos + right * (from_side * 15.5) + up * 0.15
	# Aim directly through the player's current crosswalk position!
	var to_p := player_pos - spawn_p
	to_p.y = 0.0
	if to_p.length_squared() > 1.0:
		cross_dir = to_p.normalized()

	var truck := Node3D.new()
	truck.position = spawn_p
	add_child(truck)
	var t_right := cross_dir.cross(up).normalized()
	truck.basis = Basis(t_right, up, -cross_dir).orthonormalized()

	var cab_m := MaterialLibrary.get_car_paint_mat("dump_cab", Color(0.95, 0.28, 0.08))
	var bed_m := MaterialLibrary.get_mat("dump_bed", Color(0.24, 0.34, 0.26), 0.65, 0.4)
	var win_m := MaterialLibrary.get_car_glass_mat()
	var hl_m := MaterialLibrary.get_mat("dump_hl", Color(1.0, 0.98, 0.72), 0.1, 0.0, Color(1.0, 0.95, 0.60), 4.5)
	_add_box(truck, Vector3(2.65, 2.35, 2.4), Vector3(0, 1.55, -2.2), cab_m)
	_add_box(truck, Vector3(2.45, 0.95, 0.15), Vector3(0, 2.05, -3.42), win_m)
	_add_box(truck, Vector3(2.75, 2.1, 4.6), Vector3(0, 1.75, 1.35), bed_m)
	_add_box(truck, Vector3(0.55, 0.35, 0.12), Vector3(-0.92, 0.95, -3.42), hl_m)
	_add_box(truck, Vector3(0.55, 0.35, 0.12), Vector3(0.92, 0.95, -3.42), hl_m)
	for wx: float in [-1.25, 1.25]:
		for wz: float in [-2.2, 0.8, 2.5]:
			_add_wheel(truck, 0.56, 0.34, Vector3(wx, 0.56, wz))
	var tlbl := _make_lbl("🚛 违章制裁泥头车！！", 26, Color(1.0, 0.92, 0.24), Vector3(0, 3.6, 0), Vector3.ZERO)
	tlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	truck.add_child(tlbl)

	_redlight_trucks.append({
		"node": truck,
		"dir": cross_dir,
		"tan": tan_v,
		"life": 2.4,
		"hit": false,
	})

func _spawn_open_manholes(rng: RandomNumberGenerator) -> void:
	# 10 Municipal Roadwork Open Manholes: drop straight in -> 20m pressurized water geyser blasts you sky-high!
	var n := _samples.size()
	var idx := 20
	var hole_m := MaterialLibrary.get_mat("mh_void", Color(0.02, 0.02, 0.03), 0.98)
	var iron_m := MaterialLibrary.get_mat("mh_iron", Color(0.28, 0.30, 0.33), 0.55, 0.72)
	var fence_y := MaterialLibrary.get_mat("mh_fence_y", Color(0.98, 0.78, 0.08), 0.45, 0.1, Color(0.95, 0.72, 0.05), 0.4)
	var fence_b := MaterialLibrary.get_mat("mh_fence_b", Color(0.10, 0.10, 0.12), 0.65)
	var geyser_m := MaterialLibrary.get_mat("mh_geyser", Color(0.42, 0.92, 1.0, 0.78), 0.08, 0.15, Color(0.55, 0.96, 1.0), 1.8)
	geyser_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	while idx < n - 20:
		var smp: Dictionary = _samples[idx]
		if smp["is_bridge"]:
			idx += 12
			continue
		var lane_x := rng.randf_range(-2.6, 2.6)
		var pos: Vector3 = (smp["pos"] as Vector3) + (smp["right"] as Vector3) * lane_x + (smp["up"] as Vector3) * 0.03
		var tan_v: Vector3 = smp["tangent"]
		var right: Vector3 = smp["right"]
		var up: Vector3 = smp["up"]

		var root := Node3D.new()
		root.position = pos
		root.basis = Basis(right, up, -tan_v).orthonormalized()
		add_child(root)

		# Pitch-black open sewer pit + cast-iron ring rim!
		var pit := MeshInstance3D.new()
		var pm := CylinderMesh.new(); pm.top_radius = 1.48; pm.bottom_radius = 1.48; pm.height = 0.06
		pit.mesh = pm; pit.position = Vector3(0, 0.03, 0); pit.material_override = hole_m
		root.add_child(pit)
		var rim := MeshInstance3D.new()
		var rm := TorusMesh.new(); rm.inner_radius = 1.38; rm.outer_radius = 1.72
		rim.mesh = rm; rim.position = Vector3(0, 0.07, 0); rim.material_override = iron_m
		root.add_child(rim)

		# Open iron manhole cover leaning right beside the pit!
		var lid := MeshInstance3D.new()
		var lm := CylinderMesh.new(); lm.top_radius = 1.35; lm.bottom_radius = 1.35; lm.height = 0.12
		lid.mesh = lm; lid.position = Vector3(2.2, 0.10, -0.4); lid.rotation = Vector3(0.08, 0.3, -0.14); lid.material_override = iron_m
		root.add_child(lid)

		# Yellow-black construction work fences on LEFT & RIGHT sides (leaving front open to fall in!)
		for side: float in [-1.0, 1.0]:
			_add_box(root, Vector3(0.14, 1.15, 2.8), Vector3(side * 2.25, 0.58, 0), fence_y)
			_add_box(root, Vector3(0.16, 0.25, 2.82), Vector3(side * 2.25, 0.78, 0), fence_b)
		var lbl := _make_lbl("🚧 市政抢修 · 井盖缺失！", 23, Color(1.0, 0.88, 0.18), Vector3(0, 1.95, 0), Vector3.ZERO)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.pixel_size = 0.0074
		lbl.visibility_range_end = 180.0
		root.add_child(lbl)

		# Towering 18m Pressurized Geyser Water Column + Real Kenney GPUParticles3D Frothy Water Spray!
		var geyser := MeshInstance3D.new()
		var gm := CylinderMesh.new(); gm.top_radius = 1.15; gm.bottom_radius = 0.85; gm.height = 18.0
		geyser.mesh = gm; geyser.position = Vector3(0, 9.0, 0); geyser.material_override = geyser_m
		geyser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geyser.visible = false
		root.add_child(geyser)

		var g_gpu := GPUParticles3D.new()
		g_gpu.amount = 42
		g_gpu.lifetime = 0.85
		g_gpu.emitting = false
		g_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gpm := ParticleProcessMaterial.new()
		gpm.direction = Vector3(0, 1, 0)
		gpm.spread = 14.0
		gpm.initial_velocity_min = 18.0
		gpm.initial_velocity_max = 28.0
		gpm.gravity = Vector3(0, -14.0, 0)
		gpm.scale_min = 1.1
		gpm.scale_max = 2.6
		g_gpu.process_material = gpm
		var gqm := QuadMesh.new()
		gqm.size = Vector2(1.4, 1.4)
		gqm.material = MaterialLibrary.get_vfx_gpu_mat("smoke_04", Color(0.74, 0.96, 1.0, 0.72), false)
		g_gpu.draw_pass_1 = gqm
		root.add_child(g_gpu)

		_manholes.append({
			"pos": pos,
			"tan": tan_v,
			"up": up,
			"geyser": geyser,
			"geyser_gpu": g_gpu,
			"state": 0,
			"timer": 0.0,
		})
		idx += 33

func _fire_giant_arrow(origin: Vector3, dir: Vector3) -> void:
	# Ballista turret now directly fires our unmistakable TABS-style Giant Rocket Arrow with live GPUParticles3D fire exhaust!
	_fire_firework_rocket(origin, dir, 39.0)

func _fire_cannonball(origin: Vector3, dir: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.position = origin
	rb.mass = 52.0
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.12
	pm.bounce = 0.55
	rb.physics_material_override = pm
	add_child(rb)

	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.80
	cs.shape = sp
	rb.add_child(cs)
	_add_sphere(rb, 0.80, Vector3.ZERO, MaterialLibrary.get_mat("cball_hot", Color(0.16, 0.15, 0.17), 0.25, 0.88, Color(0.95, 0.28, 0.06), 0.55))
	rb.linear_velocity = dir * 38.0 + Vector3(0, 2.5, 0)
	_cannonballs.append({"body": rb, "life": 5.5, "hit_player": false})

func _spawn_splash_fx(origin: Vector3, col: Color, count: int) -> void:
	# Authentic Kenney CC0 Textured Billboard VFX (Fire / Sparks / Billowing Smoke / Frothy Water Spray — ZERO ugly spheres!)
	var is_water := (col.b > col.r + 0.18)
	var is_fire := (col.r > 0.75 and col.b < 0.55)
	var tex_pool: Array = ["smoke_04", "dirt_02", "spark_05"] if is_water else (["fire_01", "flame_02", "spark_06", "smoke_07"] if is_fire else ["star_07", "spark_05", "flare_01", "smoke_04"])
	var capped := mini(count, 16)
	for i in range(capped):
		var tname: String = tex_pool[i % tex_pool.size()]
		var is_smoke := ("smoke" in tname or "dirt" in tname)
		var additive := (not is_smoke) and (not is_water or tname == "spark_05")
		var tint := col
		if tname == "smoke_07":
			tint = Color(0.22, 0.20, 0.20, 0.65)
		elif is_water and is_smoke:
			tint = Color(0.76, 0.94, 1.0, 0.68)
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		mi.mesh = qm
		mi.material_override = MaterialLibrary.get_vfx_sprite_mat(tname, tint, additive)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = origin + Vector3(randf_range(-0.65, 0.65), randf_range(0.0, 0.55), randf_range(-0.65, 0.65))
		var max_l := randf_range(0.38, 0.85)
		_fx_particles.append({
			"mesh": mi,
			"vel": Vector3(randf_range(-7.0, 7.0), randf_range(3.5, 11.0), randf_range(-7.0, 7.0)),
			"life": max_l,
			"max_life": max_l,
			"sc0": randf_range(0.45, 0.95),
			"sc1": randf_range(1.5, 2.9) if is_smoke else randf_range(0.95, 1.85),
			"grav": 2.5 if is_smoke else (11.0 if is_water else 6.5),
			"drag": 2.6 if is_smoke else 1.4,
		})

func _spawn_firework_burst(origin: Vector3, col: Color) -> void:
	# Multi-layered AAA Kenney Firework Skyburst: Flash core + Starburst Ring + Sparkles + Soft Smoke Halo!
	var flash := MeshInstance3D.new()
	var fq := QuadMesh.new(); fq.size = Vector2(1.0, 1.0)
	flash.mesh = fq
	flash.material_override = MaterialLibrary.get_vfx_sprite_mat("flare_01", Color(1.0, 0.96, 0.78, 0.98), true)
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flash)
	flash.global_position = origin
	_fx_particles.append({"mesh": flash, "vel": Vector3.ZERO, "life": 0.34, "max_life": 0.34, "sc0": 1.4, "sc1": 5.5, "grav": 0.0, "drag": 0.0})

	var ring_cols := [col, Color(1.0, 0.92, 0.25), col.lightened(0.35), Color(1.0, 0.45, 0.85)]
	for i in range(18):
		var theta := randf() * TAU
		var phi := acos(randf_range(-1.0, 1.0))
		var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
		var tname := "star_07" if (i % 3 == 0) else ("star_08" if (i % 3 == 1) else "spark_05")
		var c: Color = ring_cols[i % ring_cols.size()]
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new(); qm.size = Vector2(1.0, 1.0)
		mi.mesh = qm
		mi.material_override = MaterialLibrary.get_vfx_sprite_mat(tname, c, true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = origin
		var ml := randf_range(0.55, 1.05)
		_fx_particles.append({
			"mesh": mi,
			"vel": dir * randf_range(9.0, 17.5),
			"life": ml, "max_life": ml,
			"sc0": 0.65, "sc1": 2.1,
			"grav": 5.0, "drag": 2.2,
		})
	# Soft fading smoke cloud halo
	for s in range(5):
		var sm := MeshInstance3D.new()
		var sq := QuadMesh.new(); sq.size = Vector2(1.0, 1.0)
		sm.mesh = sq
		sm.material_override = MaterialLibrary.get_vfx_sprite_mat("smoke_04", col.lerp(Color(0.85, 0.88, 0.92), 0.65) * Color(1, 1, 1, 0.52), false)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sm)
		sm.global_position = origin + Vector3(randf_range(-0.8, 0.8), randf_range(-0.5, 0.5), randf_range(-0.8, 0.8))
		_fx_particles.append({"mesh": sm, "vel": Vector3(randf_range(-2, 2), randf_range(1, 3.5), randf_range(-2, 2)), "life": 0.95, "max_life": 0.95, "sc0": 1.2, "sc1": 4.2, "grav": -0.5, "drag": 2.4})

func _position_on_spline(node: Node3D, s_pos: float, lane_x: float, going_down: bool) -> void:
	if _samples.size() < 2:
		return
	var idx := 0
	var lo := 0
	var hi := _samples.size() - 2
	while lo <= hi:
		var mid := (lo + hi) / 2
		if float(_samples[mid]["s"]) <= s_pos:
			idx = mid
			lo = mid + 1
		else:
			hi = mid - 1
	var a: Dictionary = _samples[idx]
	var b: Dictionary = _samples[mini(idx + 1, _samples.size() - 1)]
	var sa: float = a["s"]
	var sb: float = b["s"]
	var t := clampf((s_pos - sa) / maxf(sb - sa, 0.001), 0.0, 1.0)
	var p: Vector3 = (a["pos"] as Vector3).lerp(b["pos"] as Vector3, t)
	var tan_v: Vector3 = (a["tangent"] as Vector3).lerp(b["tangent"] as Vector3, t).normalized()
	var right: Vector3 = (a["right"] as Vector3).lerp(b["right"] as Vector3, t).normalized()
	var up: Vector3 = (a["up"] as Vector3).lerp(b["up"] as Vector3, t).normalized()

	var fwd := tan_v if going_down else -tan_v
	var car_right := right if going_down else -right
	node.global_position = p + right * lane_x + up * 0.04
	node.global_basis = Basis(car_right, up, -fwd).orthonormalized()

func _st_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)

func _add_box_col(parent: Node3D, sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = sz
	cs.shape = s
	cs.position = pos
	parent.add_child(cs)

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_wheel(parent: Node3D, r: float, w: float, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = w
	mi.mesh = m
	mi.position = pos
	mi.rotation = Vector3(0, 0, PI * 0.5)
	mi.material_override = MaterialLibrary.get_mat("car_tire", Color(0.11, 0.11, 0.13), 0.88)
	parent.add_child(mi)
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = r * 0.62
	rm.bottom_radius = r * 0.62
	rm.height = w + 0.02
	rim.mesh = rm
	rim.position = pos
	rim.rotation = Vector3(0, 0, PI * 0.5)
	rim.material_override = MaterialLibrary.get_chrome_mat()
	parent.add_child(rim)

func _make_lbl(txt: String, font_size: int, col: Color, pos: Vector3, rot: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = MaterialLibrary.get_ui_font()
	l.font_size = font_size
	l.modulate = col
	l.outline_size = 7
	l.outline_modulate = Color(0.05, 0.05, 0.08, 0.90)
	l.position = pos
	l.rotation = rot
	l.pixel_size = 0.010
	return l
