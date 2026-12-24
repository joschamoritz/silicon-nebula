class_name Words
extends RefCounted
## Alle Texte des Menüs. Schlüssel ist der deutsche Text, bei zwei Bedeutungen mit |Zusatz. %s wird der Reihe nach ersetzt.

static var english := false    ## gesetzt in main.gd: jede Sprache außer Deutsch bekommt Englisch
static var missing := []       ## Texte ohne Übersetzung, prüft test/menu.gd

const EN := {
	"Neigen": "Tilt",
	"Finger": "Touch",
	"Du kippst das Gerät": "You tilt the device",
	"Du ziehst auf dem Bild": "You drag on screen",
	"Womit steuerst du?": "How will you steer?",
	"Hier kommt keine Neigung an": "No tilt detected",
	"Dieses Gerät meldet keine Lage.": "This device reports no motion.",
	"Keine Neigung": "No tilt",
	"Noch einmal prüfen": "Check again",
	"Geht genauso": "Works just as well",
	"Halte das Gerät bequem": "Hold it comfortably",
	"So liegt die Scheibe später still.": "The disc will rest in this position.",
	"Setzen": "Set",
	"Neu setzen": "Set again",
	"Gesetzt": "Center set",
	"so wie jetzt": "as held now",
	"Nullpunkt": "Recenter",
	"Nullpunkt setzen": "Set center",
	"Los": "Go",
	"Zurück": "Back",
	"Weiter|Pause": "Resume",
	"Weiter|nächstes": "Next",
	"Nochmal": "Retry",
	"Level wählen": "Choose level",
	"Öffnet sich nach Level %s": "Unlocks after level %s",
	"Level|viele": "Levels",
	"Einstellungen": "Settings",
	"Ton": "Sound",
	"Musik": "Music",
	"Vibration": "Vibration",
	"Das Gerät steuert": "Steering by tilt",
	"Der Finger steuert": "Steering by touch",
	"Kartenrand": "Card Edge",
	"Signalwege": "Signal Paths",
	"Speicher": "Memory",
	"Kühlung und Strom": "Cooling & Power",
	"Kern": "Core",
	"Ziel erreicht": "Goal reached",
	"alle Zellen": "All cells",
	"ohne Verlust": "No disc lost",
	"Pause": "Paused",
	"%s geschafft": "%s cleared",
	"Verbindung getrennt": "Connection lost",
	"Zellen": "Cells",
	"keine Scheibe verloren": "No disc lost",
	"%s Scheibe verloren": "%s disc lost",
	"%s Scheiben verloren": "%s discs lost",
	"Der Computer ist aus": "The computer is off",
	"Alle 16 Level geschafft": "All 16 levels cleared",
	"%s Abschnitt": "%s section",
	"%s Abschnitte": "%s sections",
	"Weiteste Runde": "Longest run",
	"Noch keine Runde gespielt": "No run played yet",
	"Drei Scheiben je Runde. Etappe ohne Verlust: Eine kommt zurück.": "Three discs per run. Clear a stage without a loss to get one back.",
	"Deine Runde wartet vor Etappe %s.": "Your run is waiting at stage %s.",
	"Bestwert": "Best score",
	"Bestwert|kurz": "Best",
	"Punkte": "Score",
	"Punkte gesamt": "Total score",
	"Etappe": "Stage",
	"Diese Etappe": "This stage",
	"Abschnitte": "Sections",
	"Etappe %s geschafft": "Stage %s cleared",
	"Ohne Verlust: Eine Scheibe ist zurück.": "No disc lost: you get one back.",
	"Runde zu Ende": "Run over",
	"Das ist dein neuer Bestwert.": "That is your new best score.",
	"Neue Runde": "New run",
	"Wirklich neu?": "Start over?",
	"Die offene Runde endet": "Ends your open run",
	"Wirklich raus?": "Really leave?",
	"Dieser Versuch endet": "Ends this attempt",
	"Serie": "Streak",
	"Ohne Verlust gibt es mehr Punkte.": "No disc lost means more points.",
	"Noch einmal": "Play again",
	"Info": "Info",
	"Info & Lizenzen": "Info & Licenses",
	"Version %s (%s)": "Version %s (%s)",
	"MIT-Lizenz": "MIT License",
	"Drittkomponenten": "Third-party code",
	"%s Einträge": "%s entries",
	"Schrift Sora": "Sora Font",
	"Im Browser": "In browser",
	"Datenschutz": "Privacy",
	"Support": "Support",
	"Adresse fehlt noch": "No address yet",
	"Godot Engine": "Godot Engine",
	"SIL Open Font License 1.1": "SIL Open Font License 1.1",
}


static func t(key: String, args := []) -> String:
	if key == "":
		return ""
	var out := key.get_slice("|", 0)
	if english:
		if EN.has(key):
			out = EN[key]
		elif not missing.has(key):
			missing.append(key)
	return out % args if args else out
