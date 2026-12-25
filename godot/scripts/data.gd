class_name Data
extends RefCounted
## Static game data: palette and every economy table. Start balancing here.
##
## Rows are dictionaries so the shop, journal and tests can walk them generically.

# --- Palette ----------------------------------------------------------------

const CREAM := Color8(255, 246, 236)
const INK := Color8(92, 74, 90)
const INK_SOFT := Color8(132, 110, 130)
const WHITE := Color.WHITE
const PINK := Color8(255, 158, 181)
const PINK_DEEP := Color8(226, 92, 128)
const PEACH := Color8(255, 200, 168)
const BUTTER := Color8(255, 238, 160)
const MINT := Color8(184, 230, 201)
const MINT_DEEP := Color8(62, 140, 100)
const SKY := Color8(189, 224, 254)
const LILAC := Color8(217, 199, 245)
const LILAC_DEEP := Color8(132, 104, 190)
const DISABLED := Color8(232, 224, 230)

# --- Snacks: bought with hearts, feed growth and fill Snek's tummy ------------

const SNACKS: Array[Dictionary] = [
	{key = "berry", name = "Strawberry", cost = 10.0, xp = 5.0, fill = 12.0, unlock = 1, color = Color8(255, 140, 160), blurb = "A juicy classic."},
	{key = "blue", name = "Blueberries", cost = 75.0, xp = 30.0, fill = 15.0, unlock = 3, color = Color8(150, 170, 240), blurb = "Tiny, round, perfect."},
	{key = "egg", name = "Quail Egg", cost = 600.0, xp = 180.0, fill = 20.0, unlock = 6, color = Color8(255, 240, 215), blurb = "Speckled and fancy."},
	{key = "dump", name = "Dumpling", cost = 5e3, xp = 1e3, fill = 25.0, unlock = 10, color = Color8(250, 230, 200), blurb = "Warm and squishy."},
	{key = "cake", name = "Shortcake", cost = 4e4, xp = 6e3, fill = 30.0, unlock = 15, color = Color8(255, 210, 225), blurb = "A birthday every day."},
	{key = "mochi", name = "Star Mochi", cost = 3.2e5, xp = 3.6e4, fill = 35.0, unlock = 20, color = Color8(220, 205, 255), blurb = "Tastes like stardust."},
	{key = "pie", name = "Moon Pie", cost = 4e6, xp = 4e5, fill = 36.0, unlock = 25, color = Color8(255, 226, 160), blurb = "Baked by moonlight."},
	{key = "jelly", name = "Cloud Jelly", cost = 6e7, xp = 4.5e6, fill = 37.0, unlock = 30, color = Color8(180, 226, 255), blurb = "Wobbles when you laugh."},
	{key = "comet", name = "Comet Candy", cost = 9e8, xp = 5e7, fill = 38.0, unlock = 35, color = Color8(255, 190, 150), blurb = "Still fizzing from space."},
]

# --- Cozy home decor: idle generators that also appear in the garden ----------
# `cap` is how many are drawn; the rest still count. `size` is world units.

const DECOR_COST_GROWTH := 1.15

const DECOR: Array[Dictionary] = [
	{key = "pebble", name = "Mossy Pebble", cost = 15.0, rate = 0.2, unlock = 1, cap = 9, size = 40.0, blurb = "Snek likes to lean on it."},
	{key = "fern", name = "Tiny Fern", cost = 110.0, rate = 1.0, unlock = 2, cap = 9, size = 62.0, blurb = "Rustles when Snek wiggles by."},
	{key = "rock", name = "Warm Rock", cost = 1.2e3, rate = 8.0, unlock = 4, cap = 3, size = 70.0, blurb = "Sunbathing spot."},
	{key = "mush", name = "Glowshroom", cost = 1.3e4, rate = 47.0, unlock = 7, cap = 6, size = 56.0, blurb = "A soft glow at night."},
	{key = "pond", name = "Little Pond", cost = 1.4e5, rate = 260.0, unlock = 11, cap = 2, size = 160.0, blurb = "Splish splash."},
	{key = "house", name = "Snek Cottage", cost = 1.5e6, rate = 1.4e3, unlock = 16, cap = 1, size = 124.0, blurb = "A home of Snek's own."},
	{key = "lantern", name = "Paper Lantern", cost = 1.8e7, rate = 8.5e3, unlock = 21, cap = 4, size = 78.0, blurb = "Keeps the night friendly."},
	{key = "tree", name = "Blossom Tree", cost = 2.4e8, rate = 5.5e4, unlock = 26, cap = 2, size = 150.0, blurb = "Petals all year round."},
	{key = "dome", name = "Stargazer Dome", cost = 3.6e9, rate = 4e5, unlock = 31, cap = 1, size = 120.0, blurb = "For wishing on comets."},
]

# --- Care upgrades: each level multiplies cost by `growth` --------------------

const CARE: Array[Dictionary] = [
	{key = "brush", name = "Soft Brush", cost = 50.0, growth = 6.0, max = 25, unlock = 1, blurb = "Pets give x2 hearts."},
	{key = "rub", name = "Tummy Rubs", cost = 200.0, growth = 4.0, max = 10, unlock = 3, blurb = "Digest snacks 30% faster."},
	{key = "song", name = "Lullabies", cost = 800.0, growth = 5.0, max = 10, unlock = 4, blurb = "Mood fades 25% slower."},
	{key = "bowl", name = "Auto Bowl", cost = 2.5e3, growth = 5.0, max = 8, unlock = 5, blurb = "Serves a snack when Snek is peckish."},
]

# --- Growth -------------------------------------------------------------------

const XP_BASE := 20.0
const XP_GROWTH := 1.6
const XP_LATE_LEVEL := 15  # growth steepens here, where shed bonuses would otherwise race ahead
const XP_LATE_GROWTH := 1.75
const LEVEL_BONUS := 0.15
const TUMMY_MAX := 100.0
const DIGEST_PER_SEC := 1.0
const PECKISH_AT := 30.0
const MOOD_DECAY_PER_SEC := 0.25
const MOOD_PER_PET := 1.5
const MOOD_PER_SNACK := 6.0
const MOOD_MAX := 100.0
const MAX_SNACKS_ON_FLOOR := 8
const CHEW_SECONDS := 0.5

# --- Wishes: now and then Snek craves one particular snack -------------------------
# Granting a wish adds growth worth this many of the best unlocked snack, so cheap
# snacks stay useful for the whole game. Ignoring one costs nothing.

const WISH_BONUS := 1.5
const WISH_MOOD := 15.0
const WISH_MIN_GAP := 35.0
const WISH_MAX_GAP := 80.0

# --- Daily present: grows for a week of visits, in a row or not --------------------

const GIFT_SECONDS := 150.0  # of idle income, per visit so far
const GIFT_FULL_VISITS := 7
const GIFT_SCALES := 3  # inside every seventh present

const NAME_LENGTH := 12

# --- Golden butterfly -----------------------------------------------------------

const BUTTERFLY_MIN_GAP := 50.0
const BUTTERFLY_MAX_GAP := 120.0
const BUTTERFLY_LIFETIME := 13.0
const FRENZY_SECONDS := 20.0
const FRENZY_MULT := 7.0

# --- Shedding (prestige) --------------------------------------------------------
# Each shed asks for a longer Snek than the last, so later runs reach new snacks
# and decor instead of replaying the first fifteen levels ever faster.

const SHED_MIN_LEVEL := 15
const SHED_LEVEL_STEP := 4
const SHED_MAX_LEVEL := 40
const SCALE_BONUS := 0.05

# --- Offline progress -----------------------------------------------------------

const OFFLINE_EFFICIENCY := 0.5
const OFFLINE_CAP_SECONDS := 8.0 * 3600.0

# --- Skins: one per shed. `pattern` picks a branch in shaders/snek_body.gdshader --

const SKINS: Array[Dictionary] = [
	{key = "mint", name = "Mint", body = Color8(160, 220, 180), belly = Color8(230, 248, 225), mark = Color8(118, 190, 148), pattern = 0},
	{key = "peach", name = "Peach", body = Color8(255, 190, 160), belly = Color8(255, 236, 220), mark = Color8(240, 152, 120), pattern = 0},
	{key = "lilac", name = "Lilac", body = Color8(200, 180, 240), belly = Color8(240, 232, 255), mark = Color8(166, 142, 220), pattern = 1},
	{key = "sky", name = "Sky", body = Color8(160, 205, 245), belly = Color8(230, 243, 255), mark = Color8(236, 247, 255), pattern = 2},
	{key = "butter", name = "Honeybee", body = Color8(252, 222, 128), belly = Color8(255, 248, 215), mark = Color8(190, 140, 90), pattern = 1},
	{key = "rose", name = "Rose", body = Color8(250, 170, 195), belly = Color8(255, 230, 238), mark = Color8(255, 232, 240), pattern = 3},
	{key = "rainbow", name = "Rainbow", body = Color8(255, 190, 200), belly = Color8(255, 250, 245), mark = Color8(255, 255, 255), pattern = 4},
	{key = "berry", name = "Berry", body = Color8(246, 128, 146), belly = Color8(255, 214, 214), mark = Color8(255, 236, 160), pattern = 5},
	{key = "cocoa", name = "Cocoa", body = Color8(196, 154, 132), belly = Color8(244, 224, 206), mark = Color8(150, 110, 94), pattern = 2},
	{key = "galaxy", name = "Galaxy", body = Color8(110, 98, 176), belly = Color8(188, 170, 236), mark = Color8(255, 246, 200), pattern = 6},
]

# --- Hats: bought with Shimmer Scales. Spending scales never lowers their bonus ----

const HATS: Array[Dictionary] = [
	{key = "bow", name = "Ribbon Bow", cost = 3},
	{key = "party", name = "Party Hat", cost = 6},
	{key = "flower", name = "Flower Crown", cost = 10},
	{key = "beanie", name = "Pom Beanie", cost = 16},
	{key = "chef", name = "Chef Hat", cost = 24},
	{key = "frog", name = "Froggy Hood", cost = 34},
	{key = "wizard", name = "Wizard Hat", cost = 46},
	{key = "halo", name = "Halo", cost = 60},
	{key = "crown", name = "Tiny Crown", cost = 80},
]

# --- Visiting critters: decor invites them, tapping them gives a gift -------------

const CRITTER_MIN_GAP := 55.0
const CRITTER_MAX_GAP := 130.0
const CRITTER_STAY := 26.0
const CRITTER_GIFT_SECONDS := 60.0
const CRITTER_MOOD := 12.0

const CRITTERS: Array[Dictionary] = [
	{key = "ladybug", name = "Ladybug", needs = "fern", count = 3, size = 30.0, night = false, blurb = "Counts her spots twice."},
	{key = "snail", name = "Snail", needs = "pebble", count = 5, size = 42.0, night = false, blurb = "Arrived right on time."},
	{key = "hedgehog", name = "Hedgehog", needs = "mush", count = 3, size = 48.0, night = false, blurb = "Soft on the inside."},
	{key = "frog", name = "Frog", needs = "pond", count = 1, size = 42.0, night = false, blurb = "Reviews puddles."},
	{key = "duck", name = "Duckling", needs = "pond", count = 5, size = 44.0, night = false, blurb = "Lost, but having fun."},
	{key = "bunny", name = "Bunny", needs = "house", count = 1, size = 50.0, night = false, blurb = "Here about the garden."},
	{key = "moth", name = "Luna Moth", needs = "lantern", count = 1, size = 46.0, night = true, blurb = "Only visits after dark."},
	{key = "bird", name = "Bluebird", needs = "tree", count = 1, size = 40.0, night = false, blurb = "Knows one good song."},
]

# --- Collection bonuses -------------------------------------------------------------

const STAR_STEPS: Array[int] = [10, 50, 200]  # times eaten for each journal star
const STAR_BONUS := 0.01
const ACHIEVEMENT_BONUS := 0.02

## `stat` names a value from GameState.stat(); reaching `goal` unlocks the badge.
const ACHIEVEMENTS: Array[Dictionary] = [
	{key = "pets1", name = "First Friend", stat = "pets", goal = 10, blurb = "Pet Snek 10 times"},
	{key = "pets2", name = "Good Hands", stat = "pets", goal = 250, blurb = "Pet Snek 250 times"},
	{key = "pets3", name = "Professional Petter", stat = "pets", goal = 2500, blurb = "Pet Snek 2,500 times"},
	{key = "eat1", name = "Snack Time", stat = "snacks", goal = 5, blurb = "Feed Snek 5 snacks"},
	{key = "eat2", name = "Regular Customer", stat = "snacks", goal = 100, blurb = "Feed Snek 100 snacks"},
	{key = "eat3", name = "Bottomless", stat = "snacks", goal = 1000, blurb = "Feed Snek 1,000 snacks"},
	{key = "menu", name = "Full Menu", stat = "tasted", goal = 9, blurb = "Taste every snack"},
	{key = "lv1", name = "Noodle", stat = "best_level", goal = 5, blurb = "Reach Lv 5"},
	{key = "lv2", name = "Long Noodle", stat = "best_level", goal = 15, blurb = "Reach Lv 15"},
	{key = "lv3", name = "Very Long Noodle", stat = "best_level", goal = 25, blurb = "Reach Lv 25"},
	{key = "lv4", name = "Legendary Noodle", stat = "best_level", goal = 35, blurb = "Reach Lv 35"},
	{key = "home1", name = "Moving In", stat = "decor", goal = 10, blurb = "Own 10 cozy items"},
	{key = "home2", name = "Interior Designer", stat = "decor", goal = 75, blurb = "Own 75 cozy items"},
	{key = "home3", name = "Garden of Dreams", stat = "decor", goal = 200, blurb = "Own 200 cozy items"},
	{key = "rich1", name = "Warm Heart", stat = "lifetime", goal = 1e4, blurb = "Earn 10K hearts"},
	{key = "rich2", name = "Big Heart", stat = "lifetime", goal = 1e8, blurb = "Earn 100M hearts"},
	{key = "rich3", name = "Endless Love", stat = "lifetime", goal = 1e12, blurb = "Earn 1T hearts"},
	{key = "fly1", name = "Golden Moment", stat = "butterflies", goal = 1, blurb = "Catch a golden butterfly"},
	{key = "fly2", name = "Butterfly Whisperer", stat = "butterflies", goal = 25, blurb = "Catch 25 butterflies"},
	{key = "crit1", name = "Good Host", stat = "critters_met", goal = 1, blurb = "Greet a visiting critter"},
	{key = "crit2", name = "Everyone's Neighbor", stat = "critters_met", goal = 8, blurb = "Meet every critter"},
	{key = "shed1", name = "Fresh Start", stat = "sheds", goal = 1, blurb = "Shed for the first time"},
	{key = "shed2", name = "New Snek, Who Dis", stat = "sheds", goal = 9, blurb = "Reveal every skin"},
	{key = "hats", name = "Hat Person", stat = "hats", goal = 5, blurb = "Own 5 hats"},
]


static func find(table: Array[Dictionary], key: String) -> Dictionary:
	for row in table:
		if row.key == key:
			return row
	return {}


static func snack(key: String) -> Dictionary:
	return find(SNACKS, key)


static func xp_needed(level: int) -> float:
	var early := mini(level, XP_LATE_LEVEL) - 1
	return XP_BASE * pow(XP_GROWTH, early) * pow(XP_LATE_GROWTH, maxi(0, level - XP_LATE_LEVEL))
