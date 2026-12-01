extends Node3D
## NIGHTFALL — משחק הישרדות תלת־ממדי. כל האמנות בסצנה נוצרת מפרימיטיבים מקוריים.

const SAVE_PATH := "user://nightfall_save.json"
const WEAPONS := [
	{"name":"אקדח", "damage":34.0, "ammo":12, "reserve":48, "rate":0.32, "range":65.0, "spread":0.018},
	{"name":"רובה ציד", "damage":20.0, "ammo":6, "reserve":24, "rate":0.8, "range":25.0, "spread":0.12},
	{"name":"רובה סער", "damage":23.0, "ammo":30, "reserve":120, "rate":0.12, "range":85.0, "spread":0.035},
	{"name":"רובה צלפים", "damage":90.0, "ammo":5, "reserve":20, "rate":1.15, "range":150.0, "spread":0.004},
	{"name":"מוט ברזל", "damage":45.0, "ammo":1, "reserve":0, "rate":0.7, "range":2.3, "spread":0.0},
	{"name":"משבש מדעי", "damage":0.0, "ammo":4, "reserve":12, "rate":1.0, "range":42.0, "spread":0.02}
]
const ENEMY_TYPES := [
	{"name":"נגוע", "health":70.0, "speed":2.4, "damage":9.0, "color":Color(0.40,0.47,0.40), "scale":1.0, "score":1},
	{"name":"מוטנט", "health":180.0, "speed":2.8, "damage":19.0, "color":Color(0.56,0.20,0.15), "scale":1.35, "score":3},
	{"name":"זוחל", "health":55.0, "speed":4.7, "damage":12.0, "color":Color(0.69,0.60,0.34), "scale":0.72, "score":2},
	{"name":"אלפא", "health":680.0, "speed":2.2, "damage":30.0, "color":Color(0.28,0.08,0.12), "scale":2.25, "score":18}
]

var player: CharacterBody3D
var camera: Camera3D
var pivot: Node3D
var hud: CanvasLayer
var panel: Control
var pause_panel: Control
var status_label: Label
var crosshair: Label
var notice: Label
var inventory_label: Label
var objective_label: Label
var menu_layer: Control
var enemies: Array[CharacterBody3D] = []
var loot_nodes: Array[Area3D] = []
var game_started := false
var inventory_open := false
var paused := false
var is_crouching := false
var first_person := true
var health := 100.0
var hunger := 100.0
var thirst := 100.0
var stamina := 100.0
var day := 1
var cycle_time := 0.0
var elapsed := 0.0
var ammo: Array[int] = [12, 6, 30, 5, 1, 4]
var reserve: Array[int] = [48, 24, 120, 20, 0, 12]
var weapon_index := 0
var items := {"תחבושת": 2, "מים": 2, "מזון": 2, "חלקי מתכת": 0, "זריקה רפואית": 0}
var kills := 0
var rescued := 0
var mission_stage := 0
var shot_cooldown := 0.0
var enemy_spawn_clock := 0.0
var intro_finished := false
var note: String = ""
var day_seconds := 210.0
var look_sensitivity := 0.0022
var spawn_barricades: Array[Vector3] = []
var remote_players: Dictionary = {}
var network_sync_clock := 0.0
var network_address: LineEdit
var last_night_state := false


func _ready() -> void:
	_setup_input()
	_build_world()
	_build_hud()
	_show_title()


func _setup_input() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("crouch", KEY_CTRL)
	_bind_key("interact", KEY_E)
	_bind_key("reload", KEY_R)
	_bind_key("inventory", KEY_TAB)
	_bind_key("pause", KEY_ESCAPE)
	_bind_key("camera_toggle", KEY_V)
	_bind_key("weapon_1", KEY_1)
	_bind_key("weapon_2", KEY_2)
	_bind_key("weapon_3", KEY_3)
	_bind_key("weapon_4", KEY_4)
	_bind_key("weapon_5", KEY_5)
	_bind_key("weapon_6", KEY_6)
	_bind_key("build", KEY_B)
	_bind_key("craft", KEY_C)
	_bind_key("use_med", KEY_Q)
	_bind_mouse("fire", MOUSE_BUTTON_LEFT)
	_bind_mouse("aim", MOUSE_BUTTON_RIGHT)


func _bind_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)


func _bind_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.025, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.25, 0.30)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.17, 0.22)
	env.fog_density = 0.018
	env.fog_sky_affect = 0.2
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "אור ירח"
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_color = Color(0.38, 0.55, 0.68)
	sun.light_energy = 0.38
	sun.shadow_enabled = true
	add_child(sun)

	_make_box("אספלט רטוב", Vector3(0, -0.35, 0), Vector3(90, 0.6, 90), Color(0.055, 0.075, 0.085), true)
	# סמטה מוקפת בניינים, שילוט, פנסים, כלי רכב ופסולת.
	for side in [-1, 1]:
		for i in range(8):
			var z := -38.0 + float(i) * 11.0
			var h := 12.0 + float((i * 7) % 13)
			var w := 9.0 + float((i * 3) % 5)
			var x := float(side) * (18.0 + w * 0.5)
			var building_color := Color(0.075, 0.095, 0.10) if i % 2 == 0 else Color(0.095, 0.10, 0.105)
			_make_box("בניין נטוש", Vector3(x, h * 0.5 - 0.2, z), Vector3(w, h, 10.0), building_color, true)
			for floor_idx in range(int(h / 3.0)):
				for window_idx in range(2):
					var wx := x - w * 0.27 + float(window_idx) * w * 0.53
					var wy := 2.0 + float(floor_idx) * 2.8
					if wy < h - 1:
						var lit := (i + window_idx + floor_idx) % 9 == 0
						_make_box("חלון", Vector3(wx, wy, z - 5.08), Vector3(1.5, 1.6, 0.12), Color(0.40, 0.20, 0.09) if lit else Color(0.018, 0.03, 0.04), false)
			_make_box("מרפסת הרוסה", Vector3(x - side * w * 0.2, h * 0.54, z - 5.4), Vector3(3.2, 0.22, 1.0), Color(0.12, 0.12, 0.12), true)

	for i in range(8):
		var z := -34.0 + float(i) * 10.0
		var lamp_x := -7.0 if i % 2 == 0 else 7.0
		_make_box("עמוד תאורה", Vector3(lamp_x, 3.0, z), Vector3(0.16, 6.0, 0.16), Color(0.12, 0.13, 0.13), true)
		_make_box("מנורה", Vector3(lamp_x + 0.4, 5.95, z), Vector3(1.1, 0.12, 0.3), Color(0.85, 0.35, 0.10), false, true)
		if i % 3 == 0:
			var light := OmniLight3D.new()
			light.position = Vector3(lamp_x + 0.4, 5.5, z)
			light.light_color = Color(1.0, 0.30, 0.10)
			light.light_energy = 1.7
			light.omni_range = 8.0
			add_child(light)

	for car_z in [-23.0, -3.0, 20.0, 34.0]:
		var car_x := -5.0 if int(car_z) % 2 == 0 else 4.0
		_make_box("רכב נטוש", Vector3(car_x, 0.65, car_z), Vector3(2.3, 1.15, 4.2), Color(0.12, 0.14, 0.14), true)
		_make_box("גג רכב", Vector3(car_x, 1.45, car_z - 0.15), Vector3(1.8, 0.7, 2.0), Color(0.08, 0.1, 0.105), true)
		for wheel_z in [-1.3, 1.3]:
			for wheel_x in [-1.1, 1.1]:
				_make_cylinder("גלגל", Vector3(car_x + wheel_x, 0.35, car_z + wheel_z), 0.34, 0.22, Color(0.025, 0.03, 0.03), Vector3(0, 0, 90))

	for i in range(28):
		var px := float(((i * 17) % 29) - 14)
		var pz := float(((i * 23) % 63) - 31)
		if absf(px) > 10.0:
			_make_box("שברי בטון", Vector3(px, 0.12, pz), Vector3(0.5 + float(i % 4) * 0.25, 0.2, 0.35), Color(0.16, 0.17, 0.16), true, false, Vector3(0, float(i), 0))
	# אזורי מפה מובחנים מוצגים במרחב המחובר של המשחק.
	_add_district_marker(Vector3(0, 0, -32), "מרכז העיר", Color(0.18, 0.46, 0.58))
	_add_district_marker(Vector3(32, 0, 12), "היער האפל", Color(0.20, 0.46, 0.24))
	_add_district_marker(Vector3(-34, 0, -4), "בית החולים", Color(0.45, 0.20, 0.20))
	_add_district_marker(Vector3(-32, 0, 30), "הבסיס הצבאי", Color(0.47, 0.37, 0.16))
	_add_district_marker(Vector3(34, 0, -24), "שכונת המגורים", Color(0.38, 0.38, 0.34))
	_add_district_marker(Vector3(0, 0, 39), "אזור התעשייה", Color(0.42, 0.26, 0.16))
	_spawn_player()
	_spawn_loot(Vector3(-5, 0.5, -13), "תחבושת")
	_spawn_loot(Vector3(5, 0.5, -4), "מים")
	_spawn_loot(Vector3(-7, 0.5, 11), "מזון")
	_spawn_loot(Vector3(7, 0.5, 27), "חלקי מתכת")
	_spawn_enemy(0, Vector3(-2, 0, -11))
	_spawn_enemy(0, Vector3(8, 0, -18))
	_spawn_enemy(2, Vector3(-9, 0, 10))
	_spawn_enemy(1, Vector3(9, 0, 23))


func _make_box(label_text: String, at: Vector3, dimensions: Vector3, tint: Color, solid: bool, emissive := false, rot := Vector3.ZERO) -> MeshInstance3D:
	var body: StaticBody3D = null
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = label_text
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_node.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.82
	if emissive:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = 1.6
	mesh_node.material_override = mat
	if solid:
		body = StaticBody3D.new()
		body.position = at
		body.rotation_degrees = rot
		mesh_node.position = Vector3.ZERO
		body.add_child(mesh_node)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
		return mesh_node
	mesh_node.position = at
	mesh_node.rotation_degrees = rot
	add_child(mesh_node)
	return mesh_node


func _make_cylinder(label_text: String, at: Vector3, radius: float, height: float, tint: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label_text
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	m.mesh = cylinder
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	m.material_override = mat
	m.position = at
	m.rotation_degrees = rot
	add_child(m)
	return m


func _add_district_marker(at: Vector3, district: String, tint: Color) -> void:
	_make_box("שער אזור", at + Vector3(0, 2.0, 0), Vector3(6, 0.35, 0.5), tint, false, true)
	var trigger := Area3D.new()
	trigger.position = at
	trigger.set_meta("district", district)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 7.5
	shape.shape = sphere
	trigger.add_child(shape)
	trigger.body_entered.connect(_on_district_enter.bind(district))
	add_child(trigger)


func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "השורד"
	player.position = Vector3(0, 1.0, 25)
	var collider := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.85
	collider.shape = cap
	player.add_child(collider)
	var torso := _character_mesh("מעיל הניצול", Vector3(0, 0.03, 0), Vector3(0.72, 0.95, 0.43), Color(0.12, 0.15, 0.14))
	player.add_child(torso)
	var head := _character_mesh("ראש", Vector3(0, 0.88, 0), Vector3(0.37, 0.43, 0.36), Color(0.42, 0.32, 0.24))
	player.add_child(head)
	pivot = Node3D.new()
	pivot.position = Vector3(0, 0.64, 0)
	player.add_child(pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0.85, 0)
	camera.rotation_degrees.x = 0
	camera.current = true
	camera.fov = 74
	pivot.add_child(camera)
	var flashlight := SpotLight3D.new()
	flashlight.name = "פנס"
	flashlight.position = Vector3.ZERO
	flashlight.rotation_degrees.x = -2
	flashlight.light_color = Color(0.75, 0.85, 0.92)
	flashlight.light_energy = 2.1
	flashlight.spot_range = 27.0
	flashlight.spot_angle = 34.0
	flashlight.shadow_enabled = true
	camera.add_child(flashlight)
	var gun := MeshInstance3D.new()
	gun.name = "נשק בידיים"
	var gun_mesh := BoxMesh.new()
	gun_mesh.size = Vector3(0.16, 0.18, 0.62)
	gun.mesh = gun_mesh
	gun.position = Vector3(0.31, -0.25, -0.53)
	var gun_mat := StandardMaterial3D.new()
	gun_mat.albedo_color = Color(0.10, 0.105, 0.10)
	gun_mat.metallic = 0.62
	gun_mat.roughness = 0.46
	gun.material_override = gun_mat
	camera.add_child(gun)
	add_child(player)
	player.set_meta("flashlight", flashlight)


func _character_mesh(label_text: String, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label_text
	var box := BoxMesh.new()
	box.size = dimensions
	m.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.9
	m.material_override = mat
	m.position = at
	return m


func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	status_label = _label(root, "", Vector2(28, 22), Vector2(620, 108), 19, Color(0.86, 0.91, 0.89))
	status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	objective_label = _label(root, "", Vector2(28, 144), Vector2(480, 92), 17, Color(0.8, 0.69, 0.53))
	crosshair = _label(root, "＋", Vector2(0, 0), Vector2(1440, 810), 28, Color(0.88, 0.88, 0.82))
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice = _label(root, "", Vector2(0, 570), Vector2(1440, 66), 22, Color(0.96, 0.68, 0.42))
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bottom := _label(root, "WASD תנועה   Shift ריצה   Ctrl התגנבות   עכבר כיוון   לחצן שמאלי ירי   R טעינה   E פעולה   V מצלמה   Tab ציוד   Esc השהיה", Vector2(25, 754), Vector2(1390, 34), 14, Color(0.58, 0.66, 0.68))
	bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel = Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-330, -250)
	panel.size = Vector2(660, 500)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.018, 0.025, 0.032, 0.96), Color(0.50, 0.16, 0.13, 0.9)))
	panel.visible = false
	root.add_child(panel)
	inventory_label = _label(panel, "", Vector2(35, 28), Vector2(590, 400), 21, Color(0.84, 0.88, 0.85))
	inventory_label.add_theme_font_size_override("font_size", 21)
	pause_panel = Panel.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-260, -225)
	pause_panel.size = Vector2(520, 450)
	pause_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.018, 0.025, 0.032, 0.97), Color(0.50, 0.16, 0.13, 0.9)))
	pause_panel.visible = false
	root.add_child(pause_panel)
	var pause_title := _label(pause_panel, "המשחק מושהה", Vector2(0, 28), Vector2(520, 50), 29, Color(0.88, 0.84, 0.78))
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var resume_button := _button(pause_panel, "חזרה למשחק", Vector2(110, 98), Vector2(300, 48))
	resume_button.pressed.connect(_toggle_pause)
	var save_button := _button(pause_panel, "שמירת משחק", Vector2(110, 158), Vector2(300, 48))
	save_button.pressed.connect(_save_game)
	var settings_label := _label(pause_panel, "רגישות העכבר", Vector2(120, 229), Vector2(280, 30), 17, Color(0.78, 0.81, 0.79))
	settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sensitivity := HSlider.new()
	sensitivity.min_value = 0.0008
	sensitivity.max_value = 0.0045
	sensitivity.step = 0.0001
	sensitivity.value = look_sensitivity
	sensitivity.position = Vector2(90, 265)
	sensitivity.size = Vector2(340, 30)
	sensitivity.value_changed.connect(func(value: float): look_sensitivity = value)
	pause_panel.add_child(sensitivity)
	var menu_button := _button(pause_panel, "שמירה וחזרה לתפריט", Vector2(110, 325), Vector2(300, 48))
	menu_button.pressed.connect(_return_to_title)
	_update_hud()


func _label(parent: Control, value: String, pos: Vector2, dimensions: Vector2, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.position = pos
	label.size = dimensions
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _panel_style(fill: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 18
	s.content_margin_bottom = 18
	return s


func _show_title() -> void:
	menu_layer = Control.new()
	menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(menu_layer)
	var veil := ColorRect.new()
	veil.color = Color(0.008, 0.015, 0.022, 0.76)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(veil)
	var title := _label(menu_layer, "N I G H T F A L L", Vector2(0, 190), Vector2(1440, 95), 54, Color(0.83, 0.82, 0.77))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var subtitle := _label(menu_layer, "בלאקווד סיטי  •  הלילה בולע את העיר", Vector2(0, 278), Vector2(1440, 42), 21, Color(0.70, 0.38, 0.30))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var story := _label(menu_layer, "הם לקחו את המשפחה שלך.\nשום דבר לא יעמוד בדרך הביתה.", Vector2(0, 355), Vector2(1440, 88), 23, Color(0.82, 0.85, 0.83))
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var play := _button(menu_layer, "משחק חדש", Vector2(570, 475), Vector2(300, 56))
	play.pressed.connect(_start_new_game)
	var cont := _button(menu_layer, "המשך משחק שמור", Vector2(570, 545), Vector2(300, 48))
	cont.pressed.connect(_continue_game)
	cont.disabled = not FileAccess.file_exists(SAVE_PATH)
	var hint := _label(menu_layer, "פרולוג: בית שקט, התקפה, בריחה דרך תעלות האוורור — ואז הדרך לעיר.", Vector2(300, 625), Vector2(840, 36), 15, Color(0.59, 0.63, 0.62))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var host := _button(menu_layer, "אירוח משחק משותף", Vector2(400, 690), Vector2(195, 46))
	host.pressed.connect(_host_coop)
	network_address = LineEdit.new()
	network_address.text = "127.0.0.1"
	network_address.placeholder_text = "כתובת IP של המארח"
	network_address.position = Vector2(605, 690)
	network_address.size = Vector2(200, 46)
	menu_layer.add_child(network_address)
	var join := _button(menu_layer, "הצטרפות למשחק", Vector2(815, 690), Vector2(195, 46))
	join.pressed.connect(_join_coop)
	var exit_button := _button(menu_layer, "יציאה", Vector2(1160, 690), Vector2(150, 46))
	exit_button.pressed.connect(func(): get_tree().quit())
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _button(parent: Control, text_value: String, pos: Vector2, dimensions: Vector2) -> Button:
	var b := Button.new()
	b.text = text_value
	b.position = pos
	b.size = dimensions
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(0.91, 0.90, 0.85))
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.09, 0.035, 0.035, 0.96), Color(0.55, 0.20, 0.15)))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.20, 0.055, 0.04, 0.98), Color(0.88, 0.37, 0.20)))
	parent.add_child(b)
	return b


func _start_new_game() -> void:
	game_started = true
	menu_layer.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_intro_sequence()
	_update_hud()


func _continue_game() -> void:
	_load_game()
	game_started = true
	menu_layer.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hud()


func _host_coop() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(8910, 4)
	if err != OK:
		_show_notice("לא ניתן לפתוח שרת ברשת המקומית: " + error_string(err), 4)
		return
	multiplayer.multiplayer_peer = peer
	_start_new_game()
	_show_notice("השרת מוכן. אפשר להצטרף דרך כתובת ה־IP המקומית, פורט 8910.", 5)


func _join_coop() -> void:
	var peer := ENetMultiplayerPeer.new()
	var address := network_address.text.strip_edges()
	if address.is_empty(): address = "127.0.0.1"
	var err := peer.create_client(address, 8910)
	if err != OK:
		_show_notice("ההתחברות נכשלה: " + error_string(err), 4)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected_to_server, CONNECT_ONE_SHOT)
	multiplayer.connection_failed.connect(_on_connection_failed, CONNECT_ONE_SHOT)
	_show_notice("מתחבר לשרת...", 4)


func _on_connected_to_server() -> void:
	_start_new_game()
	_show_notice("התחברת למשחק המשותף", 3)


func _on_connection_failed() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_show_notice("ההתחברות נכשלה. בדוק כתובת IP, חומת אש ופורט 8910.", 5)


func _on_peer_connected(_id: int) -> void:
	_show_notice("ניצול נוסף נכנס לעיר", 2)


func _on_peer_disconnected(id: int) -> void:
	if remote_players.has(id):
		remote_players[id].queue_free()
		remote_players.erase(id)


@rpc("any_peer", "call_local", "unreliable")
func _sync_player_state(peer_id: int, pos: Vector3, heading: float, player_health: float) -> void:
	if peer_id == multiplayer.get_unique_id(): return
	if not remote_players.has(peer_id):
		var avatar := Node3D.new()
		avatar.name = "שורד ברשת " + str(peer_id)
		var body := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.72, 1.25, 0.43)
		body.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.18, 0.35, 0.42)
		body.material_override = mat
		body.position.y = 0.65
		avatar.add_child(body)
		add_child(avatar)
		remote_players[peer_id] = avatar
	var remote: Node3D = remote_players[peer_id]
	remote.global_position = pos
	remote.rotation.y = heading
	remote.set_meta("health", player_health)


func _broadcast_player_state() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer: return
	_sync_player_state.rpc(multiplayer.get_unique_id(), player.global_position, player.rotation.y, health)


func _intro_sequence() -> void:
	_intro_line(0, "בית המשפחה — ערב אחד קודם", "אור חם בחלון. צעצועים על הרצפה. לרגע קצר, העולם עדיין שלם.")
	_intro_line(5, "רוני: אבא, מתי תחזור?", "אתה מבטיח לחזור. בחוץ, משהו מגרד את הדלת.")
	_intro_line(10, "ההפסקה", "האור כבה. זכוכית מתנפצת למטה. יצור גורר את אשתך ואת שני הילדים אל הרחוב.")
	_intro_line(17, "הבריחה", "אתה נשמט לתעלת האוורור. הם עוברים ממש מתחתיך. אל תנשום. אל תזוז.")
	_intro_line(24, "בלאקווד סיטי", "התעלות מובילות אל העיר. המשפחה שלך נעלמה. החיפוש מתחיל כאן.")
	intro_finished = true


func _intro_line(at_seconds: float, title_text: String, body_text: String) -> void:
	await get_tree().create_timer(at_seconds).timeout
	if not game_started: return
	_show_notice("[" + title_text + "]\n" + body_text, 4.8)


func _show_notice(text_value: String, duration := 3.0) -> void:
	notice.text = text_value
	notice.visible = true
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(notice) and notice.text == text_value:
		notice.text = ""


func _spawn_loot(at: Vector3, item_name: String) -> void:
	var loot := Area3D.new()
	loot.name = "שלל: " + item_name
	loot.position = at
	loot.set_meta("item", item_name)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.42, 0.35, 0.42)
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.32, 0.14) if item_name == "תחבושת" else Color(0.19, 0.45, 0.48)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 0.45
	visual.material_override = mat
	loot.add_child(visual)
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.4
	col.shape = shape
	loot.add_child(col)
	add_child(loot)
	loot_nodes.append(loot)


func _collect_loot(loot: Area3D) -> void:
	var item_name: String = str(loot.get_meta("item"))
	items[item_name] = int(items.get(item_name, 0)) + 1
	_show_notice("נאסף: " + item_name, 1.8)
	loot_nodes.erase(loot)
	loot.queue_free()
	_update_hud()


func _spawn_enemy(kind: int, at: Vector3) -> void:
	if enemies.size() > 24: return
	var data: Dictionary = ENEMY_TYPES[clampi(kind, 0, 3)]
	var enemy := CharacterBody3D.new()
	enemy.name = str(data.name)
	enemy.position = at
	enemy.set_meta("kind", kind)
	enemy.set_meta("health", data.health)
	enemy.set_meta("max_health", data.health)
	enemy.set_meta("speed", data.speed)
	enemy.set_meta("damage", data.damage)
	enemy.set_meta("alert", false)
	enemy.set_meta("attack_clock", 0.0)
	var capsule := CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.42 * float(data.scale)
	cap_shape.height = 1.8 * float(data.scale)
	capsule.shape = cap_shape
	capsule.position.y = 0.58 * float(data.scale)
	enemy.add_child(capsule)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = data.color
	skin.roughness = 1.0
	var torso := MeshInstance3D.new()
	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(0.68, 0.9, 0.45) * float(data.scale)
	torso.mesh = torso_mesh
	torso.material_override = skin
	torso.position.y = 0.62 * float(data.scale)
	enemy.add_child(torso)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.26 * float(data.scale)
	head_mesh.height = 0.5 * float(data.scale)
	head.mesh = head_mesh
	head.material_override = skin
	head.position.y = 1.24 * float(data.scale)
	enemy.add_child(head)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.98, 0.12, 0.035)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.8, 0.035, 0.01)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.055 * float(data.scale)
		eye.mesh = eye_mesh
		eye.material_override = eye_mat
		eye.position = Vector3(side * 0.1, 1.27, -0.21) * float(data.scale)
		enemy.add_child(eye)
	add_child(enemy)
	enemies.append(enemy)
	if kind == 3:
		_show_notice("יום 100 — האלפא מתעורר", 4)


func _process(delta: float) -> void:
	if not game_started or paused: return
	elapsed += delta
	cycle_time += delta
	shot_cooldown = maxf(0, shot_cooldown - delta)
	if cycle_time >= day_seconds:
		cycle_time -= day_seconds
		day += 1
		if day >= 100:
			day = 100
			if not _has_boss(): _spawn_enemy(3, player.global_position + Vector3(0, 0, -14))
			_show_notice("יום 100 — פקודת החילוץ מתחילה. חיסול האלפא הוא התקווה האחרונה.", 7)
		else:
			_show_notice("יום " + str(day) + " — השמש שוקעת. היצורים יוצאים לציד.", 3)
		# יום: 150 שניות, לילה: 60 שניות.
		_update_hud()
	var is_night := cycle_time > 150.0
	if is_night != last_night_state:
		last_night_state = is_night
		var sun := get_node_or_null("אור ירח") as DirectionalLight3D
		if sun:
			sun.light_energy = 0.38 if is_night else 0.76
			sun.light_color = Color(0.34, 0.46, 0.60) if is_night else Color(1.0, 0.68, 0.38)
		var world := get_node_or_null("WorldEnvironment") as WorldEnvironment
		if world:
			world.environment.fog_density = 0.023 if is_night else 0.012
			world.environment.fog_light_color = Color(0.055, 0.11, 0.15) if is_night else Color(0.24, 0.19, 0.14)
	_survival_tick(delta)
	var night := cycle_time > 150.0
	enemy_spawn_clock += delta * (2.0 if night else 1.0)
	if enemy_spawn_clock > 24.0 and enemies.size() < 16:
		enemy_spawn_clock = 0.0
		var kind := 2 if randi() % 4 == 0 else (1 if night and randi() % 5 == 0 else 0)
		var angle := randf() * TAU
		_spawn_enemy(kind, player.global_position + Vector3(cos(angle), 0, sin(angle)) * randf_range(24, 38))
	if Input.is_action_just_pressed("fire"):
		_fire_weapon()
	if Input.is_action_just_pressed("reload"):
		_reload()
	if Input.is_action_just_pressed("interact"):
		_interact()
	if Input.is_action_just_pressed("inventory"):
		_toggle_inventory()
	if Input.is_action_just_pressed("camera_toggle"):
		first_person = not first_person
		camera.position = Vector3(0, 0.85, 0.0) if first_person else Vector3(0, 0.85, 4.6)
		camera.rotation_degrees.x = 0 if first_person else -8
	if Input.is_action_just_pressed("use_med"):
		_use_item("תחבושת")
	if Input.is_action_just_pressed("craft"):
		_craft()
	if Input.is_action_just_pressed("build"):
		_build_barricade()
	network_sync_clock += delta
	if network_sync_clock >= 0.08:
		network_sync_clock = 0.0
		_broadcast_player_state()
	for idx in range(6):
		if Input.is_action_just_pressed("weapon_" + str(idx + 1)):
			weapon_index = idx
			_update_hud()
			_show_notice("נבחר: " + str(WEAPONS[idx].name), 1.2)
	var near_loot := false
	for loot in loot_nodes:
		if is_instance_valid(loot) and loot.global_position.distance_to(player.global_position) < 2.5:
			near_loot = true
			note = "E — לאסוף " + str(loot.get_meta("item"))
	if not near_loot: note = ""
	_update_hud()


func _physics_process(delta: float) -> void:
	if not game_started or paused or inventory_open: return
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir := (player.transform.basis * Vector3(input_vec.x, 0, input_vec.y)).normalized()
	var sprinting := Input.is_action_pressed("sprint") and stamina > 1 and input_vec.length() > 0.1
	var speed := 2.1 if is_crouching else (7.2 if sprinting else 4.3)
	if Input.is_action_pressed("crouch"):
		is_crouching = true
	else:
		is_crouching = false
	if sprinting: stamina = maxf(0, stamina - delta * 15)
	else: stamina = minf(100, stamina + delta * 9)
	player.velocity.x = move_dir.x * speed
	player.velocity.z = move_dir.z * speed
	if not player.is_on_floor(): player.velocity.y -= 22.0 * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching: player.velocity.y = 7.0
	player.move_and_slide()
	# מפלצות מתקדמות, מזהות ראייה ושומעות ירי.
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy):
			enemies.erase(enemy)
			continue
		var dist: float = enemy.global_position.distance_to(player.global_position)
		var alerted: bool = bool(enemy.get_meta("alert"))
		if float(enemy.get_meta("stunned", 0.0)) > 0:
			enemy.set_meta("stunned", maxf(0.0, float(enemy.get_meta("stunned")) - delta))
			enemy.velocity = Vector3.ZERO
			continue
		if dist < 24 or (alerted and dist < 42):
			enemy.set_meta("alert", true)
			var direction: Vector3 = (player.global_position - enemy.global_position).normalized()
			direction.y = 0
			enemy.look_at(Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z), Vector3.UP)
			var e_speed := float(enemy.get_meta("speed")) * (0.68 if is_crouching else 1.0)
			enemy.velocity.x = direction.x * e_speed
			enemy.velocity.z = direction.z * e_speed
			if not enemy.is_on_floor(): enemy.velocity.y -= 22.0 * delta
			enemy.move_and_slide()
			var clock := float(enemy.get_meta("attack_clock")) - delta
			enemy.set_meta("attack_clock", clock)
			if dist < 1.75 and clock <= 0:
				health = maxf(0, health - float(enemy.get_meta("damage")))
				enemy.set_meta("attack_clock", 1.25)
				_show_notice("היצור פוגע בך!", 0.8)
				if health <= 0: _player_died()
		elif dist < 34:
			enemy.set_meta("alert", true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and game_started and not paused and not inventory_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * look_sensitivity)
		pivot.rotate_x(-event.relative.y * look_sensitivity)
		pivot.rotation.x = clampf(pivot.rotation.x, -1.28, 1.28)
	if event.is_action_pressed("pause") and game_started:
		_toggle_pause()
	if event is InputEventMouseButton and event.pressed and paused:
		pass


func _fire_weapon() -> void:
	if shot_cooldown > 0: return
	var data: Dictionary = WEAPONS[weapon_index]
	if ammo[weapon_index] <= 0:
		_show_notice("אין תחמושת — R לטעינה מחדש", 1.5)
		return
	shot_cooldown = float(data.rate)
	if weapon_index != 4: ammo[weapon_index] -= 1
	# הירייה משמיעה רעש: כל אויב במרחק 55 מטר מתעורר.
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.global_position.distance_to(player.global_position) < 55:
			enemy.set_meta("alert", true)
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	if data.spread > 0:
		direction = (direction + Vector3(randf_range(-data.spread, data.spread), randf_range(-data.spread, data.spread), randf_range(-data.spread, data.spread))).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * float(data.range))
	query.exclude = [player.get_rid()]
	query.collide_with_areas = true
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result:
		var hit := result.collider as Node
		while hit and not hit.has_meta("health"): hit = hit.get_parent()
		if hit and hit in enemies:
			if weapon_index == 5:
				hit.set_meta("stunned", 3.0)
				_show_notice("היצור שותק לרגע — זו ההזדמנות לזריקה", 1.5)
			else:
				var damage := float(data.damage)
				if weapon_index == 1: damage *= 1.0 + maxf(0, 1.0 - player.global_position.distance_to(hit.global_position) / 25.0) * 1.8
				hit.set_meta("health", float(hit.get_meta("health")) - damage)
				if float(hit.get_meta("health")) <= 0: _kill_enemy(hit)
	_update_hud()


func _reload() -> void:
	if weapon_index == 4: return
	var capacity := int(WEAPONS[weapon_index].ammo)
	var needed := capacity - ammo[weapon_index]
	var loaded := mini(needed, reserve[weapon_index])
	if loaded <= 0:
		_show_notice("אין תחמושת נוספת", 1.5)
		return
	ammo[weapon_index] += loaded
	reserve[weapon_index] -= loaded
	_show_notice("נטענו " + str(loaded) + " קליעים", 1.2)
	_update_hud()


func _kill_enemy(enemy: Node3D) -> void:
	var kind := int(enemy.get_meta("kind"))
	kills += 1
	items["חלקי מתכת"] = int(items.get("חלקי מתכת", 0)) + int(ENEMY_TYPES[kind].score)
	if kind == 3:
		_show_notice("האלפא הובס. המשדר הצבאי נדלק — חילוץ המשפחה מתחיל.", 8)
		mission_stage = 5
	else:
		_show_notice("היצור נפל — נאספו חלקי מתכת", 1.5)
	enemies.erase(enemy)
	enemy.queue_free()
	_update_hud()


func _has_boss() -> bool:
	for enemy in enemies:
		if is_instance_valid(enemy) and int(enemy.get_meta("kind")) == 3: return true
	return false


func _on_district_enter(body: Node3D, district: String) -> void:
	if body != player: return
	_show_notice("נכנסת אל: " + district, 2.5)
	if district == "בית החולים" and mission_stage < 2:
		mission_stage = 2
		_show_notice("רמז: רשומות רפואיות מצביעות על ניסוי בהמרה. חפש את ארבעת המדענים.", 5)
	elif district == "הבסיס הצבאי" and mission_stage < 3:
		mission_stage = 3
		_show_notice("הבסיס נעול. אסוף חלקי מתכת ובנה מחסום כדי לשרוד את הלילה.", 4)
	elif district == "היער האפל" and mission_stage < 1:
		mission_stage = 1
		_show_notice("מחנה נטוש. יש כאן סימנים שהמשפחה הועברה מזרחה.", 4)
	_update_hud()


func _interact() -> void:
	for loot in loot_nodes.duplicate():
		if is_instance_valid(loot) and loot.global_position.distance_to(player.global_position) < 2.5:
			_collect_loot(loot)
			return
	# המדענים והזריקה: לאחר מציאת רמז בבית החולים, מתקדמת עלילה ליד אזורי העיר.
	if mission_stage >= 2 and rescued < 4 and player.global_position.distance_to(Vector3(-34, 0, -4)) < 13:
		var scientist_names := ["דן", "ארי", "לירוי", "רון"]
		var scientist: String = scientist_names[mini(rescued, 3)]
		rescued += 1
		_show_notice(scientist + ": המשימה שלנו מסוכנת.\nאתה: אעשה הכול כדי להחזיר את המשפחה שלי.\nהמדענים מצטרפים. רון: הרוב כבר החליט.", 6)
		items["זריקה רפואית"] = int(items.get("זריקה רפואית", 0)) + 1
		if rescued == 4: mission_stage = 4
		_update_hud()
		return
	if mission_stage >= 4 and items["זריקה רפואית"] > 0:
		for enemy in enemies:
			if is_instance_valid(enemy) and enemy.global_position.distance_to(player.global_position) < 3.0:
				if float(enemy.get_meta("stunned", 0.0)) <= 0:
					_show_notice("צריך לשתק את היצור לפני מתן הזריקה", 1.5)
					return
				items["זריקה רפואית"] = int(items["זריקה רפואית"]) - 1
				rescued += 1
				enemies.erase(enemy)
				enemy.queue_free()
				_show_notice("הזריקה הפכה יצור חי לאדם. היא אינה יכולה להשיב את המתים.", 4)
				return
	if mission_stage >= 3 and rescued >= 4:
		mission_stage = 4
		_show_notice("ארבעת המדענים מתכנסים. הם מצאו אות חלש שעשוי להוביל למשפחה שלך.", 4)


func _toggle_inventory() -> void:
	inventory_open = not inventory_open
	panel.visible = inventory_open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if inventory_open else Input.MOUSE_MODE_CAPTURED
	if inventory_open:
		inventory_label.text = "תיק הישרדות\n━━━━━━━━━━━━━━━━━━━━\n" + _item_lines() + "\n\nנשק: " + str(WEAPONS[weapon_index].name) + "\nתחמושת: " + str(ammo[weapon_index]) + " / " + str(reserve[weapon_index]) + "\n\nQ — תחבושת    C — יצירה    B — בניית מחסום\n1–6 — בחירת נשק\nTab — חזרה למשחק"


func _item_lines() -> String:
	var out := ""
	for item_name in items:
		out += "• " + str(item_name) + "  × " + str(items[item_name]) + "\n"
	return out


func _use_item(item_name: String) -> void:
	if int(items.get(item_name, 0)) <= 0:
		_show_notice("אין בתיק: " + item_name, 1.5)
		return
	if item_name == "תחבושת":
		if health >= 100:
			_show_notice("הבריאות מלאה", 1.3)
			return
		health = minf(100, health + 42)
	elif item_name == "מים":
		if thirst >= 100: return
		thirst = minf(100, thirst + 40)
	elif item_name == "מזון":
		if hunger >= 100: return
		hunger = minf(100, hunger + 38)
	items[item_name] = int(items[item_name]) - 1
	_show_notice("השתמשת ב" + item_name, 1.5)
	_update_hud()


func _craft() -> void:
	var metal := int(items.get("חלקי מתכת", 0))
	if metal >= 2:
		items["חלקי מתכת"] = metal - 2
		items["תחבושת"] = int(items.get("תחבושת", 0)) + 1
		_show_notice("יצרת תחבושת משני חלקי מתכת", 2)
	else:
		_show_notice("ליצירת תחבושת צריך 2 חלקי מתכת", 1.8)
	_update_hud()


func _build_barricade() -> void:
	var metal := int(items.get("חלקי מתכת", 0))
	if metal < 3:
		_show_notice("לבניית מחסום צריך 3 חלקי מתכת", 1.8)
		return
	items["חלקי מתכת"] = metal - 3
	var facing := -player.global_transform.basis.z
	var at := player.global_position + facing * 2.8
	_make_box("מחסום שבנית", at, Vector3(3.2, 1.5, 0.35), Color(0.19, 0.17, 0.14), true)
	spawn_barricades.append(at)
	_show_notice("המחסום הוקם. הוא יחסום יצורים ויגן על המחנה.", 2)
	_update_hud()


func _survival_tick(delta: float) -> void:
	hunger = maxf(0, hunger - delta * 0.020)
	thirst = maxf(0, thirst - delta * 0.030)
	if hunger <= 0 or thirst <= 0:
		health = maxf(0, health - delta * 1.5)
	if int(elapsed) % 8 == 0:
		_update_hud()


func _player_died() -> void:
	health = 0
	paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_notice("נפלת בקרב. המשחק האחרון נשמר אוטומטית. לחיצה על Esc לחזרה.", 10)
	await get_tree().create_timer(2.5).timeout
	var revive := _button(hud.get_child(0), "לקום ולהמשיך", Vector2(570, 580), Vector2(300, 54))
	revive.pressed.connect(_respawn)


func _respawn() -> void:
	health = 65
	player.position = Vector3(0, 1, 25)
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.global_position.distance_to(player.global_position) < 15:
			enemy.queue_free()
	enemies = enemies.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion())
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hud()


func _toggle_pause() -> void:
	paused = not paused
	pause_panel.visible = paused
	crosshair.visible = not paused and not inventory_open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		_show_notice("המשחק מושהה  •  Esc להמשך  •  F5 לשמירה", 20)
	else:
		notice.text = ""


func _return_to_title() -> void:
	_save_game()
	get_tree().reload_current_scene()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and game_started:
		_save_game()
		get_tree().quit()


func _update_hud() -> void:
	if not is_instance_valid(status_label): return
	var is_night := cycle_time > 150.0
	var phase := "לילה" if is_night else "יום"
	var left := (day_seconds - cycle_time) / 60.0
	status_label.text = "יום %03d / 100  •  %s  •  %.1f דקות\nבריאות  %s  %3d%%     סיבולת  %s  %3d%%\nרעב  %s %3d%%     צמא  %s %3d%%\n%s  |  %d / %d  |  חיסולים %d" % [day, phase, left, _bar(health), int(health), _bar(stamina), int(stamina), _bar(hunger), int(hunger), _bar(thirst), int(thirst), str(WEAPONS[weapon_index].name), ammo[weapon_index], reserve[weapon_index], kills]
	var objectives := ["מצא את הדרך החוצה מבלאקווד סיטי.", "חפש מחנה ביער האפל ואסוף רמזים.", "בית החולים: גלה מה גרם להתפרצות.", "מצא את הבסיס הצבאי ואת הציוד שלו.", "אסוף את ארבעת המדענים ועזור להציל בני אדם.", "הישרדות עד יום 100: חיסל את האלפא והציל את משפחתך."]
	objective_label.text = "מטרה\n" + objectives[clampi(mission_stage, 0, objectives.size() - 1)] + ("\n" + note if note != "" else "")
	if is_instance_valid(crosshair): crosshair.visible = game_started and not inventory_open
	if inventory_open and is_instance_valid(inventory_label):
		inventory_label.text = "תיק הישרדות\n━━━━━━━━━━━━━━━━━━━━\n" + _item_lines() + "\nנשק: " + str(WEAPONS[weapon_index].name) + "\nתחמושת: " + str(ammo[weapon_index]) + " / " + str(reserve[weapon_index]) + "\n\nQ — תחבושת    C — יצירה    B — בניית מחסום\n1–6 — בחירת נשק\nTab — חזרה למשחק"


func _bar(value: float) -> String:
	var filled := clampi(int(value / 10.0), 0, 10)
	return "█".repeat(filled) + "░".repeat(10 - filled)


func _input(event: InputEvent) -> void:
	if game_started and event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		_save_game()
	if game_started and event is InputEventKey and event.pressed and event.keycode == KEY_F9:
		_load_game()


func _save_game() -> void:
	var structures: Array = []
	for at in spawn_barricades:
		structures.append([at.x, at.y, at.z])
	var data := {"position":[player.position.x, player.position.y, player.position.z], "health":health, "hunger":hunger, "thirst":thirst, "stamina":stamina, "day":day, "cycle_time":cycle_time, "ammo":ammo, "reserve":reserve, "weapon":weapon_index, "items":items, "kills":kills, "rescued":rescued, "mission_stage":mission_stage, "barricades":structures}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		_show_notice("ההתקדמות נשמרה", 1.5)


func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file: return
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary: return
	var pos: Array = data.get("position", [0, 1, 25])
	player.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	health = float(data.get("health", 100))
	hunger = float(data.get("hunger", 100))
	thirst = float(data.get("thirst", 100))
	stamina = float(data.get("stamina", 100))
	day = int(data.get("day", 1))
	cycle_time = float(data.get("cycle_time", 0))
	var saved_ammo: Array = data.get("ammo", ammo)
	var saved_reserve: Array = data.get("reserve", reserve)
	for i in range(mini(6, saved_ammo.size())): ammo[i] = int(saved_ammo[i])
	for i in range(mini(6, saved_reserve.size())): reserve[i] = int(saved_reserve[i])
	weapon_index = int(data.get("weapon", 0))
	items = data.get("items", items)
	kills = int(data.get("kills", 0))
	rescued = int(data.get("rescued", 0))
	mission_stage = int(data.get("mission_stage", 0))
	for structure in data.get("barricades", []):
		if structure is Array and structure.size() >= 3:
			var at := Vector3(float(structure[0]), float(structure[1]), float(structure[2]))
			_make_box("מחסום שבנית", at, Vector3(3.2, 1.5, 0.35), Color(0.19, 0.17, 0.14), true)
			spawn_barricades.append(at)
	_show_notice("נשמר משחקך הקודם", 2)
	_update_hud()


