class_name FxLayer
extends Node2D
## Görsel efektler: Godot parçacık sistemi (CPUParticles2D) ile kırılan karo
## parçaları, kıvılcım, toz, patlama ve konfeti; Tween ile yazı/afiş, uçan
## altın ve kurtarılan kuşlar. Oyun, yerleştirme modu ve menüler kullanır.

const SHARD_GRAVITY := 1500.0
const POPUP_OUTLINE := Color("2a160b")

static var _fade_ramp: Gradient
static var _shrink_curve: Curve
static var _confetti_colors: Gradient

var _birds: Array[Sprite2D] = []
var _time := 0.0
var _last_banner: Node2D


func _ready() -> void:
	if _fade_ramp == null:
		_fade_ramp = Gradient.new()
		_fade_ramp.set_color(0, Color(1, 1, 1, 1))
		_fade_ramp.set_color(1, Color(1, 1, 1, 0))
		_fade_ramp.add_point(0.65, Color(1, 1, 1, 1))
		_shrink_curve = Curve.new()
		_shrink_curve.add_point(Vector2(0, 1))
		_shrink_curve.add_point(Vector2(0.7, 0.9))
		_shrink_curve.add_point(Vector2(1, 0.2))
		_confetti_colors = Gradient.new()
		var cols := [Color("e07a5f"), Color("f2cc8f"), Color("3d9ebd"), Color("81b29a"),
				Color("c94c6d"), Color("e8b931"), Color("8fdcf0")]
		_confetti_colors.set_color(0, cols[0])
		_confetti_colors.set_color(1, cols[-1])
		for i in range(1, cols.size() - 1):
			_confetti_colors.add_point(float(i) / (cols.size() - 1), cols[i])
		_confetti_colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT


func _process(delta: float) -> void:
	_time += delta
	# Uçan kuşların kanat çırpması
	var frame := int(_time * 10.0) % 2
	var alive: Array[Sprite2D] = []
	for b in _birds:
		if is_instance_valid(b):
			b.texture = Art.BIRD_A if frame == 0 else Art.BIRD_B
			alive.append(b)
	_birds = alive


## Etkin efekt düğümü sayısı (testler için).
func active_count() -> int:
	return get_child_count()


# =============================================================================
# Parçacıklar
# =============================================================================

func _emitter(pos: Vector2, tex: Texture2D, amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = tex
	p.amount = maxi(amount, 1)
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.5
	p.local_coords = false
	p.color_ramp = _fade_ramp
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true
	return p


## Bir karo kırılır: renkli parçalar fırlayıp yerçekimiyle düşer, dönerek söner.
func shatter(center: Vector2, cell: float, color: Color, amount := 9) -> void:
	var p := _emitter(center, Art.SHARDS[randi() % Art.SHARDS.size()], amount, 1.25)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(cell, cell) * 0.38
	p.direction = Vector2(0, -1)
	p.spread = 75.0
	p.initial_velocity_min = 160.0
	p.initial_velocity_max = 460.0
	p.gravity = Vector2(0, SHARD_GRAVITY)
	p.angular_velocity_min = -900.0
	p.angular_velocity_max = 900.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	var s := cell / 32.0
	p.scale_amount_min = s * 0.3
	p.scale_amount_max = s * 0.75
	p.scale_amount_curve = _shrink_curve
	p.color = color.lightened(0.08)
	p.hue_variation_min = -0.03
	p.hue_variation_max = 0.03
	p.damping_min = 10.0
	p.damping_max = 40.0


## Yıldızlı parıltı patlaması.
func sparkle(pos: Vector2, color: Color, amount := 14, speed := 260.0, size := 1.0) -> void:
	var p := _emitter(pos, Art.STAR, amount, 0.7)
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.4
	p.scale_amount_min = 0.35 * size
	p.scale_amount_max = 0.9 * size
	p.scale_amount_curve = _shrink_curve
	p.angle_min = 0.0
	p.angle_max = 45.0
	p.color = color


## Parça yere oturunca yanlardan çıkan toz.
func dust(pos: Vector2, width: float, color := Color(1, 0.92, 0.8, 0.45)) -> void:
	var p := _emitter(pos, Art.SMOKE, 10, 0.5)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * 0.5, 2)
	p.direction = Vector2(0, -1)
	p.spread = 90.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.damping_min = 80.0
	p.damping_max = 120.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.55
	p.color = color


## Bomba: duman, kıvılcım ve şok halkası.
func explosion(pos: Vector2, cell: float) -> void:
	var smoke := _emitter(pos, Art.SMOKE, 18, 0.9)
	smoke.spread = 180.0
	smoke.initial_velocity_min = 60.0
	smoke.initial_velocity_max = 220.0
	smoke.damping_min = 150.0
	smoke.damping_max = 250.0
	smoke.scale_amount_min = cell / 40.0
	smoke.scale_amount_max = cell / 20.0
	smoke.color = Color(0.35, 0.3, 0.28, 0.7)
	var fire := _emitter(pos, Art.SPARK, 30, 0.6)
	fire.spread = 180.0
	fire.initial_velocity_min = 200.0
	fire.initial_velocity_max = 600.0
	fire.damping_min = 300.0
	fire.damping_max = 500.0
	fire.scale_amount_min = 0.2
	fire.scale_amount_max = 0.6
	fire.color = Color("ffb347")
	ring(pos, Color("ffd27a"), cell / 18.0)


## Konfeti yağmuru (bölüm kazanıldı, zafer).
func confetti(rect: Rect2, amount := 90) -> void:
	var p := _emitter(Vector2(rect.get_center().x, rect.position.y), Art.CONFETTI, amount, 3.2)
	p.explosiveness = 0.15
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(rect.size.x * 0.5, 4)
	p.direction = Vector2(0, 1)
	p.spread = 30.0
	p.initial_velocity_min = 80.0
	p.initial_velocity_max = 260.0
	p.gravity = Vector2(0, 260)
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	p.color_initial_ramp = _confetti_colors
	p.color_ramp = _fade_ramp


# =============================================================================
# Sprite ve yazı animasyonları
# =============================================================================

func ring(pos: Vector2, color: Color, scale_to := 3.0) -> void:
	var s := Sprite2D.new()
	s.texture = Art.RING
	s.position = pos
	s.modulate = color
	s.scale = Vector2.ONE * scale_to * 0.15
	add_child(s)
	var tw := s.create_tween().set_parallel()
	tw.tween_property(s, "scale", Vector2.ONE * scale_to, 0.45).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(s, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(s.queue_free)


## Silinen satır boyunca beyaz parlama.
func flash_rect(rect: Rect2, color := Color(1, 1, 0.9, 0.9)) -> void:
	var s := Sprite2D.new()
	s.texture = Art.SPARK
	s.position = rect.get_center()
	var tex := Art.SPARK.get_size()
	s.scale = Vector2(rect.size.x * 1.3 / tex.x, rect.size.y * 2.2 / tex.y)
	s.modulate = color
	add_child(s)
	var tw := s.create_tween().set_parallel()
	tw.tween_property(s, "scale:y", s.scale.y * 0.2, 0.35)
	tw.tween_property(s, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(s.queue_free)


func _label(text: String, size: int, color: Color, outline := 10) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = Art.FONT_BOLD
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = POPUP_OUTLINE
	ls.shadow_size = 1
	ls.shadow_color = Color(0, 0, 0, 0.45)
	ls.shadow_offset = Vector2(0, maxf(3.0, size * 0.08))
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := maxf(720.0, size * text.length() * 0.7)
	l.size = Vector2(w, size * 1.5)
	l.pivot_offset = l.size * 0.5
	return l


## Yükselip sönen puan yazısı.
func popup(text: String, pos: Vector2, color: Color, size := 26, delay := 0.0) -> Label:
	var l := _label(text, size, color, maxi(6, size / 4))
	l.position = pos - l.size * 0.5
	l.scale = Vector2.ONE * 0.4
	l.modulate.a = 0.0
	add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(l, "modulate:a", 1.0, 0.05)
	tw.parallel().tween_property(l, "scale", Vector2.ONE * 1.15, 0.14).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.08)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.9).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tw.tween_callback(l.queue_free)
	return l


## Büyük afiş: "KOMBO x5", "MUHTEŞEM!" gibi. Esneyerek gelir, yükselip söner.
func banner(text: String, pos: Vector2, color: Color, size := 64, sub := "") -> Node2D:
	# Önceki yazı hâlâ ekrandaysa üst üste binmesin: hızla silinip kaybolur.
	if is_instance_valid(_last_banner):
		var old := _last_banner
		var fade := old.create_tween()
		fade.tween_property(old, "modulate:a", 0.0, 0.08)
		fade.tween_callback(old.queue_free)
	var root := Node2D.new()
	_last_banner = root
	root.position = pos
	add_child(root)
	var main := _label(text, size, color, 14)
	main.position = -main.size * 0.5
	root.add_child(main)
	if sub != "":
		var s := _label(sub, int(size * 0.42), Color("fff4d6"), 8)
		s.position = Vector2(-s.size.x * 0.5, size * 0.45)
		root.add_child(s)
	root.scale = Vector2.ONE * 0.2
	root.rotation = -0.18
	ring(pos, color, size / 22.0)
	sparkle(pos, color, 18, 360.0, size / 48.0)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector2.ONE * 1.12, 0.22).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(root, "rotation", 0.04, 0.22)
	tw.tween_property(root, "scale", Vector2.ONE, 0.1)
	tw.parallel().tween_property(root, "rotation", 0.0, 0.1)
	tw.tween_interval(0.55)
	tw.tween_property(root, "position:y", pos.y - 60.0, 0.35).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(root.queue_free)
	return root


static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)


## Altınlar kavis çizerek hedefe (ALTIN sayacı) uçar; her biri varınca `on_arrive`.
func coins(from: Vector2, to: Vector2, count: int, on_arrive := Callable()) -> void:
	for i in range(mini(count, 12)):
		var s := Sprite2D.new()
		s.texture = Art.COIN
		s.scale = Vector2.ONE * 0.75
		var start := from + Vector2(randf_range(-30, 30), randf_range(-20, 20))
		s.position = start
		add_child(s)
		var ctrl := start.lerp(to, 0.5) + Vector2(randf_range(-120, 120), -160)
		var tw := s.create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_method(func(t: float) -> void: s.position = _bezier(start, ctrl, to, t),
				0.0, 1.0, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if on_arrive.is_valid():
				on_arrive.call()
			sparkle(to, Color("ffd76a"), 5, 120.0, 0.5)
			s.queue_free()
		)


## Kafesten kurtulan kuş, yıldız izi bırakarak sayaca uçar.
func fly_bird(from: Vector2, to: Vector2, size: float, on_arrive := Callable()) -> void:
	var s := Sprite2D.new()
	s.texture = Art.BIRD_A
	s.position = from
	s.scale = Vector2.ONE * size / Art.BIRD_A.get_size().x
	add_child(s)
	_birds.append(s)
	var trail := CPUParticles2D.new()
	trail.texture = Art.STAR
	trail.amount = 24
	trail.lifetime = 0.5
	trail.local_coords = false
	trail.spread = 180.0
	trail.initial_velocity_min = 10.0
	trail.initial_velocity_max = 40.0
	trail.scale_amount_min = 0.3 / s.scale.x
	trail.scale_amount_max = 0.6 / s.scale.x
	trail.color = Color("ffe08a")
	trail.color_ramp = _fade_ramp
	trail.show_behind_parent = true
	s.add_child(trail)
	sparkle(from, Color("ffe08a"), 16, 300.0)
	ring(from, Color("8fdcf0"), size / 40.0)
	var ctrl := Vector2(lerpf(from.x, to.x, 0.3), minf(from.y, to.y) - 220.0)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", s.scale * 1.5, 0.25).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float) -> void:
		var p := _bezier(from, ctrl, to, t)
		s.flip_h = p.x < s.position.x
		s.position = p,
		0.0, 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if on_arrive.is_valid():
			on_arrive.call()
		sparkle(to, Color("8fdcf0"), 12, 200.0)
		s.queue_free()
	)
