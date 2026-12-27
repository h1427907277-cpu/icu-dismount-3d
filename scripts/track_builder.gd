class_name TrackBuilder
extends Node3D

const ROUTE_SPIRAL := 0
const ROUTE_WAVE := 1
const ROUTE_TERRACE := 2

const ROUTE_NAMES := [
	"盘龙双环居民峡谷（1.1km双360°）",
	"波浪居民商业大道（1.1km起伏街）",
	"极限机关居民长廊（1.1km高落差）",
]

const SHOP_LIST := [
	{"name": "老王牛肉拉面", "bg": Color(0.78, 0.14, 0.12), "fg": Color(1.0, 0.94, 0.72)},
	{"name": "仁爱骨科诊所", "bg": Color(0.10, 0.48, 0.78), "fg": Color(0.98, 0.99, 1.0)},
	{"name": "平安大药房", "bg": Color(0.12, 0.58, 0.28), "fg": Color(1.0, 1.0, 0.96)},
	{"name": "24H 便利店", "bg": Color(0.92, 0.44, 0.08), "fg": Color(1.0, 1.0, 1.0)},
	{"name": "铁骨正骨堂", "bg": Color(0.42, 0.16, 0.12), "fg": Color(1.0, 0.85, 0.40)},
	{"name": "旺角茶餐厅", "bg": Color(0.72, 0.16, 0.42), "fg": Color(1.0, 0.96, 0.82)},
	{"name": "好再来超市", "bg": Color(0.14, 0.36, 0.74), "fg": Color(1.0, 0.92, 0.30)},
	{"name": "张记碳烤", "bg": Color(0.20, 0.18, 0.22), "fg": Color(1.0, 0.56, 0.16)},
	{"name": "阳光理发", "bg": Color(0.18, 0.56, 0.68), "fg": Color(1.0, 1.0, 1.0)},
	{"name": "极速快递站", "bg": Color(0.86, 0.64, 0.08), "fg": Color(0.10, 0.10, 0.12)},
	{"name": "同仁中医馆", "bg": Color(0.24, 0.38, 0.22), "fg": Color(0.98, 0.90, 0.64)},
	{"name": "老字号包子铺", "bg": Color(0.82, 0.28, 0.12), "fg": Color(1.0, 0.96, 0.88)},
]

const PED_QUOTES := [
	"卧槽！病号服起飞了！",
	"师傅快踩刹车啊！！",
	"这医保能报销吗？！",
	"刚出ICU又奔ICU去了！",
	"快闪开！他滚过来了！",
	"大哥你点滴还在滴呢！",
	"骨科医生今晚别睡了！",
	"这速度至少八十迈！",
]

var samples: Array[Dictionary] = [] # {pos, tangent, right, up, s, is_bridge}
var total_length: float = 0.0
var current_route: int = ROUTE_SPIRAL
var _last_nearest_idx: int = 0

var start_spawn_pos: Vector3 = Vector3.ZERO
var start_forward: Vector3 = Vector3(0, 0, -1)
var finish_center: Vector3 = Vector3.ZERO
var finish_radius: float = 9.5

# Interactive scene elements
var _icu_glass_node: Node3D = null
var _icu_glass_pos: Vector3 = Vector3.ZERO
var _icu_glass_broken: bool = false

var _pedestrians: Array[Dictionary] = [] # Pure visual background NPCs (NO collision!)
var _shops: Array[Dictionary] = [] # Reactive storefronts (sign wobble / glass break / sign drop)
var _hydrants: Array[Dictionary] = [] # Fire hydrants that spray water if hit hard
var _ambulance_lights: Array[Dictionary] = [] # Flashing red/blue beacons
var _icu_doctors: Array[Node3D] = []
var _glass_shards: Array[Dictionary] = [] # Lightweight animated flying glass shards
var _water_drops: Array[Dictionary] = []
var _resident_items: Array[Dictionary] = [] # Flying cleavers, CRT TVs, vases, angry cats!
var _time_acc: float = 0.0

signal icu_glass_shattered(pos: Vector3)
signal shop_reacted(tier: int, shop_name: String, pos: Vector3)
signal resident_threw_item(item_kind: String, msg: String, pos: Vector3)

func build_route(route_id: int) -> void:
	current_route = route_id
	for c in get_children():
		c.queue_free()
	samples.clear()
	_pedestrians.clear()
	_shops.clear()
	_hydrants.clear()
	_ambulance_lights.clear()
	_icu_doctors.clear()
	_glass_shards.clear()
	_water_drops.clear()
	_resident_items.clear()
	_icu_glass_broken = false
	_time_acc = 0.0
	_last_nearest_idx = 0

	_generate_centerline(route_id)
	_build_swept_track_mesh_and_collision()
	_build_start_icu()
	_build_finish_icu()
	_build_street_buildings_and_shops()
	_build_street_props_and_vehicles()
	_build_background_pedestrians()
	_build_city_skyline_backdrop()

func _generate_centerline(route_id: int) -> void:
	var pts: Array[Vector3] = []
	var bridges: Array[bool] = []
	var banks: Array[float] = []

	if route_id == ROUTE_SPIRAL:
		# Route 0 (~1,130m mega mountain-city canyon!): Start ICU (Y=318m) -> 360° Right Spiral -> 245m Street -> 360° Left Counter-Spiral -> 485m Grand Blvd -> Finish ICU!
		# Segment 1: Launch straight downhill (26m)
		for i in range(11):
			var t := float(i) / 10.0
			pts.append(Vector3(0.0, 318.0 - t * 10.0, -t * 26.0))
			bridges.append(false)
			banks.append(0.0)

		# Segment 2: First 360-degree Right Spiral Canyon (R=24.5m, ~154m, surrounded 100% by residential apartment towers!)
		var R := 24.5
		var cx := R
		var cz := -26.0
		var y1_start := 308.0
		var y1_drop := 54.0
		var s_steps := 76
		for i in range(1, s_steps + 1):
			var u := float(i) / float(s_steps)
			var ang := PI + u * TAU
			pts.append(Vector3(cx + R * cos(ang), y1_start - u * y1_drop, cz + R * sin(ang)))
			bridges.append(true)
			banks.append(deg_to_rad(9.0) * sin(u * PI))

		# Segment 3: Upper-Mountain Residential S-Curve Avenue (245m, Y: 254 -> 182m)
		var y2_start := y1_start - y1_drop # 254.0
		var y2_drop := 72.0
		var seg3_steps := 88
		for i in range(1, seg3_steps + 1):
			var u := float(i) / float(seg3_steps)
			var pz := -26.0 - u * 245.0
			var sx := sin(u * PI * 2.0) * 11.5 * sin(u * PI)
			var wave := sin(u * PI * 6.0) * 1.9 * sin(u * PI)
			pts.append(Vector3(sx, y2_start - u * y2_drop + wave, pz))
			bridges.append(false)
			banks.append(0.0)

		# Segment 4: Second 360-degree Counter-Spiral Canyon (left turn! Center at (-R, y, -271))
		var cx2 := -R
		var cz2 := -271.0
		var y3_start := y2_start - y2_drop # 182.0
		var y3_drop := 54.0
		for i in range(1, s_steps + 1):
			var u := float(i) / float(s_steps)
			var ang := -u * TAU
			pts.append(Vector3(cx2 + R * cos(ang), y3_start - u * y3_drop, cz2 + R * sin(ang)))
			bridges.append(true)
			banks.append(-deg_to_rad(9.0) * sin(u * PI))

		# Segment 5: Mid-Town Residential Wave Boulevard (255m, Y: 128 -> 58m)
		var y4_start := y3_start - y3_drop # 128.0
		var y4_drop := 70.0
		var seg5_steps := 90
		for i in range(1, seg5_steps + 1):
			var u := float(i) / float(seg5_steps)
			var pz := -271.0 - u * 255.0
			var sx := sin(u * PI * 2.0) * 11.0 * sin(u * PI)
			var wave := sin(u * PI * 6.0) * 2.0 * sin(u * PI)
			pts.append(Vector3(sx, y4_start - u * y4_drop + wave, pz))
			bridges.append(false)
			banks.append(0.0)

		# Segment 6: Grand Downtown Final Residential Boulevard (230m, Y: 58 -> 0m)
		var y5_start := y4_start - y4_drop # 58.0
		var seg6_steps := 82
		for i in range(1, seg6_steps + 1):
			var u := float(i) / float(seg6_steps)
			var pz := -526.0 - u * 230.0
			var sx := sin(u * PI * 2.0) * 9.5 * sin(u * PI)
			pts.append(Vector3(sx, y5_start * (1.0 - u), pz))
			bridges.append(false)
			banks.append(0.0)

		# Segment 7: Final approach directly into Finish ICU (24m)
		for i in range(1, 10):
			var u := float(i) / 9.0
			pts.append(Vector3(0.0, -u * 3.5, -756.0 - u * 24.0))
			bridges.append(false)
			banks.append(0.0)

	elif route_id == ROUTE_WAVE:
		# Route 1 (~1,100m mega!): 18 huge roller-coaster sinusoidal waves through a dense Chinese residential canyon!
		var steps := 370
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var pz := -u * 1050.0
			var px := sin(u * PI * 8.0) * 12.5 * sin(u * PI)
			var base_y := 315.0 * (1.0 - u) - 3.5 * u
			var wave_env := sin(clampf((u - 0.025) / 0.92, 0.0, 1.0) * PI)
			var wave := sin(u * PI * 36.0) * 2.8 * wave_env
			pts.append(Vector3(px, base_y + wave, pz))
			bridges.append(false)
			banks.append(0.0)

	else:
		# Route 2 (~1,085m mega!): 16 dramatic terraced stunt drops flanked 100% by towering residential apartment walls!
		var steps := 360
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var pz := -u * 1030.0
			var px := sin(u * PI * 6.0) * 10.0 * sin(u * PI)
			var base_y := 330.0 * (1.0 - u) - 3.5 * u
			var terrace := sin(u * PI * 32.0) * 3.2 * sin(u * PI)
			pts.append(Vector3(px, base_y + terrace, pz))
			bridges.append(false) # Continuous towering residential buildings on BOTH sides — ZERO air walls!
			banks.append(0.0)

	# Compute smooth orthonormal frames along centerline
	var acc_s := 0.0
	for i in range(pts.size()):
		if i > 0:
			acc_s += pts[i].distance_to(pts[i - 1])
		var tan_v: Vector3
		if i == 0:
			tan_v = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tan_v = (pts[i] - pts[i - 1]).normalized()
		else:
			tan_v = (pts[i + 1] - pts[i - 1]).normalized()

		var horiz_right := tan_v.cross(Vector3.UP).normalized()
		if horiz_right.length_squared() < 0.001:
			horiz_right = Vector3.RIGHT
		var bank_ang: float = banks[i]
		var up_v := horiz_right.cross(tan_v).normalized()
		# Apply subtle banking around tangent
		var banked_right := horiz_right.rotated(tan_v, bank_ang).normalized()
		var banked_up := banked_right.cross(tan_v).normalized()

		samples.append({
			"pos": pts[i],
			"tangent": tan_v,
			"right": banked_right,
			"up": banked_up,
			"s": acc_s,
			"is_bridge": bridges[i],
		})

	total_length = acc_s
	start_forward = Vector3(samples[0]["tangent"].x, 0.0, samples[0]["tangent"].z).normalized()
	start_spawn_pos = samples[0]["pos"] - start_forward * 5.2 + Vector3(0, 0.05, 0)
	var last := samples[samples.size() - 1]
	finish_center = last["pos"] + Vector3(last["tangent"].x, 0.0, last["tangent"].z).normalized() * 6.5

func get_nearest_sample_info(world_pos: Vector3) -> Dictionary:
	# Search local forward/backward window first so double 360° spirals NEVER jump across vertical decks!
	var n := samples.size()
	var lo := maxi(0, _last_nearest_idx - 10)
	var hi := mini(n - 1, _last_nearest_idx + 45)
	var best_idx := lo
	var best_d2 := INF
	for i in range(lo, hi + 1):
		var d2 := world_pos.distance_squared_to(samples[i]["pos"])
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	# Fallback full scan only if very far from local window
	if best_d2 > 625.0:
		for i in range(n):
			var d2 := world_pos.distance_squared_to(samples[i]["pos"])
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
	_last_nearest_idx = best_idx
	var smp: Dictionary = samples[best_idx]
	var progress := clampf(float(smp["s"]) / maxf(total_length, 1.0), 0.0, 1.0)
	return {
		"index": best_idx,
		"pos": smp["pos"],
		"tangent": smp["tangent"],
		"right": smp["right"],
		"up": smp["up"],
		"s": smp["s"],
		"progress": progress,
		"dist": sqrt(best_d2),
	}

func _build_swept_track_mesh_and_collision() -> void:
	var road_half := 6.6
	var walk_outer := 9.8
	var curb_h := 0.20
	var default_wall_h := 110.0 # Sky-high seamless canyon wall on open avenues (ZERO high-altitude teleports!)

	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_walk := SurfaceTool.new()
	st_walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_under := SurfaceTool.new()
	st_under.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rail := SurfaceTool.new()
	st_rail.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_faces := PackedVector3Array()

	for i in range(samples.size() - 1):
		var a: Dictionary = samples[i]
		var b: Dictionary = samples[i + 1]
		var pa: Vector3 = a["pos"]
		var pb: Vector3 = b["pos"]
		var ra: Vector3 = a["right"]
		var rb: Vector3 = b["right"]
		var ua: Vector3 = a["up"]
		var ub: Vector3 = b["up"]
		var va := float(a["s"]) * 0.14
		var vb := float(b["s"]) * 0.14

		# CRITICAL 3D OVERPASS SAFETY:
		# On Route 0's vertically-stacked 360° spirals (deck vertical gap = 54m), cap wall_h = 34m on & near spiral decks
		# so the lower deck's wall NEVER pokes up through the upper road or ICU launch exit!
		var near_spiral := false
		if current_route == ROUTE_SPIRAL:
			if a["is_bridge"] or b["is_bridge"] or (pa.z > -75.0 and pa.y < 285.0) or (pa.z < -230.0 and pa.z > -320.0 and pa.y < 165.0):
				near_spiral = true
		var wall_h := 34.0 if near_spiral else default_wall_h

		# Subdivided 4-strip road surface quad -> ZERO diagonal UV shear on 360-degree tight spiral curves!
		for strip in range(4):
			var f0 := float(strip) / 4.0
			var f1 := float(strip + 1) / 4.0
			var x0 := lerpf(-road_half, road_half, f0)
			var x1 := lerpf(-road_half, road_half, f1)
			var p_la := pa + ra * x0
			var p_ra := pa + ra * x1
			var p_lb := pb + rb * x0
			var p_rb := pb + rb * x1
			_add_quad_st(st_road, p_la, p_ra, p_rb, p_lb, Vector2(f0, va), Vector2(f1, va), Vector2(f1, vb), Vector2(f0, vb))
		var r_la := pa - ra * road_half
		var r_ra := pa + ra * road_half
		var r_lb := pb - rb * road_half
		var r_rb := pb + rb * road_half
		_add_quad_col(col_faces, r_la, r_ra, r_rb, r_lb)

		# Left & right beveled curbs + sidewalks + seamless tall corridor walls
		for side: float in [-1.0, 1.0]:
			var inner_a := pa + ra * (side * road_half)
			var inner_b := pb + rb * (side * road_half)
			var curb_top_a := pa + ra * (side * (road_half + 0.45)) + ua * curb_h
			var curb_top_b := pb + rb * (side * (road_half + 0.45)) + ub * curb_h
			var outer_a := pa + ra * (side * walk_outer) + ua * curb_h
			var outer_b := pb + rb * (side * walk_outer) + ub * curb_h

			if side < 0:
				_add_quad_st(st_walk, outer_a, curb_top_a, curb_top_b, outer_b, Vector2(0, va), Vector2(0.85, va), Vector2(0.85, vb), Vector2(0, vb))
				_add_quad_st(st_walk, curb_top_a, inner_a, inner_b, curb_top_b, Vector2(0.85, va), Vector2(1, va), Vector2(1, vb), Vector2(0.85, vb))
				_add_quad_col(col_faces, outer_a, curb_top_a, curb_top_b, outer_b)
				_add_quad_col(col_faces, curb_top_a, inner_a, inner_b, curb_top_b)
			else:
				_add_quad_st(st_walk, inner_a, curb_top_a, curb_top_b, inner_b, Vector2(0, va), Vector2(0.15, va), Vector2(0.15, vb), Vector2(0, vb))
				_add_quad_st(st_walk, curb_top_a, outer_a, outer_b, curb_top_b, Vector2(0.15, va), Vector2(1, va), Vector2(1, vb), Vector2(0.15, vb))
				_add_quad_col(col_faces, inner_a, curb_top_a, curb_top_b, inner_b)
				_add_quad_col(col_faces, curb_top_a, outer_a, outer_b, curb_top_b)

			# Seamless corridor collision flush on the exact residential building wall plane (zero snagging, zero OOB!)
			var w_top_a := outer_a + ua * wall_h
			var w_top_b := outer_b + ub * wall_h
			if side < 0:
				_add_quad_col(col_faces, w_top_a, outer_a, outer_b, w_top_b)
				_add_quad_col(col_faces, outer_a, w_top_a, w_top_b, outer_b)
			else:
				_add_quad_col(col_faces, outer_a, w_top_a, w_top_b, outer_b)
				_add_quad_col(col_faces, w_top_a, outer_a, outer_b, w_top_b)

			# Low architectural sidewalk curb rail on spiral turns (backed immediately by solid residential apartment towers!)
			if a["is_bridge"] or b["is_bridge"]:
				var rail_top_a := outer_a + ua * 0.65
				var rail_top_b := outer_b + ub * 0.65
				_add_quad_st(st_rail, outer_a, rail_top_a, rail_top_b, outer_b, Vector2(0, va), Vector2(1, va), Vector2(1, vb), Vector2(0, vb))
				_add_quad_st(st_rail, rail_top_a, outer_a, outer_b, rail_top_b, Vector2(0, va), Vector2(1, va), Vector2(1, vb), Vector2(0, vb))

		# Thick road deck underside & bridge side skirts (so the 360 spiral overpass looks solid & architectural!)
		var deck_h := 2.4
		var dl_a := pa - ra * walk_outer - ua * deck_h
		var dr_a := pa + ra * walk_outer - ua * deck_h
		var dl_b := pb - rb * walk_outer - ub * deck_h
		var dr_b := pb + rb * walk_outer - ub * deck_h
		var tl_a := pa - ra * walk_outer + ua * curb_h
		var tr_a := pa + ra * walk_outer + ua * curb_h
		var tl_b := pb - rb * walk_outer + ub * curb_h
		var tr_b := pb + rb * walk_outer + ub * curb_h
		_add_quad_st(st_under, dr_a, dl_a, dl_b, dr_b, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		_add_quad_st(st_under, dl_a, tl_a, tl_b, dl_b, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		_add_quad_st(st_under, tr_a, dr_a, dr_b, tr_b, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))

		# Bridge support pillars every 6 segments on elevated sections (REAL PBR concrete + SOLID COLLISION!)
		if a["is_bridge"] and (i % 6 == 0) and pa.y > 4.0:
			var p_h := pa.y + 8.0
			var pil_sb := StaticBody3D.new()
			pil_sb.position = Vector3(pa.x, (pa.y - 8.0) * 0.5 - 2.0, pa.z)
			pil_sb.collision_layer = 1
			pil_sb.collision_mask = 0
			var pcs := CollisionShape3D.new()
			var pcyl := CylinderShape3D.new()
			pcyl.radius = 1.85
			pcyl.height = p_h
			pcs.shape = pcyl
			pil_sb.add_child(pcs)
			var pil := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 1.6
			pm.bottom_radius = 2.0
			pm.height = p_h
			pil.mesh = pm
			pil.material_override = MaterialLibrary.get_concrete_mat("concrete_pillar", Color(0.74, 0.76, 0.78))
			pil_sb.add_child(pil)
			add_child(pil_sb)

	st_road.generate_normals()
	st_walk.generate_normals()
	st_under.generate_normals()
	st_rail.generate_normals()

	var road_mi := MeshInstance3D.new()
	road_mi.mesh = st_road.commit()
	road_mi.material_override = MaterialLibrary.get_asphalt_mat()
	add_child(road_mi)

	var walk_mi := MeshInstance3D.new()
	walk_mi.mesh = st_walk.commit()
	walk_mi.material_override = MaterialLibrary.get_sidewalk_mat()
	add_child(walk_mi)

	var under_mi := MeshInstance3D.new()
	under_mi.mesh = st_under.commit()
	under_mi.material_override = MaterialLibrary.get_concrete_mat("concrete_deck", Color(0.76, 0.78, 0.80))
	add_child(under_mi)

	var rail_mi := MeshInstance3D.new()
	rail_mi.mesh = st_rail.commit()
	rail_mi.material_override = MaterialLibrary.get_concrete_mat("highway_rail", Color(0.88, 0.90, 0.92))
	add_child(rail_mi)

	# Single unified StaticBody3D for seamless track + smooth tall corridor walls
	var track_body := StaticBody3D.new()
	track_body.name = "TrackStaticBody"
	track_body.collision_layer = 1
	track_body.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.085
	pm.bounce = 0.18
	track_body.physics_material_override = pm

	var col_shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(col_faces)
	concave.backface_collision = true
	col_shape.shape = concave
	track_body.add_child(col_shape)
	add_child(track_body)

func _add_quad_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	# Godot ArrayMesh uses clockwise front-face winding -> (p0, p2, p1) faces +UP!
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv2); st.add_vertex(p2)
	st.set_uv(uv1); st.add_vertex(p1)
	st.set_uv(uv0); st.add_vertex(p0)
	st.set_uv(uv3); st.add_vertex(p3)
	st.set_uv(uv2); st.add_vertex(p2)

func _add_quad_col(faces: PackedVector3Array, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	faces.append(p0); faces.append(p1); faces.append(p2)
	faces.append(p0); faces.append(p2); faces.append(p3)

func _build_start_icu() -> void:
	# Mountaintop ICU Room perched directly behind samples[0] looking out over the downhill city!
	var s0: Dictionary = samples[0]
	var origin: Vector3 = s0["pos"]
	var fwd := start_forward
	var right := fwd.cross(Vector3.UP).normalized()

	var room := Node3D.new()
	room.name = "StartICU"
	room.position = origin
	add_child(room)

	var tile_mat := MaterialLibrary.get_hospital_tile_mat()
	var wall_mat := MaterialLibrary.get_mat("icu_wall", Color(0.88, 0.94, 0.95), 0.60)
	var trim_mat := MaterialLibrary.get_mat("icu_trim", Color(0.24, 0.58, 0.72), 0.45)
	var steel := MaterialLibrary.get_mat("med_steel", Color(0.76, 0.80, 0.84), 0.30, 0.65)

	# Room floor (16m wide x 13m deep, flush with launch edge z=0 -> z=+13)
	_make_static_box(room, Vector3(16.0, 0.8, 13.0), Vector3(0, -0.4, 6.2), tile_mat)
	# Smooth launch ramp transition from ICU floor (z=0) to track
	_make_static_box(room, Vector3(14.0, 0.4, 2.5), Vector3(0, -0.25, -0.6), tile_mat, Vector3(deg_to_rad(-16.0), 0, 0))
	# Back wall, left wall, right wall, ceiling
	_make_static_box(room, Vector3(16.4, 6.0, 0.6), Vector3(0, 2.8, 12.6), wall_mat)
	_make_static_box(room, Vector3(0.6, 6.0, 13.0), Vector3(-8.0, 2.8, 6.2), wall_mat)
	_make_static_box(room, Vector3(0.6, 6.0, 13.0), Vector3(8.0, 2.8, 6.2), wall_mat)
	_make_static_box(room, Vector3(16.4, 0.5, 13.2), Vector3(0, 5.8, 6.2), wall_mat)
	# Blue medical stripe along walls
	_make_vis_box(room, Vector3(15.6, 0.25, 0.1), Vector3(0, 1.3, 12.25), trim_mat)
	_make_vis_box(room, Vector3(0.1, 0.25, 12.2), Vector3(-7.65, 1.3, 6.2), trim_mat)
	_make_vis_box(room, Vector3(0.1, 0.25, 12.2), Vector3(7.65, 1.3, 6.2), trim_mat)

	# Interior balanced ICU lighting (keeps outside sunlit city vivid!)
	var icu_light := OmniLight3D.new()
	icu_light.position = Vector3(0, 4.7, 6.2)
	icu_light.light_color = Color(0.92, 0.97, 1.0)
	icu_light.light_energy = 1.05
	icu_light.omni_range = 16.0
	room.add_child(icu_light)

	# Surgical Shadowless Lamp (无影灯) positioned cleanly high above patient
	_make_vis_cyl(room, 0.08, 0.08, 1.1, Vector3(0, 5.25, 5.2), steel)
	_make_vis_cyl(room, 0.78, 0.88, 0.20, Vector3(0, 4.65, 5.2), MaterialLibrary.get_mat("lamp_body", Color(0.84, 0.88, 0.90), 0.35, 0.4))
	_make_vis_cyl(room, 0.65, 0.65, 0.05, Vector3(0, 4.53, 5.2), MaterialLibrary.get_mat("lamp_glow", Color(1, 1, 1), 0.2, 0.0, Color(0.95, 0.98, 1.0), 1.3))

	# ECG Heart Monitor (心电监护仪) facing +Z toward player camera so screen & text are crystal clear!
	_make_vis_box(room, Vector3(0.75, 1.1, 0.55), Vector3(2.8, 0.55, 5.4), steel)
	_make_vis_box(room, Vector3(0.72, 0.54, 0.22), Vector3(2.8, 1.38, 5.4), MaterialLibrary.get_mat("mon_case", Color(0.14, 0.16, 0.20), 0.4))
	_make_vis_box(room, Vector3(0.62, 0.42, 0.04), Vector3(2.8, 1.38, 5.51), MaterialLibrary.get_mat("ecg_screen", Color(0.04, 0.18, 0.10), 0.2, 0.0, Color(0.12, 0.82, 0.36), 1.3))
	var ecg_lbl := _make_label3d("HR 168 BPM\nBP 180/110\n警告：病人要跑!", 18, Color(0.35, 1.0, 0.58), Vector3(2.8, 1.38, 5.55), Vector3.ZERO)
	ecg_lbl.pixel_size = 0.0055
	room.add_child(ecg_lbl)

	# Sign inside ICU above window (clearly visible beneath lamp!)
	var top_sign := _make_label3d("山顶重症急救室 · ICU 808室", 34, Color(0.08, 0.32, 0.54), Vector3(0, 4.35, 0.35), Vector3.ZERO)
	top_sign.pixel_size = 0.010
	room.add_child(top_sign)

	# Real Poly Haven 3D ICU First-Aid Medical Boxes & Supply Cart inside Mountaintop ICU (neatly clear of ECG screen!)
	_make_vis_box(room, Vector3(1.2, 0.95, 0.65), Vector3(-5.2, 0.48, 5.4), MaterialLibrary.get_mat("med_cab", Color(0.92, 0.95, 0.97), 0.35, 0.2))
	var mbox1 := AssetLibrary.spawn_model("medical_box", 1.5)
	if mbox1:
		mbox1.position = Vector3(-5.2, 0.96, 5.4)
		mbox1.rotation = Vector3(0, deg_to_rad(18.0), 0)
		room.add_child(mbox1)
	_make_vis_box(room, Vector3(0.95, 0.88, 0.60), Vector3(4.2, 0.44, 5.4), MaterialLibrary.get_mat("med_cab", Color(0.92, 0.95, 0.97), 0.35, 0.2))
	var mbox2 := AssetLibrary.spawn_model("medical_box", 1.45)
	if mbox2:
		mbox2.position = Vector3(4.2, 0.89, 5.4)
		mbox2.rotation = Vector3(0, deg_to_rad(-16.0), 0)
		room.add_child(mbox2)
	var icu_planter := AssetLibrary.spawn_model("planter", 1.25)
	if icu_planter:
		icu_planter.position = Vector3(-6.4, 0.0, 2.2)
		room.add_child(icu_planter)

	# 2 Realistic High-Poly Duty Doctors inside the ICU facing the patient!
	var doc1 := _make_doctor_npc(Vector3(-3.3, 0.0, 4.8), deg_to_rad(-108.0), "快拦住他！别冲出去！")
	room.add_child(doc1)
	_icu_doctors.append(doc1)

	var doc2 := _make_doctor_npc(Vector3(3.4, 0.0, 3.2), deg_to_rad(132.0), "病床押金还没交呢！！")
	room.add_child(doc2)
	_icu_doctors.append(doc2)

	# Breakable Panoramic Floor-to-Ceiling Glass Window at z = 0.15
	_icu_glass_node = Node3D.new()
	_icu_glass_node.position = Vector3(0, 2.6, 0.15)
	room.add_child(_icu_glass_node)
	_icu_glass_pos = origin + Vector3(0, 2.0, 0.15)

	var glass_mat := MaterialLibrary.get_glass_mat(Color(0.70, 0.90, 0.98, 0.38))
	var frame_mat := MaterialLibrary.get_mat("win_frame", Color(0.24, 0.28, 0.32), 0.4, 0.6)
	# 3 panoramic glass panes + slim aluminum mullions
	for px in [-4.5, 0.0, 4.5]:
		_make_vis_box(_icu_glass_node, Vector3(4.35, 5.0, 0.08), Vector3(px, 0, 0), glass_mat)
	for mx in [-6.8, -2.25, 2.25, 6.8]:
		_make_vis_box(_icu_glass_node, Vector3(0.14, 5.2, 0.16), Vector3(mx, 0, 0), frame_mat)
	_make_vis_box(_icu_glass_node, Vector3(13.8, 0.18, 0.18), Vector3(0, 2.55, 0), frame_mat)

	# Exterior skyscraper shell supporting the Mountaintop ICU (reaches all the way down to valley floor!)
	_make_vis_box(room, Vector3(22.0, 360.0, 18.0), Vector3(0, -180.4, 8.5), MaterialLibrary.get_building_facade_mat(0))

func _build_finish_icu() -> void:
	# Valley Finish ICU Hospital right at the bottom of the slope!
	var last: Dictionary = samples[samples.size() - 1]
	var origin: Vector3 = last["pos"]
	var fwd := Vector3(last["tangent"].x, 0.0, last["tangent"].z).normalized()
	var yaw := atan2(-fwd.x, -fwd.z)

	var hosp := Node3D.new()
	hosp.name = "FinishICU"
	hosp.position = origin
	hosp.rotation = Vector3(0, yaw, 0)
	add_child(hosp)

	var tile_mat := MaterialLibrary.get_hospital_tile_mat()
	var hosp_ext := MaterialLibrary.get_mat("hosp_ext", Color(0.76, 0.80, 0.85), 0.58)
	var white_wall := MaterialLibrary.get_mat("hosp_white", Color(0.86, 0.90, 0.93), 0.55)
	var red_cross := MaterialLibrary.get_mat("red_cross", Color(0.92, 0.12, 0.12), 0.30, 0.0, Color(0.98, 0.14, 0.14), 1.6)
	var blue_hosp := MaterialLibrary.get_mat("hosp_blue", Color(0.08, 0.32, 0.64), 0.45)
	var navy_bar := MaterialLibrary.get_mat("hosp_navy", Color(0.06, 0.18, 0.36), 0.50)

	# Flat cushioned hospital arrival plaza & interior bay floor (z = 0 to z = -24)
	_make_static_box(hosp, Vector3(26.0, 1.0, 28.0), Vector3(0, -0.5, -13.0), tile_mat)
	# Back wall & side walls inside finish ICU so player stops neatly inside the ER!
	_make_static_box(hosp, Vector3(24.0, 12.0, 1.0), Vector3(0, 6.0, -25.5), white_wall)
	_make_static_box(hosp, Vector3(1.0, 12.0, 26.0), Vector3(-12.0, 6.0, -13.0), white_wall)
	_make_static_box(hosp, Vector3(1.0, 12.0, 26.0), Vector3(12.0, 6.0, -13.0), white_wall)
	# Hospital front facade with HUGE open automatic doorway (11m wide x 6.5m tall!)
	_make_static_box(hosp, Vector3(6.5, 16.0, 1.4), Vector3(-9.0, 8.0, -4.0), hosp_ext)
	_make_static_box(hosp, Vector3(6.5, 16.0, 1.4), Vector3(9.0, 8.0, -4.0), hosp_ext)
	_make_static_box(hosp, Vector3(24.5, 9.5, 1.4), Vector3(0, 11.2, -4.0), hosp_ext)
	# Dark architectural hospital window bands on upper facade
	var hwin := MaterialLibrary.get_mat("hwin_dark", Color(0.16, 0.28, 0.40), 0.20, 0.35)
	for wx in [-8.6, 8.6]:
		for wy in [10.8, 13.8]:
			_make_vis_box(hosp, Vector3(4.6, 1.7, 0.16), Vector3(wx, wy, -3.25), hwin)
	# Ceiling over ER bay
	_make_vis_box(hosp, Vector3(24.0, 0.6, 22.0), Vector3(0, 7.2, -15.0), white_wall)

	# Glowing Marquee Canopy + High-Contrast Sub-Banner + Giant Red Cross
	_make_vis_box(hosp, Vector3(18.5, 2.2, 2.2), Vector3(0, 7.7, -2.5), blue_hosp)
	var marquee := _make_label3d("市第一人民医院 · 重症急救中心 ICU", 54, Color(1, 1, 1), Vector3(0, 7.75, -1.35), Vector3.ZERO)
	hosp.add_child(marquee)
	_make_vis_box(hosp, Vector3(15.2, 0.95, 0.4), Vector3(0, 6.15, -2.2), navy_bar)
	var sub_lbl := _make_label3d("▼ 滚入大门即可触发 +30% 黄金抢救加成 ▼", 30, Color(1.0, 0.92, 0.24), Vector3(0, 6.15, -1.95), Vector3.ZERO)
	hosp.add_child(sub_lbl)

	# Giant Glowing Red Cross above marquee
	_make_vis_box(hosp, Vector3(3.6, 1.1, 0.4), Vector3(0, 11.8, -3.1), red_cross)
	_make_vis_box(hosp, Vector3(1.1, 3.6, 0.4), Vector3(0, 11.8, -3.1), red_cross)

	# Open glass sliding doors pushed to sides
	var glass_m := MaterialLibrary.get_glass_mat(Color(0.7, 0.92, 1.0, 0.45))
	_make_vis_box(hosp, Vector3(2.4, 5.2, 0.12), Vector3(-5.0, 2.6, -4.0), glass_m)
	_make_vis_box(hosp, Vector3(2.4, 5.2, 0.12), Vector3(5.0, 2.6, -4.0), glass_m)

	# Bright welcoming green/white floor beacon strip inside ER bay
	_make_vis_box(hosp, Vector3(9.5, 0.04, 14.0), Vector3(0, 0.03, -12.0), MaterialLibrary.get_mat("er_carpet", Color(0.18, 0.78, 0.56), 0.4, 0.0, Color(0.18, 0.85, 0.58), 0.7))

	# 2 Parked Ambulances outside the hospital flanking the open doors!
	_build_ambulance(hosp, Vector3(-8.5, 0.0, 2.2), deg_to_rad(18.0))
	_build_ambulance(hosp, Vector3(8.5, 0.0, 2.2), deg_to_rad(-18.0))

	# Welcoming Medical Team standing inside the Finish ICU
	var d1 := _make_doctor_npc(Vector3(-4.2, 0.0, -9.5), deg_to_rad(165.0), "抢救室准备就绪！快滚进来！")
	var d2 := _make_doctor_npc(Vector3(4.2, 0.0, -9.5), deg_to_rad(-165.0), "主任！熟人又飞回来啦！")
	hosp.add_child(d1); _icu_doctors.append(d1)
	hosp.add_child(d2); _icu_doctors.append(d2)

	# Interior operating bay details: blue wainscoting, back-wall ER banner, waiting operating table + lamp!
	var trim_m := MaterialLibrary.get_mat("icu_trim", Color(0.20, 0.54, 0.72), 0.45)
	_make_vis_box(hosp, Vector3(23.2, 1.2, 0.14), Vector3(0, 1.0, -24.9), trim_m)
	_make_vis_box(hosp, Vector3(0.14, 1.2, 21.0), Vector3(-11.4, 1.0, -14.5), trim_m)
	_make_vis_box(hosp, Vector3(0.14, 1.2, 21.0), Vector3(11.4, 1.0, -14.5), trim_m)
	var er_banner := _make_label3d("急诊抢救室 · 1号手术台\n请患者直接滚上手术床", 42, Color(0.12, 0.36, 0.62), Vector3(0, 4.4, -24.7), Vector3.ZERO)
	hosp.add_child(er_banner)
	# Waiting operating table + overhead surgical lamp at back of bay
	var steel_m := MaterialLibrary.get_mat("med_steel", Color(0.76, 0.80, 0.84), 0.30, 0.65)
	_make_vis_box(hosp, Vector3(1.1, 0.85, 2.3), Vector3(0, 0.45, -18.5), steel_m)
	_make_vis_box(hosp, Vector3(1.0, 0.14, 2.2), Vector3(0, 0.94, -18.5), MaterialLibrary.get_mat("op_pad", Color(0.16, 0.62, 0.56), 0.7))
	_make_vis_cyl(hosp, 0.85, 0.95, 0.22, Vector3(0, 5.2, -18.5), MaterialLibrary.get_mat("lamp_glow", Color(1, 1, 1), 0.2, 0.0, Color(0.95, 0.98, 1.0), 1.3))

	# Balanced light inside Finish ICU (no white washout!)
	var er_light := OmniLight3D.new()
	er_light.position = Vector3(0, 5.5, -11.0)
	er_light.light_color = Color(0.94, 0.98, 1.0)
	er_light.light_energy = 1.45
	er_light.omni_range = 28.0
	hosp.add_child(er_light)

	# Update finish_center in world coordinates right inside the open doorway
	finish_center = hosp.to_global(Vector3(0, 1.5, -9.5))

func _build_ambulance(parent: Node3D, pos: Vector3, yaw: float) -> void:
	# Solid StaticBody3D Ambulance with full-hull collision box!
	var amb := StaticBody3D.new()
	amb.position = pos
	amb.rotation = Vector3(0, yaw, 0)
	amb.collision_layer = 1
	amb.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.20
	pm.bounce = 0.35
	amb.physics_material_override = pm
	parent.add_child(amb)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.26, 2.25, 5.06)
	cs.shape = bs
	cs.position = Vector3(0, 1.25, 0)
	amb.add_child(cs)
	var white_m := MaterialLibrary.get_car_paint_mat("amb_white_cc", Color(0.96, 0.97, 0.99))
	var red_m := MaterialLibrary.get_car_paint_mat("amb_red_cc", Color(0.90, 0.12, 0.12))
	var chrome_m := MaterialLibrary.get_chrome_mat()
	var dark_m := MaterialLibrary.get_mat("car_tire", Color(0.11, 0.11, 0.13), 0.88)
	var win_m := MaterialLibrary.get_car_glass_mat()

	_make_vis_box(amb, Vector3(2.22, 1.85, 5.02), Vector3(0, 1.32, 0), white_m)
	_make_vis_box(amb, Vector3(2.26, 0.34, 5.06), Vector3(0, 1.05, 0), red_m)
	_make_vis_box(amb, Vector3(2.28, 0.22, 0.35), Vector3(0, 0.45, -2.42), chrome_m) # Chrome front bumper
	_make_vis_box(amb, Vector3(2.28, 0.22, 0.35), Vector3(0, 0.45, 2.42), chrome_m)
	_make_vis_box(amb, Vector3(2.02, 0.72, 0.92), Vector3(0, 1.58, -1.92), win_m)
	# Red cross emblem on ambulance sides
	_make_vis_box(amb, Vector3(2.28, 0.62, 0.20), Vector3(0, 1.62, 0.55), red_m)
	_make_vis_box(amb, Vector3(2.28, 0.20, 0.62), Vector3(0, 1.62, 0.55), red_m)
	# Flashing red/blue siren bar on roof!
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(1, 0.1, 0.1)
	r_mat.emission_enabled = true
	r_mat.emission = Color(1, 0.1, 0.1)
	r_mat.emission_energy_multiplier = 4.0
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.1, 0.4, 1.0)
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.1, 0.45, 1.0)
	b_mat.emission_energy_multiplier = 4.0

	_make_vis_box(amb, Vector3(0.55, 0.22, 0.30), Vector3(-0.42, 2.42, -1.2), r_mat)
	_make_vis_box(amb, Vector3(0.55, 0.22, 0.30), Vector3(0.42, 2.42, -1.2), b_mat)
	_ambulance_lights.append({"red": r_mat, "blue": b_mat})

	# Wheels
	for wx in [-1.05, 1.05]:
		for wz in [-1.5, 1.5]:
			var w := _make_vis_cyl(amb, 0.42, 0.42, 0.28, Vector3(wx, 0.42, wz), dark_m)
			w.rotation = Vector3(0, 0, PI * 0.5)

func _build_street_buildings_and_shops() -> void:
	# Line 100% OF BOTH SIDES OF EVERY TRACK (including 360° spirals!) with towering Chinese residential apartment buildings!
	# ZERO exposed invisible air walls anywhere on the map!
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026 + current_route * 99
	var shop_counter := 0

	# On Route 0, build TWO massive Chongqing-style Inner Residential Apartment Core Towers flush inside both 360° spirals!
	if current_route == ROUTE_SPIRAL:
		var cores := [
			{"pos": Vector3(24.5, 168.0, -26.0), "h": 355.0, "mat_idx": 1, "name": "盘龙一号居民楼"},
			{"pos": Vector3(-24.5, 102.0, -271.0), "h": 228.0, "mat_idx": 4, "name": "盘龙二号居民楼"},
		]
		for cd in cores:
			var core_n := Node3D.new()
			core_n.position = cd["pos"]
			add_child(core_n)
			var cyl := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 14.4
			cm.bottom_radius = 14.6
			cm.height = float(cd["h"])
			cm.radial_segments = 20
			cyl.mesh = cm
			var cmat := MaterialLibrary.get_building_facade_mat(int(cd["mat_idx"])).duplicate() as StandardMaterial3D
			cmat.uv1_scale = Vector3(14.0, float(cd["h"]) / 18.0, 1.0)
			cyl.material_override = cmat
			core_n.add_child(cyl)
			# Architectural balcony floor bands around the residential core tower
			var ledge_m := MaterialLibrary.get_concrete_mat("core_ledge", Color(0.74, 0.76, 0.79))
			var band_y := -float(cd["h"]) * 0.45
			while band_y < float(cd["h"]) * 0.48:
				var ring := MeshInstance3D.new()
				var rm := CylinderMesh.new()
				rm.top_radius = 14.85; rm.bottom_radius = 14.85; rm.height = 0.55; rm.radial_segments = 20
				ring.mesh = rm; ring.position = Vector3(0, band_y, 0); ring.material_override = ledge_m
				core_n.add_child(ring)
				band_y += 9.5

	var i := 2
	while i < samples.size() - 5:
		var smp: Dictionary = samples[i]
		var pos: Vector3 = smp["pos"]
		var right: Vector3 = smp["right"]
		var tan_v: Vector3 = smp["tangent"]
		var yaw := atan2(-tan_v.x, -tan_v.z)

		if smp["is_bridge"]:
			# 360° Spiral Canyon: Place dense overlapping tall residential apartment towers flush along the OUTER spiral curve!
			# (Spiral 1 around z=-26 curves right -> outer side is -1.0; Spiral 2 around z=-271 curves left -> outer side is +1.0)
			var outer_side := -1.0 if pos.z > -150.0 else 1.0
			var b_width := 13.8
			var b_depth := 12.0
			var b_height := rng.randf_range(44.0, 60.0)
			var b_pos := pos + right * (outer_side * (9.8 + b_depth * 0.5))
			var bldg := Node3D.new()
			bldg.position = Vector3(b_pos.x, pos.y, b_pos.z)
			bldg.rotation = Vector3(0, yaw + (-PI * 0.5 if outer_side < 0 else PI * 0.5), 0)
			add_child(bldg)

			var fmat := MaterialLibrary.get_building_facade_mat(shop_counter + i)
			var b_mesh := _make_vis_box(bldg, Vector3(b_width, b_height, b_depth), Vector3(0, b_height * 0.5 - 10.0, 0), fmat)
			b_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ledge_m := MaterialLibrary.get_concrete_mat("bldg_ledge", Color(0.70, 0.72, 0.75))
			var ld_m := _make_vis_box(bldg, Vector3(b_width + 0.45, 0.55, b_depth + 0.45), Vector3(0, b_height - 10.0, 0), ledge_m)
			ld_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			var face_z := -b_depth * 0.5 - 0.06
			var shop_info: Dictionary = SHOP_LIST[shop_counter % SHOP_LIST.size()]
			shop_counter += 1
			var win_glass := _make_vis_box(bldg, Vector3(7.4, 2.8, 0.12), Vector3(0, 2.2, face_z - 0.06), MaterialLibrary.get_glass_mat(Color(0.84, 0.93, 0.98, 0.48)))
			win_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			win_glass.visibility_range_end = 260.0
			var sign_pivot := Node3D.new()
			sign_pivot.position = Vector3(0, 5.2, face_z - 0.30)
			bldg.add_child(sign_pivot)
			var sign_bg := MaterialLibrary.get_mat("sbg_%d" % (shop_counter % 12), shop_info["bg"], 0.35, 0.0, shop_info["bg"], 0.65)
			var sb_m := _make_vis_box(sign_pivot, Vector3(7.6, 1.35, 0.28), Vector3(0, -0.4, 0), sign_bg)
			sb_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sb_m.visibility_range_end = 260.0
			var slbl := _make_label3d(shop_info["name"] + "·居民楼", 46, shop_info["fg"], Vector3(0, -0.4, -0.17), Vector3(0, PI, 0))
			slbl.visibility_range_end = 220.0
			sign_pivot.add_child(slbl)

			var empty_props: Array[RigidBody3D] = []
			_shops.append({
				"name": shop_info["name"],
				"world_pos": bldg.to_global(Vector3(0, 2.2, face_z - 0.5)),
				"win_upper_pos": bldg.to_global(Vector3(0, 6.5, face_z - 0.6)),
				"road_inward": (bldg.global_basis * Vector3(0, 0, -1)).normalized(),
				"sign_pivot": sign_pivot,
				"win_mesh": win_glass,
				"props": empty_props,
				"wobble_amp": 0.0,
				"wobble_phase": 0.0,
				"glass_broken": false,
				"sign_dropped": false,
				"resident_threw": false,
				"sign_vel": Vector3.ZERO,
				"cooldown": 0.0,
			})
			# Also register reactive apartment window on the inner residential core tower!
			var inner_inward := -right * (-outer_side)
			var inner_win_pos := pos + right * (-outer_side * 9.5) + Vector3(0, 3.0, 0)
			_shops.append({
				"name": "盘龙居民楼",
				"world_pos": inner_win_pos,
				"win_upper_pos": inner_win_pos + Vector3(0, 3.8, 0),
				"road_inward": inner_inward,
				"sign_pivot": sign_pivot,
				"win_mesh": win_glass,
				"props": empty_props,
				"wobble_amp": 0.0,
				"wobble_phase": 0.0,
				"glass_broken": false,
				"sign_dropped": false,
				"resident_threw": false,
				"sign_vel": Vector3.ZERO,
				"cooldown": 0.0,
			})
			i += 3
			continue

		for side: float in [-1.0, 1.0]:
			var b_width := 19.2 # Wide overlapping residential facades -> ZERO gaps & ZERO visible air walls at 60+ FPS!
			var b_depth := 12.5
			var b_height := rng.randf_range(44.0, 62.0) # Towering high-rise apartments for epic aerial flights!
			# Place flush right outside the 9.8m sidewalk edge!
			var b_pos := pos + right * (side * (9.8 + b_depth * 0.5))

			var bldg := Node3D.new()
			bldg.position = Vector3(b_pos.x, pos.y, b_pos.z)
			# Local -Z MUST face INWARD toward the street center!
			bldg.rotation = Vector3(0, yaw + (-PI * 0.5 if side < 0 else PI * 0.5), 0)
			add_child(bldg)

			var fmat := MaterialLibrary.get_building_facade_mat(shop_counter + i)
			var b_body := _make_vis_box(bldg, Vector3(b_width, b_height, b_depth), Vector3(0, b_height * 0.5 - 6.0, 0), fmat)
			b_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			# Ground-floor storefront facing the road (local -Z is toward road center!)
			var face_z := -b_depth * 0.5 - 0.06
			var shop_info: Dictionary = SHOP_LIST[shop_counter % SHOP_LIST.size()]
			shop_counter += 1

			# Colorful Awning canopy jutting over sidewalk
			var awn_mat := MaterialLibrary.get_mat("awn_%d" % (shop_counter % 6), (shop_info["bg"] as Color).darkened(0.12), 0.65)
			var awn_m := _make_vis_box(bldg, Vector3(10.6, 0.28, 1.65), Vector3(0, 3.65, face_z - 0.78), awn_mat)
			awn_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			awn_m.visibility_range_end = 260.0

			# Illuminated Shop Display Window (Tier 2 breakable!) with crisp dark mullions & interior shelves
			var win_node := Node3D.new()
			win_node.position = Vector3(0, 1.85, face_z - 0.08)
			bldg.add_child(win_node)
			var win_glass := _make_vis_box(win_node, Vector3(7.6, 2.7, 0.12), Vector3.ZERO, MaterialLibrary.get_glass_mat(Color(0.84, 0.93, 0.98, 0.44)))
			win_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			win_glass.visibility_range_end = 240.0
			var sin_m := _make_vis_box(bldg, Vector3(7.4, 2.5, 0.1), Vector3(0, 1.85, face_z + 0.08), MaterialLibrary.get_mat("shop_in", Color(0.86, 0.78, 0.62), 0.5, 0.0, Color(0.88, 0.76, 0.52), 0.45))
			sin_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sin_m.visibility_range_end = 240.0

			# Hanging Glowing Chinese Signboard (Tier 1 wobble, Tier 3 drops!)
			var sign_pivot := Node3D.new()
			sign_pivot.position = Vector3(0, 5.15, face_z - 0.35)
			bldg.add_child(sign_pivot)

			var sign_bg := MaterialLibrary.get_mat("sbg_%d" % (shop_counter % 12), shop_info["bg"], 0.35, 0.0, shop_info["bg"], 0.65)
			var sbox := _make_vis_box(sign_pivot, Vector3(8.4, 1.55, 0.30), Vector3(0, -0.45, 0), sign_bg)
			sbox.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sbox.visibility_range_end = 260.0
			var slbl := _make_label3d(shop_info["name"], 56, shop_info["fg"], Vector3(0, -0.45, -0.18), Vector3(0, PI, 0))
			slbl.visibility_range_end = 200.0
			sign_pivot.add_child(slbl)

			# Iconic vertical glowing Chinese neon blade sign high above streetlamps (y = 9.2m)
			var blade_x := 4.4 if side < 0 else -4.4
			var bld_s := _make_vis_box(bldg, Vector3(0.22, 3.6, 1.35), Vector3(blade_x, 9.2, face_z - 0.85), sign_bg)
			bld_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bld_s.visibility_range_end = 240.0
			var short_title := (shop_info["name"] as String).substr(0, 4)
			var vert_txt := ""
			for ci in range(short_title.length()):
				vert_txt += short_title[ci] + ("\n" if ci < short_title.length() - 1 else "")
			var bl1 := _make_label3d(vert_txt, 38, shop_info["fg"], Vector3(blade_x + 0.14, 9.2, face_z - 0.85), Vector3(0, PI * 0.5, 0))
			var bl2 := _make_label3d(vert_txt, 38, shop_info["fg"], Vector3(blade_x - 0.14, 9.2, face_z - 0.85), Vector3(0, -PI * 0.5, 0))
			bl1.visibility_range_end = 180.0
			bl2.visibility_range_end = 180.0
			bldg.add_child(bl1)
			bldg.add_child(bl2)

			# Architectural concrete rooftop cornice ledge
			var ledge_m := MaterialLibrary.get_concrete_mat("bldg_ledge", Color(0.70, 0.72, 0.75))
			var roof_l := _make_vis_box(bldg, Vector3(b_width + 0.50, 0.65, b_depth + 0.50), Vector3(0, b_height - 6.0, 0), ledge_m)
			roof_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			# Real Poly Haven 3D knockable sidewalk prop placed FLUSH at exact sidewalk spline elevation!
			var props_list: Array[RigidBody3D] = []
			var up_v: Vector3 = smp["up"]
			if rng.randf() < 0.45:
				var prop_pos: Vector3 = pos + right * (side * 8.4) + up_v * 0.55
				var prop_rb := _spawn_real_sidewalk_prop(prop_pos, (shop_counter % 2 == 0))
				props_list.append(prop_rb)
			if shop_counter % 5 == 0:
				var planter := AssetLibrary.spawn_model("planter", 1.35)
				if planter:
					planter.position = pos + right * (side * 8.95) + up_v * 0.20
					planter.basis = Basis(right, up_v, -tan_v).orthonormalized() * Basis(Vector3.UP, PI * 0.5)
					planter.scale = Vector3(1.35, 1.35, 1.35)
					add_child(planter)

			_shops.append({
				"name": shop_info["name"],
				"world_pos": bldg.to_global(Vector3(0, 1.8, face_z - 0.5)),
				"win_upper_pos": bldg.to_global(Vector3(0, 6.2, face_z - 0.6)),
				"road_inward": (bldg.global_basis * Vector3(0, 0, -1)).normalized(),
				"sign_pivot": sign_pivot,
				"win_mesh": win_glass,
				"props": props_list,
				"wobble_amp": 0.0,
				"wobble_phase": 0.0,
				"glass_broken": false,
				"sign_dropped": false,
				"resident_threw": false,
				"sign_vel": Vector3.ZERO,
				"cooldown": 0.0,
			})
		i += 5

func _build_street_props_and_vehicles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 + current_route * 131

	var car_colors := [
		Color(0.84, 0.18, 0.16), # Red sedan
		Color(0.92, 0.74, 0.14), # Yellow Chinese taxi
		Color(0.16, 0.52, 0.36), # Green taxi
		Color(0.90, 0.92, 0.95), # White SUV
		Color(0.18, 0.28, 0.48), # Dark blue sedan
		Color(0.42, 0.45, 0.48), # Silver sedan
	]

	for i in range(6, samples.size() - 10):
		var smp: Dictionary = samples[i]
		var pos: Vector3 = smp["pos"]
		var right: Vector3 = smp["right"]
		var up: Vector3 = smp["up"]
		var tan_v: Vector3 = smp["tangent"]
		var yaw := atan2(-tan_v.x, -tan_v.z)

		# Streetlamps along sidewalks every 8 segments (positioned cleanly clear of shop blade signs!)
		if i % 8 == 0:
			var lamp_side := 1.0 if ((i / 8) % 2 == 0) else -1.0
			var lpos := pos + right * (lamp_side * 7.65) + up * 0.2
			_build_streetlamp(lpos, yaw + (PI if lamp_side < 0 else 0.0))

		# Parked curb-side vehicles spaced cleanly on outer curb lane (x = ±5.1m) clear of moving center traffic!
		if i % 16 == 6 and i < samples.size() - 16 and not smp["is_bridge"]:
			var side_sign := -1.0 if ((i / 16) % 2 == 0) else 1.0
			var vpos := pos + right * (side_sign * 5.05) + up * 0.04
			var col_c: Color = car_colors[rng.randi() % car_colors.size()]
			var slope_basis := Basis(right, up, -tan_v).orthonormalized()
			slope_basis = slope_basis.rotated(up, rng.randf_range(-0.08, 0.08))
			_build_parked_car(vpos, slope_basis, col_c, i % 32 == 6)

		# Road barrier + traffic cones every 18 segments (well clear of Finish ICU entrance)
		elif i % 18 == 3 and i < samples.size() - 18:
			var lane_x := rng.randf_range(-3.0, 3.0)
			var bpos := pos + right * lane_x + up * 0.55
			_spawn_road_barrier(bpos, yaw)
			for cx in [-1.5, 1.5]:
				_spawn_traffic_cone(pos + right * (lane_x + cx) + up * 0.35)

		# Fire hydrants on sidewalk edge every 14 segments (spray water fountain when hit!)
		if i % 14 == 7 and not smp["is_bridge"]:
			var hside := -1.0 if ((i / 14) % 2 == 0) else 1.0
			var hpos := pos + right * (hside * 7.45) + up * 0.22
			var hnode := _build_fire_hydrant(hpos)
			_hydrants.append({"node": hnode, "pos": hpos, "spraying": false, "timer": 0.0})

func _build_streetlamp(pos: Vector3, yaw: float) -> void:
	# SOLID StaticBody3D Streetlamp pole -> zero ghost pass-through!
	var n := StaticBody3D.new()
	n.position = pos
	n.rotation = Vector3(0, yaw, 0)
	n.collision_layer = 1
	n.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.25
	pm.bounce = 0.45
	n.physics_material_override = pm
	add_child(n)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.22
	cyl.height = 5.8
	cs.shape = cyl
	cs.position = Vector3(0, 2.9, 0)
	n.add_child(cs)
	var lamp := AssetLibrary.spawn_model("street_lamp", 1.55)
	if lamp:
		n.add_child(lamp)
		_make_vis_sphere(n, 0.16, Vector3(0, 5.75, 0), MaterialLibrary.get_mat("st_glow", Color(1.0, 0.96, 0.82), 0.2, 0.0, Color(1.0, 0.94, 0.78), 2.4))
	else:
		var pole_m := MaterialLibrary.get_mat("lamp_pole", Color(0.24, 0.26, 0.30), 0.5, 0.5)
		_make_vis_cyl(n, 0.09, 0.13, 6.2, Vector3(0, 3.1, 0), pole_m)

func _build_parked_car(pos: Vector3, car_basis: Basis, _body_col: Color, _is_taxi: bool) -> void:
	var car := StaticBody3D.new()
	car.position = pos
	car.basis = car_basis
	car.collision_layer = 1
	car.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.14
	pm.bounce = 0.45
	car.physics_material_override = pm
	add_child(car)

	# 100% solid full-hull exact-fit collision box!
	var col_lower := CollisionShape3D.new()
	var s1 := BoxShape3D.new()
	s1.size = Vector3(2.05, 1.38, 4.45)
	col_lower.shape = s1
	col_lower.position = Vector3(0, 0.72, 0)
	car.add_child(col_lower)

	# Genuine High-Poly 3D Car (BMW M4 Competition / Sculpted Street Fleet / Truck!)
	var car_vis := AssetLibrary.spawn_realistic_car(int(absf(pos.z) * 3.0))
	car.add_child(car_vis)

func _spawn_road_barrier(pos: Vector3, yaw: float) -> void:
	# Real Poly Haven photorealistic weathered concrete Jersey barrier!
	var rb := RigidBody3D.new()
	rb.position = pos
	rb.rotation = Vector3(0, yaw, 0)
	rb.mass = 12.0
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.linear_damp = 0.25
	rb.angular_damp = 0.35
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2.1, 1.1, 0.82)
	cs.shape = s
	cs.position = Vector3(0, 0.05, 0)
	rb.add_child(cs)
	var m := AssetLibrary.spawn_model("barrier", 1.35)
	if m:
		m.position = Vector3(0, -0.50, 0)
		rb.add_child(m)
	else:
		_make_vis_box(rb, Vector3(2.1, 1.0, 0.5), Vector3.ZERO, MaterialLibrary.get_mat("barrier_y", Color(0.94, 0.72, 0.10), 0.55))
	add_child(rb)

func _spawn_real_sidewalk_prop(pos: Vector3, is_crate: bool) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.position = pos
	rb.mass = 6.5
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.linear_damp = 0.25
	rb.angular_damp = 0.35
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.95, 0.55, 0.55) if is_crate else Vector3(0.75, 0.85, 0.55)
	cs.shape = s
	rb.add_child(cs)
	var m := AssetLibrary.spawn_model("crate" if is_crate else "trash_can", 1.30 if is_crate else 0.90)
	if m:
		m.position = Vector3(0, -0.26 if is_crate else -0.42, 0)
		rb.add_child(m)
	add_child(rb)
	return rb

func _spawn_traffic_cone(pos: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.position = pos
	rb.mass = 2.5
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.22
	s.height = 0.65
	cs.shape = s
	rb.add_child(cs)
	_make_vis_cyl(rb, 0.05, 0.22, 0.65, Vector3.ZERO, MaterialLibrary.get_mat("cone_org", Color(0.96, 0.36, 0.06), 0.5))
	add_child(rb)

func _spawn_dynamic_prop(pos: Vector3, sz: Vector3, mat: Material, mass_kg: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.position = pos
	rb.mass = mass_kg
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.linear_damp = 0.25
	rb.angular_damp = 0.35
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = sz
	cs.shape = s
	rb.add_child(cs)
	_make_vis_box(rb, sz, Vector3.ZERO, mat)
	add_child(rb)
	return rb

func _build_fire_hydrant(pos: Vector3) -> Node3D:
	# SOLID StaticBody3D Fire Hydrant -> real crunch + water fountain!
	var n := StaticBody3D.new()
	n.position = pos
	n.collision_layer = 1
	n.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.2
	pm.bounce = 0.45
	n.physics_material_override = pm
	add_child(n)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.24
	cyl.height = 0.82
	cs.shape = cyl
	cs.position = Vector3(0, 0.41, 0)
	n.add_child(cs)
	var hyd := AssetLibrary.spawn_model("hydrant", 1.05)
	if hyd:
		n.add_child(hyd)
	else:
		var red := MaterialLibrary.get_mat("hydrant_red", Color(0.86, 0.14, 0.12), 0.38, 0.25)
		_make_vis_cyl(n, 0.16, 0.18, 0.78, Vector3(0, 0.39, 0), red)
	return n

func _build_background_pedestrians() -> void:
	# Pure background visual pedestrians on sidewalks -> ZERO COLLISION (never block/hit player!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415 + current_route * 41
	var shirt_cols := [
		Color(0.84, 0.28, 0.28), Color(0.22, 0.48, 0.78), Color(0.24, 0.64, 0.42),
		Color(0.88, 0.68, 0.18), Color(0.56, 0.34, 0.68), Color(0.92, 0.92, 0.94),
		Color(0.26, 0.28, 0.32), Color(0.86, 0.46, 0.18),
	]
	var skin_m := MaterialLibrary.get_mat("skin", Color(0.91, 0.75, 0.64), 0.62)
	var hair_m := MaterialLibrary.get_mat("hair", Color(0.11, 0.09, 0.08), 0.78)
	var pants_m := MaterialLibrary.get_mat("ped_pants", Color(0.18, 0.22, 0.30), 0.82)

	for i in range(5, samples.size() - 8, 3):
		var smp: Dictionary = samples[i]
		if smp["is_bridge"]:
			continue
		var pos: Vector3 = smp["pos"]
		var right: Vector3 = smp["right"]
		var up: Vector3 = smp["up"]
		var tan_v: Vector3 = smp["tangent"]
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var ppos := pos + right * (side * rng.randf_range(7.7, 9.1)) + up * 0.22

		var ped := Node3D.new()
		ped.position = ppos
		var base_yaw := atan2(-tan_v.x, -tan_v.z) + (PI * 0.5 if side > 0 else -PI * 0.5)
		ped.rotation = Vector3(0, base_yaw, 0)
		add_child(ped)

		var sc: Color = shirt_cols[rng.randi() % shirt_cols.size()]
		var shirt_m := MaterialLibrary.get_mat("ped_sh_%s" % sc.to_html(), sc, 0.75)

		# Realistic adult civilian silhouette (no collision shapes!)
		_make_vis_box(ped, Vector3(0.36, 0.54, 0.22), Vector3(0, 1.15, 0), shirt_m)
		_make_vis_box(ped, Vector3(0.13, 0.82, 0.14), Vector3(-0.09, 0.44, 0), pants_m)
		_make_vis_box(ped, Vector3(0.13, 0.82, 0.14), Vector3(0.09, 0.44, 0), pants_m)
		_make_vis_sphere(ped, 0.125, Vector3(0, 1.58, 0), skin_m)
		_make_vis_sphere(ped, 0.126, Vector3(0, 1.62, 0.015), hair_m)

		var arm_l := Node3D.new(); arm_l.position = Vector3(-0.24, 1.38, 0); ped.add_child(arm_l)
		_make_vis_box(arm_l, Vector3(0.10, 0.54, 0.10), Vector3(0, -0.24, 0), shirt_m)
		var arm_r := Node3D.new(); arm_r.position = Vector3(0.24, 1.38, 0); ped.add_child(arm_r)
		_make_vis_box(arm_r, Vector3(0.10, 0.54, 0.10), Vector3(0, -0.24, 0), shirt_m)

		var quote: String = PED_QUOTES[rng.randi() % PED_QUOTES.size()]
		var bubble := _make_label3d(quote, 22, Color(1.0, 0.98, 0.86), Vector3(0, 2.15, 0), Vector3.ZERO)
		bubble.pixel_size = 0.0072
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.outline_size = 8
		bubble.outline_modulate = Color(0.08, 0.08, 0.12)
		bubble.visible = false
		ped.add_child(bubble)

		_pedestrians.append({
			"node": ped,
			"base_pos": ppos,
			"retreat_dir": right * side,
			"arm_l": arm_l,
			"arm_r": arm_r,
			"bubble": bubble,
			"startled": false,
			"anim_t": 0.0,
		})

func _make_doctor_npc(pos: Vector3, yaw: float, quote: String) -> Node3D:
	var doc := Node3D.new()
	doc.position = pos
	doc.rotation = Vector3(0, yaw, 0)
	var coat := MaterialLibrary.get_mat("doc_coat", Color(0.95, 0.97, 0.99), 0.65)
	var scrubs := MaterialLibrary.get_mat("doc_scrubs", Color(0.14, 0.48, 0.58), 0.75)
	var hp_doc := AssetLibrary.spawn_model("hero_male", 0.94)
	if hp_doc:
		# Face inward toward the patient bed!
		hp_doc.rotation.y = PI
		doc.add_child(hp_doc)
		_dress_doctor_meshes(hp_doc, coat, scrubs)
	else:
		var skin := MaterialLibrary.get_mat("skin", Color(0.91, 0.75, 0.64), 0.62)
		var hair := MaterialLibrary.get_mat("hair", Color(0.12, 0.10, 0.09), 0.78)
		_make_vis_box(doc, Vector3(0.40, 0.82, 0.24), Vector3(0, 1.05, 0), coat)
		_make_vis_sphere(doc, 0.13, Vector3(0, 1.62, 0), skin)
		_make_vis_sphere(doc, 0.132, Vector3(0, 1.66, 0.015), hair)
	var lbl := _make_label3d(quote, 22, Color(1.0, 0.97, 0.84), Vector3(0, 2.15, 0), Vector3.ZERO)
	lbl.pixel_size = 0.0072
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.06, 0.14, 0.22)
	doc.add_child(lbl)
	return doc

func _dress_doctor_meshes(n: Node, coat: Material, scrubs: Material) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mn := mi.name.to_lower()
		if "outfit_top" in mn:
			mi.material_override = coat
		elif "outfit_bottom" in mn:
			mi.material_override = scrubs
	for c in n.get_children():
		_dress_doctor_meshes(c, coat, scrubs)

func _build_city_skyline_backdrop() -> void:
	# Expansive realistic ground valley + surrounding city skyline skyscrapers covering full 1.1km metropolis!
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(2400, 2600)
	ground.mesh = gm
	ground.position = Vector3(0, -5.0, -560)
	ground.material_override = MaterialLibrary.get_mat("city_ground", Color(0.32, 0.36, 0.34), 0.92)
	add_child(ground)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	for k in range(160):
		var bx := rng.randf_range(-380.0, 380.0)
		var bz := rng.randf_range(-1220.0, 90.0)
		# Keep well clear of the track corridor
		var too_close := false
		for j in range(0, samples.size(), 8):
			var sp: Vector3 = samples[j]["pos"]
			if Vector2(bx - sp.x, bz - sp.z).length() < 34.0:
				too_close = true
				break
		if too_close:
			continue
		var bh := rng.randf_range(55.0, 240.0)
		var bw := rng.randf_range(18.0, 36.0)
		var bd := rng.randf_range(18.0, 36.0)
		var sk_m := _make_vis_box(self, Vector3(bw, bh, bd), Vector3(bx, bh * 0.5 - 5.0, bz), MaterialLibrary.get_building_facade_mat(k))
		sk_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Soft distant rolling hillside horizon ring (subtle atmospheric backdrop beneath 2K HDRI sky!)
	var mtn_mat := MaterialLibrary.get_mat("dist_mtn", Color(0.56, 0.66, 0.76), 0.96)
	for m in range(20):
		var a := float(m) / 20.0 * TAU
		var dist_r := 1050.0
		var mx := cos(a) * dist_r
		var mz := -560.0 + sin(a) * dist_r
		var mh := rng.randf_range(70.0, 130.0)
		var hill := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(160.0, 260.0)
		sm.height = mh * 2.0
		sm.radial_segments = 16
		sm.rings = 8
		hill.mesh = sm
		hill.position = Vector3(mx, -20.0, mz)
		hill.material_override = mtn_mat
		add_child(hill)

func trigger_icu_glass_break(impact_vel: Vector3) -> void:
	if _icu_glass_broken or not is_instance_valid(_icu_glass_node):
		return
	_icu_glass_broken = true
	_icu_glass_node.visible = false
	_spawn_glass_burst(_icu_glass_pos, impact_vel.normalized() * 12.0, 34)
	icu_glass_shattered.emit(_icu_glass_pos)

func notify_player_impact(world_pos: Vector3, impact_speed: float) -> void:
	# Check reactive shop storefronts & upper residential apartment windows!
	for shop in _shops:
		if shop["cooldown"] > 0.0:
			continue
		var sp_w: Vector3 = shop["world_pos"]
		var d_xz := Vector2(world_pos.x - sp_w.x, world_pos.z - sp_w.z).length()
		var d_y := world_pos.y - sp_w.y
		if d_xz < 8.8 and d_y > -3.0 and d_y < 28.0:
			shop["cooldown"] = 0.95
			var tier := 1
			if impact_speed >= 11.5:
				tier = 3
			elif impact_speed >= 6.5:
				tier = 2

			# Tier 1+: Signboard wobbles dramatically
			shop["wobble_amp"] = maxf(shop["wobble_amp"], 0.45 + tier * 0.25)

			# Tier 2+: Storefront/Apartment glass window shatters AND angry resident hurls a cleaver/TV/vase/cat out!!
			if tier >= 2 and not shop["glass_broken"]:
				shop["glass_broken"] = true
				var wm: Node3D = shop["win_mesh"]
				if is_instance_valid(wm):
					wm.visible = false
					_spawn_glass_burst(wm.global_position, (world_pos - wm.global_position).normalized() * 6.0 + Vector3(0, 3.0, 0), 22)
			if not shop["resident_threw"]:
				shop["resident_threw"] = true
				var win_p: Vector3 = shop["win_upper_pos"] if world_pos.y > (shop["world_pos"] as Vector3).y + 2.2 else shop["world_pos"]
				_spawn_glass_burst(win_p, (shop["road_inward"] as Vector3) * 8.0 + Vector3(0, 2.5, 0), 18)
				_throw_angry_resident_item(win_p, world_pos, shop["road_inward"], shop["name"])

			# Tier 3: Heavy signboard breaks loose & sidewalk props go flying!
			if tier >= 3 and not shop["sign_dropped"]:
				shop["sign_dropped"] = true
				shop["sign_vel"] = Vector3(0, 1.5, -2.5)
				for pr in shop["props"]:
					if is_instance_valid(pr):
						var dir: Vector3 = (pr.global_position - world_pos).normalized() + Vector3(0, 0.8, 0)
						(pr as RigidBody3D).apply_central_impulse(dir.normalized() * 75.0)

			shop_reacted.emit(tier, shop["name"], shop["world_pos"])

	# Check fire hydrants -> spray water fountain!
	for h in _hydrants:
		if not h["spraying"] and world_pos.distance_to(h["pos"]) < 3.6:
			h["spraying"] = true
			h["timer"] = 6.0

func update_environment(delta: float, player_pos: Vector3, player_speed: float, launched: bool) -> void:
	_time_acc += delta

	# Trigger mountaintop ICU panoramic glass break as patient passes through threshold
	if launched and not _icu_glass_broken:
		if player_pos.distance_to(_icu_glass_pos) < 4.0 or player_pos.z < samples[0]["pos"].z - 0.5:
			trigger_icu_glass_break(start_forward * maxf(player_speed, 10.0))

	# Animate flashing ambulance emergency lights
	var flash := int(_time_acc * 6.5) % 2 == 0
	for al in _ambulance_lights:
		(al["red"] as StandardMaterial3D).emission_energy_multiplier = 5.0 if flash else 0.4
		(al["blue"] as StandardMaterial3D).emission_energy_multiplier = 0.4 if flash else 5.0

	# Animate waving ICU doctors
	for idx in range(_icu_doctors.size()):
		var d: Node3D = _icu_doctors[idx]
		if is_instance_valid(d):
			d.position.y = absf(sin(_time_acc * 5.0 + float(idx))) * 0.14

	# Update background pedestrians (visual only, NO physics collision!)
	for ped in _pedestrians:
		var node: Node3D = ped["node"]
		var d := player_pos.distance_to(ped["base_pos"])
		if launched and d < 15.0:
			ped["startled"] = true
		if ped["startled"]:
			ped["anim_t"] = minf(ped["anim_t"] + delta * 3.5, 1.0)
			var t: float = ped["anim_t"]
			# Hop back toward building wall + raise both arms in shock + turn to watch patient!
			var hop := sin(t * PI) * 0.45
			node.position = ped["base_pos"] + ped["retreat_dir"] * (t * 0.75) + Vector3(0, hop, 0)
			var look_v := player_pos - node.global_position
			look_v.y = 0
			if look_v.length_squared() > 0.05:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-look_v.x, -look_v.z), minf(1.0, delta * 8.0))
			(ped["arm_l"] as Node3D).rotation.x = lerpf(0.0, -2.6, t)
			(ped["arm_r"] as Node3D).rotation.x = lerpf(0.0, -2.6, t)
			(ped["bubble"] as Label3D).visible = d < 24.0

	# Update reactive shop signboards (wobble & falling)
	for shop in _shops:
		if shop["cooldown"] > 0.0:
			shop["cooldown"] = maxf(0.0, shop["cooldown"] - delta)
		var sp: Node3D = shop["sign_pivot"]
		if shop["sign_dropped"]:
			shop["sign_vel"].y -= 14.0 * delta
			sp.position += shop["sign_vel"] * delta
			sp.rotation.x += 2.6 * delta
			if sp.position.y < 0.4:
				sp.position.y = 0.4
				shop["sign_vel"] = Vector3.ZERO
		elif shop["wobble_amp"] > 0.01:
			shop["wobble_phase"] += delta * 11.0
			shop["wobble_amp"] = maxf(0.0, shop["wobble_amp"] - delta * 0.35)
			sp.rotation.x = sin(shop["wobble_phase"]) * shop["wobble_amp"]

	# Update spraying fire hydrants
	for h in _hydrants:
		if h["spraying"] and h["timer"] > 0.0:
			h["timer"] -= delta
			if rng_chance(delta * 26.0):
				_spawn_water_drop(h["pos"] + Vector3(0, 0.85, 0))

	# Animate lightweight glass shards
	for idx in range(_glass_shards.size() - 1, -1, -1):
		var sh: Dictionary = _glass_shards[idx]
		sh["life"] -= delta
		var mi: MeshInstance3D = sh["mesh"]
		if sh["life"] <= 0.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_glass_shards.remove_at(idx)
			continue
		sh["vel"].y -= 12.0 * delta
		mi.global_position += sh["vel"] * delta
		mi.rotation += sh["rot"] * delta

	# Animate hydrant water drops
	for idx in range(_water_drops.size() - 1, -1, -1):
		var wd: Dictionary = _water_drops[idx]
		wd["life"] -= delta
		var mi: MeshInstance3D = wd["mesh"]
		if wd["life"] <= 0.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_water_drops.remove_at(idx)
			continue
		wd["vel"].y -= 11.0 * delta
		mi.global_position += wd["vel"] * delta

	# Cleanup aged resident thrown items (cleavers, CRT TVs, porcelain vases, angry cats!)
	for idx in range(_resident_items.size() - 1, -1, -1):
		var ri: Dictionary = _resident_items[idx]
		ri["life"] -= delta
		var rb: RigidBody3D = ri["body"]
		if ri["life"] <= 0.0 or not is_instance_valid(rb):
			if is_instance_valid(rb):
				rb.queue_free()
			_resident_items.remove_at(idx)

func _throw_angry_resident_item(origin: Vector3, target_pos: Vector3, inward_dir: Vector3, bldg_name: String) -> void:
	var kinds := ["cleaver", "tv", "vase", "cat"]
	var kind: String = kinds[randi() % kinds.size()]
	var rb := RigidBody3D.new()
	rb.position = origin + inward_dir * 0.9 + Vector3(0, 0.8, 0)
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.20
	pm.bounce = 0.45
	rb.physics_material_override = pm
	add_child(rb)

	var msg := ""
	var shout := ""
	if kind == "cleaver":
		rb.mass = 8.0
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.55, 0.28, 0.08); cs.shape = bs; rb.add_child(cs)
		# Gleaming metallic Chinese kitchen cleaver + wooden handle!
		_make_vis_box(rb, Vector3(0.38, 0.24, 0.025), Vector3(0.08, 0, 0), MaterialLibrary.get_chrome_mat())
		_make_vis_box(rb, Vector3(0.20, 0.075, 0.055), Vector3(-0.20, 0.05, 0), MaterialLibrary.get_mat("wood_hdl", Color(0.52, 0.30, 0.14), 0.75))
		shout = "砸我家玻璃？！吃我大菜刀！"
		msg = "🔪 撞碎「%s」居民楼玻璃！暴躁住户甩出大菜刀！" % bldg_name
	elif kind == "tv":
		rb.mass = 24.0
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.82, 0.68, 0.64); cs.shape = bs; rb.add_child(cs)
		# Retro chunky CRT television with glowing static screen + rabbit-ear antennas!
		_make_vis_box(rb, Vector3(0.80, 0.66, 0.60), Vector3.ZERO, MaterialLibrary.get_mat("crt_case", Color(0.22, 0.23, 0.26), 0.55))
		_make_vis_box(rb, Vector3(0.62, 0.48, 0.05), Vector3(0, 0.02, -0.30), MaterialLibrary.get_mat("crt_scr", Color(0.55, 0.78, 0.92), 0.1, 0.1, Color(0.48, 0.74, 0.95), 1.4))
		var ant1 := _make_vis_cyl(rb, 0.014, 0.014, 0.52, Vector3(-0.14, 0.52, 0), MaterialLibrary.get_chrome_mat())
		ant1.rotation.z = deg_to_rad(28.0)
		var ant2 := _make_vis_cyl(rb, 0.014, 0.014, 0.52, Vector3(0.14, 0.52, 0), MaterialLibrary.get_chrome_mat())
		ant2.rotation.z = deg_to_rad(-28.0)
		shout = "别吵我看电视！！接招老彩电！"
		msg = "📺 撞碎「%s」居民楼玻璃！住户抱起老式电视机砸了出来！" % bldg_name
	elif kind == "vase":
		rb.mass = 10.0
		var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 0.24; cy.height = 0.68; cs.shape = cy; rb.add_child(cs)
		# Sculpted Ming white & cobalt-blue porcelain vase!
		var porc_w := MaterialLibrary.get_car_paint_mat("porc_white", Color(0.96, 0.97, 0.99))
		var porc_b := MaterialLibrary.get_car_paint_mat("porc_blue", Color(0.12, 0.28, 0.78))
		_make_vis_sphere(rb, 0.24, Vector3(0, -0.06, 0), porc_w)
		_make_vis_cyl(rb, 0.13, 0.10, 0.28, Vector3(0, 0.20, 0), porc_w)
		_make_vis_cyl(rb, 0.245, 0.245, 0.10, Vector3(0, -0.05, 0), porc_b)
		shout = "我刚买的青花瓷花瓶！！砸死你！"
		msg = "🏺 撞碎「%s」居民楼玻璃！住户把青花瓷花瓶砸了下来！" % bldg_name
	else:
		rb.mass = 7.0
		var cs := CollisionShape3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.28; cs.shape = sp; rb.add_child(cs)
		# Chunky Angry Orange Tabby Cat ("大橘猫") with pointy ears, green eyes, curled tail!
		var org_fur := MaterialLibrary.get_mat("cat_orange", Color(0.95, 0.56, 0.16), 0.82)
		var crm_fur := MaterialLibrary.get_mat("cat_cream", Color(0.98, 0.88, 0.70), 0.85)
		var cat_eye := MaterialLibrary.get_mat("cat_eye", Color(0.25, 0.92, 0.30), 0.15, 0.0, Color(0.25, 0.92, 0.30), 1.2)
		_make_vis_box(rb, Vector3(0.32, 0.26, 0.48), Vector3.ZERO, org_fur) # Plump body
		_make_vis_sphere(rb, 0.16, Vector3(0, 0.10, -0.26), org_fur) # Head
		_make_vis_box(rb, Vector3(0.14, 0.10, 0.08), Vector3(0, 0.04, -0.37), crm_fur) # Muzzle
		_make_vis_cyl(rb, 0.01, 0.06, 0.12, Vector3(-0.09, 0.26, -0.24), org_fur) # Left ear
		_make_vis_cyl(rb, 0.01, 0.06, 0.12, Vector3(0.09, 0.26, -0.24), org_fur) # Right ear
		_make_vis_sphere(rb, 0.032, Vector3(-0.06, 0.12, -0.39), cat_eye)
		_make_vis_sphere(rb, 0.032, Vector3(0.06, 0.12, -0.39), cat_eye)
		var tail := _make_vis_cyl(rb, 0.04, 0.045, 0.38, Vector3(0, 0.20, 0.28), org_fur)
		tail.rotation.x = deg_to_rad(-38.0)
		shout = "喵嗷！！谁敢吓我家大橘猫！！"
		msg = "🐱 撞碎「%s」居民楼玻璃！愤怒橘猫从窗户飞扑砸了出来！" % bldg_name

	# Floating comic shout bubble right on the flying object!
	var slbl := _make_label3d(shout, 22, Color(1.0, 0.92, 0.35), Vector3(0, 0.75, 0), Vector3.ZERO)
	slbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	slbl.pixel_size = 0.0075
	rb.add_child(slbl)

	var aim := (target_pos - rb.position).normalized()
	var launch_dir := (aim * 0.75 + inward_dir * 0.45 + Vector3(0, 0.38, 0)).normalized()
	rb.linear_velocity = launch_dir * 22.0
	rb.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	_resident_items.append({"body": rb, "kind": kind, "life": 7.0})
	resident_threw_item.emit(kind, msg, rb.position)

func rng_chance(p: float) -> bool:
	return randf() < p

func _spawn_glass_burst(center: Vector3, base_vel: Vector3, count: int) -> void:
	var gmat := MaterialLibrary.get_glass_mat(Color(0.82, 0.95, 1.0, 0.72))
	for i in range(count):
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(randf_range(0.14, 0.42), randf_range(0.14, 0.42), 0.04)
		mi.mesh = m
		mi.material_override = gmat
		add_child(mi)
		mi.global_position = center + Vector3(randf_range(-2.2, 2.2), randf_range(-1.5, 1.5), randf_range(-0.4, 0.4))
		_glass_shards.append({
			"mesh": mi,
			"vel": base_vel + Vector3(randf_range(-5.0, 5.0), randf_range(1.0, 6.5), randf_range(-5.0, 5.0)),
			"rot": Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)),
			"life": randf_range(1.4, 2.6),
		})

func _spawn_water_drop(origin: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(0.85, 0.85)
	mi.mesh = m
	mi.material_override = MaterialLibrary.get_vfx_sprite_mat("smoke_04", Color(0.68, 0.92, 1.0, 0.68), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = origin
	_water_drops.append({
		"mesh": mi,
		"vel": Vector3(randf_range(-2.2, 2.2), randf_range(7.0, 10.5), randf_range(-2.2, 2.2)),
		"life": 1.1,
	})

func _make_static_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation = rot
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = sz
	cs.shape = s
	sb.add_child(cs)
	_make_vis_box(sb, sz, Vector3.ZERO, mat)
	parent.add_child(sb)
	return sb

func _make_vis_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _make_vis_cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _make_vis_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _make_label3d(txt: String, font_size: int, col: Color, pos: Vector3, rot: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = MaterialLibrary.get_ui_font()
	l.font_size = font_size
	l.modulate = col
	l.outline_size = 6
	l.outline_modulate = Color(0.05, 0.05, 0.08, 0.85)
	l.position = pos
	l.rotation = rot
	l.pixel_size = 0.012
	return l
