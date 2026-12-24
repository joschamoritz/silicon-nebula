extends Control
## Probelauf für Game Center, nur für TestFlight: anmelden, einen Testwert melden, Bestenliste öffnen.
## Die Erweiterung wird über ClassDB angesprochen. So lässt sich das Projekt auch ohne sie öffnen.
const BOARD := "siliconnebula.probe"   # Kennung der Testliste in App Store Connect

var center: Object
var _log: Label


func _ready() -> void:
	if OS.has_feature("mobile"):
		get_window().content_scale_factor = DisplayServer.screen_get_scale()
	var box := VBoxContainer.new()
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	box.offset_top = 80
	box.add_theme_constant_override("separation", 16)
	for entry: Array in [["1. Anmelden", sign_in], ["2. Testwert melden", submit], ["3. Bestenliste öffnen", open_board]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size.y = 56
		button.pressed.connect(entry[1])
		box.add_child(button)
	_log = Label.new()
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_log)
	if ClassDB.class_exists("GameCenterManager"):
		center = ClassDB.instantiate("GameCenterManager")   # außerhalb von Apple-Geräten null
	if center:
		center.connect("authentication_error", func(text: String) -> void: say("Anmeldung: %s" % text))
		center.connect("authentication_result", func(ok: bool) -> void: say("Angemeldet: %s" % ("ja" if ok else "nein")))
	say("iOS %s, Godot %s, Erweiterung %s" % [OS.get_version(), Engine.get_version_info().string, "geladen" if center else "FEHLT"])


# Antworten von Game Center können aus einem anderen Thread kommen
func say(text: String) -> void:
	_show.call_deferred(text)


func _show(text: String) -> void:
	print("Game Center: ", text)
	_log.text = "%s\n%s" % [text, _log.text]


func signed_in() -> bool:
	var player: Object = center.get("local_player") if center else null
	if player and player.get("is_authenticated"):
		return true
	say("Erst anmelden")
	return false


func sign_in() -> void:
	if center:
		say("Anmeldung läuft")
		center.call("authenticate")


func submit() -> void:
	if not signed_in():
		return
	var score := int(Time.get_unix_time_from_system()) % 10000
	say("Melde %d" % score)
	ClassDB.class_call_static("GKLeaderboard", "load_leaderboards", PackedStringArray([BOARD]), func(boards: Variant, error: Variant) -> void:
		if error or not boards:
			say("Liste nicht gefunden: %s" % _text(error))
			return
		boards[0].call("submit_score", score, 0, center.get("local_player"), func(failed: Variant) -> void:
			say("Melden fehlgeschlagen: %s" % _text(failed) if failed else "Wert %d angekommen" % score)))


func open_board() -> void:
	if signed_in():
		# 0 = alle Spieler, 2 = Gesamtzeit
		center.get("access_point").call("trigger_with_leaderboard", BOARD, 0, 2, func() -> void: say("Bestenliste geöffnet"))


func _text(error: Variant) -> String:
	return str(error.get("message")) if error is Object and error.get("message") else str(error)
