## Écrit LICENCES.txt, les notices des briques tierces livrées avec le jeu (Godot et ses composants, police, GodotSteam).
## Lancer : tools/godot.sh --headless -s res://tools/licences.gd -- <chemin du fichier>
## Appelé par tools/export.sh après chaque export : le fichier est posé à côté de l'exécutable. Aucun écran
## dans le jeu (le générique ne garde que le nom du jeu, choix du 29/11) : les licences MIT de Godot et de
## GodotSteam demandent seulement que leur notice accompagne chaque copie.
extends SceneTree

const FONT_LICENCE := "res://assets/fonts/LICENCE-CormorantGaramond.txt"
const STEAM_DIR := "res://addons/godotsteam"
## Texte de repli si l'archive GodotSteam ne contient pas sa licence (MIT).
const STEAM_FALLBACK := "Copyright (c) 2015-Current | GP Garcia, Chris Ridenour, and Contributors\n\n" \
	+ "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and " \
	+ "associated documentation files (the \"Software\"), to deal in the Software without restriction, " \
	+ "including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, " \
	+ "and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, " \
	+ "subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be " \
	+ "included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", " \
	+ "WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF " \
	+ "MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR " \
	+ "COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, " \
	+ "TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS " \
	+ "IN THE SOFTWARE.\n"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("licences.gd : chemin du fichier attendu après --")
		quit(2)
		return
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	if out == null:
		push_error("licences.gd : impossible d'écrire %s" % args[0])
		quit(1)
		return
	out.store_string(build_text())
	out.close()
	print("Licences écrites : ", args[0])
	quit(0)


## Tout le fichier, en anglais (langue des licences) avec un en-tête bilingue.
static func build_text() -> String:
	var t := PackedStringArray()
	t.append("Arborescence — licences des composants tiers / third-party licenses")
	t.append("=".repeat(72))
	t.append("")
	t.append(_section("Godot Engine", Engine.get_license_text()))
	t.append(_godot_components())
	t.append(_section("Cormorant Garamond (font)", _read(FONT_LICENCE)))
	if DirAccess.dir_exists_absolute(STEAM_DIR):
		var steam := _find_licence(STEAM_DIR)
		t.append(_section("GodotSteam", steam if steam != "" else STEAM_FALLBACK))
	return "\n".join(t)


static func _section(title: String, body: String) -> String:
	return "%s\n%s\n\n%s\n" % [title, "-".repeat(title.length()), body.strip_edges()]


## Composants tiers inclus dans Godot : copyright de chacun, puis le texte de chaque licence citée.
static func _godot_components() -> String:
	var t := PackedStringArray()
	t.append("Godot Engine third-party components")
	t.append("-".repeat(35))
	t.append("")
	for c in Engine.get_copyright_info():
		t.append("- %s" % c["name"])
		for part in c["parts"]:
			for line in part["copyright"]:
				t.append("    © %s" % line)
			t.append("    License: %s" % part["license"])
	t.append("")
	var lic := Engine.get_license_info()
	var names := lic.keys()
	names.sort()
	for n in names:
		t.append(_section("License: %s" % n, str(lic[n])))
	return "\n".join(t)


static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


## Premier fichier dont le nom commence par « licen » (LICENSE, license.txt, LICENCE.md…) dans le dossier.
static func _find_licence(dir: String) -> String:
	for f in DirAccess.get_files_at(dir):
		if f.to_lower().begins_with("licen"):
			return _read(dir.path_join(f))
	return ""
