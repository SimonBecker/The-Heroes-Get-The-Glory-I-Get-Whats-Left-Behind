extends RefCounted
## Data for the first dungeon: the map, the rooms, texts and balancing.
##
## The map is drawn as text, one character = one square meter (x to the right, z downwards = south).
## Room letters are listed in ROOMS. Other characters:
##   " "  solid rock (gets a wall where it touches a room)
##   "o"  pillar
##   "S"  secret wall: looks like a wall, the hero's footprints lead to it, E opens it
##   "2" to "9", "A", "C"  Lumina's sealed doors, see SEAL_CHARS: which section lies behind the door

const MAP := [
	"",
	"                       MMMMMMMMMMM",
	"                       MMMMMMMMMMM",
	"                       MMMMMMMMMMM",
	"                       MMMMMMMMMMMcccccccccccccccccc",
	"                       MMMMMMMMMMMcccccccccccccccccc",
	"                       MMMMMMMMMMMcccccccccccccccccc",
	"                       MMMMMMMMMMM               ccc",
	"                       MMMMMMMMMMM               ccc",
	"                       MMMMMMMMMMM               ccc",
	"                           ddd                   ccc",
	"      YYYYYYYYYYY          ddd                   ccc",
	"      YYYYYYYYYYY          AAA                   ccc",
	"      YYYYYYYYYYY     RRRRRRRRRRRRR              ccc",
	" kkkk YYYoYYYoYYY     RRRRRRRRRRRRR              ccc",
	" kkkk YYYYYYYYYYYdddddRRRRRRRRRRRRR              CCC",
	" kkkkSYYYYYYYYYYYdddddRRRoRRRRRoRRR   XXXXXXXXXXXXXXXXXX",
	" kkkk YYYYYYYYYYYdddddRRRRRRRRRRRRR   XXXXXXXXXXXXXXXXXX",
	" kkkk YYYoYYYoYYY     RRRRRRRRRRRRR   XXXXXXXXXXXXXXXXXX",
	"      YYYYYYYYYYY     RRRRRRRRRRRRR   XXXoXXXXXXXXXXoXXX",
	"      YYYYYYYYYYY     RRRRRRRRRRRRR   XXXXXXXXXXXXXXXXXX",
	"      YYYYYYYYYYY          ddd        XXXXXXXXXXXXXXXXXX pppp",
	"                           ddd        XXXXXXXXXXXXXXXXXX pppp",
	"                           999        XXXXXXXXXXXXXXXXXXSpppp",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX pppp",
	"                        WWWWWWWWW     XXXXXXXXXXXXXXXXXX pppp",
	"         JJJJJJJJJ      WWWWWWWWWuuuu XXXXXXXXXXXXXXXXXX",
	"    eeee JJJJJJJJJ      WWWWWWWWWuuuuSXXXXXXXXXXXXXXXXXX",
	"    eeee JJJJJJJJJbbbbb WWWWWWWWWuuuu XXXoXXXXXXXXXXoXXX",
	"    eeeeSJJJJJJJJJbbbbb WWWWWWWWW     XXXXXXXXXXXXXXXXXX",
	"    eeee JJJJJJJJJbbbbb WWWWWWWWW     XXXXXXXXXXXXXXXXXX",
	"    eeee JJJJJJJJJ  bbb    888        XXXXXXXXXXXXXXXXXX",
	"         JJJJJJJJJ  bbb    bbb",
	"         JJJJJJJJJ  bbb6bb bbb",
	"            bbb     bbb6bb bbb",
	"            bbb     bbb6bb bbb",
	"            bbb        KKKKKKKKKKK",
	"         FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"         FFFFFFFFF     KKoKKKKKoKK     TTTTTTTT",
	"   ttttt FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"   ttttt FFFFFFFFFbbbb6KKKKKKKKKKK7bbbbTTTTTTTT",
	"   tttttSFFFFFFFFFbbbb6KKKKKKKKKKK7bbbbTTTTTTTT",
	"   ttttt FFFFFFFFFbbbb6KKKKKKKKKKK7bbbbTTTTTTTT",
	"   ttttt FFFFFFFFF     KKKKKKKKKKK     TTTTTTTT",
	"         FFFFFFFFF     KKoKKKKKoKK       bbb",
	"         FFFFFFFFF     KKKKKKKKKKK       bbb",
	"                       KKKKKKKKKKK       bbb",
	"                           555         LLLLLLLLL",
	"            VVVVVVVV       aaa         LLLLLLLLL",
	"            VVVVVVVV       aaa sss     LLLLLLLLL",
	"            VVVVVVVV       aaaSsss     LLLLLLLLL",
	"            VVVVVVVVaaaaaaaaaa sss     LLLLLLLLL",
	"            VVVVVVVVaaaaaaaaaa         LLLLLLLLL",
	"            VVVVVVVVaaaaaaaaaa         LLLLLLLLL",
	"            VVVVVVVV       aaa         LLLLLLLLL",
	"            VVVVVVVV       aaa",
	"            444            aaa",
	"            ggg            444",
	"            ggg      BBBBBBBBBBBBBB",
	"    GGGGGGGGGGG      BBBBBBBBBBBBBB    ZZZZZZZZZ",
	"    GGGGGGGGGGG      BBBBBBBBBBBBBB    ZZZZZZZZZ",
	"qqq GGGGGGGGGGG      BBBBBBBBBBBBBB    ZZZZZZZZZ",
	"qqq GGGoGGGGGGGggggg3BBBBoBBBBoBBBB    ZZZZZZZZZ",
	"qqqSGGGGGGGGGGGggggg3BBBBBBBBBBBBBB2gggZZZZZZZZZ",
	"qqq GGGGGGGGGGGggggg3BBBBBBBBBBBBBB2gggZZZZZZZZZ",
	"qqq GGGGGGGoGGG      BBBBBBBBBBBBBB2gggZZZZZZZZZ",
	"    GGGGGGGGGGG      BBBBBBBBBBBBBB    ZZZZZZZZZ",
	"    GGGGGGGGGGG      BBBBBBBBBBBBBB    ZZZZZZZZZ",
	"    GGGGGGGGGGG      BBBBBBBBBBBBBB",
	"                     BBBBBBBBBBBBBB",
	"",
	"",
]
const ORIGIN := Vector2(28, 64)  # map cell (28, 64) is the world origin (middle of the base camp)

## dirt: counts of floor dust, floor slime, slime on the walls, hero loot on the floor, swords in the walls
## dust_look: how the dust looks in this room (all of it is swept with the broom)
## monsters: who moves back in once the room is spotless
const ROOMS := {
	# Entrance. A loop (Basislager - Eingangsgang - Vorratskammer - Pilzgrotte - Basislager) and a dead end.
	"B": {"name": "Basislager", "area": 1, "h": 3.2, "dirt": {"dust": 21, "slime": 15, "wall": 5}, "dust_look": ["staub", "kuchen"], "monsters": [["slime", 2]]},
	"a": {"name": "Eingangsgang", "area": 1, "h": 3.0, "dirt": {"dust": 7, "slime": 5, "wall": 4}, "dust_look": ["staub"], "monsters": [["bat", 1]]},
	"V": {"name": "Vorratskammer", "area": 1, "h": 3.0, "dirt": {"dust": 14, "slime": 8, "wall": 4, "loot": 3}, "dust_look": ["kuchen", "staub"], "monsters": [["slime", 1], ["golem", 1]]},
	"g": {"name": "Moosgang", "area": 1, "h": 2.8, "dirt": {"dust": 6, "slime": 4, "wall": 3}, "dust_look": ["staub"], "monsters": []},
	"G": {"name": "Pilzgrotte", "area": 1, "h": 3.4, "dirt": {"dust": 17, "slime": 13, "wall": 5, "loot": 3}, "dust_look": ["staub", "glitzer"], "monsters": [["slime", 2], ["bat", 1]]},
	"Z": {"name": "Monster-Schlafsaal", "area": 1, "h": 2.8, "dirt": {"dust": 14, "slime": 8, "wall": 4, "loot": 3}, "dust_look": ["kuchen", "staub"], "monsters": [["golem", 1], ["slime", 1]]},
	"s": {"name": "Geheimnische", "area": 1, "h": 2.6, "secret": true},
	"q": {"name": "Pilz-Versteck", "area": 1, "h": 2.6, "secret": true},
	# Crossing. A loop (Kreuzung - Fallenraum - Kerker - Kreuzung) and the treasury with the lab below it.
	"K": {"name": "Kreuzung", "area": 2, "h": 3.6, "dirt": {"dust": 18, "slime": 13, "wall": 5, "loot": 3}, "dust_look": ["glitzer", "staub"], "monsters": [["golem", 1], ["slime", 2], ["bat", 1]]},
	"b": {"name": "Seitengang", "area": 2, "h": 3.0, "dirt": {"dust": 13, "slime": 9, "wall": 5}, "dust_look": ["staub", "glitzer"], "monsters": []},
	"F": {"name": "Fallenraum", "area": 2, "h": 3.2, "dirt": {"dust": 15, "slime": 10, "wall": 4, "loot": 3}, "dust_look": ["staub"], "monsters": [["golem", 2]]},
	"J": {"name": "Kerker", "area": 2, "h": 2.8, "dirt": {"dust": 15, "slime": 11, "wall": 5, "loot": 3}, "dust_look": ["staub"], "monsters": [["bat", 2], ["slime", 1]]},
	"T": {"name": "Schatzkammer", "area": 2, "h": 3.2, "dirt": {"dust": 11, "slime": 7, "wall": 3, "loot": 7}, "dust_look": ["glitzer"], "monsters": [["mimic", 1], ["slime", 1]]},
	"L": {"name": "Alchemielabor", "area": 2, "h": 3.2, "dirt": {"dust": 13, "slime": 15, "wall": 6, "loot": 4}, "dust_look": ["glitzer", "staub"], "monsters": [["slime", 2], ["golem", 1]]},
	"t": {"name": "Geheime Bibliothek", "area": 2, "h": 2.6, "secret": true},
	"e": {"name": "Vergessene Zelle", "area": 2, "h": 2.6, "secret": true},
	# The way to the boss. A long way round to the boss, a side crypt, and a secret shortcut back.
	"W": {"name": "Wachraum", "area": 3, "h": 3.2, "dirt": {"dust": 13, "slime": 8, "wall": 4, "loot": 4}, "dust_look": ["staub", "kuchen"], "monsters": [["golem", 1], ["bat", 2]]},
	"d": {"name": "Dunkler Gang", "area": 3, "h": 3.0, "dirt": {"dust": 6, "slime": 4, "wall": 4}, "dust_look": ["staub"], "monsters": []},
	"R": {"name": "Rüstkammer", "area": 3, "h": 3.4, "dirt": {"dust": 17, "slime": 10, "wall": 4, "loot": 11, "wall_loot": 4}, "dust_look": ["glitzer", "staub"], "monsters": [["golem", 2], ["mimic", 1]]},
	"Y": {"name": "Krypta", "area": 3, "h": 3.0, "dirt": {"dust": 20, "slime": 10, "wall": 5, "loot": 3}, "dust_look": ["staub"], "monsters": [["bat", 3]]},
	"M": {"name": "Spiegelsaal", "area": 3, "h": 4.0, "dirt": {"dust": 17, "slime": 13, "wall": 5, "loot": 8}, "dust_look": ["glitzer", "kuchen"], "monsters": [["slime", 2], ["bat", 1]]},
	"c": {"name": "Gang zum Bossraum", "area": 3, "h": 3.0, "dirt": {"dust": 10, "slime": 7, "wall": 4}, "dust_look": ["glitzer", "staub"], "monsters": []},
	"X": {"name": "Bossraum", "area": 3, "h": 5.0, "dirt": {"dust": 34, "slime": 26, "wall": 8, "loot": 25, "wall_loot": 6}, "dust_look": ["glitzer", "kuchen", "staub"], "monsters": [["slime", 3], ["bat", 2]]},
	"p": {"name": "Pfannenkammer", "area": 3, "h": 2.6, "secret": true},
	"k": {"name": "Gruft-Versteck", "area": 3, "h": 2.6, "secret": true},
	"u": {"name": "Geheime Abkürzung", "area": 3, "h": 3.0, "secret": true},
}
## Fixed order, so the same seed always puts the same dirt in the same place (needed for saving).
const ROOM_ORDER := ["B", "a", "V", "g", "G", "Z", "K", "b", "F", "J", "T", "L", "W", "d", "R", "Y", "M", "c", "X"]
## Corridors: no name on the big map.
const CORRIDORS := ["a", "b", "c", "d", "g", "u"]

## The dungeon is split into small sections by Lumina's sealed doors. A section is everything you can reach from its
## rooms without passing a sealed door or a secret wall, so the corridors belong to it as well.
## (The "area" of a room above only decides how its walls and floor look.)
const SECTIONS := {
	1: {"name": "Basislager", "rooms": ["B"]},
	2: {"name": "Monster-Schlafsaal", "rooms": ["Z"]},
	3: {"name": "Pilzgrotte", "rooms": ["G"]},
	4: {"name": "Vorratskammer", "rooms": ["V"]},
	5: {"name": "Kreuzung", "rooms": ["K"]},
	6: {"name": "Fallenraum & Kerker", "rooms": ["F", "J"]},
	7: {"name": "Schatzkammer & Labor", "rooms": ["T", "L"]},
	8: {"name": "Wachraum", "rooms": ["W"]},
	9: {"name": "Rüstkammer & Krypta", "rooms": ["R", "Y"]},
	10: {"name": "Spiegelsaal", "rooms": ["M"]},
	11: {"name": "Bossraum", "rooms": ["X"]},
}
const SEAL_CHARS := {"2": 2, "3": 3, "4": 4, "5": 5, "6": 6, "7": 7, "8": 8, "9": 9, "A": 10, "C": 11}
## Which seals break when: every section in "needs" has to be clean to "at" (hero loot doesn't count, because the
## Greifzange is only found in the Wachraum). Seals that wait for two sections are content with less.
const SEALS := [
	{"opens": [2, 3], "needs": [1], "at": 0.6, "line": "Das Basislager sieht schon viel besser aus! Ich öffne dir gleich zwei Türen: rechts zum Monster-Schlafsaal, links zur Pilzgrotte. Such dir aus, wo du anfängst!"},
	{"opens": [4], "needs": [2, 3], "at": 0.5, "line": "Schlafsaal und Pilzgrotte sind schon halb sauber! Das Siegel zur Vorratskammer ist offen."},
	{"opens": [5], "needs": [4], "at": 0.7, "line": "Mein Siegel leuchtet heller! Der Weg zur großen Kreuzung ist frei."},
	{"opens": [6, 7], "needs": [5], "at": 0.7, "line": "Die Kreuzung glänzt! Links geht es jetzt zu Fallenraum und Kerker, rechts zu Schatzkammer und Labor. Du hast die Wahl!"},
	{"opens": [8], "needs": [6, 7], "at": 0.5, "line": "Beide Seiten halb sauber, du bist unglaublich! Die Tür zum Wachraum ist offen."},
	{"opens": [9], "needs": [8], "at": 0.7, "line": "Der Wachraum ist fast wieder vorzeigbar. Weiter geht's zur Rüstkammer und zur Krypta!"},
	{"opens": [10], "needs": [9], "at": 0.7, "line": "Rüstkammer und Krypta? Fast wie neu! Das Siegel zum Spiegelsaal ist gebrochen. Nicht erschrecken, das im Spiegel bist du."},
	{"opens": [11], "needs": [10], "at": 0.7, "line": "Das letzte Siegel ist offen! Dahinter liegt der Bossraum. Tief durchatmen, Ysabael. Am besten durch den Mund."},
]
const SECRET_SEALED := "Hinter der Wand schwappt es... aber Luminas Siegel hält sie noch fest. Erst muss die Tür zum %s offen sein."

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
		"bio": "Inuboro, der Halbdämon. Lange weiße Haare, rote Kutte und flauschige Hundeohren, die er HASST, wenn man sie anfasst. Haart. Sehr. Hat ein Holzschwert voller Bissspuren. Er sagt, er war das nicht.",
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
	"q": {"id": "truck", "name": "Visitenkarte von Truck-kun", "line": "»Truck-kun. Lieferungen in alle Welten. Nur Hinfahrt.« Auf der Rückseite: 5 Sterne von 9.999 Helden. Wie kommt die denn hinter die Pilze?\n(Neu im Sammelalbum!)"},
	"t": {"id": "buch", "name": "Light Novel, Band 7", "line": "»Ich wurde als Besen wiedergeboren und kehre jetzt den Dungeon der Göttin«, Band 7! Ich warte seit Monaten auf Band 8...\n(Neu im Sammelalbum!)"},
	"e": {"id": "npc", "name": "Tagebuch von Dorfbewohner B", "line": "»Tag 1: Ein Held hat mich nach dem Weg gefragt. Tag 2: Ein Held hat mich nach dem Weg gefragt. Tag 3: Ich habe mich hier eingeschlossen.« Der Arme. Ich verstehe ihn so gut.\n(Neu im Sammelalbum!)"},
	"k": {"id": "speicher", "name": "Speicherpunkt-Kristall", "line": "Ein Speicherpunkt-Kristall! Laut Zählwerk hat hier jemand 4.096 Mal gespeichert. Vor jeder einzelnen Treppe. Ich tippe auf Haruto.\n(Neu im Sammelalbum!)"},
	"u": {"id": "gildenkarte", "name": "Geheimkarte der Heldengilde", "line": "»Streng geheimer Geheimgang zum Boss! Nicht weitersagen!« Verschickt an alle 4.000 Gildenmitglieder. Na immerhin weißt du jetzt auch, wo die Abkürzung ist.\n(Neu im Sammelalbum!)"},
	"p": {"id": "pfanne", "name": "Die Goldene Pfanne (legendär)", "line": "DIE GOLDENE PFANNE! Der legendäre Schatz dieses Dungeons, und die Helden sind einfach dran vorbeigerannt. Damit gewinnt man jede Kochshow in allen Welten.\n(Legendärer Fund im Sammelalbum!)"},
}

## "needs": another upgrade first ("helper": only once Ysabael has found the Helm-Schleim).
const UPGRADES := [
	{"id": "bag", "name": "Beutel Stufe 2", "desc": "10 statt 6 Einheiten", "cost": 30},
	{"id": "nozzle", "name": "Sprühdüse fein", "desc": "Anti-Schleim-Spray 30 % schneller", "cost": 60},
	{"id": "shoes", "name": "Putzschuhe", "desc": "20 % schneller laufen", "cost": 90},
	{"id": "broomhead", "name": "Breiter Besenkopf", "desc": "Der Besen erwischt einen größeren Kreis", "cost": 120},
	{"id": "bag3", "name": "Beutel Stufe 3", "desc": "14 Einheiten", "cost": 220, "needs": "bag"},
	{"id": "portal", "name": "Abgabe-Portal Kreuzung", "desc": "Staub und Schleim direkt an der Kreuzung abgeben", "cost": 250},
	{"id": "finder", "name": "Fleckensucher", "desc": "Zeigt übrige Flecken auf der Karte", "cost": 400},
	{"id": "portal2", "name": "Abgabe-Portal Rüstkammer", "desc": "Staub, Schleim und Heldenkram in der Rüstkammer abgeben", "cost": 350},
	{"id": "helm2", "name": "Helm-Schleim Stufe 2", "desc": "Putzt schneller, trägt 5 statt 3 Flecken", "cost": 400, "needs": "helper"},
	{"id": "helm3", "name": "Helm-Schleim Stufe 3", "desc": "Noch schneller, trägt 8 Flecken, hüpft flotter", "cost": 700, "needs": "helm2"},
]

const INTRO := "Ysabael, da bist du ja! Schau, noch ist alles blitzblank und die Monster sind zu Hause. Aber psst, gleich stürmt eine Heldin durch: Rüstella, die Scharlach-Ritterin. Keine Angst, Helden sehen uns nicht, für die sind wir nur Hintergrund-NPCs. Schau ruhig zu, wie sie den Dungeon verwüstet, oder lauf ihr hinterher.\n\nDanach räumst du auf. Hol dir am Putzregal (an der Wand hinter dir) Besen und Anti-Schleim-Spray: hinlaufen und E drücken. Dann zielst du mit dem Fadenkreuz auf einen Fleck und hältst die linke Maustaste. Ein Beutel fasst nur eine Sorte Dreck: Staub in die Schuttrutsche, Schleim ins Schleimfass.\n\nMein Siegel dort hinten leuchtet heller, je sauberer der Dungeon ist. Ist ein Abschnitt fast sauber, öffne ich die Tür zum nächsten. Und wenn du mich brauchst: Komm her und drück E, dann quatschen wir.\n\n(Klick ins Bild, um loszulegen. WASD laufen, Maus schauen, 1 / 2 / 3 oder Mausrad wechselt das Werkzeug, M für die große Karte, Esc gibt die Maus frei.)"

## Lumina's line when Ysabael enters a room for the first time. {held} = name of the last hero.
const ROOM_LINES := {
	"a": "Der Eingangsgang. {held} ist hier mit Anlauf durchgerannt. Siehst du die Schleimspritzer an den Wänden?",
	"V": "Die Vorratskammer! Hier lagern die Monster ihre Snacks. {held} hat natürlich alle Kisten durchwühlt.",
	"g": "Der Moosgang. Hier kommst du rundherum wieder zurück ins Basislager, praktisch zum Abgeben!",
	"G": "Die Pilzgrotte! Die leuchtenden Pilze sind mein ganzer Stolz. Bitte nicht essen, die Nebenwirkung heißt »Isekai«.",
	"Z": "Der Monster-Schlafsaal. Psst, die Nachtschicht schläft hier. Also, normalerweise. {held} hat alle geweckt.",
	"K": "Die große Kreuzung. Links geht es zum Fallenraum, rechts zur Schatzkammer und geradeaus zum Wachraum.",
	"b": "Ein Seitengang. Auch hier war {held} schon.",
	"F": "Der Fallenraum. Alle Fallen ausgelöst, wie immer. Helden lesen nie die Warnschilder. Hinten geht's weiter zum Kerker.",
	"J": "Der Kerker. Eigentlich für gefangene Helden gedacht, aber die brechen immer nach fünf Minuten aus. Plot-Rüstung.",
	"T": "Die Schatzkammer! In die große Truhe kommt alles, was die Helden liegen lassen. Daraus mache ich neue Beute für die Truhen.",
	"L": "Mein Alchemielabor! {held} hat alle Tränke ausprobiert. Auch die mit dem Totenkopf drauf. Natürlich.",
	"W": "Der Wachraum. Sonst spielen die Skelett-Wachen hier Karten... Oh, am Waffenständer hängt die Greifzange! Damit sammelst du den Heldenkram ein.",
	"d": "Ein dunkler Gang. Ich hätte hier mal mehr Fackeln aufhängen sollen...",
	"R": "Die Rüstkammer. Lauter abgelegte Rüstungen... Rüstella wechselt sie schneller, als ich sie wegräumen kann.",
	"Y": "Die Krypta. Hier machen die Skelette Mittagspause. Keine Sorge, die beißen nicht. Meistens.",
	"M": "Der Spiegelsaal. Laut Heldengilde der beste Selfie-Spot im ganzen Dungeon. Siehst du die ganzen Selfie-Stäbe?",
	"c": "Gleich kommt der Bossraum. Mach dich auf etwas gefasst.",
	"X": "Der Bossraum... und da liegt König Wabbel. {held} hat ihn mit einem einzigen Schlag plattgemacht. Mach sein Zimmer sauber, dann kommt er wieder zu Kräften.",
}
const SECRET_LINES := {
	"s": "Eine Geheimnische! Die Fußspuren der Helden führen genau hierher. Was haben die hier bloß gemacht?",
	"q": "Ein Versteck hinter den Pilzen! Hier riecht es nach... Diesel?",
	"t": "Die geheime Bibliothek! Hier verstecke ich meine Light Novels vor den Helden.",
	"e": "Eine vergessene Zelle! Da wohnt ja jemand. Oder wohnte.",
	"k": "Ein Versteck hinter der Krypta. Es leuchtet blau... Das kenne ich doch aus Videospielen!",
	"u": "Eine Abkürzung zurück zum Wachraum! Wie praktisch, damit sind die Wege zum Abgeben viel kürzer.",
	"p": "Hinter dem Bossraum? Da war ich ja seit Jahrhunderten nicht mehr...",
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
	"Im Bossraum soll es seit Ewigkeiten rascheln. König Wabbel sagt, das ist nicht er. Er ist da sehr empfindlich.",
	"Der Moosgang führt vom Basislager rundherum zur Vorratskammer. Den hat ein Held mal \"aus Versehen\" freigesprengt.",
	"Die Skelette in der Krypta haben eine Gewerkschaft gegründet. Sie fordern Kaffee. Skelette. Kaffee. Wo soll der denn hin?",
	"Hast du schon mal einen Helden gesehen, der hinter sich aufräumt? Ich auch nicht. Und ich bin unsterblich.",
]

## An old save from before the dungeon got bigger.
const REBUILT := "Ysabael, da bist du ja! Während du weg warst, habe ich angebaut: eine Pilzgrotte, einen Monster-Schlafsaal, einen Kerker, mein Alchemielabor, eine Rüstkammer, eine Krypta und einen Spiegelsaal. Und neue Geheimnisse, hihi~\n\nDein Mana, deine Werkzeuge, Verbesserungen und das Sammelalbum hast du natürlich noch. Nur der Dreck ist neu verteilt. Leider.\n\n(Klick ins Bild, um weiterzuputzen. M zeigt die große Karte.)"

## The Helm-Schleim: a tiny slime living in a helmet Rüstella threw away. The heroes never noticed him.
const HELPER_SHY := [
	"Der Helm wackelt... Da drin versteckt sich was! Aber es traut sich nicht raus, solange es hier so dreckig ist.",
	"Aus dem Helm kommt ein leises »Blubb?«. Vielleicht kommt es raus, wenn der Bossraum blitzblank ist.",
	"Zwei kleine Augen gucken aus dem Helm. Zack, wieder weg. Mach erst mal den Bossraum sauber.",
]
const HELPER_FOUND := "Helm-Schleim: »Blubb...? Du... du kannst mich sehen? Die Helden sind alle an mir vorbeigerannt. Rüstella hat ihren Helm auf mich geworfen, seitdem wohne ich da drin. Er ist nur 30 Sekunden getragen, also quasi neu!\n\nDarf ich dir helfen? Ich mache alles nach, was du machst!«\n\n(Der Helm-Schleim folgt dir jetzt. Er putzt Bodenflecken in deiner Nähe, und zwar mit dem Werkzeug, das du gerade in der Hand hast. Seinen kleinen Beutel bringt er selbst weg. Am Putzregal kannst du ihn verbessern.)"
const HELPER_QUIPS := ["Blubb!", "Ich mach's wie du!", "Sauber!", "Hihi, das kitzelt!", "Ich bin ein Profi!", "Helm sitzt!", "Blubb blubb!"]
const HELPER_HIDE := ["Ein Held! Schnell in den Helm!", "Psst! Ich bin nur ein Helm!", "*zitter*"]
const HELPER_DELIVER := ["Beutel voll! Bin gleich zurück!", "Ich bring das weg!", "Abliefern, blubb!"]
