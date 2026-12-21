extends RefCounted
## Data for the first dungeon: the map, the rooms, texts and balancing.
##
## The map is drawn as text, one character = one square meter (x to the right, z downwards = south).
## Room letters are listed in ROOMS. Other characters:
##   " "  solid rock (gets a wall where it touches a room)
##   "o"  pillar
##   "S"  secret wall: looks like a wall, the hero's footprints lead to it, E opens it
##   "1", "2"  Lumina's sealed door into area 2 / area 3

const MAP := [
	"",
	"",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXoXXXXXXXXXXoXXX",
	"                                      XXXXXXXXXXXXXXXXXX",
	"                                      XXXXXXXXXXXXXXXXXX pppp",
	"                                      XXXXXXXXXXXXXXXXXX pppp",
	"                                      XXXXXXXXXXXXXXXXXXSpppp",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX pppp",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX pppp",
	"                        WWWWWWWWWcccccXXXXXXXXXXXXXXXXXX",
	"                        WWWWWWWWWcccccXXXXXXXXXXXXXXXXXX",
	"                        WWWWWWWWWcccccXXXoXXXXXXXXXXoXXX",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX",
	"                           222        XXXXXXXXXXXXXXXXXX",
	"                           bbb",
	"                           bbb",
	"                           bbb",
	"                           bbb",
	"                       KKKKKKKKKKK",
	"         FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"         FFFFFFFFF     KKoKKKKKoKK     TTTTTTTT",
	"   ttttt FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"   ttttt FFFFFFFFFbbbbbKKKKKKKKKKKbbbbbTTTTTTTT",
	"   tttttSFFFFFFFFFbbbbbKKKKKKKKKKKbbbbbTTTTTTTT",
	"   ttttt FFFFFFFFFbbbbbKKKKKKKKKKKbbbbbTTTTTTTT",
	"   ttttt FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"         FFFFFFFFF     KKoKKKKKoKK     TTTTTTTT",
	"         FFFFFFFFF     KKKKKKKKKKK",
	"                       KKKKKKKKKKK",
	"                           111",
	"            VVVVVVVV       aaa",
	"            VVVVVVVV       aaa sss",
	"            VVVVVVVV       aaaSsss",
	"            VVVVVVVVaaaaaaaaaa sss",
	"            VVVVVVVVaaaaaaaaaa",
	"            VVVVVVVVaaaaaaaaaa",
	"            VVVVVVVV       aaa",
	"            VVVVVVVV       aaa",
	"                           aaa",
	"                           aaa",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBoBBBBoBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"",
	"",
]
const ORIGIN := Vector2(28, 50)  # map cell (28, 50) is the world origin (middle of the base camp)

## dirt: counts of floor dust, floor slime, slime on the walls, hero loot on the floor, swords in the walls
## dust_look: how the dust looks in this room (all of it is swept with the broom)
## monsters: who moves back in once the room is spotless
const ROOMS := {
	"B": {"name": "Basislager", "area": 1, "h": 3.2, "dirt": {"dust": 9, "slime": 6, "wall": 3}, "dust_look": ["staub", "kuchen"], "monsters": [["slime", 2]]},
	"a": {"name": "Eingangsgang", "area": 1, "h": 3.0, "dirt": {"dust": 4, "slime": 3, "wall": 2}, "dust_look": ["staub"], "monsters": [["bat", 1]]},
	"V": {"name": "Vorratskammer", "area": 1, "h": 3.0, "dirt": {"dust": 6, "slime": 4, "wall": 2}, "dust_look": ["kuchen", "staub"], "monsters": [["slime", 1], ["golem", 1]]},
	"s": {"name": "Geheimnische", "area": 1, "h": 2.6, "secret": true},
	"K": {"name": "Kreuzung", "area": 2, "h": 3.6, "dirt": {"dust": 8, "slime": 6, "wall": 3}, "dust_look": ["glitzer", "staub"], "monsters": [["golem", 1], ["slime", 2], ["bat", 1]]},
	"b": {"name": "Seitengang", "area": 2, "h": 3.0, "dirt": {"dust": 4, "slime": 3, "wall": 1}, "dust_look": ["staub", "glitzer"], "monsters": []},
	"F": {"name": "Fallenraum", "area": 2, "h": 3.2, "dirt": {"dust": 7, "slime": 4, "wall": 2}, "dust_look": ["staub"], "monsters": [["golem", 2]]},
	"T": {"name": "Schatzkammer", "area": 2, "h": 3.2, "dirt": {"dust": 5, "slime": 3, "wall": 1, "loot": 3}, "dust_look": ["glitzer"], "monsters": [["mimic", 1], ["slime", 1]]},
	"t": {"name": "Geheime Bibliothek", "area": 2, "h": 2.6, "secret": true},
	"W": {"name": "Wachraum", "area": 3, "h": 3.2, "dirt": {"dust": 6, "slime": 4, "wall": 2, "loot": 3}, "dust_look": ["staub", "kuchen"], "monsters": [["golem", 1], ["bat", 2]]},
	"c": {"name": "Gang zum Bossraum", "area": 3, "h": 3.0, "dirt": {"dust": 2, "slime": 2, "wall": 1}, "dust_look": ["glitzer"], "monsters": []},
	"X": {"name": "Bossraum", "area": 3, "h": 5.0, "dirt": {"dust": 12, "slime": 8, "wall": 4, "loot": 16, "wall_loot": 4}, "dust_look": ["glitzer", "kuchen", "staub"], "monsters": [["slime", 3], ["bat", 2]]},
	"p": {"name": "Pfannenkammer", "area": 3, "h": 2.6, "secret": true},
}
## Fixed order, so the same seed always puts the same dirt in the same place (needed for saving).
const ROOM_ORDER := ["B", "a", "V", "K", "b", "F", "T", "W", "c", "X"]
const AREA_NAMES := {1: "Bereich 1: Eingang", 2: "Bereich 2: Kreuzung", 3: "Bereich 3: Bossraum"}
const GATE_OPEN_AT := 0.8  # Lumina opens the next area once the current one is 80 % clean

## Dust looks different per room, but it is all dust: broom + Schuttrutsche.
const DUST_LOOKS := {
	"staub": {"a": Color(0.42, 0.36, 0.28), "b": Color(0.56, 0.48, 0.36), "rock": true},
	"glitzer": {"a": Color(0.95, 0.55, 0.85), "b": Color(1.0, 0.85, 0.45), "rock": false},  # Rüstella's armor-change glitter
	"kuchen": {"a": Color(0.98, 0.9, 0.75), "b": Color(0.9, 0.3, 0.38), "rock": false},  # strawberry cake crumbs
	"asche": {"a": Color(0.2, 0.19, 0.21), "b": Color(0.45, 0.4, 0.4), "rock": true},  # Haruto's "just a normal fireball"
	"nudeln": {"a": Color(1.0, 0.88, 0.5), "b": Color(0.95, 0.75, 0.35), "rock": false},  # Nudoruto's noodle soup
	"russ": {"a": Color(0.16, 0.14, 0.2), "b": Color(0.55, 0.45, 0.85), "rock": true},  # soot from Sasuro's purple lightning
	"fell": {"a": Color(0.95, 0.94, 0.92), "b": Color(0.8, 0.78, 0.75), "rock": false},  # Inuboro sheds
}

## The heroes who storm through the dungeon, one per run, in this order (then it starts again).
## Ysabael sees them, they never see her. Their run leaves the dirt behind.
## looks: replaces the dust looks of every room (empty = keep the room's own), dust / slime: more or less dirt.
const HEROES := [
	{
		"id": "ruestella", "name": "Rüstella", "title": "die Scharlach-Ritterin", "speed": 4.6,
		"looks": [], "dust": 1.0, "slime": 1.0,
		"bio": "Rüstella, die Scharlach-Ritterin. Wechselt ihre Rüstung öfter als andere Leute ihre Socken, und jedes Mal regnet es Glitzer. Liebt Erdbeerkuchen mehr als Gerechtigkeit. Knapp.",
		"enter": "Achtung, Ysabael! Rüstella, die Scharlach-Ritterin, betritt den Dungeon!",
		"quips": ["Rüstungswechsel!", "Für die Gerechtigkeit!", "Riecht es hier nach Erdbeerkuchen?", "Status Open! ...STATUS OPEN!", "Noch ein Rüstungswechsel!"],
		"fight": ["Scharlach-Schwertwirbel!", "Weg da, ich hab's eilig!", "Hyaaa!"],
		"notice": ["Hm? War da wer? ...Ach, nur ein Hintergrund-NPC.", "Hat da gerade jemand gefegt? Nee, Einbildung."],
		"boss": "Ein Schlag! Und jetzt: Erdbeerkuchen!",
		"done": "Rüstella ist durch. Sie hat unterwegs dreimal die Rüstung gewechselt. DREIMAL. Überall Glitzer und Kuchenkrümel...",
	},
	{
		"id": "haruto", "name": "Haruto", "title": "der Cheat-Held", "speed": 4.0,
		"looks": ["asche", "staub"], "dust": 1.25, "slime": 0.75,
		"bio": "Haruto, der Cheat-Held. Früher Büroangestellter, dann kam Truck-kun, jetzt ist er Level 999 und weiß es angeblich nicht. Benutzt für jeden Schleim einen Feuerball. Einen \"ganz normalen\".",
		"enter": "Oh nein, Ysabael... Haruto, der Cheat-Held, betritt den Dungeon. Halt dich fest.",
		"quips": ["Habe ich es etwa schon wieder übertrieben?", "Status! ...Level 999? Ist das viel?", "Ich wollte doch nur ein ruhiges Leben.", "Das war nur ein ganz normaler Feuerball."],
		"fight": ["Feuerball! Ein ganz kleiner!", "Ups. Zu stark.", "Oh, war das etwa ein Gegner?"],
		"notice": ["Mein Gefahrensinn kribbelt... ach nee, nur ein NPC.", "Hm, eine Putzfrau im Dungeon? Gibt's nicht. Weiter!"],
		"boss": "Hä? Der Boss war schon besiegt? Ach, das war ich.",
		"done": "Haruto ist durch. Er hat den halben Dungeon in Asche gelegt und sich dafür entschuldigt. Bei niemandem.",
	},
	{
		"id": "schlabbert", "name": "Schlabbert", "title": "der wiedergeborene Schleim", "speed": 3.4,
		"looks": ["staub"], "dust": 0.7, "slime": 1.6,
		"bio": "Schlabbert, der wiedergeborene Schleim. War mal Buchhalter, jetzt ist er ein blauer Schleim mit Heldenlizenz. Hinterlässt überall... sich selbst. Sehr viel Schleim. Sehr freundlich.",
		"enter": "Ysabael! Schlabbert, der wiedergeborene Schleim, betritt den Dungeon. Das wird... feucht.",
		"quips": ["Blubb! Ich war mal Buchhalter!", "Wiedergeboren als Schleim. Hätte schlimmer kommen können.", "Ich absorbiere das mal eben.", "Hallo Kollegen! ...Oh, ihr seid Gegner?"],
		"fight": ["Schleim-Umarmung!", "Blubb-Attacke!", "Tut mir leid, ist mein Job!"],
		"notice": ["Hat mich da wer angeguckt? Nö. Niemand guckt Schleime an.", "Blubb? ...Hm, da war nichts."],
		"boss": "König Wabbel? Cousin! ...Sorry, Cousin. Quest ist Quest.",
		"done": "Schlabbert ist durch. Er war sehr höflich und hat ALLES vollgeschleimt. Das Schleimfass wird sich freuen.",
	},
	{
		"id": "nudoruto", "name": "Nudoruto", "title": "der laute Ninja", "speed": 5.0,
		"looks": ["nudeln", "staub"], "dust": 1.3, "slime": 0.8,
		"bio": "Nudoruto, der laute Ninja aus dem Nudeldorf. Knallorange, also ungefähr so unauffällig wie ein Feuerwerk. Will der größte Ninja aller Zeiten werden und erzählt das JEDEM. Isst Nudelsuppe im Laufen. Kleckert im Laufen.",
		"enter": "Hörst du das, Ysabael? Das ist Nudoruto, der laute Ninja. Ninjas sollten eigentlich leise sein...",
		"quips": ["Ich werde der größte Ninja aller Zeiten!", "Ich bin viele!", "Hat hier jemand Nudelsuppe?", "Ich gebe niemals auf! ...Wo geht's lang?"],
		"fight": ["Ninja-Wirbel!", "Ich bin viele!", "Nimm das, echt jetzt!"],
		"notice": ["Ha! Ich spüre eine Präsenz! ...Nee, war meine Suppe.", "Ein Ninja sieht alles! ...Außer dich, offenbar."],
		"boss": "Ich hab gewonnen! Jetzt erstmal eine große Nudelsuppe!",
		"done": "Nudoruto ist durch. Er hat sich zehnmal verdoppelt, und alle zehn haben Nudelsuppe verschüttet. Überall Nudeln, Ysabael. ÜBERALL.",
	},
	{
		"id": "sasuro", "name": "Sasuro", "title": "der ewige Rivale", "speed": 4.4,
		"looks": ["russ", "staub"], "dust": 1.0, "slime": 0.9,
		"bio": "Sasuro, der ewige Rivale. Dunkler Umhang, dunkle Vergangenheit, dunkle Laune. Redet fast nur in einem Wort: »Hmpf.« Lässt lila Blitze los, wenn er beleidigt ist. Er ist immer beleidigt.",
		"enter": "Ysabael... Sasuro, der ewige Rivale, betritt den Dungeon. Er guckt schon wieder so finster.",
		"quips": ["Hmpf.", "Ich gehe meinen eigenen Weg.", "Ihr seid alle unter meinem Niveau.", "...Hmpf."],
		"fight": ["Lila Blitz!", "Zu langsam.", "Hmpf."],
		"notice": ["Ich spüre, dass mich jemand beobachtet. ...Hmpf. Egal.", "Da war doch... Hmpf. Nichts."],
		"boss": "Zu schwach. ...Hmpf.",
		"done": "Sasuro ist durch. Er hat kein einziges Wort gesagt außer »Hmpf« und überall lila Ruß verteilt. Teenager...",
	},
	{
		"id": "erdbeero", "name": "Erdbeero", "title": "der Seelenmäher", "speed": 4.2,
		"looks": ["staub"], "dust": 1.4, "slime": 0.8,
		"bio": "Erdbeero, der Seelenmäher. Orange Haare, schwarze Robe und ein Hackmesser, das größer ist als er selbst. Wollte eigentlich nur zur Schule gehen. Haut seitdem alles kurz und klein. Vor allem Wände.",
		"enter": "Pass auf, Ysabael! Erdbeero, der Seelenmäher, betritt den Dungeon. Mit DEM Messer. Meine armen Wände...",
		"quips": ["Ich wollte doch nur zur Schule!", "Mein Messer hat einen Namen. Ich verrate ihn nicht.", "Ganz schön viele Seelen hier.", "Hrraaah!"],
		"fight": ["Mondsichel-Hieb!", "Hrraaah!", "Aus dem Weg!"],
		"notice": ["Hm, ein Geist? ...Nee, zu sauber für einen Geist.", "Ich seh Geister, aber dich seh ich nicht. Komisch."],
		"boss": "Fertig. Kann ich jetzt zur Schule?",
		"done": "Erdbeero ist durch. Er hat mit seinem Riesenmesser die halben Wände zu Schutt gehackt. Das wird ein Staub-Marathon, Ysabael.",
	},
	{
		"id": "inuboro", "name": "Inuboro", "title": "der Halbdämon", "speed": 5.2,
		"looks": ["fell", "staub"], "dust": 1.2, "slime": 0.9,
		"bio": "Inuboro, der Halbdämon. Lange weiße Haare, rote Kutte und flauschige Hundeohren, die er HASST, wenn man sie anfasst. Haart. Sehr. Hat ein Schwert, das aussieht wie ein riesiger Zahn.",
		"enter": "Ysabael, schnell! Inuboro, der Halbdämon, kommt. Ich hab gerade erst die Fellknäuel vom letzten Mal weggesaugt...",
		"quips": ["Ich bin kein Hund!", "Ich rieche... Erdbeerkuchen? Nein, Schleim.", "Fass meine Ohren nicht an!", "Wuff. ...Das hab ich nicht gesagt!"],
		"fight": ["Krallen-Wirbel!", "Grrr!", "Ich bin KEIN Hund!"],
		"notice": ["Schnüffel... Hier riecht es nach Putzmittel. Komisch.", "Meine Ohren hören einen Besen. ...Einbildung."],
		"boss": "Ha! Der Wackelpudding war keine Herausforderung!",
		"done": "Inuboro ist durch. Er hat in jedem Raum gehaart. Ich könnte aus dem Fell einen zweiten Inuboro stricken.",
	},
]

## Things the heroes left lying around (picked up with the Greifzange, brought to the treasure chest).
const LOOT := [
	{"id": "flasche", "name": "Leere Trankflasche"},
	{"id": "helm", "name": "Abgelegter Helm (30 Sek. getragen)"},
	{"id": "schild", "name": "Verbeulter Schild"},
	{"id": "schwert", "name": "Zerbrochenes Schwert"},
	{"id": "kuchen", "name": "Leere Erdbeerkuchen-Schachtel"},
	{"id": "selfie", "name": "Selfie-Stab"},
]

## One find per secret room. The golden pan is the one legendary item of this dungeon.
const COLLECTIBLES := {
	"s": {"id": "status", "name": "Zettel: »Status Open!«", "line": "Ein Zettel, auf dem hundertmal »Status Open!« steht. Rüstella hat die ganze Zeit die Wand angeschrien, weil sie dachte, dann geht ein Menü auf.\n(Neu im Sammelalbum!)"},
	"t": {"id": "buch", "name": "Light Novel, Band 7", "line": "»Ich wurde als Besen wiedergeboren und kehre jetzt den Dungeon der Göttin«, Band 7! Ich warte seit Monaten auf Band 8...\n(Neu im Sammelalbum!)"},
	"p": {"id": "pfanne", "name": "Die Goldene Pfanne (legendär)", "line": "DIE GOLDENE PFANNE! Der legendäre Schatz dieses Dungeons, und die Helden sind einfach dran vorbeigerannt. Damit gewinnt man jede Kochshow in allen Welten.\n(Legendärer Fund im Sammelalbum!)"},
}

const UPGRADES := [
	{"id": "bag", "name": "Beutel Stufe 2", "desc": "10 statt 6 Einheiten", "cost": 25},
	{"id": "nozzle", "name": "Sprühdüse fein", "desc": "Anti-Schleim-Spray 30 % schneller", "cost": 40},
	{"id": "shoes", "name": "Putzschuhe", "desc": "20 % schneller laufen", "cost": 60},
	{"id": "broomhead", "name": "Breiter Besenkopf", "desc": "Der Besen erwischt einen größeren Kreis", "cost": 80},
	{"id": "bag3", "name": "Beutel Stufe 3", "desc": "14 Einheiten", "cost": 140, "needs": "bag"},
	{"id": "portal", "name": "Abgabe-Portal Kreuzung", "desc": "Staub und Schleim direkt an der Kreuzung abgeben", "cost": 150},
	{"id": "finder", "name": "Fleckensucher", "desc": "Zeigt übrige Flecken auf der Karte", "cost": 200},
]

const INTRO := "Ysabael, da bist du ja! Schau, noch ist alles blitzblank und die Monster sind zu Hause. Aber psst, gleich stürmt eine Heldin durch: Rüstella, die Scharlach-Ritterin. Keine Angst, Helden sehen uns nicht, für die sind wir nur Hintergrund-NPCs. Schau ruhig zu, wie sie den Dungeon verwüstet, oder lauf ihr hinterher.\n\nDanach räumst du auf. Hol dir am Putzregal (an der Wand hinter dir) Besen und Anti-Schleim-Spray: hinlaufen und E drücken. Dann zielst du mit dem Fadenkreuz auf einen Fleck und hältst die linke Maustaste. Ein Beutel fasst nur eine Sorte Dreck: Staub in die Schuttrutsche, Schleim ins Schleimfass.\n\nMein Siegel dort hinten leuchtet heller, je sauberer der Dungeon ist. Ist ein Bereich fast sauber, öffne ich die Tür zum nächsten. Und wenn du mich brauchst: Komm her und drück E, dann quatschen wir.\n\n(Klick ins Bild, um loszulegen. WASD laufen, Maus schauen, 1 / 2 / 3 oder Mausrad wechselt das Werkzeug, M für die große Karte, Esc gibt die Maus frei.)"

## Lumina's line when Ysabael enters a room for the first time. {held} = name of the last hero.
const ROOM_LINES := {
	"a": "Der Eingangsgang. {held} ist hier mit Anlauf durchgerannt. Siehst du die Schleimspritzer an den Wänden?",
	"V": "Die Vorratskammer! Hier lagern die Monster ihre Snacks. {held} hat natürlich alle Kisten durchwühlt.",
	"K": "Die große Kreuzung. Links geht es zum Fallenraum, rechts zur Schatzkammer und geradeaus zum Wachraum.",
	"b": "Ein Seitengang. Auch hier war {held} schon.",
	"F": "Der Fallenraum. Alle Fallen ausgelöst, wie immer. Helden lesen nie die Warnschilder.",
	"T": "Die Schatzkammer! In die große Truhe kommt alles, was die Helden liegen lassen. Daraus mache ich neue Beute für die Truhen.",
	"W": "Der Wachraum. Sonst spielen die Skelett-Wachen hier Karten... Oh, am Waffenständer hängt die Greifzange! Damit sammelst du den Heldenkram ein.",
	"c": "Gleich kommt der Bossraum. Mach dich auf etwas gefasst.",
	"X": "Der Bossraum... und da liegt König Wabbel. {held} hat ihn mit einem einzigen Schlag plattgemacht. Mach sein Zimmer sauber, dann kommt er wieder zu Kräften.",
}
const SECRET_LINES := {
	"s": "Eine Geheimnische! Die Fußspuren der Helden führen genau hierher. Was haben die hier bloß gemacht?",
	"t": "Die geheime Bibliothek! Hier verstecke ich meine Light Novels vor den Helden.",
	"p": "Hinter dem Bossraum? Da war ich ja seit Jahrhunderten nicht mehr...",
}
const GATE_LINES := {
	1: "Mein Siegel leuchtet heller! Bereich 1 ist fast sauber, ich öffne dir die Tür zur Kreuzung.",
	2: "Bereich 2 glänzt! Die Tür zum Wachraum ist offen. Dahinter wartet der Bossraum...",
}
const DELIVER_LINES := {
	"dust": [
		"Aus dem Schutt knete ich einen kleinen Golem. Ich nenne ihn Günther.",
		"Steinbrocken! Daraus wird ein Stein-Mimic, der wie eine Schatztruhe aussieht. Hihi~",
		"Sauber sortiert! Helden merken nie, wie viel Arbeit so ein Dungeon macht.",
		"Ordentlich sortiert, Ysabael. Daraus wird ein schöner, staubiger Golem.",
	],
	"slime": [
		"Frischer Schleim! Daraus werden die süßesten Schleime im ganzen Dungeon~",
		"Blubb! Ich höre die neuen Schleime schon glucksen.",
		"Kein einziges Staubkorn im Fass. Du bist die Beste, Ysabael!",
	],
	"loot": [
		"Heldenkram! Daraus mache ich neue Beute für die Truhen. Die Helden freuen sich dann über ihre eigenen alten Sachen.",
		"Noch ein Selfie-Stab? Die Helden halten die Welt echt für ein Spiel.",
		"Eine leere Kuchenschachtel... Wer isst denn im Dungeon? Im DUNGEON!",
	],
}
const MONSTER_NAMES := {"slime": "Schleime", "golem": "Golems", "bat": "Fledermäuse", "mimic": "Mimics"}
const ALL_CLEAN := "Der ganze Dungeon glänzt! Mein Siegel strahlt, alle Monster sind wieder eingezogen und König Wabbel macht schon Dehnübungen.\n\nBewertung der Heldengilde: »1 Stern. Zu sauber, keine Atmosphäre.« Pff.\n\nKomm zu mir ins Basislager und sag Bescheid (E), dann lasse ich den nächsten Helden rein. (Oder einfach R drücken.)"

## What Lumina chats about when Ysabael asks her (E at Lumina, "Erzähl mal was!").
const GOSSIP := [
	"Weißt du, wie die Helden hierherkommen? Meistens Truck-kun. Der Arme hat mehr Leute in andere Welten geschickt als ich.",
	"Ich verteile den Helden immer einen Cheat-Skill. Ich hab mal \"Unendlich Putzen\" angeboten. Keiner wollte ihn.",
	"Die Heldengilde bewertet Dungeons wie Restaurants. Wir haben 3,8 Sterne. Abzug gab es für \"zu wenig Schatztruhen-Mimics\".",
	"König Wabbel trainiert heimlich für die nächste Runde. Bisher hat er es geschafft, sich zweimal hinzusetzen.",
	"Ich habe 400 Jahre lang allein geputzt, bevor du kamst. Glaub mir, du bist das Beste, was diesem Dungeon passiert ist.",
	"Wenn ein Held \"Status Open\" ruft, öffne ich manchmal heimlich ein Fenster. Ein echtes. Mit frischer Luft.",
	"Hinter manchen Wänden klingt es hohl. Die Helden finden das nie. Die rennen immer nur geradeaus.",
	"Hast du schon mal einen Helden gesehen, der hinter sich aufräumt? Ich auch nicht. Und ich bin unsterblich.",
]
