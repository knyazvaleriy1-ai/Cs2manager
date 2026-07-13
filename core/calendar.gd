class_name Cal
extends RefCounted
## Календарь. Дата = {"y": int, "m": int, "d": int}. Старт карьеры — 1 января 2026.

const MONTHS := ["января", "февраля", "марта", "апреля", "мая", "июня",
	"июля", "августа", "сентября", "октября", "ноября", "декабря"]


static func make(y: int, m: int, d: int) -> Dictionary:
	return {"y": y, "m": m, "d": d}


static func days_in_month(y: int, m: int) -> int:
	var dm := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if m == 2 and (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)):
		return 29
	return dm[m - 1]


static func next_day(date: Dictionary) -> Dictionary:
	var y := int(date["y"])
	var m := int(date["m"])
	var d := int(date["d"]) + 1
	if d > days_in_month(y, m):
		d = 1
		m += 1
		if m > 12:
			m = 1
			y += 1
	return make(y, m, d)


static func add_days(date: Dictionary, n: int) -> Dictionary:
	var out := date.duplicate()
	for i in range(n):
		out = next_day(out)
	return out


## Кол-во дней от даты a до даты b (b >= a).
static func days_between(a: Dictionary, b: Dictionary) -> int:
	return to_ord(b) - to_ord(a)


static func to_ord(date: Dictionary) -> int:
	# Дней с 01.01.2000
	var total := 0
	for yy in range(2000, int(date["y"])):
		total += 366 if (yy % 4 == 0 and (yy % 100 != 0 or yy % 400 == 0)) else 365
	for mm in range(1, int(date["m"])):
		total += days_in_month(int(date["y"]), mm)
	return total + int(date["d"]) - 1


static func cmp(a: Dictionary, b: Dictionary) -> int:
	var ao := to_ord(a)
	var bo := to_ord(b)
	if ao < bo:
		return -1
	if ao > bo:
		return 1
	return 0


static func equals(a: Dictionary, b: Dictionary) -> bool:
	return cmp(a, b) == 0


## 0 = понедельник ... 6 = воскресенье. 01.01.2000 была субботой (5).
static func weekday(date: Dictionary) -> int:
	return (to_ord(date) + 5) % 7


static func first_monday_after(date: Dictionary) -> Dictionary:
	var d := next_day(date)
	while weekday(d) != 0:
		d = next_day(d)
	return d


static func date_str(date: Dictionary) -> String:
	return "%d %s %d" % [int(date["d"]), MONTHS[int(date["m"]) - 1], int(date["y"])]


static func short_str(date: Dictionary) -> String:
	return "%02d.%02d.%d" % [int(date["d"]), int(date["m"]), int(date["y"])]
