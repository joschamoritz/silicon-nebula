// Silicon Nebula: reicht „Bewegung reduzieren“ aus den iPhone-Einstellungen an main.gd weiter, Godot 4.8 fragt sie nicht ab.
// testflight.yml hängt diese Datei an dummy.cpp im erzeugten Xcode-Projekt an. Läuft, sobald die App-Schleife steht, und schaut danach
// jede Sekunde nach, damit eine Änderung ohne Neustart der App ankommt.
#include <dispatch/dispatch.h>
#include <stdlib.h>
extern "C" bool UIAccessibilityIsReduceMotionEnabled(void);
static void silicon_nebula_calm(void *) {
	static int last = -1;
	const int now = UIAccessibilityIsReduceMotionEnabled() ? 1 : 0;
	if (now != last) {
		last = now;
		setenv("REDUCE_MOTION", now ? "1" : "0", 1);
	}
	dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), nullptr, silicon_nebula_calm);
}
__attribute__((constructor)) static void silicon_nebula_start() { dispatch_async_f(dispatch_get_main_queue(), nullptr, silicon_nebula_calm); }
