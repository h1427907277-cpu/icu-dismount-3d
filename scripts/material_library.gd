class_name MaterialLibrary
extends RefCounted

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _ui_font: SystemFont = null
static var _ui_bold_font: SystemFont = null

static func get_ui_font() -> SystemFont:
	if _ui_font == null:
		_ui_font = SystemFont.new()
		_ui_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Segoe UI", "Arial"])
		_ui_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_ui_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return _ui_font

static func get_ui_bold_font() -> SystemFont:
	if _ui_bold_font == null:
		_ui_bold_font = SystemFont.new()
		_ui_bold_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Segoe UI", "Arial"])
		_ui_bold_font.font_weight = 700
		_ui_bold_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _ui_bold_font

static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[path] = tex
	return tex

static func get_mat(key: String, color: Color, roughness: float = 0.65, metallic: float = 0.0, emission: Color = Color(0, 0, 0), emission_energy: float = 0.0) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	_cache[key] = m
	return m

static func get_car_paint_mat(key: String, color: Color) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.42
	m.roughness = 0.20
	m.clearcoat_enabled = true
	m.clearcoat = 0.92
	m.clearcoat_roughness = 0.08
	_cache[key] = m
	return m

static func get_chrome_mat() -> StandardMaterial3D:
	if _cache.has("chrome"):
		return _cache["chrome"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 0.91, 0.94)
	m.metallic = 0.92
	m.roughness = 0.14
	_cache["chrome"] = m
	return m

static func get_car_glass_mat() -> StandardMaterial3D:
	if _cache.has("car_glass_pbr"):
		return _cache["car_glass_pbr"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.18, 0.26)
	m.metallic = 0.35
	m.roughness = 0.06
	m.clearcoat_enabled = true
	m.clearcoat = 0.95
	m.clearcoat_roughness = 0.04
	_cache["car_glass_pbr"] = m
	return m

static func get_asphalt_mat() -> StandardMaterial3D:
	if _cache.has("asphalt"):
		return _cache["asphalt"]
	# Composite crisp weathered road paint markings directly onto real Poly Haven 1K asphalt photo!
	var base_tex := _load_tex("res://assets/textures/asphalt/albedo.jpg")
	var img: Image = null
	if base_tex:
		img = base_tex.get_image().duplicate()
		if img.is_compressed():
			img.decompress()
		if img.get_width() > 512:
			img.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	else:
		img = Image.create(512, 512, false, Image.FORMAT_RGB8)
		img.fill(Color(0.20, 0.21, 0.23))

	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var u := float(x) / float(w)
			var orig := img.get_pixel(x, y)
			# Slightly deepen asphalt richness so road markings & cars pop cleanly
			var c := Color(orig.r * 0.56, orig.g * 0.58, orig.b * 0.62)
			# Double yellow centerlines (blended slightly with tarmac grain for authentic painted realism!)
			if (u > 0.483 and u < 0.495) or (u > 0.505 and u < 0.517):
				c = c.lerp(Color(0.92, 0.72, 0.14), 0.86)
			# Dashed white lane lines
			elif ((u > 0.244 and u < 0.256) or (u > 0.744 and u < 0.756)) and ((y % 128) < 68):
				c = c.lerp(Color(0.90, 0.91, 0.92), 0.82)
			# Solid white shoulder edge lines
			elif u < 0.032 or u > 0.968:
				c = c.lerp(Color(0.86, 0.87, 0.88), 0.78)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)

	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.88
	m.metallic = 0.02
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var nrm := _load_tex("res://assets/textures/asphalt/normal.jpg")
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 1.25
	var rgh := _load_tex("res://assets/textures/asphalt/roughness.jpg")
	if rgh:
		m.roughness_texture = rgh
	_cache["asphalt"] = m
	return m

static func get_sidewalk_mat() -> StandardMaterial3D:
	if _cache.has("sidewalk"):
		return _cache["sidewalk"]
	var base_tex := _load_tex("res://assets/textures/sidewalk/albedo.jpg")
	var img: Image = null
	if base_tex:
		img = base_tex.get_image().duplicate()
		if img.is_compressed():
			img.decompress()
		if img.get_width() > 512:
			img.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	else:
		img = Image.create(256, 256, false, Image.FORMAT_RGB8)
		img.fill(Color(0.65, 0.64, 0.61))

	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var u := float(x) / float(w)
			var c := img.get_pixel(x, y)
			# Tactile yellow pedestrian strip blended over real concrete tile texture!
			if u > 0.44 and u < 0.56:
				c = c.lerp(Color(0.88, 0.75, 0.20), 0.76)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)

	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.82
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var nrm := _load_tex("res://assets/textures/sidewalk/normal.jpg")
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 1.15
	var rgh := _load_tex("res://assets/textures/sidewalk/roughness.jpg")
	if rgh:
		m.roughness_texture = rgh
	_cache["sidewalk"] = m
	return m

static func get_concrete_mat(key: String = "concrete_pbr", tint: Color = Color(0.88, 0.90, 0.92)) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.85
	var alb := _load_tex("res://assets/textures/concrete/albedo.jpg")
	if alb:
		m.albedo_texture = alb
	var nrm := _load_tex("res://assets/textures/concrete/normal.jpg")
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 1.0
	var rgh := _load_tex("res://assets/textures/concrete/roughness.jpg")
	if rgh:
		m.roughness_texture = rgh
	m.uv1_scale = Vector3(2.0, 2.0, 1.0)
	_cache[key] = m
	return m

static func get_hospital_tile_mat() -> StandardMaterial3D:
	if _cache.has("hospital_tile"):
		return _cache["hospital_tile"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.90, 0.96, 0.98)
	m.roughness = 0.22
	m.metallic = 0.06
	m.clearcoat_enabled = true
	m.clearcoat = 0.55
	m.clearcoat_roughness = 0.14
	var alb := _load_tex("res://assets/textures/hospital_tile/albedo.jpg")
	if alb:
		m.albedo_texture = alb
	var nrm := _load_tex("res://assets/textures/hospital_tile/normal.jpg")
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.85
	var rgh := _load_tex("res://assets/textures/hospital_tile/roughness.jpg")
	if rgh:
		m.roughness_texture = rgh
	m.uv1_scale = Vector3(4.5, 4.5, 1.0)
	_cache["hospital_tile"] = m
	return m

static func get_hospital_gown_mat() -> StandardMaterial3D:
	if _cache.has("hospital_gown"):
		return _cache["hospital_gown"]
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 333
	for y in range(h):
		for x in range(w):
			var stripe := ((x / 14) % 2) == 0
			var weave := rng.randf_range(-0.018, 0.018)
			var c := Color(0.90 + weave, 0.95 + weave, 0.99 + weave) if stripe else Color(0.40 + weave, 0.68 + weave, 0.90 + weave)
			if (y % 48) == 0:
				c = c.darkened(0.04)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.88
	_cache["hospital_gown"] = m
	return m

static func get_building_facade_mat(idx: int) -> StandardMaterial3D:
	var key := "facade_pbr_%d" % (idx % 6)
	if _cache.has(key):
		return _cache[key]
	# Composite architectural glass window grid with warm lit interiors over REAL Poly Haven brick/plaster photos!
	var use_brick := (idx % 3 == 0)
	var src_path := "res://assets/textures/brick/albedo.jpg" if use_brick else "res://assets/textures/plaster/albedo.jpg"
	var src_nrm := "res://assets/textures/brick/normal.jpg" if use_brick else "res://assets/textures/plaster/normal.jpg"
	var tints := [
		Color(0.92, 0.88, 0.82),
		Color(0.76, 0.82, 0.88),
		Color(0.95, 0.82, 0.74),
		Color(0.70, 0.74, 0.79),
		Color(0.88, 0.84, 0.76),
		Color(0.82, 0.86, 0.90),
	]
	var tint: Color = tints[idx % tints.size()]

	var base_tex := _load_tex(src_path)
	var img: Image
	if base_tex:
		img = base_tex.get_image().duplicate()
		if img.is_compressed():
			img.decompress()
		img.resize(256, 512, Image.INTERPOLATE_BILINEAR)
	else:
		img = Image.create(256, 512, false, Image.FORMAT_RGB8)
		img.fill(Color(0.75, 0.75, 0.75))

	for y in range(512):
		for x in range(256):
			var fx := x % 64
			var fy := y % 64
			var orig := img.get_pixel(x, y)
			var c := Color(orig.r * tint.r, orig.g * tint.g, orig.b * tint.b)
			# Subtle horizontal floor cornice band
			if fy <= 4:
				c = c.darkened(0.18)
			elif y < 430 and fx >= 10 and fx <= 54 and fy >= 12 and fy <= 50:
				# Dark window frame border
				if fx <= 13 or fx >= 51 or fy <= 15 or fy >= 47 or (fx >= 31 and fx <= 33):
					c = Color(0.16, 0.19, 0.23)
				else:
					var lit := ((x / 64 + y / 64 + idx) % 4) == 0
					if lit:
						c = Color(0.94, 0.86, 0.64)
					else:
						# Realistic sky-gradient reflective window glass!
						var gy := float(fy - 15) / 32.0
						c = Color(0.28, 0.42, 0.56).lerp(Color(0.12, 0.20, 0.30), gy)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)

	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.62
	m.metallic = 0.12
	var nrm := _load_tex(src_nrm)
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.75
	_cache[key] = m
	return m

static func get_glass_mat(tint: Color = Color(0.68, 0.88, 0.96, 0.34)) -> StandardMaterial3D:
	var key := "glass_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint
	m.roughness = 0.05
	m.metallic = 0.28
	m.clearcoat_enabled = true
	m.clearcoat = 0.90
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[key] = m
	return m

static func get_xray_bone_mat(state: int) -> StandardMaterial3D:
	var key := "xray_bone_%d" % state
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.no_depth_test = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.render_priority = 12
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if state == 0:
		m.albedo_color = Color(0.35, 0.88, 1.0, 0.88)
	elif state == 1:
		m.albedo_color = Color(1.0, 0.68, 0.12, 0.96)
	else:
		m.albedo_color = Color(1.0, 0.15, 0.12, 0.98)
	_cache[key] = m
	return m

static func get_xray_body_mat() -> StandardMaterial3D:
	if _cache.has("xray_body"):
		return _cache["xray_body"]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.08, 0.22, 0.32, 0.24)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.render_priority = 8
	_cache["xray_body"] = m
	return m

static func get_vfx_sprite_mat(tex_name: String, col: Color, additive: bool = true) -> StandardMaterial3D:
	var key := "vfx_sp_%s_%s_%s" % [tex_name, col.to_html(), str(additive)]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = col
	var tex := _load_tex("res://assets/vfx/%s.png" % tex_name)
	if tex:
		m.albedo_texture = tex
	_cache[key] = m
	return m

static func get_vfx_gpu_mat(tex_name: String, col: Color, additive: bool = true) -> StandardMaterial3D:
	var key := "vfx_gpu_%s_%s_%s" % [tex_name, col.to_html(), str(additive)]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	var tex := _load_tex("res://assets/vfx/%s.png" % tex_name)
	if tex:
		m.albedo_texture = tex
	_cache[key] = m
	return m
