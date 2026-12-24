# Silicon Nebula

Ein Geschicklichkeitsspiel für das iPhone: Du lässt eine schwere Metallscheibe über eine riesige Platine gleiten, durch Neigen oder mit dem Finger. Sechzehn Level und eine Endlosrunde, keine Uhr, Deutsch und Englisch. Gebaut mit Godot 4.8.

[Website](https://joschamoritz.github.io/silicon-nebula/) · [Support](https://joschamoritz.github.io/silicon-nebula/support/) · [Datenschutz](https://joschamoritz.github.io/silicon-nebula/datenschutz/)

## Aufbau

| Ordner | Inhalt |
|---|---|
| `godot/main.gd` | Eingabe und Ablauf |
| `godot/rules/` | Regeln und Physik |
| `godot/view/` | Darstellung und Licht |
| `godot/ui/` | Menü, Anzeigen, Spielstand |
| `godot/sound/` | Musik und Klänge |
| `godot/data/` | Level, Abschnitte der Endlosrunde und aufgezeichnete Vergleichsläufe |
| `godot/test/` | Tests |
| `docs/` | Website |

## Starten und testen
Öffne `godot/project.godot` mit Godot 4.8. Am Computer steuerst du mit den Pfeiltasten oder der Maus.

```
godot --headless --path godot --import
godot --headless --path godot --script res://test/parity.gd
```

## TestFlight
Actions > TestFlight > Run workflow. Ohne Haken bei „hochladen“ wird nur geprüft, ob sich die App bauen lässt.

Nötig sind vier Secrets unter Settings > Secrets and variables > Actions: `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` und `ASC_KEY_P8` (Inhalt der .p8-Datei). Der Schlüssel braucht die Rolle Admin, damit die Signatur in der Cloud entsteht. Die Versionsnummer steht in `godot/export_presets.cfg`, die Buildnummer zählt GitHub hoch.

## Lizenz
Alle Rechte vorbehalten, siehe [LICENSE](LICENSE). Der Code ist öffentlich einsehbar, aber nicht zur Weiterverwendung freigegeben.
