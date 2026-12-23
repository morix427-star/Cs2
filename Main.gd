extends Node3D

# ==== Состояние игры ====
var player: CharacterBody3D
var camera: Camera3D
var yaw := 0.0
var pitch := 0.0

var hp := 100
var ammo := 30
var reserve := 90
var has_bomb := true

var bomb_planted := false
var bomb_timer := 0.0
var bomb_node: Node3D

var round_num := 1
var total_rounds := 8
var score_ct := 0
var score_t := 0
var round_time := 105.0
var current_time := 105.0
var round_active := false
var game_started := false
var last_shot := 0.0

# ==== UI ====
var menu_ui: Control
var hud_ui: Control
var end_ui: Control
var timer_label: Label
var round_label: Label
var score_label: Label
var hp_label: Label
var ammo_label: Label
var bomb_hint: Label
var bomb_planted_label: Label
var end_title: Label
var end_score: Label

# ==== Touch ====
var move_touch_vec := Vector2.ZERO
var look_touch_vec := Vector2.ZERO
var move_touch_id := -1
var look_touch_id := -1
var move_origin := Vector2.ZERO

func _ready():
	setup_world()
	setup_player()
	setup_ui()
	menu_ui.visible = true
	hud_ui.visible = false
	end_ui.visible = false

# ============================================================
#  МИР — DUST 2 (упрощённо)
# ============================================================
func setup_world():
	# Свет
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)

	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var skym = ProceduralSkyMaterial.new()
	skym.sky_top_color = Color(0.4, 0.6, 0.9)
	skym.sky_horizon_color = Color(0.9, 0.85, 0.7)
	sky.sky_material = skym
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = Color(0.83, 0.77, 0.66)
	e.fog_density = 0.005
	env.environment = e
	add_child(env)

	# Земля
	var ground = StaticBody3D.new()
	var gm = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(200, 200)
	gm.mesh = pm
	gm.material_override = make_mat(Color(0.83, 0.77, 0.66))
	ground.add_child(gm)
	var gcol = CollisionShape3D.new()
	gcol.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcol)
	add_child(ground)

	# Стены
	var wall_c = Color(0.8, 0.72, 0.57)
	add_wall(Vector3(0, 6, -100), Vector3(200, 12, 4), wall_c)
	add_wall(Vector3(0, 6, 100), Vector3(200, 12, 4), wall_c)
	add_wall(Vector3(-100, 6, 0), Vector3(4, 12, 200), wall_c)
	add_wall(Vector3(100, 6, 0), Vector3(4, 12, 200), wall_c)
	add_wall(Vector3(-20, 4, 0), Vector3(40, 8, 4), wall_c)
	add_wall(Vector3(0, 4, 20), Vector3(4, 8, 40), wall_c)
	add_wall(Vector3(30, 4, -30), Vector3(40, 8, 4), wall_c)
	add_wall(Vector3(60, 4, -20), Vector3(4, 8, 60), wall_c)
	add_wall(Vector3(90, 4, -20), Vector3(4, 8, 60), wall_c)

	# Ящики
	var crate_c = Color(0.55, 0.43, 0.28)
	add_wall(Vector3(20, 1.5, 10), Vector3(3, 3, 3), crate_c)
	add_wall(Vector3(25, 1.5, 15), Vector3(3, 3, 3), crate_c)
	add_wall(Vector3(-30, 1.5, 20), Vector3(3, 3, 3), crate_c)
	add_wall(Vector3(50, 3, 50), Vector3(6, 6, 6), crate_c)
	add_wall(Vector3(-50, 1.5, 50), Vector3(3, 3, 3), crate_c)

	# Зона закладки
	var site = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 7
	cyl.bottom_radius = 7
	cyl.height = 0.1
	site.mesh = cyl
	var smat = StandardMaterial3D.new()
	smat.albedo_color = Color(1, 0.3, 0.2, 0.35)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	site.material_override = smat
	site.position = Vector3(60, 0.05, 60)
	add_child(site)

	# Модели спецназа
	create_ct_model(Vector3(-5, 0, 30))
	create_ct_model(Vector3(5, 0, 35))

func make_mat(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	return m

func add_wall(pos: Vector3, size: Vector3, color: Color):
	var body = StaticBody3D.new()
	body.position = pos
	var mesh = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = make_mat(color)
	body.add_child(mesh)
	var col = CollisionShape3D.new()
	var bs = BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	add_child(body)

# ============================================================
#  МОДЕЛЬ СПЕЦНАЗА (Counter-Terrorist)
# ============================================================
func create_ct_model(pos: Vector3):
	var root = Node3D.new()
	root.position = pos

	var skin = make_mat(Color(0.83, 0.65, 0.45))
	var uniform = make_mat(Color(0.16, 0.25, 0.37))
	var vest = make_mat(Color(0.1, 0.12, 0.18))
	var gun = make_mat(Color(0.13, 0.13, 0.13))
	var goggle = make_mat(Color(0, 1, 0.66))

	# Ноги
	add_part(root, Vector3(-0.22, 0.55, 0), Vector3(0.35, 1.1, 0.35), uniform)
	add_part(root, Vector3(0.22, 0.55, 0), Vector3(0.35, 1.1, 0.35), uniform)
	# Ботинки
	add_part(root, Vector3(-0.22, 0.12, 0.1), Vector3(0.38, 0.25, 0.55), vest)
	add_part(root, Vector3(0.22, 0.12, 0.1), Vector3(0.38, 0.25, 0.55), vest)
	# Торс
	add_part(root, Vector3(0, 1.65, 0), Vector3(0.85, 1.1, 0.45), uniform)
	# Жилет
	add_part(root, Vector3(0, 1.7, 0), Vector3(0.9, 0.9, 0.5), vest)
	add_part(root, Vector3(0, 1.35, 0), Vector3(0.95, 0.2, 0.55), vest)
	# Руки
	add_part(root, Vector3(-0.6, 1.7, 0), Vector3(0.28, 1, 0.28), uniform)
	add_part(root, Vector3(0.6, 1.7, 0), Vector3(0.28, 1, 0.28), uniform)
	# Перчатки
	add_part(root, Vector3(-0.6, 1.15, 0.05), Vector3(0.3, 0.25, 0.3), vest)
	add_part(root, Vector3(0.6, 1.15, 0.05), Vector3(0.3, 0.25, 0.3), vest)
	# Голова
	add_part(root, Vector3(0, 2.65, 0), Vector3(0.5, 0.55, 0.5), skin)
	# Шлем
	var helmet = MeshInstance3D.new()
	var sph = SphereMesh.new()
	sph.radius = 0.34
	sph.height = 0.68
	helmet.mesh = sph
	helmet.material_override = vest
	helmet.position = Vector3(0, 2.85, 0)
	root.add_child(helmet)
	# Очки
	add_part(root, Vector3(0, 2.7, 0.26), Vector3(0.45, 0.15, 0.1), goggle)
	# Наушники
	add_part(root, Vector3(-0.28, 2.65, 0), Vector3(0.12, 0.25, 0.2), vest)
	add_part(root, Vector3(0.28, 2.65, 0), Vector3(0.12, 0.25, 0.2), vest)
	# Оружие (M4)
	add_part(root, Vector3(0.4, 1.45, 0.55), Vector3(0.12, 0.18, 0.9), gun)
	add_part(root, Vector3(0.4, 1.45, 1.2), Vector3(0.06, 0.06, 0.7), gun)
	add_part(root, Vector3(0.4, 1.25, 0.4), Vector3(0.08, 0.3, 0.15), gun)
	add_part(root, Vector3(0.4, 1.45, 0.0), Vector3(0.1, 0.15, 0.4), gun)
	add_part(root, Vector3(0.4, 1.58, 0.3), Vector3(0.05, 0.1, 0.15), gun)
	# Патч CT
	add_part(root, Vector3(0, 1.85, 0.28), Vector3(0.2, 0.2, 0.02), make_mat(Color(0, 0.66, 1)))

	add_child(root)

func add_part(parent: Node3D, pos: Vector3, size: Vector3, mat: Material):
	var mesh = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = mat
	mesh.position = pos
	parent.add_child(mesh)

# ============================================================
#  ИГРОК
# ============================================================
func setup_player():
	player = CharacterBody3D.new()
	player.position = Vector3(0, 2, 20)
	var col = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	player.add_child(col)

	camera = Camera3D.new()
	camera.position = Vector3(0, 0.7, 0)
	camera.fov = 90
	camera.current = true
	player.add_child(camera)

	add_child(player)

# ============================================================
#  UI
# ============================================================
func setup_ui():
	var layer = CanvasLayer.new()
	add_child(layer)

	# ==== MENU ====
	menu_ui = Control.new()
	menu_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu_ui)

	var bg = ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_ui.add_child(bg)

	var title = Label.new()
	title.text = "COUNTER-STRIKE"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	title.position = Vector2(80, 120)
	menu_ui.add_child(title)

	var sub = Label.new()
	sub.text = "DE_DUST2  •  8 РАУНДОВ  •  ЗАКЛАДКА БОМБЫ"
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	sub.position = Vector2(80, 210)
	menu_ui.add_child(sub)

	var panel = ColorRect.new()
	panel.color = Color(0.1, 0.15, 0.22, 0.8)
	panel.position = Vector2(80, 280)
	panel.size = Vector2(500, 200)
	menu_ui.add_child(panel)

	var info = Label.new()
	info.text = "  Карта: DE_DUST2\n  Раундов: 8\n  Режим: Закладка бомбы\n  Цель T: заложить бомбу\n  Цель CT: не дать заложить"
	info.add_theme_font_size_override("font_size", 18)
	info.position = Vector2(100, 290)
	menu_ui.add_child(info)

	var play = Button.new()
	play.text = "  ▶  ИГРАТЬ"
	play.custom_minimum_size = Vector2(340, 60)
	play.position = Vector2(80, 520)
	play.add_theme_font_size_override("font_size", 22)
	play.pressed.connect(start_game)
	menu_ui.add_child(play)

	var quit = Button.new()
	quit.text = "  ВЫХОД"
	quit.custom_minimum_size = Vector2(340, 50)
	quit.position = Vector2(80, 590)
	quit.add_theme_font_size_override("font_size", 18)
	quit.pressed.connect(func(): get_tree().quit())
	menu_ui.add_child(quit)

	# ==== HUD ====
	hud_ui = Control.new()
	hud_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud_ui)

	# Прицел
	var cross = Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 24)
	cross.add_theme_color_override("font_color", Color(0, 1, 0))
	cross.position = Vector2(630, 350)
	hud_ui.add_child(cross)

	# Таймер
	timer_label = Label.new()
	timer_label.add_theme_font_size_override("font_size", 34)
	timer_label.position = Vector2(580, 20)
	timer_label.size = Vector2(200, 40)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_ui.add_child(timer_label)

	round_label = Label.new()
	round_label.add_theme_font_size_override("font_size", 16)
	round_label.position = Vector2(580, 60)
	round_label.size = Vector2(200, 30)
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_ui.add_child(round_label)

	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 20)
	score_label.position = Vector2(500, 25)
	hud_ui.add_child(score_label)

	hp_label = Label.new()
	hp_label.add_theme_font_size_override("font_size", 26)
	hp_label.add_theme_color_override("font_color", Color(0.3, 1, 0.3))
	hp_label.position = Vector2(30, 660)
	hud_ui.add_child(hp_label)

	ammo_label = Label.new()
	ammo_label.add_theme_font_size_override("font_size", 26)
	ammo_label.position = Vector2(1050, 660)
	hud_ui.add_child(ammo_label)

	bomb_hint = Label.new()
	bomb_hint.text = "💣 ЗАЛОЖИТЕ БОМБУ (кнопка PLANT)"
	bomb_hint.add_theme_font_size_override("font_size", 22)
	bomb_hint.add_theme_color_override("font_color", Color(1, 0.5, 0))
	bomb_hint.position = Vector2(430, 350)
	bomb_hint.visible = false
	hud_ui.add_child(bomb_hint)

	bomb_planted_label = Label.new()
	bomb_planted_label.text = "💣 БОМБА ЗАЛОЖЕНА!"
	bomb_planted_label.add_theme_font_size_override("font_size", 28)
	bomb_planted_label.add_theme_color_override("font_color", Color(1, 0.2, 0.2))
	bomb_planted_label.position = Vector2(480, 110)
	bomb_planted_label.visible = false
	hud_ui.add_child(bomb_planted_label)

	# Кнопки управления
	var fire_btn = Button.new()
	fire_btn.text = "FIRE"
	fire_btn.custom_minimum_size = Vector2(150, 150)
	fire_btn.position = Vector2(1080, 520)
	fire_btn.add_theme_font_size_override("font_size", 22)
	fire_btn.pressed.connect(shoot)
	hud_ui.add_child(fire_btn)

	var jump_btn = Button.new()
	jump_btn.text = "JUMP"
	jump_btn.custom_minimum_size = Vector2(120, 120)
	jump_btn.position = Vector2(1095, 370)
	jump_btn.pressed.connect(jump)
	hud_ui.add_child(jump_btn)

	var reload_btn = Button.new()
	reload_btn.text = "R"
	reload_btn.custom_minimum_size = Vector2(90, 90)
	reload_btn.position = Vector2(960, 520)
	reload_btn.pressed.connect(reload_weapon)
	hud_ui.add_child(reload_btn)

	var plant_btn = Button.new()
	plant_btn.text = "PLANT"
	plant_btn.custom_minimum_size = Vector2(140, 70)
	plant_btn.position = Vector2(570, 600)
	plant_btn.add_theme_font_size_override("font_size", 18)
	plant_btn.pressed.connect(try_plant_bomb)
	hud_ui.add_child(plant_btn)

	# ==== END ====
	end_ui = Control.new()
	end_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(end_ui)

	var ebg = ColorRect.new()
	ebg.color = Color(0, 0, 0, 0.9)
	ebg.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_ui.add_child(ebg)

	end_title = Label.new()
	end_title.add_theme_font_size_override("font_size", 72)
	end_title.position = Vector2(300, 220)
	end_title.size = Vector2(680, 100)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_ui.add_child(end_title)

	end_score = Label.new()
	end_score.add_theme_font_size_override("font_size", 36)
	end_score.add_theme_color_override("font_color", Color(1, 0.58, 0))
	end_score.position = Vector2(400, 340)
	end_score.size = Vector2(480, 60)
	end_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_ui.add_child(end_score)

	var restart = Button.new()
	restart.text = "  ИГРАТЬ СНОВА"
	restart.custom_minimum_size = Vector2(340, 60)
	restart.position = Vector2(470, 450)
	restart.add_theme_font_size_override("font_size", 20)
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	end_ui.add_child(restart)

	# Touch-зоны (невидимые)
	var move_zone = Control.new()
	move_zone.position = Vector2(0, 300)
	move_zone.size = Vector2(400, 400)
	hud_ui.add_child(move_zone)
	move_zone.set_meta("zone", "move")

	var look_zone = Control.new()
	look_zone.position = Vector2(500, 100)
	look_zone.size = Vector2(780, 500)
	hud_ui.add_child(look_zone)
	look_zone.set_meta("zone", "look")

# ============================================================
#  УПРАВЛЕНИЕ КАСАНИЯМИ
# ============================================================
func _input(event):
	if not game_started:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < 400 and event.position.y > 300 and move_touch_id == -1:
				move_touch_id = event.index
				move_origin = event.position
			elif look_touch_id == -1:
				look_touch_id = event.index
		else:
			if event.index == move_touch_id:
				move_touch_id = -1
				move_touch_vec = Vector2.ZERO
			elif event.index == look_touch_id:
				look_touch_id = -1
				look_touch_vec = Vector2.ZERO
	elif event is InputEventScreenDrag:
		if event.index == move_touch_id:
			var delta = event.position - move_origin
			move_touch_vec = (delta / 100.0).limit_length(1.0)
		elif event.index == look_touch_id:
			look_touch_vec = event.relative

# ============================================================
#  ИГРОВАЯ ЛОГИКА
# ============================================================
func start_game():
	game_started = true
	round_num = 1
	score_ct = 0
	score_t = 0
	menu_ui.visible = false
	hud_ui.visible = true
	end_ui.visible = false
	start_round()

func start_round():
	round_active = true
	current_time = round_time
	bomb_planted = false
	bomb_timer = 0
	hp = 100
	ammo = 30
	reserve = 90
	has_bomb = true
	if bomb_node != null:
		bomb_node.queue_free()
		bomb_node = null
	player.position = Vector3(0, 2, 20)
	player.velocity = Vector3.ZERO
	yaw = 0
	pitch = 0
	player.rotation.y = 0
	camera.rotation.x = 0
	round_label.text = "Раунд %d/%d" % [round_num, total_rounds]
	bomb_hint.visible = false
	bomb_planted_label.visible = false
	update_ui()

func _process(delta):
	if not game_started:
		return
	if not round_active:
		return

	if not bomb_planted:
		current_time -= delta
		if current_time <= 0:
			end_round("CT")
			return
		timer_label.text = format_time(max(0, current_time))
	else:
		bomb_timer -= delta
		if bomb_timer <= 0:
			end_round("T")
			return
		timer_label.text = "💣 %d" % int(ceil(bomb_timer))

	# Подсказка закладки
	var dist = Vector2(player.position.x - 60, player.position.z - 60).length()
	bomb_hint.visible = has_bomb and not bomb_planted and dist < 7

func format_time(s: float) -> String:
	var m = int(s / 60)
	var sec = int(s) % 60
	return "%d:%02d" % [m, sec]

func _physics_process(delta):
	if not game_started or not player:
		return

	# Look
	yaw -= look_touch_vec.x * 0.003
	pitch -= look_touch_vec.y * 0.003
	pitch = clamp(pitch, -1.5, 1.5)
	player.rotation.y = yaw
	camera.rotation.x = pitch

	# Move
	var dir = Vector3(move_touch_vec.x, 0, move_touch_vec.y)
	dir = player.transform.basis * dir
	dir.y = 0
	var speed = 6.0
	var target_vel = dir * speed

	# Гравитация
	if not player.is_on_floor():
		player.velocity.y -= 18.0 * delta
	else:
		player.velocity.y = -1.0

	player.velocity.x = target_vel.x
	player.velocity.z = target_vel.z
	player.move_and_slide()

func jump():
	if player and player.is_on_floor():
		player.velocity.y = 7.0

func shoot():
	if not round_active:
		return
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_shot < 0.12:
		return
	if ammo <= 0:
		reload_weapon()
		return
	last_shot = now
	ammo -= 1
	update_ui()

	# Вспышка выстрела
	var flash = OmniLight3D.new()
	flash.light_color = Color(1, 0.85, 0.3)
	flash.light_energy = 6.0
	flash.omni_range = 6.0
	flash.position = camera.global_position
	add_child(flash)
	get_tree().create_timer(0.06).timeout.connect(flash.queue_free)

	# Raycast попадания
	var space = get_world_3d().direct_space_state
	var from = camera.global_position
	var to = from - camera.global_transform.basis.z * 100.0
	var query = PhysicsRayQueryParameters3D.create(from, to)
	var result = space.intersect_ray(query)
	if result:
		var spark = MeshInstance3D.new()
		var sph = SphereMesh.new()
		sph.radius = 0.1
		sph.height = 0.2
		spark.mesh = sph
		spark.material_override = make_mat(Color(1, 0.9, 0.4))
		spark.position = result.position
		add_child(spark)
		get_tree().create_timer(0.5).timeout.connect(spark.queue_free)

func reload_weapon():
	if reserve <= 0 or ammo >= 30:
		return
	var need = 30 - ammo
	var take = min(need, reserve)
	ammo += take
	reserve -= take
	update_ui()

func try_plant_bomb():
	if not has_bomb or bomb_planted or not round_active:
		return
	var dist = Vector2(player.position.x - 60, player.position.z - 60).length()
	if dist < 7:
		plant_bomb()

func plant_bomb():
	bomb_planted = true
	bomb_timer = 40.0
	has_bomb = false
	bomb_planted_label.visible = true
	bomb_hint.visible = false

	# Визуальная бомба
	bomb_node = Node3D.new()
	bomb_node.position = Vector3(player.position.x, 0.15, player.position.z)
	var bmesh = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.5, 0.2, 0.3)
	bmesh.mesh = bm
	bmesh.material_override = make_mat(Color(0.1, 0.1, 0.1))
	bomb_node.add_child(bmesh)
	var blight = OmniLight3D.new()
	blight.light_color = Color(1, 0, 0)
	blight.light_energy = 3.0
	blight.omni_range = 6.0
	bomb_node.add_child(blight)
	add_child(bomb_node)

	# Мигание
	var blink_timer = Timer.new()
	blink_timer.wait_time = 0.5
	blink_timer.autostart = true
	blink_timer.timeout.connect(func():
		if bomb_node:
			blight.light_energy = 0.2 if blight.light_energy > 1 else 3.0
	)
	bomb_node.add_child(blink_timer)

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
		await get_tree().create_timer(1.5).timeout
		end_game()
	else:
		round_num += 1
		await get_tree().create_timer(2.0).timeout
		start_round()

func end_game():
	game_started = false
	hud_ui.visible = false
	end_ui.visible = true
	var win = score_t > score_ct
	end_title.text = "ПОБЕДА T" if win else "ПОБЕДА CT"
	end_title.add_theme_color_override("font_color",
		Color(1, 0.58, 0) if win else Color(0, 0.66, 1))
	end_score.text = "CT %d : %d T" % [score_ct, score_t]

func update_ui():
	score_label.text = "CT %d  :  %d T" % [score_ct, score_t]
	hp_label.text = "❤ %d" % hp
	ammo_label.text = "🔫 %d / %d" % [ammo, reserve]
