class_name Career
extends RefCounted
## Карьера: продвижение календаря, зарплаты, выплаты FMP/призовых,
## ротация маппула, обработка входящих.


static func start(world: Dictionary) -> void:
	Tournament.schedule_year(world, 2026)
	world["pending_payouts"] = []
	var team := Game.get_player_team()
	world["news"].append({
		"date": world["date"].duplicate(),
		"title": "Добро пожаловать в CS2 Manager 2026!",
		"body": "Вы — менеджер команды %s. Бюджет: %s. Сезон начинается: следите за входящими — скоро придут приглашения на турниры." % [team["name"], Game.money_str(team["budget"])],
	})


## Продвигает мир на один день. Возвращает {"request": {} | запрос пользователю}.
static func advance_day(world: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	world["date"] = Cal.next_day(world["date"])
	var date: Dictionary = world["date"]
	var y := int(date["y"])
	var m := int(date["m"])
	var d := int(date["d"])
	if d == 1 and m == 1 and y > 2026:
		Growth.new_year(world)
		_news(world, "С Новым годом!", "Наступил %d год. Всем игрокам исполнилось на год больше." % y)
	if d == 1:
		_pay_salaries(world)
		var changes := Growth.monthly_tick(world, rng)
		var user_tid := int(world["player_team_id"])
		for c: Dictionary in changes:
			if int(c["team_id"]) == user_tid:
				var arrow := "вырос" if int(c["to"]) > int(c["from"]) else "упал"
				_news(world, "Форма: %s" % c["nick"], "Рейтинг %s %s: %d → %d." % [c["nick"], arrow, c["from"], c["to"]])
	_process_payouts(world)
	_check_rotation(world, rng)
	if y == 2026 and m == 12 and d == 1 and not bool(world.get("format_news_sent", false)):
		world["format_news_sent"] = true
		Tournament._inbox(world, "BEAST Bounty меняет формат с 2027 года",
			"Турнирный оператор BEAST объявил: с 2027 года в BEAST Bounty играют только 16 команд, онлайн-стадии отменены — ВСЕ матчи пройдут в Копенгагене. Призовой фонд поднят до $1.250.000 (1 место — 195 очков FMP и $360.000).",
			"info", {})
	if m == 12 and d == 20:
		Tournament.schedule_year(world, y + 1)
		_news(world, "Календарь сезона %d опубликован" % (y + 1), "Турнирные операторы объявили расписание на следующий год.")
	var req := process_tournaments(world, rng)
	return {"request": req}


## Крутит турнирную обработку текущего дня. Возвращает запрос пользователю или {}.
static func process_tournaments(world: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	for t: Dictionary in world["tournaments"]:
		for i in range(10):
			var before_stage := int(t.get("stage_idx", 0))
			var before_status := String(t["status"])
			var req := Tournament.process_day(world, t, world["date"], rng)
			if not req.is_empty():
				return req
			if int(t.get("stage_idx", 0)) == before_stage and String(t["status"]) == before_status:
				break
	return {}


static func _pay_salaries(world: Dictionary) -> void:
	var user_tid := int(world["player_team_id"])
	for team: Dictionary in world["teams"]:
		var total := 0.0
		for p: Dictionary in team["players"]:
			total += float(p["salary"])
		if not team["coach"].is_empty():
			total += float(team["coach"]["salary"])
		team["budget"] = float(team["budget"]) - total
		if int(team["id"]) == user_tid:
			world["finances"].append({
				"date": world["date"].duplicate(), "kind": "salary",
				"amount": -total, "note": "Зарплаты игроков и тренера",
			})
			if float(team["budget"]) < 0.0:
				_news(world, "Бюджет в минусе!", "После выплаты зарплат бюджет: %s. Нужны призовые!" % Game.money_str(team["budget"]))


static func _process_payouts(world: Dictionary) -> void:
	var remaining: Array = []
	var user_tid := int(world["player_team_id"])
	for po: Dictionary in world.get("pending_payouts", []):
		if Cal.cmp(world["date"], po["date"]) < 0:
			remaining.append(po)
			continue
		var team := Game.get_team(int(po["team_id"]))
		if team.is_empty():
			continue
		# FMP не уходят в минус, потолка нет
		team["fmp"] = maxi(0, int(team["fmp"]) + int(po["points"]))
		var money := float(po["money"])
		if money > 0.0:
			# Команда получает 70%, остальное — игрокам и тренеру
			team["budget"] = float(team["budget"]) + money * 0.7
		if int(po["team_id"]) == user_tid:
			if money > 0.0:
				world["finances"].append({
					"date": world["date"].duplicate(), "kind": "prize",
					"amount": money * 0.7, "note": "%s — %d место (70%% команде)" % [po["tournament"], po["place"]],
				})
			_news(world, "Выплата: %s" % po["tournament"],
				"Место %d: +%d очков FMP, призовые %s (команде — %s)." % [po["place"], po["points"], Game.money_str(money), Game.money_str(money * 0.7)])
	world["pending_payouts"] = remaining


static func _check_rotation(world: Dictionary, rng: RandomNumberGenerator) -> void:
	var due: Variant = world.get("rotation_due", null)
	if due == null or typeof(due) != TYPE_DICTIONARY:
		return
	if Cal.cmp(world["date"], due) < 0:
		return
	world["rotation_due"] = null
	var change := Maps.rotate_after_major(world["map_pool"], rng, Cal.to_ord(world["date"]))
	if change.is_empty():
		_news(world, "Маппул без изменений", "После мейджора активный пул карт остался прежним.")
	else:
		_news(world, "Ротация маппула!", "%s покидает маппул. На замену входит %s." % [Maps.display(change["removed"]), Maps.display(change["added"])])


## Ответ на входящее сообщение.
static func answer_inbox(world: Dictionary, msg: Dictionary, accept: bool) -> void:
	msg["answered"] = true
	msg["choice"] = accept
	var kind := String(msg["kind"])
	if kind == "invite" or kind == "register":
		var t := Tournament.find(world, int(msg["data"].get("tid", -1)))
		if not t.is_empty():
			Tournament.user_accept(world, t, accept)


## Симулировать матч пользователя автоматически (кнопка «Симулировать»).
static func sim_user_match(world: Dictionary, tid: int, mid: int, rng: RandomNumberGenerator) -> Dictionary:
	var t := Tournament.find(world, tid)
	var m := Tournament.find_match(t, mid)
	if m.is_empty() or m["played"]:
		return {}
	Tournament.play_ai_match(world, t, m, rng)
	return m


static func _news(world: Dictionary, title: String, body: String) -> void:
	world["news"].append({"date": world["date"].duplicate(), "title": title, "body": body})
	if world["news"].size() > 200:
		world["news"].pop_front()
