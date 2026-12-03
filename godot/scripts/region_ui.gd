## Ce que la carte, le journal et le suivi d'objectif disent d'une région : sa couleur, son nom et son
## avancement. Tout vient de data/regions/<id>.json et des drapeaux de la partie (Game.flags), donc
## une région ajoutée par ses fichiers apparaît d'elle-même. Aucun nœud.
extends RefCounted

const Content = preload("res://scripts/content.gd")
const Regions = preload("res://scripts/regions.gd")
const Demo = preload("res://scripts/demo.gd")


## Couleur de la région : celle de sa branche dans l'Arbre de vie.
static func tint(id: String) -> Color:
	var bi: int = Content.tree().get("branches", []).find(Regions.branch_of(id))
	return Game.tree.branch_color(bi) if bi >= 0 else Color(Regions.def(id).get("color", "#9ab09a"))


## Nom court (« map_name » : Roncier) et nom complet (« name » : Région de Ronce).
static func short_name(id: String) -> String:
	return Loc.data(str(Regions.def(id).get("map_name", id.capitalize())))


static func full_name(id: String) -> String:
	var d := Regions.def(id)
	return Loc.data(str(d["name"])) if d.has("name") else short_name(id)


## Avancement : {sanctuaires: [ravivés, total], autels: [trouvés, total], secrets: [trouvés, total],
## coeurs: [purifiés, total], coeur: tous purifiés ?, boss: vaincu ?}.
static func progress(id: String, flags: Dictionary = Game.flags) -> Dictionary:
	var d := Regions.def(id)
	var out := {}
	for pair in [["sanctuaires", "sanctuaries", "sanctuaire_"], ["autels", "altars", "autel_"], ["secrets", "secrets", "secret_"]]:
		var total := 0
		var done := 0
		for spot in d.get(pair[1], []):
			total += 1
			if bool(flags.get(pair[2] + str(spot.get("id", "")), false)):
				done += 1
		out[pair[0]] = [done, total]
	var need := Demo.hearts_needed(id)
	out["coeurs"] = [mini(Regions.hearts_done(id, flags), need), need]
	out["coeur"] = bool(flags.get(Regions.heart_flag(id), false))
	out["boss"] = bool(flags.get(Regions.boss_flag(id), false))
	return out


## Une ligne d'avancement : « 1 / 4 sanctuaires · 0 / 4 autels » ; le boss vaincu, les secrets s'y
## ajoutent (la carte montre alors ce qui reste à trouver).
static func summary(id: String, flags: Dictionary = Game.flags) -> String:
	var p := progress(id, flags)
	var parts: Array = []
	for k in ["sanctuaires", "autels"]:
		if p[k][1] > 0:
			parts.append((Loc.t("%d / %d sanctuaires") if k == "sanctuaires" else Loc.t("%d / %d autels")) % [p[k][0], p[k][1]])
	if p["boss"] and p["secrets"][1] > 0:
		parts.append((Loc.t("%d / %d secret") if p["secrets"][1] == 1 else Loc.t("%d / %d secrets")) % [p["secrets"][0], p["secrets"][1]])
	return " · ".join(parts)


## Tout est trouvé dans la région : sanctuaires, autels et secrets (et son boss vaincu).
static func complete(id: String, flags: Dictionary = Game.flags) -> bool:
	var p := progress(id, flags)
	if not p["boss"]:
		return false
	for k in ["sanctuaires", "autels", "secrets"]:
		if p[k][0] < p[k][1]:
			return false
	return true


## Où en est la région : « région complète » (tout y est trouvé), « région purifiée », « Cœurs purifiés », « 1 / 3 Cœurs », ou "" tant que rien n'est fait.
static func state(id: String, flags: Dictionary = Game.flags) -> String:
	var p := progress(id, flags)
	if p["boss"]:
		return Loc.t("région complète") if complete(id, flags) else Loc.t("région purifiée")
	if p["coeur"]:
		return Loc.t("Cœurs purifiés") if p["coeurs"][1] > 1 else Loc.t("Cœur purifié")
	if p["coeurs"][0] > 0:
		return Loc.t("%d / %d Cœurs") % p["coeurs"]
	return ""


## « Sous la graine » : le lieu de la finale (brèche au pied de la graine, creux où attend la Flétrissure).
## Ce n'est pas une région : la carte et le journal lui font une place à part.
const UNDER_SEED_ID := "@graine" # i18n: non
const UNDER_SEED_NAME := "Sous la graine" # i18n
const UNDER_SEED_TINT := Color("d9a24c")


## Où en est la finale : « scellée » (une région reste à purifier), « brèche ouverte » ou « Flétrissure vaincue ».
static func finale_state(flags: Dictionary = Game.flags) -> String:
	if bool(flags.get("finale_vaincue", false)):
		return Loc.t("Flétrissure vaincue")
	if bool(flags.get("finale_ouverte", false)):
		return Loc.t("brèche ouverte")
	return Loc.t("scellée")


## Une ligne d'avancement de la finale pour la légende de la carte : les régions purifiées sur le total
## tant que la brèche est scellée.
static func finale_summary(flags: Dictionary = Game.flags) -> String:
	if bool(flags.get("finale_vaincue", false)) or bool(flags.get("finale_ouverte", false)):
		return finale_state(flags)
	var done := 0
	for id in Regions.ids():
		if bool(flags.get(Regions.boss_flag(id), false)):
			done += 1
	return Loc.t("scellée  ·  %d / %d régions purifiées") % [done, Regions.ids().size()]


## Section du journal d'un objectif : « @graine » pour ceux qui se jouent sous la graine (cible « finale »),
## sinon sa région ("" : l'aventure).
static func journal_section(o: Dictionary) -> String:
	if str(o.get("target", {}).get("type", "")) == "finale":
		return UNDER_SEED_ID
	return str(o.get("region", ""))
