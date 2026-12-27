class_name RagdollPatient
extends Node3D

signal body_impacted(zone_id: String, severity: int, impact_speed: float, world_pos: Vector3)
signal vehicle_grip_broken(impact_speed: float, world_pos: Vector3)

const OUTFIT_ELEMENTARY := 0
const OUTFIT_HIGHSCHOOL := 1
const OUTFIT_OFFICE := 2
const OUTFIT_ELDER := 3

const CHAR_NAMES := ["小学生", "高中生", "社畜", "老头"]
const CHAR_SCALES := [0.78, 0.92, 0.95, 0.89]
const CHAR_MASS_MULTS := [0.76, 0.92, 1.0, 0.88]

const ZONE_NAMES := {
	"head": "头颅",
	"neck": "颈椎",
	"chest": "肋骨胸腔",
	"pelvis": "脊柱骨盆",
	"arm_l": "左臂",
	"arm_r": "右臂",
	"leg_l": "左腿",
	"leg_r": "右腿",
}

var outfit_id: int = OUTFIT_OFFICE
var parts: Dictionary = {} # part_name -> RigidBody3D
var part_to_zone: Dictionary = {} # part_name -> zone_id
var joints: Array[Dictionary] = []
var _prev_vel: Dictionary = {}
var _prev_head_ang: Vector3 = Vector3.ZERO
var _zone_cooldown: Dictionary = {}
var _zone_damage_level: Dictionary = {} # 0=ok, 1=bruise, 2=crack, 3=fracture

# Real High-Poly Skinned 3D Adult Male (CesiumMan / Mixamo Soldier) driven by our 120Hz Jolt Ragdoll!
var _skin_root: Node3D = null
var _skeleton: Skeleton3D = null
var _skin_meshes: Array[MeshInstance3D] = []
var _skin_orig_mats: Array[Material] = []
var _bone_bindings: Array[Dictionary] = [] # {bone_idx, part_name, offset_in_part}

# Realistic 2-Piece Anatomical 3D X-Ray Bones (surface cracks on 骨裂, physically snap & bend apart on 严重骨折!)
var _xray_bones: Dictionary = {} # zone_id -> Array[Dictionary {upper, lower, crack_ring, splinters, meshes}]
var _xray_active: bool = false
var _xray_highlight_zone: String = ""
var _xray_highlight_sev: int = 2
var _xray_anim_t: float = 0.0

var _active_physics: bool = false
var _launch_grace_timer: float = 0.0
var _grip_joints: Array[Generic6DOFJoint3D] = []
var gripping_vehicle: bool = false
var _grip_vehicle_ref: RigidBody3D = null
var _grip_vehicle_prev_vel: Vector3 = Vector3.ZERO
var _grip_time: float = 0.0

var max_joint_drift_recorded: float = 0.0

func _ready() -> void:
	for z in ZONE_NAMES.keys():
		_zone_damage_level[z] = 0
		_zone_cooldown[z] = 0.0
		_xray_bones[z] = []

func build_character(p_outfit: int = OUTFIT_OFFICE) -> void:
	outfit_id = clampi(p_outfit, 0, 3)
	var sc: float = CHAR_SCALES[outfit_id]
	var mm: float = CHAR_MASS_MULTS[outfit_id]
	release_vehicle_grip(Vector3.ZERO, false)
	if is_instance_valid(_skin_root):
		_skin_root.queue_free()
		_skin_root = null
	for c in get_children():
		c.queue_free()
	parts.clear()
	part_to_zone.clear()
	joints.clear()
	_prev_vel.clear()
	_skin_meshes.clear()
	_skin_orig_mats.clear()
	_bone_bindings.clear()
	for z in ZONE_NAMES.keys():
		_zone_damage_level[z] = 0
		_zone_cooldown[z] = 0.0
		_xray_bones[z] = []
	max_joint_drift_recorded = 0.0

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = 0.11
	phys_mat.bounce = 0.24

	# === 1. BUILD ROCK-SOLID 12-SEGMENT JOLT PHYSICS RAGDOLL DRIVER (scaled to character age/build!) ===
	var pelvis := _make_part("pelvis", "pelvis", Vector3(0, 0.95 * sc, 0), 13.0 * mm, _capsule_shape(0.135 * sc, 0.30 * sc), Vector3(0, 0, PI * 0.5), phys_mat)
	var chest := _make_part("chest", "chest", Vector3(0, 1.26 * sc, 0), 18.0 * mm, _capsule_shape(0.16 * sc, 0.44 * sc), Vector3.ZERO, phys_mat)
	var head := _make_part("head", "head", Vector3(0, 1.61 * sc, 0), 5.5 * mm, _sphere_shape(0.125 * sc), Vector3.ZERO, phys_mat)

	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		_make_part("upper_arm_" + s, "arm_" + s, Vector3(side * 0.25 * sc, 1.27 * sc, 0), 2.5 * mm, _capsule_shape(0.055 * sc, 0.28 * sc), Vector3.ZERO, phys_mat)
		_make_part("forearm_" + s, "arm_" + s, Vector3(side * 0.25 * sc, 0.98 * sc, 0), 2.0 * mm, _capsule_shape(0.048 * sc, 0.28 * sc), Vector3.ZERO, phys_mat)
		_make_part("thigh_" + s, "leg_" + s, Vector3(side * 0.105 * sc, 0.69 * sc, 0), 7.5 * mm, _capsule_shape(0.078 * sc, 0.42 * sc), Vector3.ZERO, phys_mat)
		_make_part("shin_" + s, "leg_" + s, Vector3(side * 0.105 * sc, 0.26 * sc, 0), 4.5 * mm, _capsule_shape(0.062 * sc, 0.44 * sc), Vector3.ZERO, phys_mat)

	# Connect ALL joints with locked linear axes -> ZERO limb separation!
	_connect_joint(pelvis, chest, Vector3(0, 1.05 * sc, 0), Vector3(-26, -24, -20), Vector3(32, 24, 20))
	_connect_joint(chest, head, Vector3(0, 1.47 * sc, 0), Vector3(-34, -40, -25), Vector3(34, 40, 25))
	_connect_joint(chest, parts["upper_arm_l"], Vector3(-0.23 * sc, 1.40 * sc, 0), Vector3(-110, -45, -25), Vector3(75, 45, 80))
	_connect_joint(chest, parts["upper_arm_r"], Vector3(0.23 * sc, 1.40 * sc, 0), Vector3(-110, -45, -80), Vector3(75, 45, 25))
	_connect_joint(parts["upper_arm_l"], parts["forearm_l"], Vector3(-0.25 * sc, 1.13 * sc, 0), Vector3(-125, -10, -10), Vector3(5, 10, 10))
	_connect_joint(parts["upper_arm_r"], parts["forearm_r"], Vector3(0.25 * sc, 1.13 * sc, 0), Vector3(-125, -10, -10), Vector3(5, 10, 10))
	_connect_joint(pelvis, parts["thigh_l"], Vector3(-0.105 * sc, 0.89 * sc, 0), Vector3(-90, -25, -15), Vector3(35, 25, 35))
	_connect_joint(pelvis, parts["thigh_r"], Vector3(0.105 * sc, 0.89 * sc, 0), Vector3(-90, -25, -35), Vector3(35, 25, 15))
	_connect_joint(parts["thigh_l"], parts["shin_l"], Vector3(-0.105 * sc, 0.48 * sc, 0), Vector3(-4, -8, -8), Vector3(122, 8, 8))
	_connect_joint(parts["thigh_r"], parts["shin_r"], Vector3(0.105 * sc, 0.48 * sc, 0), Vector3(-4, -8, -8), Vector3(122, 8, 8))

	# === 2. ATTACH REALISTIC 2-PIECE SNAPPING 3D ANATOMICAL X-RAY BONES ===
	_add_snapping_bone(head, "head", 0.085 * sc, 0.17 * sc, Vector3(0, 0.01 * sc, 0), true)
	_add_snapping_bone(chest, "neck", 0.036 * sc, 0.14 * sc, Vector3(0, 0.22 * sc, 0), false)
	_add_snapping_bone(chest, "chest", 0.044 * sc, 0.34 * sc, Vector3(0, 0.01 * sc, 0.02 * sc), false)
	_add_snapping_bone(pelvis, "pelvis", 0.055 * sc, 0.24 * sc, Vector3.ZERO, false, Vector3(0, 0, PI * 0.5))
	for s in ["l", "r"]:
		_add_snapping_bone(parts["upper_arm_" + s], "arm_" + s, 0.024 * sc, 0.24 * sc, Vector3.ZERO, false)
		_add_snapping_bone(parts["forearm_" + s], "arm_" + s, 0.020 * sc, 0.24 * sc, Vector3.ZERO, false)
		_add_snapping_bone(parts["thigh_" + s], "leg_" + s, 0.030 * sc, 0.36 * sc, Vector3.ZERO, false)
		_add_snapping_bone(parts["shin_" + s], "leg_" + s, 0.024 * sc, 0.36 * sc, Vector3(0, 0.02 * sc, 0), false)

	# === 3. ATTACH REAL HIGH-POLY SKINNED 3D CHARACTER + DISTINCT IDENTITY ACCESSORIES ===
	_build_highpoly_skinned_visual()
	_attach_character_accessories(sc)
	set_physics_active(false)

func _build_highpoly_skinned_visual() -> void:
	# Genuine 7.6 MB AAA High-Poly Realistic Human (hero_male.glb: sculpted face, eyes, hair, clothes!)
	# Styled into 4 hilarious distinct identities: 小学生 / 高中生 / 社畜 / 老头!
	_skin_root = Node3D.new()
	_skin_root.name = "HighPolySkinRoot"
	add_child(_skin_root)

	var sc: float = CHAR_SCALES[outfit_id]
	var char_inst := AssetLibrary.spawn_model("hero_male", 0.94 * sc)
	if not char_inst:
		return
	# Native glTF character faces +Z; rotate PI around Y so character faces -Z (out ICU window) and Left/Right match ragdoll!
	char_inst.rotation.y = PI
	_skin_root.add_child(char_inst)

	var ap := AssetLibrary.find_anim_player(char_inst)
	if ap:
		ap.stop()

	_skeleton = _find_skeleton(char_inst)
	_collect_skin_meshes(char_inst)

	# Dress each of the 4 identities distinctly while keeping realistic PBR skin, eyes & face!
	var top_mat: Material = null
	var bot_mat: Material = null
	var hair_mat: Material = null
	var shoe_mat: Material = null
	match outfit_id:
		OUTFIT_ELEMENTARY:
			# 小学生: Bright sky-blue & white primary school uniform + navy pants + bright sneakers!
			top_mat = MaterialLibrary.get_mat("kid_top", Color(0.24, 0.62, 0.96), 0.78)
			bot_mat = MaterialLibrary.get_mat("kid_bot", Color(0.14, 0.22, 0.44), 0.82)
			shoe_mat = MaterialLibrary.get_mat("kid_shoe", Color(0.96, 0.32, 0.22), 0.65)
		OUTFIT_HIGHSCHOOL:
			# 高中生: Classic Chinese blue-white wide high-school tracksuit!
			top_mat = MaterialLibrary.get_hospital_gown_mat() # Crisp iconic blue-white sporty stripes!
			bot_mat = MaterialLibrary.get_mat("hs_bot", Color(0.12, 0.26, 0.56), 0.82)
			shoe_mat = MaterialLibrary.get_mat("hs_shoe", Color(0.95, 0.96, 0.98), 0.65)
		OUTFIT_OFFICE:
			# 社畜: Crisp white dress shirt + charcoal office trousers + black leather shoes!
			top_mat = MaterialLibrary.get_mat("off_top", Color(0.94, 0.96, 0.98), 0.68)
			bot_mat = MaterialLibrary.get_mat("off_bot", Color(0.16, 0.18, 0.22), 0.78)
			shoe_mat = MaterialLibrary.get_mat("off_shoe", Color(0.08, 0.08, 0.10), 0.32, 0.15)
		OUTFIT_ELDER:
			# 老头: Silver-white hair + warm grandpa beige cardigan/vest + khaki slacks!
			top_mat = MaterialLibrary.get_mat("old_top", Color(0.68, 0.60, 0.46), 0.88)
			bot_mat = MaterialLibrary.get_mat("old_bot", Color(0.32, 0.30, 0.26), 0.86)
			hair_mat = MaterialLibrary.get_mat("old_hair", Color(0.86, 0.87, 0.90), 0.72)
			shoe_mat = MaterialLibrary.get_mat("old_shoe", Color(0.22, 0.20, 0.18), 0.85)

	for i in range(_skin_meshes.size()):
		var mi := _skin_meshes[i]
		var mn := mi.name.to_lower()
		if "outfit_top" in mn and top_mat:
			mi.material_override = top_mat
			_skin_orig_mats[i] = top_mat
		elif "outfit_bottom" in mn and bot_mat:
			mi.material_override = bot_mat
			_skin_orig_mats[i] = bot_mat
		elif "hair" in mn and hair_mat:
			mi.material_override = hair_mat
			_skin_orig_mats[i] = hair_mat
		elif "footwear" in mn and shoe_mat:
			mi.material_override = shoe_mat
			_skin_orig_mats[i] = shoe_mat

	if _skeleton:
		var map_dict := {
			"Hips": "pelvis",
			"Spine": "chest",
			"Spine1": "chest",
			"Spine2": "chest",
			"Neck": "head",
			"Head": "head",
			"LeftShoulder": "chest",
			"LeftArm": "upper_arm_l",
			"LeftForeArm": "forearm_l",
			"LeftHand": "forearm_l",
			"RightShoulder": "chest",
			"RightArm": "upper_arm_r",
			"RightForeArm": "forearm_r",
			"RightHand": "forearm_r",
			"LeftUpLeg": "thigh_l",
			"LeftLeg": "shin_l",
			"LeftFoot": "shin_l",
			"RightUpLeg": "thigh_r",
			"RightLeg": "shin_r",
			"RightFoot": "shin_r",
		}
		var skel_local_xf := _get_relative_transform(_skeleton, self)
		for bi in range(_skeleton.get_bone_count()):
			var bname := _skeleton.get_bone_name(bi)
			if map_dict.has(bname):
				var pname: String = map_dict[bname]
				var part_xf := (parts[pname] as RigidBody3D).transform
				var bone_pose_in_root := skel_local_xf * _skeleton.get_bone_global_pose(bi)
				var offset_in_part := part_xf.affine_inverse() * bone_pose_in_root
				_bone_bindings.append({
					"bone_idx": bi,
					"part_name": pname,
					"offset": offset_in_part,
				})

func _attach_character_accessories(sc: float) -> void:
	var chest_rb: RigidBody3D = parts["chest"]
	var head_rb: RigidBody3D = parts["head"]
	var rarm_rb: RigidBody3D = parts["forearm_r"]

	if outfit_id == OUTFIT_ELEMENTARY:
		# 小学生: Oversized yellow school backpack + bright red Young Pioneer scarf (红领巾) + yellow cap!
		var bag_y := MaterialLibrary.get_mat("kid_bag_y", Color(0.98, 0.78, 0.14), 0.65)
		var bag_b := MaterialLibrary.get_mat("kid_bag_b", Color(0.16, 0.46, 0.88), 0.68)
		var red_scarf := MaterialLibrary.get_mat("red_scarf", Color(0.94, 0.12, 0.10), 0.72)
		_add_acc_box(chest_rb, Vector3(0.32, 0.36, 0.18) * sc, Vector3(0, 0.02, 0.18) * sc, bag_y)
		_add_acc_box(chest_rb, Vector3(0.28, 0.14, 0.05) * sc, Vector3(0, -0.05, 0.28) * sc, bag_b)
		# Red scarf around collar + hanging front V-knot
		_add_acc_box(chest_rb, Vector3(0.24, 0.05, 0.18) * sc, Vector3(0, 0.19, 0.0) * sc, red_scarf)
		_add_acc_box(chest_rb, Vector3(0.08, 0.24, 0.03) * sc, Vector3(0, 0.07, -0.14) * sc, red_scarf)
		# Iconic little yellow safety cap (小黄帽) on head!
		_add_acc_cyl(head_rb, 0.12 * sc, 0.135 * sc, 0.08 * sc, Vector3(0, 0.11, 0.0) * sc, bag_y)
		_add_acc_box(head_rb, Vector3(0.15, 0.02, 0.10) * sc, Vector3(0, 0.08, -0.12) * sc, bag_y)
	elif outfit_id == OUTFIT_HIGHSCHOOL:
		# 高中生: Heavy black backpack stuffed with 《五年高考三年模拟》 white/purple study books!
		var hs_bag := MaterialLibrary.get_mat("hs_bag", Color(0.14, 0.16, 0.20), 0.75)
		var book_p := MaterialLibrary.get_mat("book_53", Color(0.58, 0.24, 0.82), 0.62)
		var paper_w := MaterialLibrary.get_mat("paper_w", Color(0.97, 0.97, 0.94), 0.80)
		_add_acc_box(chest_rb, Vector3(0.34, 0.40, 0.20) * sc, Vector3(0, 0.0, 0.19) * sc, hs_bag)
		_add_acc_box(chest_rb, Vector3(0.22, 0.16, 0.06) * sc, Vector3(0.04, 0.22, 0.18) * sc, book_p)
		_add_acc_box(chest_rb, Vector3(0.20, 0.14, 0.04) * sc, Vector3(-0.04, 0.21, 0.21) * sc, paper_w)
		# Black-rimmed studious glasses
		var gl_m := MaterialLibrary.get_mat("blk_glasses", Color(0.08, 0.08, 0.10), 0.25, 0.4)
		_add_acc_box(head_rb, Vector3(0.17, 0.04, 0.03) * sc, Vector3(0, 0.03, -0.115) * sc, gl_m)
	elif outfit_id == OUTFIT_OFFICE:
		# 社畜: Bright red necktie + work ID lanyard + black leather briefcase clutched on right hand!
		var tie_m := MaterialLibrary.get_mat("off_tie", Color(0.88, 0.12, 0.14), 0.45)
		var badge_m := MaterialLibrary.get_mat("off_badge", Color(0.20, 0.62, 0.96), 0.35)
		var case_m := MaterialLibrary.get_mat("off_case", Color(0.12, 0.10, 0.09), 0.38, 0.22)
		var gold_m := MaterialLibrary.get_mat("off_gold", Color(0.92, 0.78, 0.26), 0.22, 0.85)
		_add_acc_box(chest_rb, Vector3(0.055, 0.30, 0.025) * sc, Vector3(0, 0.04, -0.145) * sc, tie_m)
		_add_acc_box(chest_rb, Vector3(0.08, 0.10, 0.015) * sc, Vector3(-0.08, 0.05, -0.145) * sc, badge_m)
		# Black leather briefcase attached to right forearm!
		_add_acc_box(rarm_rb, Vector3(0.10, 0.28, 0.38) * sc, Vector3(0.09, -0.14, -0.02) * sc, case_m)
		_add_acc_box(rarm_rb, Vector3(0.11, 0.04, 0.06) * sc, Vector3(0.09, -0.02, -0.02) * sc, gold_m)
	else:
		# 老头: Silver-white mustache, bushy white eyebrows, gold reading glasses + retro bamboo fan on back!
		var w_hair := MaterialLibrary.get_mat("old_hair", Color(0.88, 0.89, 0.92), 0.72)
		var gold_f := MaterialLibrary.get_mat("old_glass", Color(0.88, 0.74, 0.32), 0.22, 0.85)
		var cane_m := MaterialLibrary.get_mat("old_cane", Color(0.46, 0.26, 0.12), 0.65)
		_add_acc_box(head_rb, Vector3(0.10, 0.032, 0.035) * sc, Vector3(0, -0.035, -0.12) * sc, w_hair) # Mustache!
		_add_acc_box(head_rb, Vector3(0.13, 0.022, 0.025) * sc, Vector3(0, 0.055, -0.118) * sc, w_hair) # Eyebrows!
		_add_acc_box(head_rb, Vector3(0.16, 0.036, 0.028) * sc, Vector3(0, 0.025, -0.122) * sc, gold_f) # Gold reading glasses!
		# Retro wooden walking cane hooked on right forearm!
		_add_acc_cyl(rarm_rb, 0.018 * sc, 0.018 * sc, 0.78 * sc, Vector3(0.06, -0.22, -0.08) * sc, cane_m)

func _add_acc_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new(); m.size = sz
	mi.mesh = m; mi.position = pos; mi.material_override = mat
	parent.add_child(mi)
	_skin_meshes.append(mi)
	_skin_orig_mats.append(mat)

func _add_acc_cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new(); m.top_radius = rt; m.bottom_radius = rb; m.height = h
	mi.mesh = m; mi.position = pos; mi.material_override = mat
	parent.add_child(mi)
	_skin_meshes.append(mi)
	_skin_orig_mats.append(mat)

func _get_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null

func _collect_skin_meshes(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		_skin_meshes.append(mi)
		_skin_orig_mats.append(mi.material_override)
	for c in n.get_children():
		_collect_skin_meshes(c)

func _add_snapping_bone(parent: Node3D, zone_id: String, radius: float, total_len: float, pos: Vector3, is_skull: bool, rot: Vector3 = Vector3.ZERO) -> void:
	# Real 2-piece anatomical 3D bone that shows dark jagged surface crack on 骨裂 and physically SNAPS IN HALF on 严重骨折!
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation = rot
	holder.visible = false
	parent.add_child(holder)

	var bone_meshes: Array[MeshInstance3D] = []
	var upper := Node3D.new()
	var lower := Node3D.new()
	holder.add_child(upper)
	holder.add_child(lower)

	var bmat := MaterialLibrary.get_xray_bone_mat(0)
	if is_skull:
		# Upper cranium + lower jaw halves!
		var sm1 := MeshInstance3D.new()
		var s1 := SphereMesh.new(); s1.radius = radius; s1.height = radius * 1.9
		sm1.mesh = s1; sm1.position = Vector3(0, 0.02, 0); sm1.material_override = bmat
		sm1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		upper.add_child(sm1); bone_meshes.append(sm1)
		var sm2 := MeshInstance3D.new()
		var s2 := BoxMesh.new(); s2.size = Vector3(radius * 1.2, radius * 0.7, radius * 1.1)
		sm2.mesh = s2; sm2.position = Vector3(0, -0.055, -0.01); sm2.material_override = bmat
		sm2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lower.add_child(sm2); bone_meshes.append(sm2)
	else:
		var half_len := total_len * 0.48
		# Upper shaft + epiphysis joint knob
		var m_up := MeshInstance3D.new()
		var c1 := CylinderMesh.new(); c1.top_radius = radius * 1.25; c1.bottom_radius = radius * 0.88; c1.height = half_len
		m_up.mesh = c1; m_up.position = Vector3(0, half_len * 0.52, 0); m_up.material_override = bmat
		m_up.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		upper.add_child(m_up); bone_meshes.append(m_up)
		# Lower shaft + epiphysis joint knob
		var m_lo := MeshInstance3D.new()
		var c2 := CylinderMesh.new(); c2.top_radius = radius * 0.88; c2.bottom_radius = radius * 1.25; c2.height = half_len
		m_lo.mesh = c2; m_lo.position = Vector3(0, -half_len * 0.52, 0); m_lo.material_override = bmat
		m_lo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lower.add_child(m_lo); bone_meshes.append(m_lo)
		# Add rib bars on chest for unmistakable ribcage anatomy!
		if zone_id == "chest":
			for ry: float in [-0.10, -0.03, 0.04, 0.11]:
				var rib := MeshInstance3D.new()
				var rm := BoxMesh.new(); rm.size = Vector3(0.24, 0.024, 0.12)
				rib.mesh = rm; rib.position = Vector3(0, ry, -0.02); rib.material_override = bmat
				rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				(upper if ry >= 0.0 else lower).add_child(rib); bone_meshes.append(rib)

	# Dark-black jagged fracture crack seam RIGHT ON THE BONE SURFACE (visible on 骨裂 & 严重骨折!)
	var crack_seam := Node3D.new()
	crack_seam.visible = false
	holder.add_child(crack_seam)
	var seam_mat := MaterialLibrary.get_mat("bone_crack_seam", Color(0.05, 0.01, 0.01), 0.2)
	seam_mat.no_depth_test = true
	seam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seam_mat.render_priority = 15
	var glow_mat := MaterialLibrary.get_mat("bone_crack_glow", Color(1.0, 0.96, 0.72), 0.1, 0.0, Color(1.0, 0.92, 0.65), 3.0)
	glow_mat.no_depth_test = true
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.render_priority = 14
	for ci in range(4):
		var a := float(ci) * PI * 0.5 + 0.3
		var zigzag := MeshInstance3D.new()
		var zm := BoxMesh.new(); zm.size = Vector3(radius * 2.45, 0.014, 0.016)
		zigzag.mesh = zm
		zigzag.position = Vector3(0, 0.008 if ci % 2 == 0 else -0.008, 0)
		zigzag.rotation = Vector3(0.25 if ci % 2 == 0 else -0.25, a, 0.35 if ci % 2 == 0 else -0.35)
		zigzag.material_override = seam_mat
		zigzag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crack_seam.add_child(zigzag)
	var gband := MeshInstance3D.new()
	var gm := CylinderMesh.new(); gm.top_radius = radius * 1.06; gm.bottom_radius = radius * 1.06; gm.height = 0.022
	gband.mesh = gm; gband.material_override = glow_mat; gband.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crack_seam.add_child(gband)

	# Tiny white bone chips flaking right along the break seam!
	var splinters: Array[Dictionary] = []
	for si in range(6):
		var sp := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(0.028, 0.014, 0.014)
		sp.mesh = sm; sp.material_override = glow_mat; sp.visible = false
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(sp)
		var ang := float(si) / 6.0 * TAU
		splinters.append({"mesh": sp, "dir": Vector3(cos(ang), randf_range(-0.4, 0.4), sin(ang)).normalized()})

	_xray_bones[zone_id].append({
		"holder": holder,
		"upper": upper,
		"lower": lower,
		"crack_seam": crack_seam,
		"splinters": splinters,
		"meshes": bone_meshes,
	})

func _make_part(p_name: String, zone_id: String, pos: Vector3, mass_kg: float, shape: Shape3D, shape_rot: Vector3, phys_mat: PhysicsMaterial) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = p_name
	rb.position = pos
	rb.mass = mass_kg
	rb.collision_layer = 2
	rb.collision_mask = 1 | 4
	rb.continuous_cd = true
	rb.contact_monitor = true
	rb.max_contacts_reported = 4
	rb.linear_damp = 0.032
	rb.angular_damp = 0.22
	rb.can_sleep = false
	rb.physics_material_override = phys_mat

	var col := CollisionShape3D.new()
	col.shape = shape
	col.rotation = shape_rot
	rb.add_child(col)

	add_child(rb)
	parts[p_name] = rb
	part_to_zone[p_name] = zone_id
	_prev_vel[p_name] = Vector3.ZERO
	return rb

func _capsule_shape(r: float, h: float) -> CapsuleShape3D:
	var s := CapsuleShape3D.new()
	s.radius = r
	s.height = h
	return s

func _sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s

func _connect_joint(a: RigidBody3D, b: RigidBody3D, anchor_local_to_root: Vector3, deg_min: Vector3, deg_max: Vector3) -> void:
	var j := Generic6DOFJoint3D.new()
	j.position = anchor_local_to_root
	add_child(j)
	j.node_a = a.get_path()
	j.node_b = b.get_path()
	j.exclude_nodes_from_collision = true

	j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	j.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	j.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	j.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	j.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	j.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	j.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	j.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)

	j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, deg_to_rad(deg_min.x))
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(deg_max.x))
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, deg_to_rad(deg_min.y))
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(deg_max.y))
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, deg_to_rad(deg_min.z))
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(deg_max.z))

	joints.append({
		"joint": j,
		"a": a,
		"b": b,
		"local_a": anchor_local_to_root - a.position,
		"local_b": anchor_local_to_root - b.position,
	})

func set_physics_active(active: bool) -> void:
	_active_physics = active
	for pname in parts.keys():
		var rb: RigidBody3D = parts[pname]
		rb.freeze = not active
		if active:
			rb.sleeping = false
			_prev_vel[pname] = rb.linear_velocity
	if active:
		_launch_grace_timer = 0.25

func attach_grip_to_vehicle(veh: RigidBody3D) -> void:
	release_vehicle_grip(Vector3.ZERO, false)
	if not is_instance_valid(veh):
		return
	gripping_vehicle = true
	_grip_vehicle_ref = veh
	_grip_vehicle_prev_vel = veh.linear_velocity
	_grip_time = 0.0

	for pname in ["pelvis", "forearm_l", "forearm_r"]:
		if not parts.has(pname):
			continue
		var rb: RigidBody3D = parts[pname]
		var j := Generic6DOFJoint3D.new()
		get_parent().add_child(j)
		j.global_position = rb.global_position
		j.node_a = veh.get_path()
		j.node_b = rb.get_path()
		j.exclude_nodes_from_collision = true
		j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		j.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
		j.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		j.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		j.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		j.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		j.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
		j.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
		var ang_lim := deg_to_rad(14.0) if pname == "pelvis" else deg_to_rad(25.0)
		j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		j.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -ang_lim)
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ang_lim)
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -ang_lim)
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ang_lim)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -ang_lim)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ang_lim)
		_grip_joints.append(j)

func release_vehicle_grip(eject_boost: Vector3 = Vector3.ZERO, emit_sig: bool = true, shock_spd: float = 10.0) -> void:
	for j in _grip_joints:
		if is_instance_valid(j):
			j.queue_free()
	_grip_joints.clear()
	var was_gripping := gripping_vehicle
	gripping_vehicle = false
	_grip_vehicle_ref = null
	if was_gripping and eject_boost.length_squared() > 0.01:
		apply_instant_velocity_bump(eject_boost)
	if was_gripping and emit_sig:
		vehicle_grip_broken.emit(shock_spd, get_center_pos())

func apply_launch_velocity(vel: Vector3, ang_vel: Vector3 = Vector3.ZERO) -> void:
	set_physics_active(true)
	for pname in parts.keys():
		var rb: RigidBody3D = parts[pname]
		rb.linear_velocity = vel
		rb.angular_velocity = ang_vel
		_prev_vel[pname] = vel

func apply_gentle_nudge(force_vec: Vector3) -> void:
	if not _active_physics:
		return
	for pname in ["pelvis", "chest"]:
		if parts.has(pname):
			(parts[pname] as RigidBody3D).apply_central_force(force_vec)

func apply_instant_velocity_bump(delta_v: Vector3) -> void:
	if not _active_physics:
		return
	for pname in parts.keys():
		var rb: RigidBody3D = parts[pname]
		rb.linear_velocity += delta_v
		_prev_vel[pname] = rb.linear_velocity

func stick_arrow_to_nearest_part(arrow_node: Node3D, hit_pos: Vector3) -> RigidBody3D:
	var best_rb: RigidBody3D = get_pelvis()
	var best_d := INF
	for pname in parts.keys():
		var rb: RigidBody3D = parts[pname]
		var d := rb.global_position.distance_squared_to(hit_pos)
		if d < best_d:
			best_d = d
			best_rb = rb
	if best_rb:
		var world_xf := arrow_node.global_transform
		if arrow_node.get_parent():
			arrow_node.get_parent().remove_child(arrow_node)
		best_rb.add_child(arrow_node)
		arrow_node.global_transform = world_xf
	return best_rb

func teleport_all_parts(target_center: Vector3, new_vel: Vector3) -> void:
	var cur := get_center_pos()
	var delta_shift := target_center - cur
	for pname in parts.keys():
		var rb: RigidBody3D = parts[pname]
		rb.global_position += delta_shift
		rb.linear_velocity = new_vel
		_prev_vel[pname] = new_vel

func get_pelvis() -> RigidBody3D:
	return parts.get("pelvis", null)

func get_center_pos() -> Vector3:
	var p := get_pelvis()
	return p.global_position if p else global_position

func get_speed() -> float:
	var p := get_pelvis()
	return p.linear_velocity.length() if p else 0.0

func get_zone_world_pos(zone_id: String) -> Vector3:
	if zone_id == "neck" and parts.has("chest") and parts.has("head"):
		return ((parts["chest"] as RigidBody3D).global_position + (parts["head"] as RigidBody3D).global_position) * 0.5
	for pname in part_to_zone.keys():
		if part_to_zone[pname] == zone_id and parts.has(pname):
			return (parts[pname] as RigidBody3D).global_position
	return get_center_pos()

func set_xray_mode(enabled: bool, highlight_zone: String = "", highlight_severity: int = 2) -> void:
	_xray_active = enabled
	_xray_highlight_zone = highlight_zone
	_xray_highlight_sev = highlight_severity
	_xray_anim_t = 0.0

	var xray_body := MaterialLibrary.get_xray_body_mat()
	for i in range(_skin_meshes.size()):
		if is_instance_valid(_skin_meshes[i]):
			_skin_meshes[i].material_override = xray_body if enabled else _skin_orig_mats[i]

	for z in _xray_bones.keys():
		var bone_state := 0
		if z == highlight_zone:
			bone_state = 2 if highlight_severity >= 3 else 1
		elif _zone_damage_level.get(z, 0) >= 3:
			bone_state = 2
		elif _zone_damage_level.get(z, 0) == 2:
			bone_state = 1
		var bmat := MaterialLibrary.get_xray_bone_mat(bone_state)
		for bd in _xray_bones[z]:
			var holder: Node3D = bd["holder"]
			if not is_instance_valid(holder):
				continue
			holder.visible = enabled
			for mi in bd["meshes"]:
				(mi as MeshInstance3D).material_override = bmat
			# Show surface crack seam whenever bone is cracked or fractured!
			var show_crack := enabled and bone_state >= 1
			(bd["crack_seam"] as Node3D).visible = show_crack
			# Reset snap angle for smooth animated bending during closeup!
			var up_n: Node3D = bd["upper"]
			var lo_n: Node3D = bd["lower"]
			if bone_state >= 2 and z != highlight_zone:
				# Previously broken bones stay visibly snapped!
				up_n.rotation = Vector3(0, 0, deg_to_rad(18.0))
				lo_n.rotation = Vector3(0, 0, deg_to_rad(-18.0))
				up_n.position = Vector3(0, 0.015, 0)
				lo_n.position = Vector3(0, -0.015, 0)
			else:
				up_n.rotation = Vector3.ZERO; lo_n.rotation = Vector3.ZERO
				up_n.position = Vector3.ZERO; lo_n.position = Vector3.ZERO
			for sp in bd["splinters"]:
				(sp["mesh"] as MeshInstance3D).visible = enabled and z == highlight_zone
				(sp["mesh"] as MeshInstance3D).position = Vector3.ZERO

func _process(delta: float) -> void:
	# 1. Drive the High-Poly 3D Skinned Adult Male Skeleton3D seamlessly from our 12 Jolt RigidBody3Ds!
	if _active_physics and is_instance_valid(_skeleton) and not _bone_bindings.is_empty():
		var skel_inv := _skeleton.global_transform.affine_inverse()
		for b in _bone_bindings:
			var rb: RigidBody3D = parts[b["part_name"]]
			if is_instance_valid(rb):
				var target_world := rb.global_transform * (b["offset"] as Transform3D)
				_skeleton.set_bone_global_pose(b["bone_idx"], skel_inv * target_world)

	# 2. Animate crisp 3D bone surface crack opening & physical bone snapping during snappy 0.46s X-Ray closeup!
	if _xray_active and _xray_highlight_zone != "" and _xray_bones.has(_xray_highlight_zone):
		var real_dt := delta / maxf(Engine.time_scale, 0.12)
		_xray_anim_t = minf(_xray_anim_t + real_dt * 4.8, 1.0)
		var snap_ease := smoothstep(0.0, 0.50, _xray_anim_t)
		for bd in _xray_bones[_xray_highlight_zone]:
			var seam: Node3D = bd["crack_seam"]
			if is_instance_valid(seam):
				var sc := lerpf(0.2, 1.15, snap_ease)
				seam.scale = Vector3(sc, sc, sc)
			# Physically snap & bend the two bone halves apart at the fracture plane!
			var max_deg := 24.0 if _xray_highlight_sev >= 3 else 7.5
			var max_gap := 0.024 if _xray_highlight_sev >= 3 else 0.005
			var up_n: Node3D = bd["upper"]
			var lo_n: Node3D = bd["lower"]
			up_n.rotation = Vector3(0, 0, deg_to_rad(max_deg * snap_ease))
			lo_n.rotation = Vector3(0, 0, deg_to_rad(-max_deg * snap_ease))
			up_n.position = Vector3(0, max_gap * snap_ease, 0)
			lo_n.position = Vector3(0, -max_gap * snap_ease, 0)
			# Subtle slow-mo bone chips flaking right along the crack!
			for sp in bd["splinters"]:
				var sm: MeshInstance3D = sp["mesh"]
				if is_instance_valid(sm):
					sm.position = (sp["dir"] as Vector3) * (0.14 * _xray_anim_t)
					sm.rotate_x(real_dt * 4.0)

func _physics_process(delta: float) -> void:
	if not _active_physics:
		return

	if _launch_grace_timer > 0.0:
		_launch_grace_timer -= delta

	for z in _zone_cooldown.keys():
		if _zone_cooldown[z] > 0.0:
			_zone_cooldown[z] = maxf(0.0, _zone_cooldown[z] - delta)

	# Check vehicle grip release on solid crash or violent flip
	if gripping_vehicle and is_instance_valid(_grip_vehicle_ref):
		_grip_time += delta
		var v_now := _grip_vehicle_ref.linear_velocity
		var v_dv := (v_now - _grip_vehicle_prev_vel).length()
		_grip_vehicle_prev_vel = v_now
		var up_dot := _grip_vehicle_ref.global_basis.y.dot(Vector3.UP)
		if _grip_time > 0.55 and (v_dv >= 6.8 or up_dot < 0.15):
			var eject := Vector3(randf_range(-2.0, 2.0), 4.8, 0.0) + v_now.normalized() * 3.5
			release_vehicle_grip(eject, true, maxf(v_dv, 9.0))

	# 1. Velocity safety clamp + frequent juicy fracture detection + cervical spine whiplash!
	for pname in parts.keys():
		var rb: RigidBody3D = parts[pname]
		var spd := rb.linear_velocity.length()
		if spd > 45.0:
			rb.linear_velocity = rb.linear_velocity * (45.0 / spd)
		var aspd := rb.angular_velocity.length()
		if aspd > 16.0:
			rb.angular_velocity = rb.angular_velocity * (16.0 / aspd)

		var prev_v: Vector3 = _prev_vel.get(pname, rb.linear_velocity)
		var dv := (rb.linear_velocity - prev_v).length()
		_prev_vel[pname] = rb.linear_velocity

		if _launch_grace_timer <= 0.0 and rb.get_contact_count() > 0 and dv >= 2.4:
			if gripping_vehicle and _grip_time > 0.55 and dv >= 6.5:
				release_vehicle_grip(Vector3(0, 4.5, 0) + rb.linear_velocity.normalized() * 3.0, true, dv)
			var zone: String = part_to_zone[pname]
			if _zone_cooldown[zone] <= 0.0:
				var severity := 1
				if dv >= 8.4:
					severity = 3
				elif dv >= 4.6:
					severity = 3 if (_zone_damage_level[zone] >= 2 and dv >= 5.6) else 2
				_zone_cooldown[zone] = 0.28 if severity == 1 else 0.48
				if severity > _zone_damage_level[zone]:
					_zone_damage_level[zone] = severity
				body_impacted.emit(zone, severity, dv, rb.global_position)

				if (zone == "head" or zone == "chest") and dv >= 4.0 and _zone_cooldown["neck"] <= 0.0:
					var neck_dv := dv * 0.88
					var nsev := 1
					if neck_dv >= 8.0:
						nsev = 3
					elif neck_dv >= 4.4:
						nsev = 3 if (_zone_damage_level["neck"] >= 2 and neck_dv >= 5.2) else 2
					_zone_cooldown["neck"] = 0.45 if nsev == 1 else 0.72
					if nsev > _zone_damage_level["neck"]:
						_zone_damage_level["neck"] = nsev
					body_impacted.emit("neck", nsev, neck_dv, get_zone_world_pos("neck"))

	if _launch_grace_timer <= 0.0 and parts.has("head") and _zone_cooldown["neck"] <= 0.0:
		var head_rb: RigidBody3D = parts["head"]
		var whip := (head_rb.angular_velocity - _prev_head_ang).length()
		_prev_head_ang = head_rb.angular_velocity
		if whip >= 7.5:
			var nsev := 3 if whip >= 13.5 else 2
			_zone_cooldown["neck"] = 0.85
			if nsev > _zone_damage_level["neck"]:
				_zone_damage_level["neck"] = nsev
			body_impacted.emit("neck", nsev, whip, get_zone_world_pos("neck"))

	# 2. Tight Jolt joint integrity watchdog (ZERO limb separation!)
	for jd in joints:
		var a: RigidBody3D = jd["a"]
		var b: RigidBody3D = jd["b"]
		var wa: Vector3 = a.global_transform * (jd["local_a"] as Vector3)
		var wb: Vector3 = b.global_transform * (jd["local_b"] as Vector3)
		var err := wa - wb
		var dist := err.length()
		if dist > 0.025:
			b.global_position += err * 0.85
			b.linear_velocity = b.linear_velocity.lerp(a.linear_velocity, 0.45)
			var wa2: Vector3 = a.global_transform * (jd["local_a"] as Vector3)
			var wb2: Vector3 = b.global_transform * (jd["local_b"] as Vector3)
			dist = wa2.distance_to(wb2)
		if dist > max_joint_drift_recorded:
			max_joint_drift_recorded = dist
