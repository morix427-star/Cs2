extends Node3D

var state := "menu"
var player: CharacterBody3D
var camera: Camera3D
var menu_cam: Camera3D
var load_cam: Camera3D

var view_hands: Node3D
var view_gun: Node3D
var flash_light: OmniLight3D
var flash_mesh: MeshInstance3D
var recoil_offset := Vector3.ZERO
var recoil_rot := Vector3.ZERO
var bob_time := 0.0
var sway := Vector2.ZERO
var reload_timer := 0.0
var reloading := false
var land_dip := 0.0
var was_on_floor := true

var yaw := 0.0
var pitch := 0.0
var hp := 100
var armor := 100
var ammo := 30
var reserve := 90
var money := 16000
var has_bomb := true

var round_num := 1
var total_rounds := 8
var score_ct := 0
var score_t := 0
var round_time := 105.0
var current_time := 105.0
var bomb_planted := false
var bomb_timer := 0.0
var last_shot := 0.0
var round_active := false
var loading_progress := 0.0

var menu_ui: Control
var loading_ui: Control
var hud_ui: Control
var end_ui: Control
var load_bar: ColorRect
var timer_label: Label
var score_label: Label
var round_label: Label
var hp_label: Label
var ammo_label: Label
var loc_label: Label
var bomb_hint: Label
var planted_label: Label
var end_title: Label
var end_score: Label
var minimap_player_dot: ColorRect

var move_vec := Vector2.ZERO
var look_vec := Vector2.ZERO
var move_id := -1
var look_id := -1
var move_origin := Vector2.ZERO

var menu_ct: Node3D
var world_root: Node3D
var bomb_node: Node3D
var bots: Array = []

func _ready():
	print("BOOT: _ready start")
	build_sky_and_light()
	build_menu_scene()
	build_dust2_world()
	setup_player()
	setup_ui()
	show_state("menu")
	print("BOOT: _ready done")

func build_sky_and_light():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var skym = ProceduralSkyMaterial.new()
	skym.sky_top_color = Color(0.35, 0.62, 0.95)
	skym.sky_horizon_color = Color(0.98, 0.9, 0.75)
	skym.ground_bottom_color = Color(0.72, 0.64, 0.5)
	skym.ground_horizon_color = Color(0.95, 0.88, 0.74)
	sky.sky_material = skym
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color(0.95, 0.92, 0.85)
	e.ambient_light_energy = 1.15
	e.fog_enabled = true
	e.fog_light_color = Color(0.93, 0.87, 0.74)
	e.fog_density = 0.0025
	env.environment = e
	add_child(env)

	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color(1.0, 0.96, 0.85)
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	add_child(sun)

func make_sand_tex(base: Color, accent: Color) -> ImageTexture:
	var img = Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var n = sin(x * 0.18) * cos(y * 0.18) * 0.03
			var c = base.lightened(n)
			if ((x / 16) + (y / 16)) % 2 == 0:
				c = c.lerp(accent, 0.07)
			if x % 32 == 0 or y % 32 == 0:
				c = c.darkened(0.08)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func make_sand_mat(base: Color, accent: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = make_sand_tex(base, accent)
	m.uv1_scale = Vector3(2.5, 2.5, 2.5)
	m.roughness = 0.92
	return m

func make_mat(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func make_wood_mat() -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	var img = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v = sin(y * 0.55) * 0.05 + sin(x * 0.2) * 0.03
			var c = Color(0.55, 0.28, 0.12).lightened(v)
			img.set_pixel(x, y, c)
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.7
	return m

func add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var m = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	if collide:
		var body = StaticBody3D.new()
		body.position = pos
		var col = CollisionShape3D.new()
		var bs = BoxShape3D.new()
		bs.size = size
		col.shape = bs
		body.add_child(m)
		parent.add_child(body)
	else:
		parent.add_child(m)
	return m

func build_menu_scene():
	var mw = Node3D.new()
	add_child(mw)
	var sand = make_sand_mat(Color(0.88, 0.78, 0.62), Color(0.76, 0.66, 0.5))
	var wall_o = make_sand_mat(Color(0.86, 0.64, 0.42), Color(0.72, 0.5, 0.32))
	add_box(mw, Vector3(0, -0.5, -6), Vector3(40, 1, 30), sand, false)
	add_box(mw, Vector3(0, 4.5, -13), Vector3(28, 9, 1.2), wall_o, false)
	menu_ct = create_ct_model(Vector3(0, 0, -5), 1.25)
	mw.add_child(menu_ct)
	menu_cam = Camera3D.new()
	menu_cam.position = Vector3(0.4, 2.1, 2.6)
	menu_cam.fov = 48
	mw.add_child(menu_cam)
	menu_cam.look_at(Vector3(0, 1.85, -5))
	load_cam = Camera3D.new()
	load_cam.fov = 62
	add_child(load_cam)

func build_dust2_world():
	world_root = Node3D.new()
	add_child(world_root)
	var sand = make_sand_mat(Color(0.88, 0.79, 0.64), Color(0.77, 0.67, 0.52))
	var wall_o = make_sand_mat(Color(0.87, 0.65, 0.43), Color(0.73, 0.51, 0.33))
	var wall_b = make_sand_mat(Color(0.84, 0.73, 0.57), Color(0.71, 0.59, 0.43))
	var crate = make_sand_mat(Color(0.58, 0.46, 0.3), Color(0.47, 0.36, 0.22))
	var road = make_mat(Color(0.68, 0.66, 0.62))

	var ground = StaticBody3D.new()
	var gm = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(220, 220)
	gm.mesh = pm
	gm.material_override = sand
	ground.add_child(gm)
	var gcol = CollisionShape3D.new()
	gcol.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcol)
	world_root.add_child(ground)

	add_box(world_root, Vector3(45, 0.02, 15), Vector3(22, 0.04, 58), road, false)
	add_box(world_root, Vector3(0, 6, -75), Vector3(150, 12, 4), wall_o)
	add_box(world_root, Vector3(0, 6, 95), Vector3(150, 12, 4), wall_b)
	add_box(world_root, Vector3(-75, 6, 10), Vector3(4, 12, 170), wall_b)
	add_box(world_root, Vector3(75, 6, 10), Vector3(4, 12, 170), wall_o)
	add_box(world_root, Vector3(-8, 5, 40), Vector3(16, 10, 3), wall_b)
	add_box(world_root, Vector3(8, 5, 40), Vector3(16, 10, 3), wall_b)
	add_box(world_root, Vector3(30, 5, 30), Vector3(3, 10, 45), wall_o)
	add_box(world_root, Vector3(65, 5, 15), Vector3(3, 10, 60), wall_o)
	add_box(world_root, Vector3(48, 1.5, -46), Vector3(3, 3, 3), crate)
	add_box(world_root, Vector3(51.5, 1.5, -46), Vector3(3, 3, 3), crate)

	spawn_bot(Vector3(52, 0, -54), -140)
	spawn_bot(Vector3(-6, 0, 24), 200)
	spawn_bot(Vector3(38, 0, -38), 160)

func spawn_bot(pos: Vector3, rot_y_deg: float):
	var bot = create_ct_model(pos, 1.0)
	bot.rotation_degrees = Vector3(0, rot_y_deg, 0)
	world_root.add_child(bot)
	bot.set_meta("anim", {
		"t": randf() * 10.0,
		"phase": randf() * PI * 2.0,
		"flinch": 0.0,
		"base_rot": rot_y_deg,
		"origin": bot.position
	})
	bots.append(bot)

func create_ct_model(pos: Vector3, sc := 1.0) -> Node3D:
	var root = Node3D.new()
	root.position = pos
	root.scale = Vector3(sc, sc, sc)
	var uniform = make_mat(Color(0.16, 0.22, 0.3))
	var vest = make_mat(Color(0.12, 0.14, 0.16))
	var mask = make_mat(Color(0.08, 0.08, 0.09))
	var skin = make_mat(Color(0.83, 0.65, 0.45))

	var legs = Node3D.new()
	legs.name = "Legs"
	root.add_child(legs)
	add_box(legs, Vector3(-0.24, 0.55, 0), Vector3(0.34, 1.1, 0.36), uniform, false)
	add_box(legs, Vector3(0.24, 0.55, 0), Vector3(0.34, 1.1, 0.36), uniform, false)

	var torso = Node3D.new()
	torso.name = "Torso"
	root.add_child(torso)
	add_box(torso, Vector3(0, 1.65, 0), Vector3(0.84, 1.12, 0.46), uniform, false)
	add_box(torso, Vector3(0, 1.7, 0), Vector3(0.92, 0.92, 0.52), vest, false)
	add_box(torso, Vector3(-0.62, 1.72, 0.05), Vector3(0.28, 0.95, 0.3), uniform, false)
	add_box(torso, Vector3(0.62, 1.72, 0.25), Vector3(0.28, 0.95, 0.3), uniform, false)

	var head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 2.4, 0)
	torso.add_child(head)
	add_box(head, Vector3(0, 0.2, 0), Vector3(0.48, 0.52, 0.48), skin, false)
	add_box(head, Vector3(0, 0.22, 0.24), Vector3(0.44, 0.36, 0.2), mask, false)

	var ak = Node3D.new()
	ak.position = Vector3(0.35, 1.5, 0.7)
	torso.add_child(ak)
	build_ak_model(ak, 1.0, false)
	return root

func build_ak_model(parent: Node3D, scale_mul: float, detailed: bool) -> Node3D:
	var metal = make_mat(Color(0.12, 0.12, 0.13))
	var wood = make_wood_mat()
	var root = Node3D.new()
	root.scale = Vector3.ONE * scale_mul
	parent.add_child(root)
	add_box(root, Vector3(0, 0, 0), Vector3(0.13, 0.18, 0.56), metal, false)
	add_box(root, Vector3(0, -0.01, -0.38), Vector3(0.11, 0.13, 0.32), wood, false)
	add_box(root, Vector3(0, -0.02, 0.42), Vector3(0.12, 0.18, 0.36), wood, false)
	add_box(root, Vector3(0, -0.22, 0.2), Vector3(0.09, 0.26, 0.14), wood, false)
	add_box(root, Vector3(0, -0.22, -0.1), Vector3(0.09, 0.28, 0.16), metal, false)
	return root

func setup_player():
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1.0, 80)
	var col = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	player.add_child(col)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0.65, 0)
	camera.fov = 86
	player.add_child(camera)
	add_child(player)

	view_hands = Node3D.new()
	camera.add_child(view_hands)
	view_gun = Node3D.new()
	view_gun.position = Vector3(0.28, -0.3, -0.55)
	view_hands.add_child(view_gun)
	build_ak_model(view_gun, 1.35, true)

	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1, 0.82, 0.35)
	flash_light.light_energy = 0.0
	flash_light.omni_range = 8.0
	view_gun.add_child(flash_light)
	flash_mesh = MeshInstance3D.new()
	var fm = SphereMesh.new()
	fm.radius = 0.14
	fm.height = 0.28
	flash_mesh.mesh = fm
	flash_mesh.visible = false
	view_gun.add_child(flash_mesh)

func setup_ui():
	var layer = CanvasLayer.new()
	add_child(layer)

	# MENU
	menu_ui = Control.new()
	menu_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu_ui)

	var bg = ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.12, 0.85)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_ui.add_child(bg)

	var title = Label.new()
	title.text = "COUNTER-STRIKE 2"
	title.add_theme_font_size_override("font_size", 48)
	title.position = Vector2(80, 80)
	menu_ui.add_child(title)

	var start_btn = Button.new()
	start_btn.text = "НАЧАТЬ"
	start_btn.position = Vector2(80, 200)
	start_btn.size = Vector2(340, 80)
	start_btn.add_theme_font_size_override("font_size", 26)
	start_btn.pressed.connect(on_start_pressed)
	menu_ui.add_child(start_btn)

	# LOADING
	loading_ui = Control.new()
	loading_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(loading_ui)
	var lbg = ColorRect.new()
	lbg.color = Color(0.15, 0.15, 0.18)
	lbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading_ui.add_child(lbg)
	var ltxt = Label.new()
	ltxt.text = "Загрузка DUST 2..."
	ltxt.add_theme_font_size_override("font_size", 32)
	ltxt.position = Vector2(80, 300)
	loading_ui.add_child(ltxt)
	load_bar = ColorRect.new()
	load_bar.color = Color(0.2, 0.75, 1.0)
	load_bar.position = Vector2(80, 400)
	load_bar.size = Vector2(0, 20)
	loading_ui.add_child(load_bar)

	# HUD
	hud_ui = Control.new()
	hud_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud_ui)

	minimap_player_dot = ColorRect.new()
	minimap_player_dot.color = Color(1, 0.85, 0.1)
	minimap_player_dot.position = Vector2(100, 100)
	minimap_player_dot.size = Vector2(10, 10)
	hud_ui.add_child(minimap_player_dot)

	timer_label = Label.new()
	timer_label.text = "1:45"
	timer_label.add_theme_font_size_override("font_size", 30)
	timer_label.position = Vector2(595, 10)
	hud_ui.add_child(timer_label)

	score_label = Label.new()
	score_label.text = "0 | 0"
	score_label.add_theme_font_size_override("font_size", 22)
	score_label.position = Vector2(590, 50)
	hud_ui.add_child(score_label)

	round_label = Label.new()
	round_label.text = "Раунд 1/8"
	round_label.add_theme_font_size_override("font_size", 16)
	round_label.position = Vector2(505, 45)
	hud_ui.add_child(round_label)

	hp_label = Label.new()
	hp_label.text = "HP 100"
	hp_label.add_theme_font_size_override("font_size", 26)
	hp_label.position = Vector2(420, 650)
	hud_ui.add_child(hp_label)

	ammo_label = Label.new()
	ammo_label.text = "30 / 90"
	ammo_label.add_theme_font_size_override("font_size", 28)
	ammo_label.position = Vector2(760, 650)
	hud_ui.add_child(ammo_label)

	bomb_hint = Label.new()
	bomb_hint.text = "BOMB: PRESS PLANT"
	bomb_hint.add_theme_font_size_override("font_size", 20)
	bomb_hint.position = Vector2(450, 300)
	bomb_hint.visible = false
	hud_ui.add_child(bomb_hint)

	planted_label = Label.new()
	planted_label.text = "BOMB PLANTED!"
	planted_label.add_theme_font_size_override("font_size", 26)
	planted_label.position = Vector2(520, 90)
	planted_label.visible = false
	hud_ui.add_child(planted_label)

	var fire_btn = Button.new()
	fire_btn.text = "FIRE"
	fire_btn.position = Vector2(1090, 510)
	fire_btn.size = Vector2(160, 160)
	fire_btn.pressed.connect(shoot)
	hud_ui.add_child(fire_btn)

	var jump_btn = Button.new()
	jump_btn.text = "JUMP"
	jump_btn.position = Vector2(1100, 360)
	jump_btn.size = Vector2(130, 130)
	jump_btn.pressed.connect(jump)
	hud_ui.add_child(jump_btn)

	var reload_btn = Button.new()
	reload_btn.text = "R"
	reload_btn.position = Vector2(970, 510)
	reload_btn.size = Vector2(95, 95)
	reload_btn.pressed.connect(reload_weapon)
	hud_ui.add_child(reload_btn)

	var plant_btn = Button.new()
	plant_btn.text = "PLANT"
	plant_btn.position = Vector2(560, 590)
	plant_btn.size = Vector2(160, 70)
	plant_btn.pressed.connect(try_plant_bomb)
	hud_ui.add_child(plant_btn)

	# END
	end_ui = Control.new()
	end_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(end_ui)
	var ebg = ColorRect.new()
	ebg.color = Color(0, 0, 0, 0.9)
	ebg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_ui.add_child(ebg)
	end_title = Label.new()
	end_title.add_theme_font_size_override("font_size", 60)
	end_title.position = Vector2(300, 220)
	end_title.size = Vector2(680, 100)
	end_ui.add_child(end_title)
	end_score = Label.new()
	end_score.add_theme_font_size_override("font_size", 34)
	end_score.position = Vector2(400, 340)
	end_score.size = Vector2(480, 60)
	end_ui.add_child(end_score)
	var restart = Button.new()
	restart.text = "MENU"
	restart.position = Vector2(480, 460)
	restart.size = Vector2(320, 70)
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	end_ui.add_child(restart)

func show_state(s: String):
	state = s
	menu_ui.visible = s == "menu"
	loading_ui.visible = s == "loading"
	hud_ui.visible = s == "playing"
	end_ui.visible = s == "over"
	menu_cam.current = s == "menu"
	load_cam.current = s == "loading"
	camera.current = s == "playing"
	view_hands.visible = s == "playing"

func on_start_pressed():
	show_state("loading")
	loading_progress = 0.0
	load_bar.size.x = 0

func start_game():
	show_state("playing")
	round_num = 1
	score_ct = 0
	score_t = 0
	start_round()

func start_round():
	round_active = true
	current_time = round_time
	bomb_planted = false
	bomb_timer = 0.0
	hp = 100
	armor = 100
	ammo = 30
	reserve = 90
	has_bomb = true
	reloading = false
	if bomb_node != null:
		bomb_node.queue_free()
		bomb_node = null
	player.position = Vector3(0, 1.0, 80)
	player.velocity = Vector3.ZERO
	yaw = 0
	pitch = 0
	player.rotation.y = 0
	camera.rotation.x = 0
	round_label.text = "Раунд %d/%d" % [round_num, total_rounds]
	bomb_hint.visible = false
	planted_label.visible = false
	update_ui()

func update_ui():
	score_label.text = "%d | %d" % [score_ct, score_t]
	hp_label.text = "HP %d" % hp
	ammo_label.text = "%d / %d" % [ammo, reserve]

func _input(event):
	if state != "playing":
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < 430 and event.position.y > 280 and move_id == -1:
				move_id = event.index
				move_origin = event.position
			elif look_id == -1:
				look_id = event.index
		else:
			if event.index == move_id:
				move_id = -1
				move_vec = Vector2.ZERO
			elif event.index == look_id:
				look_id = -1
				look_vec = Vector2.ZERO
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			move_vec = ((event.position - move_origin) / 110.0).limit_length(1.0)
		elif event.index == look_id:
			look_vec = event.relative

func _process(delta):
	if state == "menu":
		if menu_ct:
			menu_ct.rotation.y += delta * 0.25
	elif state == "loading":
		loading_progress += delta / 2.6
		load_bar.size.x = 700.0 * clamp(loading_progress, 0.0, 1.0)
		if loading_progress >= 1.0:
			start_game()
	elif state == "playing" and round_active:
		if not bomb_planted:
			current_time -= delta
			if current_time <= 0:
				end_round("CT")
			else:
				timer_label.text = fmt_time(max(0, current_time))
		else:
			bomb_timer -= delta
			if bomb_timer <= 0:
				end_round("T")
			else:
				timer_label.text = "BOMB %d" % int(ceil(bomb_timer))
		var dist = Vector2(player.position.x - 48, player.position.z + 46).length()
		bomb_hint.visible = has_bomb and not bomb_planted and dist < 7
		update_view_model(delta)
		update_bots(delta)
		var nx = (player.position.x + 75.0) / 150.0
		var nz = (player.position.z + 75.0) / 170.0
		minimap_player_dot.position = Vector2(20 + clamp(nx, 0.0, 1.0) * 170.0 - 5,
			20 + clamp(nz, 0.0, 1.0) * 170.0 - 5)

func update_view_model(delta):
	recoil_offset = recoil_offset.lerp(Vector3.ZERO, delta * 9.0)
	recoil_rot = recoil_rot.lerp(Vector3.ZERO, delta * 9.0)
	sway = sway.lerp(Vector2.ZERO, delta * 8.0)
	var speed_factor = clamp(Vector2(player.velocity.x, player.velocity.z).length() / 6.5, 0.0, 1.0)
	bob_time += delta * (3.5 + speed_factor * 8.0)
	var bob_x = sin(bob_time) * 0.014 * speed_factor
	var bob_y = abs(cos(bob_time)) * 0.012 * speed_factor
	var reload_dip := 0.0
	var reload_rot := 0.0
	if reloading:
		var p = 1.0 - reload_timer / 1.1
		reload_dip = -sin(p * PI) * 0.22
		reload_rot = -sin(p * PI) * 22.0
	land_dip = lerp(land_dip, 0.0, delta * 8.0)
	var base_pos = Vector3(0.28, -0.3, -0.55)
	view_gun.position = base_pos + recoil_offset + Vector3(bob_x + sway.x, -bob_y + reload_dip - land_dip, 0.0)
	view_gun.rotation_degrees = Vector3(-2 + rad_to_deg(recoil_rot.x) + reload_rot * 0.35, sway.y * 8.0, rad_to_deg(recoil_rot.z) + reload_rot)
	flash_light.light_energy = lerp(flash_light.light_energy, 0.0, delta * 30.0)
	if flash_light.light_energy < 0.05:
		flash_mesh.visible = false
	if reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			reloading = false
			var need = 30 - ammo
			var take = min(need, reserve)
			ammo += take
			reserve -= take
			update_ui()

func update_bots(delta):
	for bot in bots:
		var a: Dictionary = bot.get_meta("anim")
		a.t += delta
		var node: Node3D = bot
		var torso = node.get_node_or_null("Torso")
		if torso:
			torso.position.y = sin(a.t * 1.6 + a.phase) * 0.02
			torso.rotation_degrees.z = sin(a.t * 1.2 + a.phase) * 1.5
		var head = node.get_node_or_null("Torso/Head")
		if head:
			head.rotation_degrees.y = sin(a.t * 0.8 + a.phase) * 25.0
		var ppos = player.position if player else Vector3.ZERO
		var dist = node.position.distance_to(ppos)
		if dist < 20.0 and dist > 0.1:
			var target_yaw = rad_to_deg(atan2(ppos.x - node.position.x, ppos.z - node.position.z))
			node.rotation_degrees.y = lerp_angle(deg_to_rad(node.rotation_degrees.y), deg_to_rad(target_yaw), delta * 2.5)

func fmt_time(s: float) -> String:
	return "%d:%02d" % [int(s / 60), int(s) % 60]

func _physics_process(delta):
	if state != "playing" or player == null:
		return
	yaw -= look_vec.x * 0.003
	pitch -= look_vec.y * 0.003
	pitch = clamp(pitch, -1.45, 1.45)
	player.rotation.y = yaw
	camera.rotation.x = pitch
	sway += look_vec * 0.05
	sway = sway.limit_length(0.06)
	var dir = Vector3(move_vec.x, 0, move_vec.y)
	dir = player.transform.basis * dir
	dir.y = 0
	player.velocity.x = dir.x * 6.5
	player.velocity.z = dir.z * 6.5
	var grounded = player.is_on_floor()
	if not grounded:
		player.velocity.y -= 20.0 * delta
	else:
		player.velocity.y = -1.0
		if not was_on_floor:
			land_dip = 0.08
	was_on_floor = grounded
	player.move_and_slide()
	if player.position.x > 30 and player.position.z > -20 and player.position.z < 45:
		loc_label.text = "Long A"
	elif player.position.x > 32 and player.position.z <= -20:
		loc_label.text = "Site A"
	elif player.position.x < -28:
		loc_label.text = "B Tunnels"
	elif player.position.z > 62:
		loc_label.text = "T Spawn"
	else:
		loc_label.text = "Mid"

func jump():
	if player and player.is_on_floor():
		player.velocity.y = 7.5

func shoot():
	if not round_active or reloading:
		return
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_shot < 0.105:
		return
	if ammo <= 0:
		reload_weapon()
		return
	last_shot = now
	ammo -= 1
	update_ui()
	recoil_offset += Vector3(randf_range(-0.01, 0.01), 0.02, 0.09)
	recoil_rot += Vector3(0.045, randf_range(-0.005, 0.005), randf_range(-0.01, 0.01))
	pitch += 0.018
	pitch = clamp(pitch, -1.45, 1.45)
	flash_light.light_energy = 7.0
	flash_mesh.visible = true
	flash_mesh.scale = Vector3.ONE * randf_range(0.8, 1.35)
	var space = get_world_3d().direct_space_state
	var from = camera.global_position
	var to = from - camera.global_transform.basis.z * 120.0
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player.get_rid()]
	var result = space.intersect_ray(query)
	if result:
		for bot in bots:
			var a: Dictionary = bot.get_meta("anim")
			if bot.position.distance_to(result.position) < 4.0:
				a.flinch = 0.5

func reload_weapon():
	if reloading or reserve <= 0 or ammo >= 30:
		return
	reloading = true
	reload_timer = 1.1

func try_plant_bomb():
	if not has_bomb or bomb_planted or not round_active:
		return
	var dist = Vector2(player.position.x - 48, player.position.z + 46).length()
	if dist < 7:
		bomb_planted = true
		bomb_timer = 40.0
		has_bomb = false
		planted_label.visible = true
		bomb_hint.visible = false
		bomb_node = Node3D.new()
		bomb_node.position = Vector3(player.position.x, 0.15, player.position.z)
		add_child(bomb_node)

func end_round(winner: String):
	if not round_active:
		return
	round_active = false
	if winner == "CT":
		score_ct += 1
	else:
		score_t += 1
	update_ui()
	if round_num >= total_rounds:
		end_game()
	else:
		round_num += 1
		start_round()

func end_game():
	show_state("over")
	var win = score_t > score_ct
	end_title.text = "T WIN" if win else "CT WIN"
	end_score.text = "CT %d : %d T" % [score_ct, score_t]
