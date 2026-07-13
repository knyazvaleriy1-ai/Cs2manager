class_name Maps
extends RefCounted
## Маппул, дизбаланс сторон и ротация после мейджоров.

const MAP_NAMES := {
	"de_mirage": "Mirage",
	"de_dust2": "Dust 2",
	"de_nuke": "Nuke",
	"de_anubis": "Anubis",
	"de_ancient": "Ancient",
	"de_overpass": "Overpass",
	"de_inferno": "Inferno",
	"de_cache": "Cache",
	"de_vertigo": "Vertigo",
	"de_train": "Train",
	"de_cbble": "Cobblestone",
}

## Шансы на удаление из активного пула (при ротации после мейджора).
const REMOVAL_WEIGHTS := {
	"de_mirage": 5,
	"de_dust2": 5,
	"de_nuke": 10,
	"de_anubis": 15,
	"de_ancient": 20,
	"de_overpass": 25,
	"de_inferno": 20,
}

## Шансы на возвращение из запасного пула.
const RETURN_WEIGHTS := {
	"de_cache": 60,
	"de_vertigo": 15,
	"de_train": 15,
	"de_cbble": 10,
}

const DEFAULT_ACTIVE := ["de_mirage", "de_dust2", "de_nuke", "de_anubis",
	"de_ancient", "de_overpass", "de_inferno"]
const DEFAULT_RESERVE := ["de_cache", "de_vertigo", "de_train", "de_cbble"]


static func display(map_id: String) -> String:
	return MAP_NAMES.get(map_id, map_id)


static func make_pool() -> Dictionary:
	var removal := {}
	for m in DEFAULT_ACTIVE:
		removal[m] = REMOVAL_WEIGHTS[m]
	var ret := {}
	for m in DEFAULT_RESERVE:
		ret[m] = RETURN_WEIGHTS[m]
	return {
		"active": DEFAULT_ACTIVE.duplicate(),
		"reserve": DEFAULT_RESERVE.duplicate(),
		"removal_weights": removal,
		"return_weights": ret,
		"added_ord": {},
	}


## Бонусы дизбаланса сторон. Возвращает {"ct": {"all": x, "sniper": y}, "t": {...}}.
static func side_bonus(map_id: String) -> Dictionary:
	match map_id:
		"de_mirage":
			return {"ct": {"all": 2.0}, "t": {}}
		"de_dust2":
			return {"ct": {}, "t": {"all": 0.5, "star_only": 2.0}}
		"de_nuke":
			return {"ct": {"all": 2.5}, "t": {}}
		"de_anubis":
			return {"ct": {}, "t": {"all": 3.0}}
		"de_ancient":
			return {"ct": {"all": 2.0}, "t": {}}
		"de_overpass":
			return {"ct": {"all": 3.0, "sniper": 4.0}, "t": {}}
		"de_inferno":
			return {"ct": {"all": 1.0}, "t": {}}
		"de_train":
			return {"ct": {"all": 3.0, "sniper": 5.0}, "t": {}}
		"de_cbble":
			return {"ct": {}, "t": {"all": 1.0}}
		_:
			return {"ct": {}, "t": {}}  # Cache, Vertigo — без бонусов


static func _weighted_pick(rng: RandomNumberGenerator, weights: Dictionary, keys: Array) -> String:
	var total := 0.0
	for k in keys:
		total += float(weights.get(k, 10))
	var roll := rng.randf() * total
	for k in keys:
		roll -= float(weights.get(k, 10))
		if roll <= 0.0:
			return k
	return keys[keys.size() - 1]


## Ротация спустя 2 недели после мейджора. 80% шанс замены карты.
## Карта, вошедшая в пул, не может быть удалена минимум год.
## Возвращает {"removed": ..., "added": ...} или пустой словарь.
static func rotate_after_major(pool: Dictionary, rng: RandomNumberGenerator, today_ord: int) -> Dictionary:
	if rng.randf() > 0.80:
		return {}
	if pool["reserve"].is_empty():
		return {}
	var candidates: Array = []
	for m in pool["active"]:
		var added: int = int(pool["added_ord"].get(m, -100000))
		if today_ord - added >= 365:
			candidates.append(m)
	if candidates.is_empty():
		return {}
	var removed := _weighted_pick(rng, pool["removal_weights"], candidates)
	var incoming := _weighted_pick(rng, pool["return_weights"], pool["reserve"])
	pool["active"].erase(removed)
	pool["reserve"].erase(incoming)
	pool["active"].append(incoming)
	pool["reserve"].append(removed)
	pool["added_ord"][incoming] = today_ord
	# Вес удаления новой карты наследует вес ушедшей, и наоборот для возвращения.
	pool["removal_weights"][incoming] = pool["removal_weights"].get(removed, 15)
	pool["return_weights"][removed] = pool["return_weights"].get(incoming, 25)
	return {"removed": removed, "added": incoming}
