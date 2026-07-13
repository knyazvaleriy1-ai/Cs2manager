class_name Economy
extends RefCounted
## Экономика команды: 4 полоски.
## 0 = ECO NEED, 1 = BAD, 2 = NORMAL, 3 = GOOD, 4 = PERFECT.

const ECO_NEED := 0
const BAD := 1
const NORMAL := 2
const GOOD := 3
const PERFECT := 4

const STATE_NAMES := ["ECO NEED", "BAD ECONOMY", "NORMAL", "GOOD ECONOMY", "PERFECT ECONOMY"]

## Типы закупки
const BUY_ECO := "eco"
const BUY_FORCE := "force"
const BUY_FULL := "full"
const BUY_PISTOL := "pistol"


## Решение о закупке по состоянию экономики.
## Возвращает {"buy": String, "sniper_no_awp": bool}
static func decide_buy(state: int, rng: RandomNumberGenerator) -> Dictionary:
	var buy := BUY_FULL
	var no_awp := false
	match state:
		ECO_NEED:
			buy = BUY_ECO if rng.randf() < 0.99 else BUY_FORCE
		BAD:
			buy = BUY_ECO if rng.randf() < 0.60 else BUY_FORCE
		NORMAL:
			buy = BUY_FULL if rng.randf() < 0.70 else BUY_FORCE
		GOOD:
			buy = BUY_FULL
			no_awp = rng.randf() < 0.20
		PERFECT:
			buy = BUY_FULL
	return {"buy": buy, "sniper_no_awp": no_awp}


## Множитель рейтинга от типа закупки. ECO -80%, FORCE -25%.
static func buy_multiplier(buy: String) -> float:
	match buy:
		BUY_ECO:
			return 0.20
		BUY_FORCE:
			return 0.75
		_:
			return 1.0


## Переход состояния после раунда.
## state — текущее состояние, buy — что закупали, won — выиграли ли раунд,
## consecutive_full_losses — сколько фулл-баев подряд проиграно ДО этого раунда.
static func transition(state: int, buy: String, won: bool, consecutive_full_losses: int, rng: RandomNumberGenerator) -> int:
	if won:
		return _transition_win(state, buy, rng)
	return _transition_loss(state, buy, consecutive_full_losses, rng)


static func _roll(rng: RandomNumberGenerator, table: Array) -> int:
	# table: [[вероятность, состояние], ...]
	var roll := rng.randf()
	var acc := 0.0
	for row: Array in table:
		acc += float(row[0])
		if roll < acc:
			return int(row[1])
	return int(table[table.size() - 1][1])


static func _transition_loss(state: int, buy: String, consecutive_full_losses: int, rng: RandomNumberGenerator) -> int:
	match state:
		PERFECT:
			if buy == BUY_FULL:
				# Чтобы слить PERFECT, нужно проиграть 2 фулл-бая подряд
				if consecutive_full_losses >= 1:
					return _roll(rng, [[0.70, NORMAL], [0.25, GOOD], [0.05, BAD]])
				return PERFECT
			return GOOD
		GOOD:
			if buy == BUY_FULL:
				return _roll(rng, [[0.75, NORMAL], [0.25, BAD]])
			return _roll(rng, [[0.60, NORMAL], [0.40, BAD]])
		NORMAL:
			if buy == BUY_FULL:
				return ECO_NEED
			if buy == BUY_FORCE:
				return _roll(rng, [[0.50, BAD], [0.50, NORMAL]])
			return NORMAL
		BAD:
			if buy == BUY_ECO:
				# Проиграли эко — деньги сохранены, экономика улучшается
				return _roll(rng, [[0.70, GOOD], [0.30, NORMAL]])
			if buy == BUY_FORCE:
				return _roll(rng, [[0.80, BAD], [0.20, NORMAL]])
			return ECO_NEED
		ECO_NEED:
			if buy == BUY_ECO:
				return _roll(rng, [[0.95, NORMAL], [0.05, GOOD]])
			if buy == BUY_FORCE:
				return _roll(rng, [[0.86, ECO_NEED], [0.13, BAD], [0.01, NORMAL]])
			return ECO_NEED
	return state


static func _transition_win(state: int, buy: String, rng: RandomNumberGenerator) -> int:
	match state:
		ECO_NEED:
			if buy == BUY_ECO:
				return _roll(rng, [[0.80, GOOD], [0.15, NORMAL], [0.05, PERFECT]])
			return _roll(rng, [[0.70, GOOD], [0.30, NORMAL]])
		BAD:
			if buy == BUY_ECO:
				return _roll(rng, [[0.88, GOOD], [0.12, PERFECT]])
			return _roll(rng, [[0.60, GOOD], [0.30, NORMAL], [0.10, PERFECT]])
		NORMAL:
			if buy == BUY_FULL:
				return _roll(rng, [[0.70, GOOD], [0.30, PERFECT]])
			return _roll(rng, [[0.55, GOOD], [0.35, NORMAL], [0.10, PERFECT]])
		GOOD:
			if buy == BUY_FULL:
				return _roll(rng, [[0.65, PERFECT], [0.35, GOOD]])
			return _roll(rng, [[0.50, PERFECT], [0.50, GOOD]])
		PERFECT:
			return PERFECT
	return state
