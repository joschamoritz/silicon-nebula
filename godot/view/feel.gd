class_name Feel
extends RefCounted
## Was die Hand spürt: Stöße, Schalter und Schübe. Trifft mehreres zusammen, gilt das Stärkere.

signal pulse(ms: int, power: float)

## Je Ereignis ein oder mehrere Schläge: Beginn in s, Dauer in ms, Stärke
const BEATS := {
	"fall": [[0.0, 60, 0.7]], "shotdown": [[0.0, 80, 1.0]], "crush": [[0.0, 80, 1.0]], "shieldout": [[0.0, 50, 0.8]],
	"deny": [[0.0, 25, 0.6]], "shove": [[0.0, 25, 0.7]], "nudge": [[0.0, 16, 0.4]],
	"jump": [[0.0, 20, 0.6]], "land": [[0.0, 25, 0.75]],
	"charge": [[0.0, 22, 0.7], [0.09, 35, 1.0]],                       # Ladung rastet ein
	"gate": [[0.0, 90, 0.45]], "shield": [[0.0, 70, 0.5]], "melt": [[0.0, 110, 0.5]],
	"check": [[0.0, 25, 0.7]], "extra": [[0.0, 22, 0.7], [0.12, 22, 0.8]],
	"cling": [[0.0, 20, 0.8]], "tear": [[0.0, 35, 0.9]], "seated": [[0.0, 40, 0.7]],
	"unlock": [[Rules.B_UNLOCK, 60, 1.0]],                             # erst wenn der Riegel offen ist
	"boost": [[0.0, 60, 0.7]], "antritt": [[0.0, 60, 0.7]], "turbo": [[0.0, 80, 0.9]],
	"magnet": [[0.0, 45, 0.45]], "crack": [[0.0, 15, 0.5]],
	"grip": [[0.0, 35, 0.7]], "lamp": [[0.0, 12, 0.5]], "switch": [[0.0, 60, 1.0]]}       # Ziel: Backen greifen, Leuchte geht an, Hauptschalter rastet ein
const BUMP := [2.0, 7.0]       ## Aufprall in Feldern/s: ab hier spürbar, ab hier volle Stärke
const REST := 0.05             ## s Ruhe nach jedem Schlag

var _due := []                 ## Schläge, die noch kommen
var _left := 0.0               ## s, bis der laufende Schlag samt Ruhe vorbei ist
var _power := 0.0


func event(e: Dictionary) -> void:
	if e.type == "bump":
		var k := clampf((e.force - BUMP[0]) / (BUMP[1] - BUMP[0]), 0.0, 1.0)
		_hit(roundi(14 + 16 * k), 0.35 + 0.65 * k)
		return
	for b in BEATS.get(e.type, []):
		if b[0] > 0.0:
			_due.append([b[0], b[1], b[2]])
		else:
			_hit(b[1], b[2])


## edge: Überhang an der Kante von 0 bis 1, dort tickt es dichter und kräftiger
func step(dt: float, edge: float) -> void:
	_left -= dt
	for d in _due:
		d[0] -= dt
		if d[0] <= 0.0:
			_hit(d[1], d[2])
	_due = _due.filter(func(d): return d[0] > 0.0)
	if edge > 0.0 and _left <= 0.0:
		pulse.emit(roundi(6 + 16 * edge), 0.35 + 0.65 * edge)
		_left = 0.15 - 0.11 * edge
		_power = 0.0


func clear() -> void:
	_due.clear()
	_left = 0.0


func _hit(ms: int, power: float) -> void:
	if _left > 0.0 and power <= _power:
		return
	_left = ms / 1000.0 + REST
	_power = power
	pulse.emit(ms, power)
