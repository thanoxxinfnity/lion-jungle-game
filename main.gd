extends Node3D

const WORLD_RADIUS := 36.0
const FRUIT_COUNT := 14
const GAME_TIME := 90.0
const SPEED := 6.5

var player: CharacterBody3D
var lion: Node3D
var cam: Camera3D
var score_label: Label
var time_label: Label
var overlay: ColorRect
var overlay_label: Label
var joy
var joy_vec := Vector2.ZERO
var score := 0
var time_left := GAME_TIME
var playing := true
var bob_t := 0.0
var fruits: Array[Area3D] = []
var rng := RandomNumberGenerator.new()
var high := 0

const SAVE_PATH := "user://lion_jungle.cfg"

func _ready() -> void:
	rng.randomize()
	load_high()
	build_world()
	build_player()
	build_camera()
	build_ui()
	for i in FRUIT_COUNT:
		spawn_fruit()

func make_mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.5, 0.9)
	sky_mat.sky_horizon_color = Color(0.75, 0.85, 0.95)
	sky_mat.ground_bottom_color = Color(0.2, 0.3, 0.15)
	sky_mat.ground_horizon_color = Color(0.55, 0.65, 0.45)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	var ground := StaticBody3D.new()
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(WORLD_RADIUS * 3.0, WORLD_RADIUS * 3.0)
	gm.mesh = pm
	gm.material_override = make_mat(Color(0.32, 0.55, 0.22))
	ground.add_child(gm)
	var gs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(WORLD_RADIUS * 3.0, 1.0, WORLD_RADIUS * 3.0)
	gs.shape = bs
	gs.position.y = -0.5
	ground.add_child(gs)
	add_child(ground)

	for i in 18:
		var a := TAU * float(i) / 18.0
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.6
		sm.height = 2.2
		rock.mesh = sm
		rock.material_override = make_mat(Color(0.42, 0.42, 0.4))
		rock.position = Vector3(cos(a) * (WORLD_RADIUS + 2.0), 0.6, sin(a) * (WORLD_RADIUS + 2.0))
		rock.scale = Vector3(1.2, 0.9, 1.2)
		add_child(rock)

	var tree_scene: PackedScene = load("res://models/tree.glb")
	for i in 26:
		var p := random_ground_pos(8.0)
		var holder := Node3D.new()
		holder.position = p
		if tree_scene:
			var t := tree_scene.instantiate()
			var s := rng.randf_range(0.8, 1.6)
			t.scale = Vector3(s, s, s)
			t.rotate_y(rng.randf() * TAU)
			holder.add_child(t)
		else:
			var mug := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.15
			cyl.bottom_radius = 0.22
			cyl.height = 2.0
			mug.mesh = cyl
			mug.material_override = make_mat(Color(0.4, 0.28, 0.15))
			mug.position.y = 1.0
			holder.add_child(mug)
			var crown := MeshInstance3D.new()
			var sm2 := SphereMesh.new()
			sm2.radius = 1.2
			sm2.height = 1.8
			crown.mesh = sm2
			crown.material_override = make_mat(Color(0.18, 0.45, 0.15))
			crown.position.y = 2.4
			holder.add_child(crown)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CylinderShape3D.new()
		cap.radius = 0.35
		cap.height = 2.0
		cs.shape = cap
		cs.position.y = 1.0
		body.add_child(cs)
		holder.add_child(body)
		add_child(holder)

	for i in 60:
		var tuft := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.08, 0.35, 0.08)
		tuft.mesh = tm
		tuft.material_override = make_mat(Color(0.24, 0.48, 0.16))
		tuft.position = random_ground_pos(0.0)
		tuft.position.y = 0.17
		tuft.rotate_y(rng.randf() * TAU)
		add_child(tuft)

func random_ground_pos(min_dist_origin := 0.0) -> Vector3:
	for i in 40:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (WORLD_RADIUS - 4.0)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		if p.length() >= min_dist_origin:
			return p
	return Vector3(6, 0, 6)

func build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1, 0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.4
	cs.shape = cap
	cs.position.y = 0.7
	player.add_child(cs)
	var r := RayCast3D.new()
	r.target_position = Vector3(0, -1.2, 0)
	player.add_child(r)

	lion = Node3D.new()
	var packed: PackedScene = load("res://models/lion.glb")
	if packed:
		var inst := packed.instantiate()
		inst.scale = Vector3(0.55, 0.55, 0.55)
		lion.add_child(inst)
	else:
		var fb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		fb.mesh = sm
		fb.material_override = make_mat(Color(0.85, 0.6, 0.2))
		lion.add_child(fb)
	player.add_child(lion)
	add_child(player)

func build_camera() -> void:
	cam = Camera3D.new()
	cam.position = Vector3(6, 7, 6)
	cam.fov = 65
	add_child(cam)
	cam.look_at(player.global_position + Vector3(0, 1, 0))

func spawn_fruit() -> void:
	var area := Area3D.new()
	area.position = random_ground_pos(4.0)
	area.position.y = 0.7

	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	mi.mesh = sm
	var mat := make_mat(Color(1.0, 0.35, 0.15), 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.1)
	mat.emission_energy_multiplier = 0.5
	mi.material_override = mat
	area.add_child(mi)

	var leaf := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.18, 0.04, 0.08)
	leaf.mesh = lm
	leaf.material_override = make_mat(Color(0.2, 0.6, 0.2))
	leaf.position = Vector3(0, 0.36, 0)
	area.add_child(leaf)

	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.7
	cs.shape = sph
	area.add_child(cs)

	area.body_entered.connect(_on_fruit_touched.bind(area))
	add_child(area)
	fruits.append(area)

func _on_fruit_touched(body: Node3D, area: Area3D) -> void:
	if body != player or not playing:
		return
	score += 10
	update_hud()
	fruits.erase(area)
	area.queue_free()
	spawn_fruit()

func build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	score_label = Label.new()
	score_label.position = Vector2(28, 20)
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.text = "Score: 0"
	layer.add_child(score_label)

	time_label = Label.new()
	time_label.anchor_left = 1.0
	time_label.anchor_right = 1.0
	time_label.offset_left = -190
	time_label.offset_top = 20
	time_label.add_theme_font_size_override("font_size", 40)
	time_label.text = "90s"
	layer.add_child(time_label)

	var hint := Label.new()
	hint.position = Vector2(28, 70)
	hint.add_theme_font_size_override("font_size", 24)
	hint.modulate = Color(1, 1, 1, 0.75)
	hint.text = "Drag on the left to move. Collect fruit!"
	layer.add_child(hint)

	joy = Joystick.new()
	joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy.position = Vector2(30, -330)
	joy.size = Vector2(300, 300)
	joy.main = self
	layer.add_child(joy)

	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.gui_input.connect(_on_overlay_input)
	layer.add_child(overlay)

	overlay_label = Label.new()
	overlay_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_label.add_theme_font_size_override("font_size", 46)
	overlay.add_child(overlay_label)

func update_hud() -> void:
	score_label.text = "Score: %d" % score
	time_label.text = "%ds" % int(ceil(time_left))

func _on_overlay_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		get_tree().reload_current_scene()
	if event is InputEventMouseButton and event.pressed:
		get_tree().reload_current_scene()

func game_over() -> void:
	playing = false
	if score > high:
		high = score
		save_high()
	overlay.visible = true
	overlay_label.text = "Time up!\nScore: %d\nBest: %d\n\nTap to play again" % [score, high]

func load_high() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		high = cf.get_value("game", "high", 0)

func save_high() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "high", high)
	cf.save(SAVE_PATH)

func _physics_process(delta: float) -> void:
	if not playing:
		return
	time_left -= delta
	if time_left <= 0:
		time_left = 0
		update_hud()
		game_over()
		return
	update_hud()

	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0
	cam_fwd = cam_fwd.normalized()
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0
	cam_right = cam_right.normalized()

	var input := joy_vec
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input.x += 1
	if input.length() > 1.0:
		input = input.normalized()

	var dir := (cam_right * input.x + cam_fwd * -input.y)
	if dir.length() > 0.05:
		dir = dir.normalized()
		var target_yaw := atan2(dir.x, dir.z)
		lion.rotation.y = lerp_angle(lion.rotation.y, target_yaw, delta * 12.0)

	var vel := player.velocity
	vel.x = dir.x * SPEED
	vel.z = dir.z * SPEED
	vel.y -= 22.0 * delta
	if player.is_on_floor():
		vel.y = 0.0
	player.velocity = vel
	player.move_and_slide()

	var flat := Vector2(player.global_position.x, player.global_position.z)
	if flat.length() > WORLD_RADIUS:
		flat = flat.normalized() * WORLD_RADIUS
		player.global_position.x = flat.x
		player.global_position.z = flat.y

	if dir.length() > 0.05:
		bob_t += delta * 10.0
		lion.position.y = abs(sin(bob_t)) * 0.08
	else:
		lion.position.y = lerp(lion.position.y, 0.0, delta * 8.0)

	for f in fruits:
		if is_instance_valid(f):
			f.rotate_y(delta * 2.0)
			f.get_child(0).position.y = sin(Time.get_ticks_msec() * 0.003 + f.position.x) * 0.08

	var want := player.global_position + Vector3(6, 6.5, 6)
	cam.global_position = cam.global_position.lerp(want, delta * 4.0)
	cam.look_at(player.global_position + Vector3(0, 1.0, 0))


class Joystick extends Control:
	var main
	var base_center := Vector2.ZERO
	var knob := Vector2.ZERO
	var active := -1
	var radius := 110.0

	func _ready() -> void:
		base_center = size * 0.5
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and active == -1:
				active = event.index
				base_center = event.position - position
				knob = base_center
				queue_redraw()
			elif not event.pressed and event.index == active:
				active = -1
				knob = base_center
				if main:
					main.joy_vec = Vector2.ZERO
				queue_redraw()
		elif event is InputEventScreenDrag and event.index == active:
			knob = event.position - position
			var off := knob - base_center
			if off.length() > radius:
				off = off.normalized() * radius
			if main:
				main.joy_vec = off / radius
			queue_redraw()

	func _draw() -> void:
		draw_circle(base_center, radius + 10.0, Color(1, 1, 1, 0.18))
		draw_circle(base_center, radius, Color(1, 1, 1, 0.12))
		var off := knob - base_center
		if off.length() > radius:
			off = off.normalized() * radius
		draw_circle(base_center + off, 46.0, Color(1, 1, 1, 0.55))
