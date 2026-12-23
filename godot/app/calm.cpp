
// Silicon Nebula: reicht „Bewegung reduzieren“ aus den iPhone-Einstellungen an main.gd weiter, Godot 4.8 fragt sie nicht ab.
// testflight.yml hängt diese Datei an dummy.cpp im erzeugten Xcode-Projekt an. Läuft, sobald die App-Schleife steht.
#include <dispatch/dispatch.h>
#include <stdlib.h>
extern "C" bool UIAccessibilityIsReduceMotionEnabled(void);
static void silicon_nebula_calm(void *) { setenv("REDUCE_MOTION", UIAccessibilityIsReduceMotionEnabled() ? "1" : "0", 1); }
__attribute__((constructor)) static void silicon_nebula_start() { dispatch_async_f(dispatch_get_main_queue(), nullptr, silicon_nebula_calm); }
