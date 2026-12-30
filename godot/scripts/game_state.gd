class_name GameState
extends RefCounted
## Snek's state and every economy rule. No nodes, no rendering, fully unit tested.
## Ported from snekfeed/state.py; tests/golden.json checks the two still agree.

const SAVE_VERSION := 2
const COUNTS: Array[String] = [
	"level", "best_level", "scales", "scales_spent", "sheds", "pets", "snacks_eaten", "butterflies",
	"visits", "gift_day", "invite_day", "daily_day", "wish_days", "bubbles", "best_combo",
]
const NUMBERS: Array[String] = [
	"hearts", "run_hearts", "lifetime_hearts", "xp", "tummy", "mood", "frenzy_left", "bowl_timer", "saved_at", "wand_ready_at", "daily_hearts",
]

static var gift_codes := _read_gift_codes()  ## SHA-256 of a code -> the skin it opens

var hearts := 0.0
var run_hearts := 0.0  ## earned since the last shed
var lifetime_hearts := 0.0
var level := 1
var best_level := 1
var xp := 0.0
var tummy := 35.0
var mood := 60.0
var decor := {}
var care := {}
var scales := 0  ## total ever earned; the bonus uses this, so buying hats never costs power
var scales_spent := 0
var sheds := 0
var skin := "mint"
var frenzy_left := 0.0
var bowl_timer := 0.0
var pets := 0
var snacks_eaten := 0
var butterflies := 0
var eaten := {}  ## snack key -> times eaten
var critters := {}  ## critter key -> times greeted
var hats := {}  ## hat key -> 1 once owned
var hat := ""
var achievements := {}  ## achievement key -> 1 once unlocked
var gifts := {}  ## gift skin key -> 1 once its code was entered
var places := {}  ## arranged home piece -> [x, y] from Plot, or [] while it is put away. Empty until the player arranges.
var name := "Snek"
var visits := 0  ## daily presents opened
var stories := _zeroes(Data.STORIES)
var daily_day := 0
var daily_progress := _zeroes(Data.DAILY_WISHES)
var daily_hearts := 0.0  ## today's reward, also the receipt for automatic collection
var wish_days := 0  ## days with two wishes, never a streak
var invite_day := 0  ## last day an invited friend was greeted
var gift_day := 0  ## local day number of the last present
var bubbles := 0  ## popped by the player or by Snek
var best_combo := 0  ## longest bubble streak
var wand_ready_at := 0.0  ## wall time when bubbles can fly again
var habits := {cuddly = 0, foodie = 0, curious = 0, playful = 0, mischievous = 0, sleepyhead = 0}
var wish := ""  ## snack Snek is craving; a passing whim, so it is not saved
var pet_care := false  ## enabled by the experimental game, independent of legacy economy replays
var meals_since_clean := 0
var dirt := 0
var pending_snacks: Array[String] = []  ## paid for, still waiting for meal credit
var saved_at := 0.0


func _init(now := -1.0) -> void:
	saved_at = Time.get_unix_time_from_system() if now < 0.0 else now
	decor = _zeroes(Data.DECOR)
	care = _zeroes(Data.CARE)
	eaten = _zeroes(Data.SNACKS)
	critters = _zeroes(Data.CRITTERS)
	hats = _zeroes(Data.HATS)
	achievements = _zeroes(Data.ACHIEVEMENTS)
	gifts = _zeroes(Data.SKINS.filter(func(s: Dictionary) -> bool: return s.has("code")))


static func _zeroes(table: Array[Dictionary]) -> Dictionary:
	var out := {}
	for row in table:
		out[row.key] = 0
	return out


static func _total(counts: Dictionary) -> int:
	var n := 0
	for v: int in counts.values():
		n += v
	return n


# --- multipliers ------------------------------------------------------------------


func level_mult() -> float:
	return 1.0 + Data.LEVEL_BONUS * (level - 1)


func scale_mult() -> float:
	return 1.0 + Data.SCALE_BONUS * scales


## A happy Snek makes a cozier home: 1.0x when sulky, 1.5x when beaming.
func mood_mult() -> float:
	return 1.0 + 0.5 * (mood / Data.MOOD_MAX)


func frenzy_mult() -> float:
	return Data.FRENZY_MULT if frenzy_left > 0.0 else 1.0


## Journal stars and achievements.
func collection_mult() -> float:
	var stars := 0
	for key: String in eaten:
		stars += snack_stars(key)
	return 1.0 + Data.STAR_BONUS * stars + Data.ACHIEVEMENT_BONUS * _total(achievements)


func mult(include_frenzy := true) -> float:
	var m := level_mult() * scale_mult() * mood_mult() * collection_mult()
	return m * frenzy_mult() if include_frenzy else m


# --- income -----------------------------------------------------------------------


func base_rate() -> float:
	var total := 0.0
	for d in Data.DECOR:
		total += d.rate * decor[d.key]
	return total


func passive_rate(include_frenzy := true) -> float:
	return base_rate() * mult(include_frenzy)


func pet_value() -> float:
	# Pets stay relevant late game by also echoing 2% of idle income.
	return (pow(2.0, care.brush) + 0.02 * base_rate()) * mult()


func earn(amount: float) -> void:
	hearts += amount
	run_hearts += amount
	lifetime_hearts += amount


func pet() -> float:
	var value := pet_value()
	earn(value)
	pets += 1
	mood = minf(Data.MOOD_MAX, mood + Data.MOOD_PER_PET)
	return value


# --- tummy & mood -----------------------------------------------------------------


func digest_rate() -> float:
	return Data.DIGEST_PER_SEC * (1.0 + 0.3 * care.rub)


func needs_cleanup() -> bool:
	return meals_since_clean >= 3


func clean_up() -> bool:
	if not needs_cleanup():
		return false
	meals_since_clean = 0
	mood = minf(Data.MOOD_MAX, mood + 12.0)
	return true


func bathe() -> void:
	# A just-washed Snek can still play in the suds, without farming mood.
	mood = minf(Data.MOOD_MAX, mood + minf(24.0, dirt * 0.5))
	dirt = 0


func mood_decay() -> float:
	return Data.MOOD_DECAY_PER_SEC * pow(0.75, care.song)


func is_peckish() -> bool:
	return tummy < Data.PECKISH_AT


func has_room(pending_fill := 0.0) -> bool:
	return tummy + pending_fill < Data.TUMMY_MAX


func tick(dt: float) -> void:
	earn(passive_rate() * dt)
	tummy = maxf(0.0, tummy - digest_rate() * dt)
	mood = maxf(0.0, mood - mood_decay() * dt)
	frenzy_left = maxf(0.0, frenzy_left - dt)
	bowl_timer = maxf(0.0, bowl_timer - dt)


# --- snacks & growth --------------------------------------------------------------


func snack_unlocked(key: String) -> bool:
	return level >= Data.snack(key).unlock


func can_buy_snack(key: String, pending_fill := 0.0) -> bool:
	return snack_unlocked(key) and hearts >= Data.snack(key).cost and has_room(pending_fill)


func buy_snack(key: String, pending_fill := 0.0) -> bool:
	if not can_buy_snack(key, pending_fill):
		return false
	hearts -= Data.snack(key).cost
	return true


## Extra growth for serving exactly what Snek was dreaming of, or 0.
func grant_wish(key: String) -> float:
	if wish == "" or key != wish:
		return 0.0
	wish = ""
	if not pet_care:
		mood = minf(Data.MOOD_MAX, mood + Data.WISH_MOOD)
	return Data.snack(best_snack()).xp * Data.WISH_BONUS


func make_wish(roll: float) -> void:
	var pool: Array[String] = []
	for s in Data.SNACKS:
		if level >= s.unlock and s.key != wish:
			pool.append(s.key)
	wish = pool[mini(int(roll * pool.size()), pool.size() - 1)] if level >= Data.SNACKS[1].unlock else ""


## Snek eats a snack. Returns how many levels were gained.
func eat(key: String, bonus := 0.0) -> int:
	var row := Data.snack(key)
	tummy = minf(Data.TUMMY_MAX, tummy + row.fill)
	if pet_care:
		meals_since_clean = mini(3, meals_since_clean + 1)
		dirt = mini(100, dirt + 12)
		# Snacks can comfort a lonely pet, but a full bowl cannot keep mood high.
		if mood < 50.0:
			mood = minf(50.0, mood + 1.0)
	else:
		mood = minf(Data.MOOD_MAX, mood + Data.MOOD_PER_SNACK)
	snacks_eaten += 1
	eaten[key] += 1
	return gain_xp(row.xp + bonus)


func gain_xp(amount: float) -> int:
	xp += amount
	var gained := 0
	while xp >= Data.xp_needed(level):
		xp -= Data.xp_needed(level)
		level += 1
		gained += 1
	best_level = maxi(best_level, level)
	return gained


func unlocks_at(at_level: int) -> PackedStringArray:
	var names: PackedStringArray = []
	for table: Array[Dictionary] in [Data.SNACKS, Data.DECOR, Data.CARE]:
		for row in table:
			if row.unlock == at_level:
				names.append(row.name)
	if at_level == shed_level():
		names.append("Shedding")
	return names


func best_snack() -> String:
	var best := "berry"
	for s in Data.SNACKS:
		if level >= s.unlock:
			best = s.key
	return best


func snack_stars(key: String) -> int:
	var stars := 0
	for step in Data.STAR_STEPS:
		if eaten[key] >= step:
			stars += 1
	return stars


# --- decor ------------------------------------------------------------------------


func decor_unlocked(key: String) -> bool:
	return level >= Data.find(Data.DECOR, key).unlock


## Price of the next `count` items together.
func decor_cost(key: String, count := 1) -> float:
	var first: float = Data.find(Data.DECOR, key).cost * pow(Data.DECOR_COST_GROWTH, decor[key])
	if count == 1:
		return first
	return first * (pow(Data.DECOR_COST_GROWTH, count) - 1.0) / (Data.DECOR_COST_GROWTH - 1.0)


## How many the current hearts can buy, at least 1 so there is always a price to show.
func decor_affordable(key: String) -> int:
	var ratio := hearts * (Data.DECOR_COST_GROWTH - 1.0) / decor_cost(key) + 1.0
	var n := maxi(1, int(floorf(log(ratio) / log(Data.DECOR_COST_GROWTH))))
	while n > 1 and decor_cost(key, n) > hearts:
		n -= 1
	return n


func buy_decor(key: String, count := 1) -> bool:
	var cost := decor_cost(key, count)
	if count < 1 or not decor_unlocked(key) or hearts < cost:
		return false
	hearts -= cost
	decor[key] += count
	return true


## Which of Data.PLOTS the home has grown into, or would with `more` items. Put away items count.
func plot(more := 0) -> int:
	var owned := _total(decor) + more
	var at := 0
	while at + 1 < Data.PLOTS.size() and owned >= Data.PLOTS[at + 1].items:
		at += 1
	return at


# --- arranging --------------------------------------------------------------------


## Every piece the garden can draw right now, put away or not.
func home_pieces() -> PackedStringArray:
	var out: PackedStringArray = []
	for d in Data.DECOR:
		for i in mini(decor[d.key], d.cap):
			out.append(Plot.id(d.key, i))
	if care.bowl > 0:
		out.append(Plot.BOWL)
	return out


func is_put_away(id: String) -> bool:
	return places.has(id) and places[id].is_empty()


## The pieces of one kind that stand in the garden (`out`) or wait in the basket.
func pieces_of(key: String, out: bool) -> Array[String]:
	var found: Array[String] = []
	for id in home_pieces():
		if Plot.key_of(id) == key and is_put_away(id) != out:
			found.append(id)
	return found


# --- care -------------------------------------------------------------------------


func care_unlocked(key: String) -> bool:
	return level >= Data.find(Data.CARE, key).unlock


func care_maxed(key: String) -> bool:
	return care[key] >= Data.find(Data.CARE, key).max


func care_cost(key: String) -> float:
	var c := Data.find(Data.CARE, key)
	return c.cost * pow(c.growth, care[key])


func buy_care(key: String) -> bool:
	var cost := care_cost(key)
	if not care_unlocked(key) or care_maxed(key) or hearts < cost:
		return false
	hearts -= cost
	care[key] += 1
	return true


func bowl_interval() -> float:
	return 24.0 / (1.0 + 0.5 * (care.bowl - 1))


## The best snack the Auto Bowl should serve right now, or "". It serves only when
## Snek is peckish with nothing waiting, and never spends more than half the bank.
func auto_bowl_pick(pending_fill: float) -> String:
	if care.bowl == 0 or bowl_timer > 0.0 or pending_fill > 0.0 or not is_peckish():
		return ""
	for i in range(Data.SNACKS.size() - 1, -1, -1):
		var s := Data.SNACKS[i]
		if level >= s.unlock and s.cost <= hearts * 0.5:
			hearts -= s.cost
			bowl_timer = bowl_interval()
			return s.key
	return ""


# --- golden butterfly & critters -----------------------------------------------------


## `roll` is uniform in [0, 1). Returns {kind = lucky|frenzy|feast, amount}.
func butterfly_reward(roll: float) -> Dictionary:
	butterflies += 1
	if roll < 0.5 or base_rate() == 0.0:
		var amount := 13.0 + maxf(10.0 * pet_value(), minf(hearts * 0.15, passive_rate(false) * 900.0))
		earn(amount)
		return {kind = "lucky", amount = amount}
	if roll < 0.8:
		frenzy_left = Data.FRENZY_SECONDS
		return {kind = "frenzy", amount = Data.FRENZY_SECONDS}
	return {kind = "feast", amount = 0.0}


func critter_invited(key: String, night: bool) -> bool:
	var row := Data.find(Data.CRITTERS, key)
	return decor[row.needs] >= row.count and (night or not row.night)


## Critters whose favorite decor is here. Returns "" when nobody would come.
func pick_critter(night: bool, roll: float, rain := false) -> String:
	var pool: Array[String] = []
	for c in Data.CRITTERS:
		if critter_invited(c.key, night):
			# Someone new is three times as likely, so the journal fills steadily.
			for _i in (1 if critters[c.key] > 0 else 3) * (Data.RAIN_VISITS if rain and c.get("rain", false) else 1):
				pool.append(c.key)
	return "" if pool.is_empty() else pool[mini(int(roll * pool.size()), pool.size() - 1)]


func is_friend(key: String) -> bool:
	return critters.get(key, 0) >= Data.FRIEND_AT


func can_invite(key: String, day: int) -> bool:
	return day > invite_day and is_friend(key)


func greet_critter(key: String) -> float:
	var gift := passive_rate(false) * Data.CRITTER_GIFT_SECONDS + 5.0 * pet_value()
	critters[key] += 1
	mood = minf(Data.MOOD_MAX, mood + Data.CRITTER_MOOD)
	earn(gift)
	return gift


# --- bubble time ----------------------------------------------------------------------------


## Seconds until the wand is full. Never more than one refill, even if the clock was set back.
func wand_rest(now: float) -> float:
	return clampf(wand_ready_at - now, 0.0, Data.BUBBLE_REST)


## `combo` is how many bubbles this streak holds, this one included. Returns the hearts.
func pop_bubble(golden: bool, combo: int) -> float:
	bubbles += 1
	best_combo = maxi(best_combo, combo)
	var value := pet_value() * (Data.BUBBLE_GOLD_PETS if golden else 1.0)
	earn(value)
	return value


## The thank-you when the last bubble is gone. It grows with the bubbles popped, up to a full show.
func finish_bubbles(popped: int) -> float:
	var share := minf(1.0, popped / float(Data.BUBBLE_FULL))
	var amount := share * (passive_rate(false) * Data.BUBBLE_FINISH_SECONDS + pet_value() * Data.BUBBLE_FINISH_PETS)
	mood = minf(Data.MOOD_MAX, mood + share * Data.BUBBLE_MOOD)
	earn(amount)
	return amount


# --- daily present ---------------------------------------------------------------------


## Local calendar day, so a new present arrives at the player's own midnight.
static func today(now := -1.0) -> int:
	if now < 0.0:
		now = Time.get_unix_time_from_system()
	return int((now + Time.get_time_zone_from_system().bias * 60.0) / 86400.0)


## The date fixes the choices across reloads and sheds. A clock rollback cannot
## open a second set. Both the touch and trail options are always available.
func start_daily(day: int) -> bool:
	if best_level < Data.BUBBLE_UNLOCK or day <= daily_day:
		return false
	daily_day = day
	daily_hearts = 0.0
	daily_progress = _zeroes(Data.DAILY_WISHES)
	return true


func daily_wishes() -> Array[String]:
	if daily_day == 0:
		return []
	return [
		["pets", "boops"][daily_day % 2],
		["blooms", "lights"][(daily_day / 2) % 2],
		["snacks", "bubbles", "bath"][daily_day % 3],
	]


func daily_done() -> int:
	var done := 0
	for key in daily_wishes():
		if daily_progress[key] >= Data.find(Data.DAILY_WISHES, key).goal:
			done += 1
	return done


## Returns true only on the event that finishes an individual wish.
func advance_daily(key: String) -> bool:
	if key not in daily_wishes():
		return false
	var goal: int = Data.find(Data.DAILY_WISHES, key).goal
	if daily_progress[key] >= goal:
		return false
	daily_progress[key] += 1
	if daily_progress[key] < goal:
		return false
	if daily_done() == Data.DAILY_NEEDED and daily_hearts == 0:
		daily_hearts = passive_rate(false) * Data.DAILY_SECONDS + pet_value() * Data.DAILY_PETS
		earn(daily_hearts)
		wish_days += 1
	return true


func gift_ready(day: int) -> bool:
	return day > gift_day and best_level >= 2


## Returns {hearts, scales}. Missing days never shrinks the next present.
func open_gift(day: int) -> Dictionary:
	if not gift_ready(day):
		return {}
	gift_day = day
	visits += 1
	var amount := passive_rate(false) * Data.GIFT_SECONDS * mini(visits, Data.GIFT_FULL_VISITS) + 25.0 * pet_value()
	earn(amount)
	var extra := Data.GIFT_SCALES if visits % Data.GIFT_FULL_VISITS == 0 else 0
	scales += extra
	return {hearts = amount, scales = extra}


static func tidy_name(text: String) -> String:
	var out := ""
	for c in text.strip_edges():
		if c.unicode_at(0) >= 32:
			out += c
	out = out.left(Data.NAME_LENGTH).strip_edges()
	return "Snek" if out == "" else out


# --- collection ------------------------------------------------------------------------


func stat(name: String) -> float:
	if critters.has(name):
		return critters[name]
	match name:
		"pets": return pets
		"snacks": return snacks_eaten
		"best_level": return best_level
		"decor": return _total(decor)
		"lifetime": return lifetime_hearts
		"butterflies": return butterflies
		"sheds": return sheds
		"visits": return visits
		"wish_days": return wish_days
		"bubbles": return bubbles
		"best_combo": return best_combo
		"hats": return _total(hats)
		"tasted": return eaten.values().filter(func(n: int) -> bool: return n > 0).size()
		"critters_met": return critters.values().filter(func(n: int) -> bool: return n > 0).size()
	push_error("unknown stat " + name)
	return 0.0


## Unlock every badge whose goal is met. Returns the newly unlocked rows.
func check_achievements() -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	for a in Data.ACHIEVEMENTS:
		if achievements[a.key] == 0 and stat(a.stat) >= a.goal:
			achievements[a.key] = 1
			fresh.append(a)
	return fresh


## Hand over every hat whose goal is met. Returns the new ones.
func claim_hats() -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	for h in Data.HATS:
		if h.has("goal") and hats[h.key] == 0 and stat(h.stat) >= h.goal:
			hats[h.key] = 1
			fresh.append(h)
	return fresh


func scales_free() -> int:
	return scales - scales_spent


func buy_hat(key: String) -> bool:
	var row := Data.find(Data.HATS, key)
	if row.is_empty() or not row.has("cost") or hats[key] > 0 or scales_free() < row.cost:
		return false
	scales_spent += row.cost
	hats[key] = 1
	hat = key
	return true


# --- shedding ----------------------------------------------------------------------------


## The level this shed needs. It climbs with every shed.
func shed_level() -> int:
	return mini(Data.SHED_MAX_LEVEL, Data.SHED_MIN_LEVEL + Data.SHED_LEVEL_STEP * sheds)


func shed_gain() -> int:
	return 0 if level < shed_level() else int(pow(level - 10, 1.5))


func unlocked_skins() -> PackedStringArray:
	var out: PackedStringArray = []
	for i in Data.SKINS.size():
		var row := Data.SKINS[i]
		var have: bool
		if i < Data.SHED_SKINS:
			have = i <= sheds
		elif row.has("code"):
			have = gifts[row.key] > 0
		else:
			have = stat(row.stat) >= row.goal
		if have:
			out.append(row.key)
	return out


## A gift code as typed, without the case, spaces and dashes people get wrong.
static func gift_code(text: String) -> String:
	var code := ""
	for c in text.to_upper():
		if c >= "0" and c <= "9" or c >= "A" and c <= "Z":
			code += c
	return code


static func _read_gift_codes() -> Dictionary:
	var codes := {}
	for row in Data.SKINS:
		if row.has("code"):
			codes[row.code] = row.key
	return codes


## Open a gift code. Returns the skin inside, or "" for a code nobody made.
func redeem(text: String) -> String:
	var key: String = gift_codes.get(gift_code(text).sha256_text(), "")
	if key != "":
		gifts[key] = 1
	return key


func shed() -> int:
	var gain := shed_gain()
	if gain == 0:
		return 0
	scales += gain
	sheds += 1
	if sheds < Data.SHED_SKINS:  # later sheds have nothing new to reveal, so keep the favourite
		skin = Data.SKINS[sheds].key
	hearts = 0.0
	run_hearts = 0.0
	level = 1
	xp = 0.0
	tummy = 35.0
	mood = 80.0
	wish = ""
	pending_snacks.clear()
	meals_since_clean = 0
	dirt = 0
	decor = _zeroes(Data.DECOR)
	care = _zeroes(Data.CARE)
	for id: String in places.keys():  # bought again, everything returns to where it stood
		if is_put_away(id):
			places.erase(id)
	frenzy_left = 0.0
	bowl_timer = 0.0
	return gain


# --- personality -------------------------------------------------------------------------


## Only shared experiences shift personality. Time away and shedding leave it alone.
const HABIT_LIMIT := 16


func remember(kind: String) -> void:
	for key: String in habits:
		habits[key] = clampi(habits[key] + (4 if key == kind else -1), 0, HABIT_LIMIT)


func personality() -> Array[String]:
	var traits: Array[String] = []
	for key: String in habits:
		if habits[key] >= 6:
			traits.append(key)
	traits.sort_custom(func(a: String, b: String) -> bool: return habits[a] > habits[b])
	return traits.slice(0, 2)


## After a shed, dream only about snacks the player can currently offer.
func favorite_snack() -> String:
	var favorite := ""
	for key: String in eaten:
		if eaten[key] > eaten.get(favorite, 0) and snack_unlocked(key):
			favorite = key
	return favorite


# --- offline --------------------------------------------------------------------------------


## Credit an interval spent away. Returns the hearts earned.
func credit_away(away: float) -> float:
	var credited := minf(maxf(0.0, away), Data.OFFLINE_CAP_SECONDS)
	var earned := passive_rate(false) * credited * Data.OFFLINE_EFFICIENCY
	earn(earned)
	tummy = maxf(0.0, tummy - digest_rate() * credited)
	# Snek misses you, but never drops below "a little lonely".
	mood = maxf(minf(mood, 25.0), mood - mood_decay() * credited)
	frenzy_left = 0.0
	return earned


# --- encoding --------------------------------------------------------------------------------


func to_dict() -> Dictionary:
	var d := {version = SAVE_VERSION, skin = skin, hat = hat, name = name}
	for key in COUNTS + NUMBERS:
		d[key] = get(key)
	for key in _tables():
		d[key] = get(key).duplicate()
	d.meals_since_clean = meals_since_clean
	d.dirt = dirt
	d.pending_snacks = pending_snacks.duplicate()
	d.places = places.duplicate(true)
	return d


static func _tables() -> Array[String]:
	return ["decor", "care", "eaten", "critters", "hats", "achievements", "gifts", "habits", "daily_progress", "stories"]


## Decode a version 1 (Python) or 2 save. Returns {state} or {error, unsupported}.
## Any invalid known field rejects the whole save; unknown fields are ignored.
static func from_dict(data: Variant, now := -1.0) -> Dictionary:
	if data is not Dictionary:
		return _bad("save must be an object")
	var version: Variant = data.get("version", 1)
	if not _is_count(version):
		return _bad("version must be an integer")
	if int(version) < 1 or int(version) > SAVE_VERSION:
		return {error = "unsupported save version %d" % version, unsupported = true}
	var st := GameState.new(now)
	for key in COUNTS:
		if data.has(key):
			if not _is_count(data[key]):
				return _bad(key + " must be a whole number")
			st.set(key, int(data[key]))
	for key in NUMBERS:
		if data.has(key):
			if not _is_number(data[key]):
				return _bad(key + " must be finite and nonnegative")
			st.set(key, float(data[key]))
	for key in _tables():
		if not data.has(key):
			continue
		if data[key] is not Dictionary:
			return _bad(key + " must be an object")
		var target: Dictionary = st.get(key)
		for item: String in target:
			if data[key].has(item):
				if not _is_count(data[key][item]):
					return _bad("%s.%s must be a whole number" % [key, item])
				target[item] = int(data[key][item])
	for row in Data.DAILY_WISHES:
		if st.daily_progress[row.key] > row.goal:
			return _bad("daily wish progress out of range")
	for score: int in st.habits.values():
		if score > HABIT_LIMIT:
			return _bad("habit out of range")
	for field: String in ["meals_since_clean", "dirt"]:
		var value: Variant = data.get(field, 0)
		var limit := 3 if field == "meals_since_clean" else 100
		if not _is_count(value) or value > limit:
			return _bad("invalid " + field)
		st.set(field, int(value))
	if data.has("pending_snacks"):
		var pending: Variant = data.pending_snacks
		if pending is not Array or pending.size() > Data.MAX_SNACKS_ON_FLOOR:
			return _bad("invalid number of pending snacks")
		for key: Variant in pending:
			if key is not String or not st.eaten.has(key) or not st.snack_unlocked(key):
				return _bad("invalid pending snack")
			st.pending_snacks.append(key)
	if data.has("places"):
		if data.places is not Dictionary:
			return _bad("places must be an object")
		for id: String in data.places:
			if not Plot.exists(id):
				continue
			var at: Variant = data.places[id]
			if at is not Array or at.size() not in [0, 2] or not at.all(Plot.is_offset):
				return _bad("places.%s must be two small numbers or empty" % id)
			st.places[id] = at.map(Plot.rounded)  # reading a number can be off in the last digit
	for key: String in ["skin", "hat", "name"]:
		if data.has(key):
			if data[key] is not String:
				return _bad(key + " must be text")
			st.set(key, data[key])
	if st.level < 1 or st.tummy > Data.TUMMY_MAX or st.mood > Data.MOOD_MAX:
		return _bad("level, tummy or mood out of range")
	for c in Data.CARE:
		if st.care[c.key] > c.max:
			return _bad("care.%s exceeds its maximum" % c.key)
	for key: String in ["hats", "achievements", "gifts"]:
		for item: String in st.get(key):
			if st.get(key)[item] > 1:
				return _bad("%s.%s can only be owned once" % [key, item])
	if st.scales_spent > st.scales:
		return _bad("more scales spent than earned")
	var needed := Data.xp_needed(st.level)
	if st.xp > needed * (1.0 + 1e-9):
		return _bad("xp must be below the next level requirement")
	st.xp = minf(st.xp, needed * (1.0 - 1e-12))  # text can round a hair past the line
	if not st._stays_finite():
		return _bad("save calculations must remain finite")
	st.best_level = maxi(st.best_level, st.level)
	if int(version) == 1 and st.sheds > 0:
		st.best_level = maxi(st.best_level, Data.SHED_MIN_LEVEL)
	st.name = tidy_name(st.name)
	if st.skin not in st.unlocked_skins():
		st.skin = "mint"
	if st.hats.get(st.hat, 0) == 0:
		st.hat = ""
	return {state = st}


## Everything the restored game computes straight away must be representable.
func _stays_finite() -> bool:
	var credit := passive_rate(false) * Data.OFFLINE_CAP_SECONDS * Data.OFFLINE_EFFICIENCY
	var derived: Array[float] = [
		Data.xp_needed(level), pet_value(), passive_rate(), credit,
		hearts + credit, run_hearts + credit, lifetime_hearts + credit,
	]
	for key: String in decor:
		derived.append(decor_cost(key))
	for key: String in care:
		derived.append(care_cost(key))
	return derived.all(func(v: float) -> bool: return is_finite(v))


static func _bad(message: String) -> Dictionary:
	return {error = message, unsupported = false}


static func _is_number(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v) and v >= 0


## JSON has one number type, so 2.0 counts as a whole number. 2^53 is where that stops being exact.
static func _is_count(v: Variant) -> bool:
	return _is_number(v) and v <= 9007199254740992.0 and float(v) == floorf(v)
