extends Node3D

# ===== Состояние =====
var state := "menu" # menu, loading, playing, round_end, over
var player: CharacterBody3D
var camera: Camera3D
var menu_cam: Camera3D
var load_cam: Camera3D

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
var load_angle := 0.0

# ===== UI =====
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
var money_label: Label
var loc_label: Label
var bomb_hint: Label
var planted_label: Label
var end_title: Label
var end_score: Label

# ===== Touch =====
var move_vec := Vector2.ZERO
var look_vec := Vector2.ZERO
var move_id := -1
var look_id := -1
var move_origin := Vector2.ZERO

# ===== Модели/карта =====
var menu_ct: Node3D
var world_root: Node3D
var bomb_node: Node3D

func _ready():
	build_menu_scene()
	build_dust2_world()
	setup_player()
	setup_ui()
	show_state("menu")

# ============================================================
#  ТЕКСТУРЫ (процедурные, без файлов)
# ============================================================
func make_sand_tex(w: int, h: int, base: Color, accent: Color) -> ImageTexture:
	var img = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var n = sin(x * 0.12) * cos(y * 0.12) * 0.04
			var c = base.lightened(n)
			if (x / 16 + y / 16) % 2 == 0:
				c = c.lerp(accent, 0.08)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func make_mat(color: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m

func make_sand_mat(base: Color, accent: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = make_sand_tex(128, 128, base, accent)
	m.uv1_scale = Vector3(4, 4, 4)
	m.roughness = 0.95
	return m

# ============================================================
#  3D МЕНЮ (фон как на скрине 1)
# ============================================================
func build_menu_scene():
	var menu_world = Node3D.new()
	menu_world.name = "MenuWorld"
	add_child(menu_world)

	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var skym = ProceduralSkyMaterial.new()
	skym.sky_top_color = Color(0.55, 0.72, 0.95)
	skym.sky_horizon_color = Color(0.95, 0.85, 0.68)
	sky.sky_material = skym
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.75
	e.fog_enabled = true
	e.fog_light_color = Color(0.92, 0.82, 0.66)
	e.fog_density = 0.008
	env.environment = e
	menu_world.add_child(env)

	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	menu_world.add_child(sun)

	# Площадка + стены Дуст2 для фона меню
	var ground = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = make_sand_mat(Color(0.86, 0.78, 0.64), Color(0.75, 0.65, 0.5))
	menu_world.add_child(ground)

	# Задняя стена с синими/оранжевыми узорами (как на скрине)
	add_menu_wall(menu_world, Vector3(0, 4, -12), Vector3(30, 8, 1), Color(0.82, 0.68, 0.52))
	add_menu_wall(menu_world, Vector3(-12, 4, -4), Vector3(1, 8, 18), Color(0.78, 0.64, 0.48))
	add_menu_wall(menu_world, Vector3(12, 4, -4), Vector3(1, 8, 18), Color(0.78, 0.64, 0.48))

	# Декор: ящики
	add_menu_wall(menu_world, Vector3(5, 0.8, -6), Vector3(2, 1.6, 2), Color(0.55, 0.45, 0.3))

	# Модель спецназа по центру
	menu_ct = create_ct_model(Vector3(0, 0, -3), true)
	menu_world.add_child(menu_ct)
	menu_ct.rotation_degrees = Vector3(0, 15, 0)

	menu_cam = Camera3D.new()
	menu_cam.position = Vector3(0.2, 2.0, 4.2)
	menu_cam.fov = 50
	menu_world.add_child(menu_cam)
	menu_cam.look_at(Vector3(0, 1.8, -3))

	# Камера загрузки Dust2 (аэросъёмка)
	load_cam = Camera3D.new()
	load_cam.position = Vector3(45, 55, 45)
	load_cam.fov = 60
	add_child(load_cam)
	load_cam.look_at(Vector3(20, 0, 10))

func add_menu_wall(parent: Node3D, pos: Vector3, size: Vector3, c: Color):
	var m = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = pos
	m.material_override = make_sand_mat(c, c.darkened(0.15))
	parent.add_child(m)

# ============================================================
#  КАРТА DUST 2 (упрощённый, но узнаваемый маршрут)
# ============================================================
func build_dust2_world():
	world_root = Node3D.new()
	world_root.name = "Dust2"
	add_child(world_root)

	var wall_mat = make_sand_mat(Color(0.82, 0.74, 0.58), Color(0.68, 0.58, 0.42))
	var wall_orange = make_sand_mat(Color(0.85, 0.62, 0.42), Color(0.7, 0.48, 0.3))
	var crate_mat = make_mat(Color(0.55, 0.44, 0.28))
	var road_mat = make_mat(Color(0.62, 0.6, 0.58))

	# Пол-песок
	var ground = StaticBody3D.new()
	var gm = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(220, 220)
	gm.mesh = pm
	gm.material_override = make_sand_mat(Color(0.84, 0.76, 0.62), Color(0.72, 0.63, 0.48))
	ground.add_child(gm)
	var gcol = CollisionShape3D.new()
	gcol.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcol)
	world_root.add_child(ground)

	# Освещение мира
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	world_root.add_child(sun)

	# ===== Геометрия Dust 2 =====
	# T Spawn (юг) -> Mid / Long / Tunnels
	add_wall(world_root, Vector3(0, 5, 95), Vector3(140, 10, 4), wall_mat)
	add_wall(world_root, Vector3(-70, 5, 0), Vector3(4, 10, 200), wall_mat)
	add_wall(world_root, Vector3(70, 5, 0), Vector3(4, 10, 200), wall_mat)

	# Mid (центр)
	add_wall(world_root, Vector3(-10, 4, 35), Vector3(30, 8, 3), wall_mat)
	add_wall(world_root, Vector3(15, 4, 20), Vector3(3, 8, 35), wall_mat)
	add_wall(world_root, Vector3(-22, 4, -10), Vector3(35, 8, 3), wall_mat)

	# Long A (правая сторона) + подъём
	add_wall(world_root, Vector3(35, 4, 45), Vector3(3, 8, 45), wall_mat)
	add_wall(world_root, Vector3(55, 4, -5), Vector3(3, 8, 40), wall_orange)
	add_wall(world_root, Vector3(45, 4, -25), Vector3(25, 8, 3), wall_orange)

	# Жёлтая машина на Long (как на скрине)
	var car = Node3D.new()
	car.position = Vector3(45, 0, 15)
	var car_body = MeshInstance3D.new()
	var cbm = BoxMesh.new()
	cbm.size = Vector3(4.2, 0.9, 1.8)
	car_body.mesh = cbm
	car_body.position.y = 0.75
	car_body.material_override = make_mat(Color(0.9, 0.72, 0.18))
	car.add_child(car_body)
	var car_top = MeshInstance3D.new()
	var ctm = BoxMesh.new()
	ctm.size = Vector3(2.2, 0.7, 1.6)
	car_top.mesh = ctm
	car_top.position = Vector3(-0.2, 1.45, 0)
	car_top.material_override = make_mat(Color(0.85, 0.68, 0.16))
	car.add_child(car_top)
	world_root.add_child(car)

	# B Tunnels (левая сторона)
	add_wall(world_root, Vector3(-40, 4, 30), Vector3(3, 8, 50), wall_orange)
	add_wall(world_root, Vector3(-58, 4, 5), Vector3(3, 8, 30), wall_orange)
	add_wall(world_root, Vector3(-48, 4, -20), Vector3(24, 8, 3), wall_mat)

	# Зона A (Bomb Site A)
	add_wall(world_root, Vector3(45, 4, -55), Vector3(40, 8, 3), wall_orange)
	add_wall(world_root, Vector3(64, 4, -35), Vector3(3, 8, 40), wall_orange)
	add_wall(world_root, Vector3(25, 4, -35), Vector3(3, 8, 30), wall_mat)

	# Ящики на A и Mid
	add_crate(world_root, Vector3(48, 1.5, -40), Vector3(3, 3, 3), crate_mat)
	add_crate(world_root, Vector3(54, 1.5, -44), Vector3(3, 3, 3), crate_mat)
	add_crate(world_root, Vector3(50, 4.5, -42), Vector3(3, 3, 3), crate_mat)
	add_crate(world_root, Vector3(2, 1.5, 10), Vector3(3, 3, 3), crate_mat)
	add_crate(world_root, Vector3(-15, 1.5, 15), Vector3(3, 3, 3), crate_mat)
	add_crate(world_root, Vector3(-45, 1.5, 5), Vector3(3, 3, 3), crate_mat)

	# Красная зона закладки A (50, -42)
	var site = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 7.0
	cyl.bottom_radius = 7.0
	cyl.height = 0.08
	site.mesh = cyl
	var smat = StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.25, 0.15, 0.35)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	site.material_override = smat
	site.position = Vector3(50, 0.06, -42)
	world_root.add_child(site)

	# Модели спецназа на карте (как союзники/цели)
	var ct1 = create_ct_model(Vector3(10, 0, 25), false)
	world_root.add_child(ct1)
	ct1.rotation_degrees = Vector3(0, 180, 0)
	var ct2 = create_ct_model(Vector3(-30, 0, 15), false)
	world_root.add_child(ct2)
	ct2.rotation_degrees = Vector3(0, 90, 0)

func add_wall(parent: Node3D, pos: Vector3, size: Vector3, mat: Material):
	var body = StaticBody3D.new()
	body.position = pos
	var m = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	body.add_child(m)
	var col = CollisionShape3D.new()
	var bs = BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	parent.add_child(body)

func add_crate(parent: Node3D, pos: Vector3, size: Vector3, mat: Material):
	var body = StaticBody3D.new()
	body.position = pos
	var m = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	body.add_child(m)
	var col = CollisionShape3D.new()
	var bs = BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	parent.add_child(body)

# ============================================================
#  МОДЕЛЬ СПЕЦНАЗА (с противогазом, шлемом, жилетом, M4)
# ============================================================
func create_ct_model(pos: Vector3, detail: bool) -> Node3D:
	var root = Node3D.new()
	root.position = pos

	var skin = make_mat(Color(0.83, 0.65, 0.45))
	var uniform = make_mat(Color(0.16, 0.22, 0.3))
	var vest = make_mat(Color(0.12, 0.14, 0.16))
	var gun = make_mat(Color(0.1, 0.1, 0.1))
	var mask = make_mat(Color(0.08, 0.08, 0.09))
	var lens = StandardMaterial3D.new()
	lens.albedo_color = Color(0.05, 0.12, 0.18)
	lens.metallic = 0.6
	lens.roughness = 0.1

	# Ноги
	add_part(root, Vector3(-0.24, 0.55, 0), Vector3(0.34, 1.1, 0.36), uniform)
	add_part(root, Vector3(0.24, 0.55, 0), Vector3(0.34, 1.1, 0.36), uniform)
	# Наколенники
	add_part(root, Vector3(-0.24, 0.65, 0.18), Vector3(0.3, 0.35, 0.12), vest)
	add_part(root, Vector3(0.24, 0.65, 0.18), Vector3(0.3, 0.35, 0.12), vest)
	# Ботинки
	add_part(root, Vector3(-0.24, 0.14, 0.12), Vector3(0.38, 0.28, 0.58), vest)
	add_part(root, Vector3(0.24, 0.14, 0.12), Vector3(0.38, 0.28, 0.58), vest)

	# Торс + разгрузка
	add_part(root, Vector3(0, 1.65, 0), Vector3(0.84, 1.12, 0.46), uniform)
	add_part(root, Vector3(0, 1.7, 0), Vector3(0.92, 0.92, 0.52), vest)
	# Подсумки
	add_part(root, Vector3(-0.22, 1.32, 0.28), Vector3(0.2, 0.25, 0.12), vest)
	add_part(root, Vector3(0.0, 1.32, 0.28), Vector3(0.2, 0.25, 0.12), vest)
	add_part(root, Vector3(0.22, 1.32, 0.28), Vector3(0.2, 0.25, 0.12), vest)

	# Руки + перчатки
	add_part(root, Vector3(-0.62, 1.72, 0.05), Vector3(0.28, 0.95, 0.3), uniform)
	add_part(root, Vector3(0.62, 1.72, 0.25), Vector3(0.28, 0.95, 0.3), uniform)
	add_part(root, Vector3(-0.62, 1.15, 0.08), Vector3(0.3, 0.25, 0.32), vest)
	add_part(root, Vector3(0.62, 1.15, 0.28), Vector3(0.3, 0.25, 0.32), vest)

	# Голова + шлем + противогаз
	add_part(root, Vector3(0, 2.6, 0), Vector3(0.48, 0.52, 0.48), skin)
	var helmet = MeshInstance3D.new()
	var sph = SphereMesh.new()
	sph.radius = 0.36
	sph.height = 0.72
	helmet.mesh = sph
	helmet.material_override = uniform
	helmet.position = Vector3(0, 2.82, 0)
	root.add_child(helmet)

	# Противогаз
	add_part(root, Vector3(0, 2.62, 0.24), Vector3(0.44, 0.36, 0.2), mask)
	# Линзы
	var l1 = MeshInstance3D.new()
	var cs = CylinderMesh.new()
	cs.top_radius = 0.1
	cs.bottom_radius = 0.1
	cs.height = 0.08
	l1.mesh = cs
	l1.material_override = lens
	l1.rotation_degrees = Vector3(90, 0, 0)
	l1.position = Vector3(-0.13, 2.68, 0.36)
	root.add_child(l1)
	var l2 = l1.duplicate()
	l2.position = Vector3(0.13, 2.68, 0.36)
	root.add_child(l2)
	# Фильтр противогаза
	var flt = MeshInstance3D.new()
	var fcs = CylinderMesh.new()
	fcs.top_radius = 0.09
	fcs.bottom_radius = 0.09
	fcs.height = 0.18
	flt.mesh = fcs
	flt.material_override = make_mat(Color(0.15, 0.3, 0.45))
	flt.rotation_degrees = Vector3(20, 0, 0)
	flt.position = Vector3(0.24, 2.5, 0.3)
	root.add_child(flt)

	# Винтовка M4
	add_part(root, Vector3(0.35, 1.5, 0.7), Vector3(0.12, 0.18, 0.85), gun)
	add_part(root, Vector3(0.35, 1.5, 1.25), Vector3(0.05, 0.05, 0.55), gun)
	add_part(root, Vector3(0.35, 1.28, 0.55), Vector3(0.1, 0.3, 0.16), gun)
	add_part(root, Vector3(0.35, 1.52, 0.2), Vector3(0.1, 0.16, 0.4), gun)
	add_part(root, Vector3(0.35, 1.62, 0.45), Vector3(0.06, 0.1, 0.18), gun)

	if detail:
		root.scale = Vector3(1.15, 1.15, 1.15)
	return root

func add_part(parent: Node3D, pos: Vector3, size: Vector3, mat: Material):
	var m = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	parent.add_child(m)

# ============================================================
#  ИГРОК
# ============================================================
func setup_player():
	player = CharacterBody3D.new()
	player.position = Vector3(0, 2, 80)
	var col = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	player.add_child(col)

	camera = Camera3D.new()
	camera.position = Vector3(0, 0.7, 0)
	camera.fov = 88
	player.add_child(camera)
	add_child(player)

# ============================================================
#  UI (Меню / Загрузка / HUD / Конец)
# ============================================================
func setup_ui():
	var layer = CanvasLayer.new()
	add_child(layer)

	# ============ MENU (как на скрине 1) ============
	menu_ui = Control.new()
	menu_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu_ui)

	# Левая панель навигации
	var sidebar = ColorRect.new()
	sidebar.color = Color(0.08, 0.1, 0.13, 0.82)
	sidebar.position = Vector2(0, 0)
	sidebar.size = Vector2(150, 720)
	menu_ui.add_child(sidebar)

	var nav_items = ["ГЛАВНАЯ", "ПРОФИЛЬ", "ИНВЕНТАРЬ", "СНАРЯЖЕНИЕ", "МАГАЗИН", "РЫНОК", "НАСТРОЙКИ"]
	for i in nav_items.size():
		var b = Button.new()
		b.text = nav_items[i]
		b.position = Vector2(10, 30 + i * 90)
		b.size = Vector2(130, 70)
		b.add_theme_font_size_override("font_size", 14)
		if i == 0:
			b.modulate = Color(0.2, 0.7, 0.9)
		menu_ui.add_child(b)

	# Карточки по центру-слева
	menu_ui.add_child(make_menu_card(Vector2(175, 30), Vector2(360, 160), "Kancyna Ambush", "21 наклейка, 5 видов отделки", Color(0.12, 0.14, 0.18, 0.92)))
	menu_ui.add_child(make_menu_card(Vector2(175, 205), Vector2(360, 150), "SNOWFALL", "День • 0 из 40 • до 28 февраля", Color(0.1, 0.16, 0.24, 0.92)))
	menu_ui.add_child(make_menu_card(Vector2(175, 370), Vector2(360, 150), "АРСЕНАЛ", "Баланс звёзд: 0 • 0%", Color(0.1, 0.32, 0.16, 0.92)))
	menu_ui.add_child(make_menu_card(Vector2(175, 535), Vector2(360, 150), "БОЕВОЙ ПРОПУСК", "Уровень 0 • Сезон 2", Color(0.14, 0.15, 0.18, 0.92)))

	# Заголовок логотипа справа сверху
	var logo = Label.new()
	logo.text = "COUNTER-STRIKE 2"
	logo.add_theme_font_size_override("font_size", 34)
	logo.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	logo.position = Vector2(700, 30)
	menu_ui.add_child(logo)

	# Ник
	var nick = Label.new()
	nick.text = "player_redb32de19618"
	nick.add_theme_font_size_override("font_size", 18)
	nick.position = Vector2(620, 410)
	menu_ui.add_child(nick)

	# Кнопка выбора режима
	var mode_btn = Button.new()
	mode_btn.text = "КОМАНДНЫЙ БОЙ\nMSK авто • 8 раундов • Dust 2"
	mode_btn.position = Vector2(880, 490)
	mode_btn.size = Vector2(380, 90)
	mode_btn.add_theme_font_size_override("font_size", 18)
	menu_ui.add_child(mode_btn)

	# Большая зелёная кнопка НАЧАТЬ
	var start_btn = Button.new()
	start_btn.text = "Н А Ч А Т Ь"
	start_btn.position = Vector2(880, 595)
	start_btn.size = Vector2(380, 105)
	start_btn.add_theme_font_size_override("font_size", 34)
	start_btn.modulate = Color(0.35, 0.85, 0.25)
	start_btn.pressed.connect(on_start_pressed)
	menu_ui.add_child(start_btn)

	# ============ LOADING (как на скрине 2-3) ============
	loading_ui = Control.new()
	loading_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(loading_ui)

	# Правая панель загрузки
	var load_panel = ColorRect.new()
	load_panel.color = Color(0.55, 0.5, 0.42, 0.78)
	load_panel.position = Vector2(880, 30)
	load_panel.size = Vector2(380, 660)
	loading_ui.add_child(load_panel)

	var map_title = Label.new()
	map_title.text = "DUST 2"
	map_title.add_theme_font_size_override("font_size", 44)
	map_title.position = Vector2(910, 320)
	loading_ui.add_child(map_title)

	var map_mode = Label.new()
	map_mode.text = "Командный бой"
	map_mode.add_theme_font_size_override("font_size", 24)
	map_mode.add_theme_color_override("font_color", Color(0.3, 0.65, 1))
	map_mode.position = Vector2(910, 385)
	loading_ui.add_child(map_mode)

	var map_desc = Label.new()
	map_desc.text = "Две команды, быстрый раунд.\nЦель T: заложить бомбу на A.\nЦель CT: не дать заложить.\nВсего 8 раундов."
	map_desc.add_theme_font_size_override("font_size", 16)
	map_desc.position = Vector2(910, 470)
	loading_ui.add_child(map_desc)

	var load_txt = Label.new()
	load_txt.text = "Загрузка оружия и звуков"
	load_txt.add_theme_font_size_override("font_size", 16)
	load_txt.position = Vector2(910, 590)
	loading_ui.add_child(load_txt)

	var bar_bg = ColorRect.new()
	bar_bg.color = Color(0.2, 0.22, 0.25, 0.9)
	bar_bg.position = Vector2(910, 625)
	bar_bg.size = Vector2(310, 12)
	loading_ui.add_child(bar_bg)

	load_bar = ColorRect.new()
	load_bar.color = Color(0.2, 0.75, 1.0)
	load_bar.position = Vector2(910, 625)
	load_bar.size = Vector2(0, 12)
	loading_ui.add_child(load_bar)

	var loc_text = Label.new()
	loc_text.text = "Центр"
	loc_text.add_theme_font_size_override("font_size", 28)
	loc_text.position = Vector2(40, 650)
	loading_ui.add_child(loc_text)

	# ============ HUD (как на скринах 4-6) ============
	hud_ui = Control.new()
	hud_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud_ui)

	# Миникарта (круг-заглушка + локация)
	var minimap_bg = ColorRect.new()
	minimap_bg.color = Color(0.1, 0.13, 0.16, 0.78)
	minimap_bg.position = Vector2(20, 20)
	minimap_bg.size = Vector2(170, 170)
	hud_ui.add_child(minimap_bg)

	var mm_dot = ColorRect.new()
	mm_dot.color = Color(1, 0.85, 0.1)
	mm_dot.position = Vector2(100, 100)
	mm_dot.size = Vector2(10, 10)
	hud_ui.add_child(mm_dot)

	loc_label = Label.new()
	loc_label.text = "Снаружи туннеля"
	loc_label.add_theme_font_size_override("font_size", 14)
	loc_label.position = Vector2(25, 195)
	hud_ui.add_child(loc_label)

	money_label = Label.new()
	money_label.text = "$16000"
	money_label.add_theme_font_size_override("font_size", 22)
	money_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.75))
	money_label.position = Vector2(25, 220)
	hud_ui.add_child(money_label)

	# Верхняя панель счёта и таймера
	var top_bg = ColorRect.new()
	top_bg.color = Color(0.05, 0.06, 0.08, 0.75)
	top_bg.position = Vector2(500, 0)
	top_bg.size = Vector2(280, 75)
	hud_ui.add_child(top_bg)

	timer_label = Label.new()
	timer_label.text = "1:45"
	timer_label.add_theme_font_size_override("font_size", 30)
	timer_label.position = Vector2(595, 4)
	hud_ui.add_child(timer_label)

	score_label = Label.new()
	score_label.text = "0  |  0"
	score_label.add_theme_font_size_override("font_size", 22)
	score_label.position = Vector2(590, 42)
	hud_ui.add_child(score_label)

	round_label = Label.new()
	round_label.text = "Раунд 1/8"
	round_label.add_theme_font_size_override("font_size", 14)
	round_label.position = Vector2(505, 45)
	hud_ui.add_child(round_label)

	# Прицел
	var cross = Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 22)
	cross.add_theme_color_override("font_color", Color(0.1, 1, 0.3))
	cross.position = Vector2(634, 350)
	hud_ui.add_child(cross)

	# Низ: HP, броня, патроны
	hp_label = Label.new()
	hp_label.text = "🛡 100   ❤ 100"
	hp_label.add_theme_font_size_override("font_size", 26)
	hp_label.position = Vector2(420, 650)
	hud_ui.add_child(hp_label)

	ammo_label = Label.new()
	ammo_label.text = "30 / 90"
	ammo_label.add_theme_font_size_override("font_size", 28)
	ammo_label.position = Vector2(760, 650)
	hud_ui.add_child(ammo_label)

	bomb_hint = Label.new()
	bomb_hint.text = "💣 ЗАЛОЖИТЕ БОМБУ (кнопка PLANT)"
	bomb_hint.add_theme_font_size_override("font_size", 20)
	bomb_hint.add_theme_color_override("font_color", Color(1, 0.5, 0))
	bomb_hint.position = Vector2(450, 300)
	bomb_hint.visible = false
	hud_ui.add_child(bomb_hint)

	planted_label = Label.new()
	planted_label.text = "💣 БОМБА ЗАЛОЖЕНА!"
	planted_label.add_theme_font_size_override("font_size", 26)
	planted_label.add_theme_color_override("font_color", Color(1, 0.2, 0.2))
	planted_label.position = Vector2(520, 90)
	planted_label.visible = false
	hud_ui.add_child(planted_label)

	# Сенсорные кнопки (как на скринах)
	var fire_btn = Button.new()
	fire_btn.text = "🔫\nОГОНЬ"
	fire_btn.position = Vector2(1090, 510)
	fire_btn.size = Vector2(160, 160)
	fire_btn.add_theme_font_size_override("font_size", 20)
	fire_btn.pressed.connect(shoot)
	hud_ui.add_child(fire_btn)

	var jump_btn = Button.new()
	jump_btn.text = "ПРЫЖОК"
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
	plant_btn.text = "ЗАЛОЖИТЬ"
	plant_btn.position = Vector2(560, 590)
	plant_btn.size = Vector2(160, 70)
	plant_btn.pressed.connect(try_plant_bomb)
	hud_ui.add_child(plant_btn)

	# ============ END ============
	end_ui = Control.new()
	end_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(end_ui)

	var ebg = ColorRect.new()
	ebg.color = Color(0, 0, 0, 0.9)
	ebg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_ui.add_child(ebg)

	end_title = Label.new()
	end_title.add_theme_font_size_override("font_size", 68)
	end_title.position = Vector2(300, 220)
	end_title.size = Vector2(680, 100)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_ui.add_child(end_title)

	end_score = Label.new()
	end_score.add_theme_font_size_override("font_size", 34)
	end_score.add_theme_color_override("font_color", Color(1, 0.58, 0))
	end_score.position = Vector2(400, 340)
	end_score.size = Vector2(480, 60)
	end_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_ui.add_child(end_score)

	var restart = Button.new()
	restart.text = "В МЕНЮ"
	restart.position = Vector2(480, 460)
	restart.size = Vector2(320, 70)
	restart.add_theme_font_size_override("font_size", 22)
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	end_ui.add_child(restart)

func make_menu_card(pos: Vector2, sz: Vector2, title: String, sub: String, col: Color) -> Control:
	var c = ColorRect.new()
	c.color = col
	c.position = pos
	c.size = sz
	var t = Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 20)
	t.position = Vector2(16, 20)
	c.add_child(t)
	var s = Label.new()
	s.text = sub
	s.add_theme_font_size_override("font_size", 13)
	s.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	s.position = Vector2(16, 60)
	c.add_child(s)
	return c

# ============================================================
#  СОСТОЯНИЯ
# ============================================================
func show_state(s: String):
	state = s
	menu_ui.visible = s == "menu"
	loading_ui.visible = s == "loading"
	hud_ui.visible = s == "playing"
	end_ui.visible = s == "over"
	menu_cam.current = s == "menu"
	load_cam.current = s == "loading"
	camera.current = s == "playing"

func on_start_pressed():
	show_state("loading")
	loading_progress = 0.0
	load_bar.size.x = 0

func start_game():
	state = "playing"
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
	if bomb_node != null:
		bomb_node.queue_free()
		bomb_node = null

	player.position = Vector3(0, 2, 80)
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
	score_label.text = "%d  |  %d" % [score_ct, score_t]
	hp_label.text = "🛡 %d   ❤ %d" % [armor, hp]
	ammo_label.text = "%d / %d" % [ammo, reserve]
	money_label.text = "$%d" % money

# ============================================================
#  УПРАВЛЕНИЕ КАСАНИЯМИ
# ============================================================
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

# ============================================================
#  ПРОЦЕСС
# ============================================================
func _process(delta):
	if state == "menu":
		if menu_ct:
			menu_ct.rotation.y += delta * 0.25
	elif state == "loading":
		load_angle += delta * 0.2
		loading_progress += delta / 3.0
		load_bar.size.x = 310.0 * clamp(loading_progress, 0.0, 1.0)
		var cx = 25.0 + cos(load_angle) * 40.0
		var cz = 10.0 + sin(load_angle) * 40.0
		load_cam.position = Vector3(cx, 42, cz)
		load_cam.look_at(Vector3(20, 0, 10))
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
				timer_label.text = "💣 %d" % int(ceil(bomb_timer))

		var dist = Vector2(player.position.x - 50, player.position.z + 42).length()
		bomb_hint.visible = has_bomb and not bomb_planted and dist < 7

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

	var dir = Vector3(move_vec.x, 0, move_vec.y)
	dir = player.transform.basis * dir
	dir.y = 0
	player.velocity.x = dir.x * 6.5
	player.velocity.z = dir.z * 6.5

	if not player.is_on_floor():
		player.velocity.y -= 20.0 * delta
	else:
		player.velocity.y = -1.0

	player.move_and_slide()

	# Обновление локации
	if player.position.x > 30 and player.position.z > -10:
		loc_label.text = "Проход на «длину»"
	elif player.position.x > 30 and player.position.z <= -10:
		loc_label.text = "Точка A"
	elif player.position.x < -20:
		loc_label.text = "Туннели B"
	else:
		loc_label.text = "Центр / Мид"

# ============================================================
#  ДЕЙСТВИЯ
# ============================================================
func jump():
	if player and player.is_on_floor():
		player.velocity.y = 7.5

func shoot():
	if not round_active:
		return
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_shot < 0.11:
		return
	if ammo <= 0:
		reload_weapon()
		return
	last_shot = now
	ammo -= 1
	update_ui()

	var flash = OmniLight3D.new()
	flash.light_color = Color(1, 0.85, 0.3)
	flash.light_energy = 6.0
	flash.omni_range = 6.0
	flash.position = camera.global_position
	add_child(flash)
	get_tree().create_timer(0.05).timeout.connect(flash.queue_free)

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
	var dist = Vector2(player.position.x - 50, player.position.z + 42).length()
	if dist < 7:
		bomb_planted = true
		bomb_timer = 40.0
		has_bomb = false
		planted_label.visible = true
		bomb_hint.visible = false
		bomb_node = Node3D.new()
		bomb_node.position = Vector3(player.position.x, 0.15, player.position.z)
		var bm = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(0.5, 0.2, 0.3)
		bm.mesh = box
		bm.material_override = make_mat(Color(0.1, 0.1, 0.1))
		bomb_node.add_child(bm)
		var l = OmniLight3D.new()
		l.light_color = Color(1, 0, 0)
		l.light_energy = 3.0
		l.omni_range = 6.0
		bomb_node.add_child(l)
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
		await get_tree().create_timer(1.4).timeout
		end_game()
	else:
		round_num += 1
		await get_tree().create_timer(1.8).timeout
		start_round()

func end_game():
	state = "over"
	show_state("over")
	var win = score_t > score_ct
	end_title.text = "ПОБЕДА T" if win else "ПОБЕДА CT"
	end_title.add_theme_color_override("font_color", Color(1, 0.58, 0) if win else Color(0, 0.66, 1))
	end_score.text = "CT %d : %d T" % [score_ct, score_t]
