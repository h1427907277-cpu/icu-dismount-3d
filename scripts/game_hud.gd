class_name GameHUD
extends CanvasLayer

signal route_selected(route_id: int)
signal vehicle_selected(mode_id: int)
signal outfit_selected(outfit_id: int)
signal restart_pressed()
signal launch_button_down()
signal launch_button_up()

var skeleton_diagram: SkeletonDiagram

var _surgery_lbl: Label
var _doctors_lbl: Label
var _peds_lbl: Label
var _grip_lbl: Label
var _doc_remark_lbl: Label
var _speed_lbl: Label
var _progress_bar: ProgressBar
var _progress_lbl: Label
var _feed_lbl: Label
var _feed_timer: float = 0.0

var _setup_panel: PanelContainer
var _mini_hint: Label
var _power_bar: ProgressBar
var _power_lbl: Label
var _route_btns: Array[Button] = []
var _veh_btns: Array[Button] = []
var _outfit_btns: Array[Button] = []

var _xray_overlay: Control
var _crack_overlay: FractureCrackOverlay
var _xray_title: Label
var _xray_sub: Label

var _result_modal: PanelContainer
var _result_grade: Label
var _result_badge: Label
var _result_surgery: Label
var _result_doctors: Label
var _result_diagnosis: RichTextLabel
var _result_comment: Label

func _ready() -> void:
	layer = 10
	var font := MaterialLibrary.get_ui_font()

	# Root container
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# === 1. X-RAY 1-SECOND CLOSEUP OVERLAY ===
	_xray_overlay = Control.new()
	_xray_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_xray_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xray_overlay.visible = false
	root.add_child(_xray_overlay)

	var xray_tint := ColorRect.new()
	xray_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	xray_tint.color = Color(0.02, 0.10, 0.16, 0.44)
	xray_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xray_overlay.add_child(xray_tint)

	# Cinematic top/bottom letterbox bars during 1s fracture closeup
	var top_bar := ColorRect.new()
	top_bar.anchor_left = 0; top_bar.anchor_right = 1; top_bar.anchor_top = 0; top_bar.anchor_bottom = 0
	top_bar.offset_bottom = 52
	top_bar.color = Color(0.01, 0.04, 0.08, 0.88)
	_xray_overlay.add_child(top_bar)

	var bot_bar := ColorRect.new()
	bot_bar.anchor_left = 0; bot_bar.anchor_right = 1; bot_bar.anchor_top = 1; bot_bar.anchor_bottom = 1
	bot_bar.offset_top = -68
	bot_bar.color = Color(0.01, 0.04, 0.08, 0.88)
	_xray_overlay.add_child(bot_bar)

	_xray_title = _make_label("【X光透视 · 骨裂特写】", 26, Color(1.0, 0.72, 0.16), font)
	_xray_title.anchor_left = 0; _xray_title.anchor_right = 1; _xray_title.anchor_top = 1; _xray_title.anchor_bottom = 1
	_xray_title.offset_top = -62; _xray_title.offset_bottom = -26
	_xray_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xray_overlay.add_child(_xray_title)

	_xray_sub = _make_label("骨科主治医师正在加急磨刀...", 15, Color(0.68, 0.94, 1.0), font)
	_xray_sub.anchor_left = 0; _xray_sub.anchor_right = 1; _xray_sub.anchor_top = 1; _xray_sub.anchor_bottom = 1
	_xray_sub.offset_top = -28; _xray_sub.offset_bottom = -4
	_xray_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xray_overlay.add_child(_xray_sub)

	_crack_overlay = FractureCrackOverlay.new()
	_xray_overlay.add_child(_crack_overlay)

	# === 2. TOP-LEFT MEDICAL SCORE CARD ===
	var score_card := _make_card(Color(0.06, 0.10, 0.16, 0.84), Color(0.28, 0.74, 0.86, 0.78))
	score_card.position = Vector2(18, 16)
	score_card.custom_minimum_size = Vector2(330, 198)
	root.add_child(score_card)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	score_card.add_child(sv)

	var hdr := _make_label("🏥 ICU 实时医疗评估", 15, Color(0.45, 0.92, 1.0), font)
	sv.add_child(hdr)

	_surgery_lbl = _make_label("预计手术时长：0.0 小时", 22, Color(1.0, 0.88, 0.28), font)
	sv.add_child(_surgery_lbl)

	_doctors_lbl = _make_label("预计累倒医生：0 名", 19, Color(1.0, 0.48, 0.42), font)
	sv.add_child(_doctors_lbl)

	_peds_lbl = _make_label("🏃 撞飞同行路人：0 名", 17, Color(1.0, 0.78, 0.28), font)
	sv.add_child(_peds_lbl)

	_grip_lbl = _make_label("状态：准备冲出山顶 ICU", 13, Color(0.55, 0.96, 0.72), font)
	sv.add_child(_grip_lbl)

	_doc_remark_lbl = _make_label("值班医生：正在准备担架...", 13, Color(0.80, 0.88, 0.94), font)
	sv.add_child(_doc_remark_lbl)

	var hstat := HBoxContainer.new()
	sv.add_child(hstat)
	_speed_lbl = _make_label("时速：0 km/h", 13, Color(0.75, 0.95, 0.82), font)
	hstat.add_child(_speed_lbl)
	var spc := Control.new(); spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hstat.add_child(spc)
	_progress_lbl = _make_label("距终点ICU：100%", 13, Color(0.72, 0.90, 1.0), font)
	hstat.add_child(_progress_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0; _progress_bar.max_value = 100; _progress_bar.value = 0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 10)
	sv.add_child(_progress_bar)

	# === 3. TOP-RIGHT SKELETON DIAGRAM + EVENT FEED ===
	var right_box := VBoxContainer.new()
	right_box.anchor_left = 1; right_box.anchor_right = 1; right_box.anchor_top = 0; right_box.anchor_bottom = 0
	right_box.offset_left = -180; right_box.offset_right = -16; right_box.offset_top = 16
	right_box.add_theme_constant_override("separation", 8)
	root.add_child(right_box)

	skeleton_diagram = SkeletonDiagram.new()
	right_box.add_child(skeleton_diagram)

	_feed_lbl = _make_label("", 15, Color(1.0, 0.92, 0.55), font)
	_feed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_box.add_child(_feed_lbl)

	# === 4. BOTTOM SETUP & LAUNCH CONTROL BAR ===
	_setup_panel = _make_card(Color(0.06, 0.10, 0.16, 0.86), Color(0.32, 0.72, 0.88, 0.75))
	_setup_panel.anchor_left = 0.5; _setup_panel.anchor_right = 0.5
	_setup_panel.anchor_top = 1.0; _setup_panel.anchor_bottom = 1.0
	_setup_panel.offset_left = -450; _setup_panel.offset_right = 450
	_setup_panel.offset_top = -172; _setup_panel.offset_bottom = -14
	root.add_child(_setup_panel)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 7)
	_setup_panel.add_child(bv)

	# Row 1: Route Selector
	var row1 := HBoxContainer.new(); row1.add_theme_constant_override("separation", 6)
	bv.add_child(row1)
	row1.add_child(_make_label("赛道路线：", 14, Color(0.76, 0.90, 0.98), font))
	for i in range(TrackBuilder.ROUTE_NAMES.size()):
		var b := _make_btn(TrackBuilder.ROUTE_NAMES[i], font)
		var idx := i
		b.pressed.connect(func(): route_selected.emit(idx))
		row1.add_child(b)
		_route_btns.append(b)

	# Row 2: Vehicle + Outfit Selector
	var row2 := HBoxContainer.new(); row2.add_theme_constant_override("separation", 6)
	bv.add_child(row2)
	row2.add_child(_make_label("出院载具：", 14, Color(0.76, 0.90, 0.98), font))
	for i in range(LaunchVehicle.MODE_NAMES.size()):
		var b := _make_btn(LaunchVehicle.MODE_NAMES[i], font)
		var idx := i
		b.pressed.connect(func(): vehicle_selected.emit(idx))
		row2.add_child(b)
		_veh_btns.append(b)

	row2.add_child(_make_label("  主角：", 14, Color(0.76, 0.90, 0.98), font))
	var outfit_names := ["小学生", "高中生", "社畜", "老头"]
	for i in range(outfit_names.size()):
		var b := _make_btn(outfit_names[i], font)
		var idx := i
		b.pressed.connect(func(): outfit_selected.emit(idx))
		row2.add_child(b)
		_outfit_btns.append(b)

	# Row 3: Power Gauge + Launch Button + Hint
	var row3 := HBoxContainer.new(); row3.add_theme_constant_override("separation", 10)
	bv.add_child(row3)
	_power_lbl = _make_label("蓄力发射 [按住空格/按钮]：", 14, Color(1.0, 0.92, 0.45), font)
	row3.add_child(_power_lbl)

	_power_bar = ProgressBar.new()
	_power_bar.min_value = 0; _power_bar.max_value = 100; _power_bar.value = 0
	_power_bar.custom_minimum_size = Vector2(260, 24)
	_power_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3.add_child(_power_bar)

	var launch_btn := _make_btn("🚀 按住蓄力 · 松手冲破落地窗！", font)
	launch_btn.custom_minimum_size = Vector2(240, 34)
	launch_btn.button_down.connect(func(): launch_button_down.emit())
	launch_btn.button_up.connect(func(): launch_button_up.emit())
	row3.add_child(launch_btn)

	var hint_lbl := _make_label("操作提示：[A/D 或 ←/→] 瞄准方向与翻滚微调  |  [按住空格] 蓄力冲出ICU  |  [R] 重开  |  [M] 静音  |  [F11] 全屏", 12, Color(0.72, 0.84, 0.92), font)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(hint_lbl)

	# Persistent small bottom-left quick hint while rolling
	_mini_hint = _make_label("[A/D] 微调翻滚  |  [R] 立刻重开  |  [ESC] 退出", 13, Color(0.95, 0.98, 1.0, 0.88), font)
	_mini_hint.anchor_left = 0; _mini_hint.anchor_top = 1; _mini_hint.anchor_bottom = 1
	_mini_hint.offset_left = 18; _mini_hint.offset_top = -28; _mini_hint.offset_bottom = -6
	_mini_hint.visible = false
	root.add_child(_mini_hint)

	# === 5. END-OF-RUN MODAL: 《重症急救室抢救评估单》 ===
	_result_modal = _make_card(Color(0.96, 0.95, 0.91, 0.97), Color(0.78, 0.16, 0.16, 0.95))
	_result_modal.anchor_left = 0.5; _result_modal.anchor_right = 0.5
	_result_modal.anchor_top = 0.5; _result_modal.anchor_bottom = 0.5
	_result_modal.offset_left = -310; _result_modal.offset_right = 310
	_result_modal.offset_top = -255; _result_modal.offset_bottom = 255
	_result_modal.visible = false
	root.add_child(_result_modal)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	_result_modal.add_child(rv)

	var rtitle := _make_label("市第一人民医院 · 《重症急救室抢救评估单》", 22, Color(0.72, 0.10, 0.10), font)
	rtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rtitle)

	var stamp_lbl := _make_label("【急救中心核准 · 骨科特级加急单】", 12, Color(0.84, 0.16, 0.16, 0.85), font)
	stamp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(stamp_lbl)

	var top_res := HBoxContainer.new()
	top_res.alignment = BoxContainer.ALIGNMENT_CENTER
	top_res.add_theme_constant_override("separation", 24)
	rv.add_child(top_res)

	var left_res := VBoxContainer.new()
	left_res.add_theme_constant_override("separation", 6)
	top_res.add_child(left_res)

	_result_badge = _make_label("★ 成功滚入终点 ICU（+30% 黄金抢救加成）", 15, Color(0.08, 0.52, 0.28), font)
	left_res.add_child(_result_badge)
	_result_surgery = _make_label("预计总手术时长：26.5 小时", 20, Color(0.14, 0.18, 0.24), font)
	left_res.add_child(_result_surgery)
	_result_doctors = _make_label("预计累倒主刀医生：4 名", 20, Color(0.76, 0.14, 0.14), font)
	left_res.add_child(_result_doctors)

	_result_grade = _make_label("SSS", 56, Color(0.86, 0.12, 0.10), font)
	top_res.add_child(_result_grade)

	var diag_hdr := _make_label("━━ 逐部位伤情诊断清单 ━━", 14, Color(0.25, 0.32, 0.40), font)
	diag_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(diag_hdr)

	_result_diagnosis = RichTextLabel.new()
	_result_diagnosis.bbcode_enabled = true
	_result_diagnosis.custom_minimum_size = Vector2(560, 175)
	_result_diagnosis.add_theme_font_override("normal_font", font)
	_result_diagnosis.add_theme_font_override("bold_font", MaterialLibrary.get_ui_bold_font())
	_result_diagnosis.add_theme_font_size_override("normal_font_size", 15)
	_result_diagnosis.add_theme_font_size_override("bold_font_size", 15)
	_result_diagnosis.add_theme_color_override("default_color", Color(0.14, 0.16, 0.20))
	rv.add_child(_result_diagnosis)

	_result_comment = _make_label("主治医师评语：", 15, Color(0.18, 0.28, 0.42), font)
	_result_comment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_result_comment)

	var rbtns := HBoxContainer.new()
	rbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	rbtns.add_theme_constant_override("separation", 18)
	rv.add_child(rbtns)

	var again_btn := _make_btn("🔄 再来一局 (按 R)", font)
	again_btn.custom_minimum_size = Vector2(210, 42)
	again_btn.pressed.connect(func(): restart_pressed.emit())
	rbtns.add_child(again_btn)

func _process(delta: float) -> void:
	if _feed_timer > 0.0:
		_feed_timer -= delta
		if _feed_timer <= 0.0:
			_feed_lbl.text = ""

func set_setup_visible(vis: bool) -> void:
	_setup_panel.visible = vis
	if _mini_hint:
		_mini_hint.visible = not vis

func set_selected_buttons(route_id: int, veh_id: int, outfit_id: int) -> void:
	for i in range(_route_btns.size()):
		_route_btns[i].modulate = Color(0.55, 1.0, 0.82) if i == route_id else Color(0.85, 0.90, 0.95)
	for i in range(_veh_btns.size()):
		_veh_btns[i].modulate = Color(1.0, 0.88, 0.45) if i == veh_id else Color(0.85, 0.90, 0.95)
	for i in range(_outfit_btns.size()):
		_outfit_btns[i].modulate = Color(0.65, 0.88, 1.0) if i == outfit_id else Color(0.85, 0.90, 0.95)

func set_power_ratio(ratio: float) -> void:
	_power_bar.value = clampf(ratio * 100.0, 0.0, 100.0)

func format_surgery_time(hours: float) -> String:
	if hours >= 24.0:
		var days := int(hours / 24.0)
		var rem := hours - float(days) * 24.0
		return "%d 天 %.1f 小时" % [days, rem]
	return "%.1f 小时" % hours

func update_live_stats(surgery_hours: float, doctors_exhausted: int, speed_mps: float, progress: float, knocked_peds: int = 0, grip_text: String = "") -> void:
	_surgery_lbl.text = "预计手术时长：%s" % format_surgery_time(surgery_hours)
	_doctors_lbl.text = "预计累倒医生：%d 名" % doctors_exhausted
	_peds_lbl.text = "🏃 撞飞同行路人：%d 名" % knocked_peds
	if grip_text != "":
		_grip_lbl.text = grip_text
	if doctors_exhausted == 0:
		_doc_remark_lbl.text = "值班医生：暂无需加台，还能准点下班"
	elif doctors_exhausted <= 2:
		_doc_remark_lbl.text = "值班医生：已取消午休，骨科正在热身！"
	elif doctors_exhausted <= 5:
		_doc_remark_lbl.text = "骨科主任：快去隔壁院区借两箱红牛来！"
	else:
		_doc_remark_lbl.text = "院长紧急广播：全院骨科医师已集体躺平！"

	_speed_lbl.text = "时速：%d km/h" % int(round(speed_mps * 3.6))
	var pct := clampf(progress * 100.0, 0.0, 100.0)
	_progress_bar.value = pct
	_progress_lbl.text = "终点ICU进度：%d%%" % int(round(pct))

func show_event_feed(msg: String, col: Color = Color(1.0, 0.92, 0.55)) -> void:
	_feed_lbl.text = msg
	_feed_lbl.add_theme_color_override("font_color", col)
	_feed_timer = 2.4

func show_xray_overlay(vis: bool, zone_id: String = "", severity: int = 2) -> void:
	_xray_overlay.visible = vis
	if vis:
		var zname: String = RagdollPatient.ZONE_NAMES.get(zone_id, "骨骼")
		var crack_tag := "%s · 严重粉碎性骨折!" % zname if severity >= 3 else "%s · 清晰骨裂!" % zname
		_crack_overlay.trigger_crack(crack_tag, severity)
		if severity >= 3:
			_xray_title.text = "【X光透视特写】%s · 严重粉碎性骨折！" % zname
			_xray_title.add_theme_color_override("font_color", Color(1.0, 0.24, 0.20))
			_xray_sub.text = "清脆暴击！裂纹贯穿骨骼，骨科主任咖啡直接撒了一地"
		else:
			_xray_title.text = "【X光透视特写】%s · 清晰骨裂！" % zname
			_xray_title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.16))
			_xray_sub.text = "咔嚓一声脆响！骨骼裂痕扩散，手术排期立刻加急"
	else:
		_crack_overlay.stop_crack()

func update_xray_crack_screen(screen_pos: Vector2, progress: float) -> void:
	if _crack_overlay and _crack_overlay.active:
		_crack_overlay.update_crack(screen_pos, progress)

func show_result_modal(reached_icu: bool, total_hours: float, doctors: int, zone_states: Dictionary, zone_hits: Dictionary, knocked_peds: int = 0) -> void:
	_result_modal.visible = true
	if reached_icu:
		_result_badge.text = "★ 成功滚入终点 ICU（+30%% 黄金抢救加成） | 顺带撞飞同行路人：%d 位" % knocked_peds
		_result_badge.add_theme_color_override("font_color", Color(0.08, 0.54, 0.28))
	else:
		_result_badge.text = "🚑 救护车紧急接回 | 顺带撞飞同行路人：%d 位" % knocked_peds
		_result_badge.add_theme_color_override("font_color", Color(0.72, 0.42, 0.08))

	_result_surgery.text = "预计总手术时长：%s" % format_surgery_time(total_hours)
	_result_doctors.text = "预计累倒主刀医生：%d 名" % doctors

	var grade := "D"
	var comment := ""
	if total_hours >= 72.0:
		grade = "SSS"
		comment = "主治医师评语：医学史级奇迹！建议直接写进《骨科手术灾难教科书》，全院医生已连夜递交调休申请。"
	elif total_hours >= 46.0:
		grade = "SS"
		comment = "主治医师评语：浑身上下只剩头发没裂！钢板库存告急，已向隔壁省市紧急调货。"
	elif total_hours >= 28.0:
		grade = "S"
		comment = "主治医师评语：标准 ICU VIP 钻石年卡客户，欢迎下周同一时间再次光临！"
	elif total_hours >= 15.0:
		grade = "A"
		comment = "主治医师评语：骨裂位置相当讲究，实习医生们纷纷表示练手价值极高。"
	elif total_hours >= 7.0:
		grade = "B"
		comment = "主治医师评语：中规中矩，打个石膏躺两周还能继续下坡冲浪。"
	elif total_hours >= 2.5:
		grade = "C"
		comment = "主治医师评语：皮外红肿居多，擦点红花油今晚就能出院。"
	else:
		grade = "D"
		comment = "主治医师评语：竟然毫发无损地滑进了 ICU？保安！查一下他是不是来蹭空调的！"

	_result_grade.text = grade
	_result_comment.text = comment

	var lines: Array[String] = []
	for z in RagdollPatient.ZONE_NAMES.keys():
		var zname: String = RagdollPatient.ZONE_NAMES[z]
		var st: int = zone_states.get(z, 0)
		var hits: int = zone_hits.get(z, 0)
		var status_bb := "[color=#2b7a58]完好无损[/color]"
		if st == 1:
			status_bb = "[color=#b5621e]轻微红肿/挫伤 (%d次撞击)[/color]" % hits
		elif st == 2:
			status_bb = "[color=#d46a00][b]中等骨裂[/b] (%d次撞击)[/color]" % hits
		elif st >= 3:
			status_bb = "[color=#cc1414][b]严重骨折/粉碎性骨折！[/b] (%d次撞击)[/color]" % hits
		lines.append("• [b]%s[/b]：%s" % [zname, status_bb])
	_result_diagnosis.text = "\n".join(lines)

func hide_result_modal() -> void:
	_result_modal.visible = false

func _make_card(bg: Color, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	return pc

func _make_label(txt: String, sz: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l

func _make_btn(txt: String, font: Font) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 13)
	b.focus_mode = Control.FOCUS_NONE
	return b
