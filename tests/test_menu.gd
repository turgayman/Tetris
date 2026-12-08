extends SceneTree
## Ana menü testleri.
##   godot --headless --script res://tests/test_menu.gd

var _failures := 0
var _checks := 0


func _initialize() -> void:
	# Test betiği autoload'lardan önce derlendiği için SaveData'ya düğüm yolundan erişiyoruz.
	var save: Node = root.get_node("SaveData")
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame

	check(menu._pages["main"].visible, "ana sayfa görünür başlamalı")
	check(not menu._pages["settings"].visible, "ayarlar gizli başlamalı")

	menu.show_page("settings")
	check(menu._pages["settings"].visible and not menu._pages["main"].visible, "ayarlara geçiş")
	var ghost_button := _find_button(menu._pages["settings"], "Hayalet parça")
	check(ghost_button != null, "hayalet parça düğmesi olmalı")
	if ghost_button != null:
		var before: bool = save.ghost_enabled
		ghost_button.pressed.emit()
		check(save.ghost_enabled != before, "düğme ayarı değiştirmeli")
		check(ghost_button.text.ends_with("KAPALI" if before else "AÇIK"), "düğme yazısı güncellenmeli")
		ghost_button.pressed.emit()  # Kullanıcının ayarını geri getir.
		check(save.ghost_enabled == before, "ikinci basış geri almalı")

	menu._go_back()
	check(menu._pages["main"].visible, "geri ana menüye dönmeli")
	menu.show_page("howto")
	check(menu._pages["howto"].visible, "nasıl oynanır sayfası")
	menu.show_page("main")

	var music_button := _find_button(menu._pages["settings"], "Müzik")
	check(music_button != null, "müzik düğmesi olmalı")
	check(_find_button(menu._pages["settings"], "Ses efektleri") != null, "ses düğmesi olmalı")
	check(_find_button(menu._pages["main"], "MACERA") != null
			or _find_button(menu._pages["main"], "YENİ MACERA") != null, "MACERA düğmesi olmalı")

	check(_find_button(menu._pages["main"], "YERLEŞTİR") != null, "YERLEŞTİR düğmesi olmalı")
	check(menu.has_method("_on_place") and ResourceLoader.exists(menu.PLACE_SCENE),
			"YERLEŞTİR sahnesi olmalı")
	var play := _find_button(menu._pages["main"], "KLASİK MOD")
	check(play != null, "KLASİK MOD düğmesi olmalı")
	play.pressed.emit()
	await process_frame
	await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/game.tscn",
			"KLASİK MOD oyun sahnesini açmalı")
	check(root.get_node("Run").mode == "classic", "klasik mod seçilmeli")

	print("\n%d kontrol, %d hata" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("HATA: " + msg)


func _find_button(node: Node, prefix: String) -> Button:
	for child in node.get_children():
		if child is Button and (child as Button).text.begins_with(prefix):
			return child
		var found := _find_button(child, prefix)
		if found != null:
			return found
	return null
