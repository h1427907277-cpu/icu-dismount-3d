class_name LaunchVehicle
extends RigidBody3D

const MODE_BED := 0
const MODE_WHEELCHAIR := 1
const MODE_SKATEBOARD := 2
const MODE_ON_FOOT := 3

const MODE_NAMES := ["ICU 病床", "急救轮椅", "街头滑板", "徒步飞扑"]

var mode_id: int = MODE_BED

func setup_vehicle(p_mode: int) -> void:
	mode_id = p_mode
	for c in get_children():
		c.queue_free()

	collision_layer = 4 # Dynamic prop layer
	collision_mask = 1 | 4
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp = 0.03
	angular_damp = 0.22
	can_sleep = false

	var pm := PhysicsMaterial.new()
	pm.friction = 0.07 # Ultra-slick racing hospital wheels!
	pm.bounce = 0.26
	physics_material_override = pm

	var steel := MaterialLibrary.get_mat("med_steel", Color(0.76, 0.80, 0.84), 0.30, 0.65)
	var dark_rubber := MaterialLibrary.get_mat("rubber", Color(0.14, 0.14, 0.16), 0.85)
	var mattress := MaterialLibrary.get_mat("mattress", Color(0.94, 0.96, 0.98), 0.82)
	var blue_accent := MaterialLibrary.get_mat("med_blue", Color(0.20, 0.52, 0.82), 0.45)

	if mode_id == MODE_BED:
		mass = 45.0
		_add_box_col(Vector3(0.92, 0.56, 2.05), Vector3(0, 0.48, 0))
		# Bed frame
		_add_box(Vector3(0.90, 0.10, 2.02), Vector3(0, 0.48, 0), steel)
		# Mattress + Pillow
		_add_box(Vector3(0.84, 0.16, 1.94), Vector3(0, 0.61, 0), mattress)
		_add_box(Vector3(0.56, 0.11, 0.36), Vector3(0, 0.72, 0.68), MaterialLibrary.get_mat("pillow", Color(0.98, 0.98, 1.0), 0.9))
		# Headboard & Footboard
		_add_box(Vector3(0.90, 0.55, 0.06), Vector3(0, 0.72, 0.98), blue_accent)
		_add_box(Vector3(0.90, 0.42, 0.06), Vector3(0, 0.66, -0.98), blue_accent)
		# Side guardrails
		for sx in [-0.46, 0.46]:
			_add_box(Vector3(0.04, 0.24, 1.35), Vector3(sx, 0.74, 0.05), steel)
		# IV drip pole at back corner
		_add_cyl(0.018, 0.018, 1.45, Vector3(0.42, 1.25, 0.88), steel)
		_add_box(Vector3(0.14, 0.22, 0.06), Vector3(0.42, 1.78, 0.82), MaterialLibrary.get_glass_mat(Color(0.85, 0.96, 1.0, 0.55)))
		# 4 caster wheels
		for wx in [-0.38, 0.38]:
			for wz in [-0.82, 0.82]:
				_add_wheel(0.12, 0.06, Vector3(wx, 0.12, wz), dark_rubber)
				_add_cyl(0.025, 0.025, 0.32, Vector3(wx, 0.28, wz), steel)

	elif mode_id == MODE_WHEELCHAIR:
		mass = 24.0
		_add_box_col(Vector3(0.76, 0.85, 0.88), Vector3(0, 0.50, 0))
		# Seat & backrest
		_add_box(Vector3(0.54, 0.08, 0.52), Vector3(0, 0.52, 0.02), dark_rubber)
		_add_box(Vector3(0.54, 0.56, 0.08), Vector3(0, 0.82, 0.26), blue_accent)
		# Armrests & push handles
		for sx in [-0.30, 0.30]:
			_add_box(Vector3(0.05, 0.05, 0.54), Vector3(sx, 0.74, 0.02), dark_rubber)
			_add_cyl(0.018, 0.018, 0.55, Vector3(sx, 0.76, 0.27), steel)
			# Big rear wheels
			_add_wheel(0.32, 0.05, Vector3(sx * 1.18, 0.32, 0.14), dark_rubber)
			_add_wheel(0.24, 0.06, Vector3(sx * 1.18, 0.32, 0.14), steel)
			# Small front casters
			_add_wheel(0.10, 0.04, Vector3(sx * 0.92, 0.10, -0.34), dark_rubber)
		# Footrest
		_add_box(Vector3(0.46, 0.04, 0.20), Vector3(0, 0.18, -0.38), steel)

	elif mode_id == MODE_SKATEBOARD:
		mass = 8.0
		_add_box_col(Vector3(0.34, 0.14, 0.95), Vector3(0, 0.10, 0))
		var deck := MaterialLibrary.get_mat("skate_deck", Color(0.86, 0.30, 0.14), 0.45)
		_add_box(Vector3(0.30, 0.035, 0.92), Vector3(0, 0.12, 0), deck)
		_add_box(Vector3(0.26, 0.012, 0.82), Vector3(0, 0.142, 0), dark_rubber)
		var wheel_mat := MaterialLibrary.get_mat("skate_wheel", Color(0.95, 0.78, 0.15), 0.35)
		for wx in [-0.14, 0.14]:
			for wz in [-0.30, 0.30]:
				_add_wheel(0.055, 0.042, Vector3(wx, 0.055, wz), wheel_mat)

	else:
		# MODE_ON_FOOT -> No physical vehicle
		visible = false
		freeze = true
		collision_layer = 0
		collision_mask = 0

func get_patient_local_offset() -> Vector3:
	match mode_id:
		MODE_BED:
			return Vector3(0, 0.74, -0.22)
		MODE_WHEELCHAIR:
			return Vector3(0, 0.56, -0.05)
		MODE_SKATEBOARD:
			return Vector3(0, 0.16, 0.0)
		_:
			return Vector3(0, 0.02, 0.0)

func get_patient_initial_pitch_deg() -> float:
	match mode_id:
		MODE_BED:
			return 36.0 # Semi-reclined adult male gripping the ICU bedrails tightly!
		MODE_WHEELCHAIR:
			return -12.0 # Gripping wheelchair armrests leaning forward!
		MODE_SKATEBOARD:
			return 14.0 # Crouched surfing the skateboard!
		_:
			return 24.0 # Diving sprint forward!

func _add_box_col(sz: Vector3, pos: Vector3) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = sz
	c.shape = s
	c.position = pos
	add_child(c)

func _add_box(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	add_child(mi)

func _add_cyl(rt: float, rb: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	add_child(mi)

func _add_wheel(r: float, width: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = width
	mi.mesh = m
	mi.position = pos
	mi.rotation = Vector3(0, 0, PI * 0.5)
	mi.material_override = mat
	add_child(mi)
