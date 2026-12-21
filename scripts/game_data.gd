extends RefCounted
## Static game data: debris kinds, monsters, upgrades and flavour text.

# hp: seconds of scrubbing at power 1.0; value: mana at floor 1; size: radius in px.
const DEBRIS := {
	"dust":   {"hp": 0.4, "value": 0.5, "size": 10.0, "min_floor": 1},
	"bone":   {"hp": 0.9, "value": 1.0, "size": 13.0, "min_floor": 1},
	"slime":  {"hp": 1.4, "value": 1.5, "size": 16.0, "min_floor": 1},
	"arrow":  {"hp": 1.1, "value": 1.3, "size": 15.0, "min_floor": 2},
	"sword":  {"hp": 2.2, "value": 3.0, "size": 17.0, "min_floor": 2},
	"potion": {"hp": 1.4, "value": 2.0, "size": 12.0, "min_floor": 3},
	"scorch": {"hp": 3.5, "value": 5.0, "size": 24.0, "min_floor": 4},
	"chest":  {"hp": 8.0, "value": 18.0, "size": 20.0, "min_floor": 5},
}

# Which debris a defeated monster leaves behind.
const MONSTERS := {
	"slime":    {"drops": ["slime", "slime", "dust"], "min_floor": 1},
	"skeleton": {"drops": ["bone", "bone", "dust"], "min_floor": 1},
	"goblin":   {"drops": ["sword", "arrow", "potion", "dust"], "min_floor": 2},
	"dragon":   {"drops": ["scorch", "chest", "bone"], "min_floor": 4},
}

# cost = base * growth ^ level
const UPGRADES := [
	{"id": "radius", "name": "Größerer Besen", "desc": "Mehr Fläche pro Wisch", "base": 12.0, "growth": 1.55, "max": 25},
	{"id": "power", "name": "Schrubbkraft", "desc": "Hartnäckiger Dreck löst sich schneller", "base": 18.0, "growth": 1.65, "max": 50},
	{"id": "helpers", "name": "Putz-Schleim anheuern", "desc": "Ein kleiner Schleim putzt für dich mit", "base": 60.0, "growth": 2.2, "max": 12},
	{"id": "helper_skill", "name": "Schleim-Training", "desc": "Schleime putzen schneller und fleißiger", "base": 90.0, "growth": 1.8, "max": 40},
	{"id": "value", "name": "Mana-Ausbeute", "desc": "+25 % Mana für jedes aufgeräumte Teil", "base": 45.0, "growth": 1.9, "max": 50},
]

const HERO_FIRST := ["Takeshi", "Haruto", "Yuuto", "Sora", "Riku", "Kaito", "Hinata", "Daichi", "Ren", "Itsuki", "Akira", "Shou"]
const HERO_TITLE := [
	"der Auserwählte",
	"von LKW-kun hierher geschickt",
	"Level 999 seit Tag 1",
	"mit dem Cheat-Skill »Unendliches Inventar«",
	"der eigentlich nur Slimes zähmen wollte",
	"und seine 7 Verlobten",
	"der als Verkaufsautomat wiedergeboren werden sollte",
	"der Held, der niemals die Tür benutzt",
	"der Schwarze Schwertkämpfer (selbsternannt)",
	"der Bürokrat aus Tokyo",
	"mit Status: ??? / ??? / ???",
]

const GODDESS_INTRO := "Willkommen, liebe Dungeon-Hüterin! Ich bin Lumina, Göttin dieses Dungeons. Diese Isekai-Helden hinterlassen immer so ein Chaos... Fahr mit der Maus über den Dreck, um aufzuräumen, damit ich neue Monster einräumen kann!"
const GODDESS_INTRO_3D := "Willkommen, liebe Dungeon-Hüterin! Ich bin Lumina, Göttin dieses Dungeons. Diese Isekai-Helden hinterlassen immer so ein Chaos... Klick ins Bild und schau dich mit der Maus um, laufen kannst du mit WASD (oder Maustaste gedrückt halten). Dein Besen putzt alles im Kreis vor dir weg, also einfach auf den Dreck schauen. Mit Esc bekommst du die Maus für den Putz-Laden zurück."
const GODDESS_LINES := [
	"Blitzblank! Die Monster werden sich hier wie zu Hause fühlen~",
	"Wundervoll! Dann räume ich mal ein paar frische Monster ein...",
	"Was würde ich nur ohne dich machen? Im Chaos versinken!",
	"Ordnung ist die halbe Magie, sage ich immer.",
	"So sauber! Fast zu schade für den nächsten Helden...",
	"Ein Dungeon, so glänzend wie mein Heiligenschein!",
	"Die Gilde der Dungeon-Göttinnen wird neidisch sein~",
]


## Short number format for the UI: 7.5, 420, 12.3K, 4.1M ...
static func fmt(v: float) -> String:
	if v < 10.0 and not is_equal_approx(v, roundf(v)):
		return "%.1f" % v
	if v < 1000.0:
		return str(int(v))
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var i := -1
	while v >= 1000.0 and i < units.size() - 1:
		v /= 1000.0
		i += 1
	return str(snappedf(v, 0.1)) + units[i]
