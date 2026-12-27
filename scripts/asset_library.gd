class_name AssetLibrary
extends RefCounted

static var _scene_cache: Dictionary = {}

const MODEL_PATHS := {
	"hydrant": "res://assets/models/polyhaven/fire_hydrant/fire_hydrant_1k.gltf",
	"street_lamp": "res://assets/models/polyhaven/street_lamp_01/street_lamp_01_1k.gltf",
	"barrier": "res://assets/models/polyhaven/concrete_road_barrier/concrete_road_barrier_1k.gltf",
	"wet_sign": "res://assets/models/polyhaven/WetFloorSign_01/WetFloorSign_01_1k.gltf",
	"medical_box": "res://assets/models/polyhaven/medical_box/medical_box_1k.gltf",
	"crate": "res://assets/models/polyhaven/wooden_crate_01/wooden_crate_01_1k.gltf",
	"planter": "res://assets/models/polyhaven/planter_box_01/planter_box_01_1k.gltf",
	"trash_can": "res://assets/models/polyhaven/metal_trash_can/metal_trash_can_1k.gltf",
	# High-Poly AAA Realistic Cars (BMW M4 Competition + 6 diverse street fleet models + trucks!)
	"bmw_m4": "res://assets/models/hd_cars/bmw_m4.glb",
	"fleet_sedan": "res://assets/models/hd_cars/fleet_sedan.glb",
	"fleet_sedan2": "res://assets/models/hd_cars/fleet_sedan2.glb",
	"fleet_suv": "res://assets/models/hd_cars/fleet_suv.glb",
	"fleet_suv2": "res://assets/models/hd_cars/fleet_suv2.glb",
	"fleet_coupe": "res://assets/models/hd_cars/fleet_coupe.glb",
	"fleet_coupe2": "res://assets/models/hd_cars/fleet_coupe2.glb",
	"truck_red": "res://assets/models/kenney_cars/vehicle-truck-red.glb",
	"truck_yellow": "res://assets/models/kenney_cars/vehicle-truck-yellow.glb",
	"truck_green": "res://assets/models/kenney_cars/vehicle-truck-green.glb",
	"truck_purple": "res://assets/models/kenney_cars/vehicle-truck-purple.glb",
	# High-Poly Animated Realistic Human Characters (Ready Player Me Adult Male + Mixamo Soldier + CesiumMan!)
	"hero_male": "res://assets/models/characters/hero_male.glb",
	"char_tackler": "res://assets/models/hd_chars/Soldier.glb",
	"char_civilian": "res://assets/models/hd_chars/CesiumMan.glb",
}

static func spawn_model(key: String, scale_factor: float = 1.0) -> Node3D:
	if not MODEL_PATHS.has(key):
		return null
	var path: String = MODEL_PATHS[key]
	if not _scene_cache.has(key):
		if ResourceLoader.exists(path):
			_scene_cache[key] = load(path)
		else:
			_scene_cache[key] = null
	var packed: PackedScene = _scene_cache[key]
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst:
		inst.scale = Vector3(scale_factor, scale_factor, scale_factor)
	return inst

static func spawn_realistic_car(variant_idx: int) -> Node3D:
	# Spawns a normalized, centered real-world scale high-poly 3D vehicle facing -Z!
	var slot := variant_idx % 8
	var root := Node3D.new()
	if slot == 0 or slot == 4:
		# Ultra-high-poly 11.9MB BMW M4 Competition!
		var m := spawn_model("bmw_m4", 0.232)
		if m:
			m.position = Vector3(0.15, 0.0, 0.14)
			m.rotation.y = PI
			root.add_child(m)
			return root
	elif slot == 7:
		var tkeys := ["truck_red", "truck_yellow", "truck_green", "truck_purple"]
		var m := spawn_model(tkeys[variant_idx % tkeys.size()], 1.44)
		if m:
			m.rotation.y = PI
			root.add_child(m)
			return root
	else:
		var fkeys := ["fleet_sedan", "fleet_suv", "fleet_coupe", "fleet_sedan2", "fleet_suv2", "fleet_coupe2"]
		var m := spawn_model(fkeys[variant_idx % fkeys.size()], 0.88)
		if m:
			m.rotation.y = PI
			root.add_child(m)
			return root
	return root

static func find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var found := find_anim_player(c)
		if found:
			return found
	return null
