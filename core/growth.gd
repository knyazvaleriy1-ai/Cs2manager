class_name Growth
extends RefCounted
## Развитие игроков: возраст, потенциал, месячные тики роста/спада.

## Годовой кап изменения рейтинга по возрасту.
static func yearly_cap(age: int) -> int:
	if age <= 16:
		return 5
	if age == 17 or age == 18:
		return 4
	if age == 19:
		return 3
	if age == 20:
		return 2
	if age >= 21 and age <= 25:
		return 1
	if age >= 26 and age <= 29:
		return -1
	if age >= 30 and age <= 32:
		return -2
	if age >= 33 and age <= 36:
		return -3
	return -5


## Тик 1-го числа каждого месяца: шанс 20% на изменение рейтинга
## в пределах годового капа. Возвращает список изменений для новостей.
static func monthly_tick(world: Dictionary, rng: RandomNumberGenerator) -> Array:
	var changes: Array = []
	for team: Dictionary in world["teams"]:
		for p: Dictionary in team["players"]:
			if rng.randf() >= 0.20:
				continue
			var cap := yearly_cap(int(p["age"]))
			var used := int(p.get("year_delta", 0))
			var delta := 0
			if cap > 0 and used < cap:
				delta = 1
			elif cap < 0 and used > cap:
				delta = -1
			if delta == 0:
				continue
			var old_rating := int(p["rating"])
			var new_rating := old_rating + delta
			if delta > 0:
				# Потенциал ограничивает рост
				new_rating = mini(new_rating, mini(99, int(p["potential"])))
			new_rating = clampi(new_rating, 1, 99)
			if new_rating == old_rating:
				continue
			p["rating"] = new_rating
			p["year_delta"] = used + delta
			changes.append({
				"team": team["name"], "team_id": team["id"], "nick": p["nick"],
				"from": old_rating, "to": new_rating,
			})
	return changes


## 1 января: всем +1 год, сброс годовых лимитов.
static func new_year(world: Dictionary) -> void:
	for team: Dictionary in world["teams"]:
		for p: Dictionary in team["players"]:
			p["age"] = int(p["age"]) + 1
			p["year_delta"] = 0
		if not team["coach"].is_empty():
			team["coach"]["age"] = int(team["coach"]["age"]) + 1
