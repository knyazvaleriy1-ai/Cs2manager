class_name DB
extends RefCounted
## Загрузка баз данных и генерация мира карьеры.
## В БД задана одна команда (заполняется пользователем), остальные 49
## генерируются как заглушки, чтобы работали турниры и рейтинг.

const WORLD_TEAMS := 50

const GEN_TEAM_NAMES := [
	["Crimson Owls", "OWLS"], ["Steel Wolves", "STLW"], ["Night Ravens", "NRVN"],
	["Arctic Foxes", "AFOX"], ["Iron Titans", "IRTN"], ["Shadow Lynx", "LYNX"],
	["Golden Spartans", "GSPR"], ["Neon Vipers", "NVPR"], ["Storm Eagles", "STRM"],
	["Void Panthers", "VOID"], ["Ember Sharks", "EMBR"], ["Frost Giants", "FRST"],
	["Lunar Knights", "LUNR"], ["Toxic Hornets", "TOXH"], ["Royal Cobras", "RYLC"],
	["Phantom Bears", "PHTM"], ["Blaze Falcons", "BLZF"], ["Cyber Dragons", "CYBD"],
	["Savage Bulls", "SVGB"], ["Mystic Herons", "MYST"], ["Rapid Jackals", "RPDJ"],
	["Obsidian Rams", "OBSR"], ["Solar Tigers", "SOLT"], ["Venom Squids", "VNMS"],
	["Ghost Badgers", "GHST"], ["Thunder Moose", "THDM"], ["Quantum Crows", "QNTC"],
	["Scarlet Hawks", "SCRL"], ["Diamond Boars", "DMND"], ["Rogue Bisons", "RGBS"],
	["Plasma Otters", "PLSM"], ["Onyx Falcons", "ONYX"], ["Turbo Wasps", "TRBW"],
	["Silent Pumas", "SLNT"], ["Vortex Geckos", "VRTX"], ["Molten Yaks", "MLTN"],
	["Astral Ibis", "ASTR"], ["Grim Weasels", "GRIM"], ["Prime Mantis", "PRMM"],
	["Echo Serpents", "ECHO"], ["Radiant Elks", "RDNT"], ["Nova Ferrets", "NOVA"],
	["Bronze Lizards", "BRNZ"], ["Hyper Cranes", "HYPC"], ["Dusk Piranhas", "DUSK"],
	["Zenith Foxes", "ZNTH"], ["Rift Stallions", "RIFT"], ["Comet Lemurs", "CMTL"],
	["Pixel Raptors", "PXLR"],
]

const GEN_COLORS := ["#e74c3c", "#3498db", "#2ecc71", "#e67e22", "#9b59b6",
	"#1abc9c", "#f1c40f", "#fd79a8", "#00cec9", "#d63031", "#0984e3", "#6c5ce7"]

const GEN_COUNTRIES := ["DK", "SE", "FR", "DE", "UA", "RU", "US", "BR", "PL",
	"FI", "NO", "GB", "KZ", "CN", "AU", "CA", "ES", "PT", "IL", "MN", "BA", "SK"]

const NICK_A := ["s1", "dev", "ele", "ni", "fro", "kra", "zy", "bl", "sh", "ro",
	"ka", "je", "ma", "xo", "ti", "gla", "hu", "ne", "vo", "dra", "qi", "ze",
	"lu", "pi", "ra", "sto", "mi", "fla", "cha", "bro"]
const NICK_B := ["mple", "zed", "ctro", "ko", "zen", "xen", "per", "ade", "rox",
	"bit", "vak", "sky", "fox", "dan", "rio", "wolf", "nex", "zor", "man", "tik",
	"rus", "len", "dor", "gun", "pex", "zzy", "kim", "tar", "vic", "los"]

const FIRST_NAMES := ["Alex", "Daniel", "Viktor", "Lukas", "Mateusz", "Ivan",
	"Oleg", "Pedro", "Lucas", "Emil", "Oscar", "Nikolaj", "Timur", "Artem",
	"Jonas", "Felix", "Marco", "David", "Sergey", "Adam", "Filip", "Erik",
	"Anton", "Pavel", "Jakub", "Nikita", "Denis", "Egor", "Leon", "Max"]
const LAST_NAMES := ["Johansson", "Kovalenko", "Nielsen", "Schmidt", "Silva",
	"Nowak", "Petrov", "Andersen", "Costa", "Virtanen", "Berg", "Dubois",
	"Novak", "Ivanov", "Larsen", "Weber", "Rossi", "Santos", "Lindqvist",
	"Horvat", "Popescu", "Karlsson", "Smirnov", "Jensen", "Fischer", "Moreau",
	"Kowalski", "Sokolov", "Hansen", "Becker"]

const ROLES_CLASSIC := ["sniper", "igl", "entry", "lurker", "support"]
const ROLES_IGL_AWPER := ["igl_sniper", "entry", "second_star", "lurker", "support"]
const ROLES_NO_AWPER := ["igl", "entry", "second_star", "lurker", "support"]


static func load_db_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY or not data.has("teams"):
		return {}
	return data


static func roles_for_lineup(lineup_type: String) -> Array:
	match lineup_type:
		"igl_awper":
			return ROLES_IGL_AWPER
		"no_awper":
			return ROLES_NO_AWPER
		_:
			return ROLES_CLASSIC


## Создаёт мир карьеры из выбранной БД.
static func build_world(db: Dictionary, seed_value: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	var world := {
		"db_type": db["meta"].get("type", "custom"),
		"db_name": db["meta"].get("name", "Custom"),
		"db_author": db["meta"].get("author", ""),
		"date": Cal.make(2026, 1, 1),
		"teams": [],
		"player_team_id": 0,
		"map_pool": Maps.make_pool(),
		"inbox": [],
		"news": [],
		"finances": [],
		"tournaments": [],
		"next_id": 1000,
		"save_name": "career",
	}
	var next_pid := 1
	var teams: Array = []
	# Команды из БД (пользовательские)
	var db_teams: Array = db["teams"]
	for i in range(db_teams.size()):
		var t: Dictionary = _team_from_db(db_teams[i], i, next_pid)
		next_pid += 10
		teams.append(t)
	# Генерация заглушек до 50 команд
	var name_idx := 0
	for i in range(db_teams.size(), WORLD_TEAMS):
		var t := _gen_team(rng, i, name_idx, next_pid)
		next_pid += 10
		name_idx += 1
		teams.append(t)
	world["teams"] = teams
	# Начальный FMP по силе состава (топ команды получают больше)
	var by_strength := teams.duplicate()
	by_strength.sort_custom(func(a, b): return team_strength(a) > team_strength(b))
	for rank in range(by_strength.size()):
		var t: Dictionary = by_strength[rank]
		t["fmp"] = maxi(5, 900 - rank * 18 + rng.randi_range(-8, 8))
	return world


static func team_strength(team: Dictionary) -> float:
	var total := 0.0
	for p: Dictionary in team["players"]:
		total += float(p["rating"])
	return total / maxf(1.0, team["players"].size())


static func _team_from_db(src: Dictionary, id: int, pid_base: int) -> Dictionary:
	var t := {
		"id": id,
		"name": src.get("name", "Team"),
		"tag": src.get("tag", "TEAM"),
		"color": src.get("color", "#8b5cf6"),
		"country": src.get("country", "EU"),
		"budget": float(src.get("budget", 500000)),
		"reputation": int(src.get("reputation", 100)),
		"best_map": src.get("best_map", "de_mirage"),
		"permban": src.get("permban", "de_ancient"),
		"lineup_type": src.get("lineup_type", "classic"),
		"players": [],
		"coach": {},
		"map_stats": _default_map_stats(src.get("best_map", "de_mirage"), src.get("permban", "de_ancient")),
		"fmp": 0,
		"placeholder": false,
	}
	var pid := pid_base
	for p: Dictionary in src.get("players", []):
		var np: Dictionary = p.duplicate(true)
		np["id"] = pid
		pid += 1
		np["stats"] = _blank_stats()
		t["players"].append(np)
	var coach: Dictionary = src.get("coach", {})
	if not coach.is_empty():
		var nc: Dictionary = coach.duplicate(true)
		nc["id"] = pid
		nc["stats"] = _blank_stats()
		t["coach"] = nc
	return t


static func _blank_stats() -> Dictionary:
	return {"maps": 0, "kills": 0.0, "deaths": 0, "rounds": 0, "rating_sum": 0.0,
		"mvp": 0, "evp": 0}


static func _default_map_stats(best_map: String, permban: String) -> Dictionary:
	var out := {}
	for m in Maps.MAP_NAMES.keys():
		var wr := 50
		if m == best_map:
			wr = 68
		elif m == permban:
			wr = 30
		out[m] = {"wins": 0, "losses": 0, "base_wr": wr}
	return out


static func _gen_team(rng: RandomNumberGenerator, id: int, name_idx: int, pid_base: int) -> Dictionary:
	var pair: Array = GEN_TEAM_NAMES[name_idx % GEN_TEAM_NAMES.size()]
	# Сила команды падает с номером (id 1 — сильная, id 49 — слабая)
	var base_rating := clampf(91.0 - float(id) * 1.05 + rng.randf_range(-2.0, 2.0), 55.0, 93.0)
	var lineup_roll := rng.randf()
	var lineup_type := "classic"
	if lineup_roll > 0.85:
		lineup_type = "igl_awper"
	elif lineup_roll > 0.97:
		lineup_type = "no_awper"
	var country: String = GEN_COUNTRIES[rng.randi_range(0, GEN_COUNTRIES.size() - 1)]
	var t := {
		"id": id,
		"name": pair[0],
		"tag": pair[1],
		"color": GEN_COLORS[rng.randi_range(0, GEN_COLORS.size() - 1)],
		"country": country,
		"budget": float(maxi(60000, 2200000 - id * 45000 + rng.randi_range(-30000, 30000))),
		"reputation": clampi(205 - id * 4 + rng.randi_range(-10, 10), 10, 200),
		"best_map": "",
		"permban": "",
		"lineup_type": lineup_type,
		"players": [],
		"coach": {},
		"map_stats": {},
		"fmp": 0,
		"placeholder": true,
	}
	# Винрейты по картам, лучшая и пермбан
	var best := ""
	var worst := ""
	var best_wr := -1
	var worst_wr := 101
	var stats := {}
	for m in Maps.MAP_NAMES.keys():
		var wr := rng.randi_range(34, 66)
		stats[m] = {"wins": 0, "losses": 0, "base_wr": wr}
		if wr > best_wr:
			best_wr = wr
			best = m
		if wr < worst_wr:
			worst_wr = wr
			worst = m
	t["map_stats"] = stats
	t["best_map"] = best
	t["permban"] = worst
	# Игроки
	var roles := roles_for_lineup(lineup_type)
	var used_nicks := {}
	var pid := pid_base
	for ri in range(roles.size()):
		var role: String = roles[ri]
		var nick := _gen_nick(rng, used_nicks)
		var age := rng.randi_range(17, 31)
		var rating := clampi(int(round(base_rating + rng.randf_range(-3.5, 3.5))), 40, 97)
		if role == "sniper" or role == "igl_sniper" or role == "second_star":
			rating = clampi(rating + rng.randi_range(0, 2), 40, 98)
		var potential := clampi(rating + maxi(0, rng.randi_range(0, 34 - age)), rating, 99)
		var is_igl := role == "igl" or role == "igl_sniper"
		var p := {
			"id": pid,
			"nick": nick,
			"real_name": _gen_name(rng),
			"country": country if rng.randf() < 0.6 else GEN_COUNTRIES[rng.randi_range(0, GEN_COUNTRIES.size() - 1)],
			"age": age,
			"rating": rating,
			"potential": potential,
			"role": role,
			"reputation": clampi(int(t["reputation"]) + rng.randi_range(-30, 20), 5, 200),
			"salary": maxi(2000, int(rating) * 900 - 40000 + rng.randi_range(-3000, 3000)),
			"contract_until": {"y": rng.randi_range(2026, 2029), "m": rng.randi_range(1, 12)},
			"is_captain": is_igl,
			"leadership": rng.randi_range(4, 10) if is_igl else 0,
			"stats": _blank_stats(),
		}
		pid += 1
		t["players"].append(p)
	# Тренер
	t["coach"] = {
		"id": pid,
		"nick": _gen_nick(rng, used_nicks),
		"real_name": _gen_name(rng),
		"country": country,
		"age": rng.randi_range(28, 45),
		"rating": clampi(int(round(base_rating + rng.randf_range(-8.0, 2.0))), 30, 95),
		"potential": 95,
		"role": "coach",
		"reputation": clampi(int(t["reputation"]) + rng.randi_range(-20, 10), 5, 200),
		"salary": maxi(2000, int(base_rating) * 500 - 20000),
		"contract_until": {"y": rng.randi_range(2026, 2028), "m": rng.randi_range(1, 12)},
		"stats": _blank_stats(),
	}
	return t


static func _gen_nick(rng: RandomNumberGenerator, used: Dictionary) -> String:
	for attempt in range(40):
		var nick: String = NICK_A[rng.randi_range(0, NICK_A.size() - 1)] + NICK_B[rng.randi_range(0, NICK_B.size() - 1)]
		if rng.randf() < 0.25:
			nick = nick.capitalize()
		if rng.randf() < 0.12:
			nick += str(rng.randi_range(1, 99))
		if not used.has(nick):
			used[nick] = true
			return nick
	return "player" + str(rng.randi_range(100, 999))


static func _gen_name(rng: RandomNumberGenerator) -> String:
	return FIRST_NAMES[rng.randi_range(0, FIRST_NAMES.size() - 1)] + " " + LAST_NAMES[rng.randi_range(0, LAST_NAMES.size() - 1)]


## Текущий винрейт команды на карте (реальные игры важнее базового).
static func map_winrate(team: Dictionary, map_id: String) -> float:
	var ms: Dictionary = team["map_stats"].get(map_id, {"wins": 0, "losses": 0, "base_wr": 50})
	var games: int = int(ms["wins"]) + int(ms["losses"])
	var real_wr := 50.0
	if games > 0:
		real_wr = 100.0 * float(ms["wins"]) / float(games)
	var w := minf(1.0, float(games) / 10.0)
	return real_wr * w + float(ms["base_wr"]) * (1.0 - w)


static func record_map_result(team: Dictionary, map_id: String, won: bool) -> void:
	if not team["map_stats"].has(map_id):
		team["map_stats"][map_id] = {"wins": 0, "losses": 0, "base_wr": 50}
	if won:
		team["map_stats"][map_id]["wins"] = int(team["map_stats"][map_id]["wins"]) + 1
	else:
		team["map_stats"][map_id]["losses"] = int(team["map_stats"][map_id]["losses"]) + 1
