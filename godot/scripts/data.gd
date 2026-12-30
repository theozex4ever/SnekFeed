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

# --- Terrarium size: it grows as the home fills up --------------------------------
# `items` is how many home items this run needs, `area` the room compared with the size every
# garden had before it could grow. The width grows about as fast as Snek does (x1.5), so Snek
# never fills the garden, and stops before Snek looks small on a phone. The first step comes
# within minutes to show what home items do; each later one takes about twice as many.

const PLOTS: Array[Dictionary] = [
	{items = 0, area = 0.8, name = "Cozy Nook"},
	{items = 4, area = 1.0, name = "Little Lawn"},
	{items = 10, area = 1.2, name = "Sunny Garden"},
	{items = 24, area = 1.4, name = "Wild Meadow"},
	{items = 50, area = 1.6, name = "Secret Garden"},
	{items = 100, area = 1.8, name = "Snek Paradise"},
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

# --- Garden memories -------------------------------------------------------------------

const STORIES: Array[Dictionary] = [
	{key = "welcome", title = "There you are!", art = "icons/heart", hint = "Come back after a little break.", text = "I saved up a whole wiggle for you."},
	{key = "raindrops", title = "A sip of sky", art = "icons/rain", hint = "Watch the garden during a shower.", text = "Caught a raindrop on my tongue. Tastes like clouds."},
	{key = "duet", title = "A tiny duet", art = "icons/song", hint = "Give a visitor a moment to settle in.", text = "I hummed a little tune. Somebody hummed back!"},
	{key = "tickle", title = "Who tickled who?", art = "decor/fern", hint = "Leave a Tiny Fern out to explore.", text = "I poked a fern. It poked me right back."},
	{key = "sunbeam", title = "Five more minutes", art = "decor/rock", hint = "Find a sunny spot by a Warm Rock.", text = "Just resting my chin. And my eyes. And my tail."},
	{key = "firelight", title = "Little stars", art = "decor/mush", hint = "Leave a Glowshroom or Paper Lantern out at night.", text = "The stars came down to see me tonight."},
	{key = "splash", title = "Bubble trouble", art = "decor/pond", hint = "Make room for a Little Pond.", text = "I blew a bubble at my reflection. We both got wet."},
	{key = "petals", title = "Pink snow", art = "decor/tree", hint = "Grow a Blossom Tree.", text = "One little nudge and the whole tree snowed pink!"},
]
const SPOTS := {
	fern = {key = "tickle", affinity = "mischievous"},
	rock = {key = "sunbeam", affinity = "sleepyhead", night = false},
	mush = {key = "firelight", affinity = "curious", night = true},
	lantern = {key = "firelight", affinity = "curious", night = true},
	pond = {key = "splash", affinity = "playful"},
	tree = {key = "petals", affinity = "curious"},
}

# --- Daily wishes: one from each group, two are enough ---------------------------

const DAILY_WISHES: Array[Dictionary] = [
	{key = "pets", goal = 12, text = "Give me 12 pets", art = "icons/heart", action = "pet"},
	{key = "boops", goal = 3, text = "Boop my nose 3 times", art = "icons/rub", action = "pet"},
	{key = "blooms", goal = 3, text = "Open 3 flowers on Firefly Trail", art = "play/bloom", action = "trail"},
	{key = "lights", goal = 12, text = "Lead me to 12 fireflies", art = "icons/firefly", action = "trail"},
	{key = "snacks", goal = 2, text = "Share 2 snacks with me", art = "snacks/berry", action = "snack"},
	{key = "bubbles", goal = 15, text = "Pop 15 bubbles together", art = "icons/bubbles", action = "bubbles"},
	{key = "bath", goal = 1, text = "Give me a bubbly bath", art = "icons/bath", action = "bath"},
]
const DAILY_NEEDED := 2
const DAILY_SECONDS := 60.0
const DAILY_PETS := 12.0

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

# --- Skins ----------------------------------------------------------------------------
# The first SHED_SKINS arrive one per shed. The rest have a `stat` and `goal`, like badges, or a
# gift `code`: the SHA-256 of a code in capitals without its dashes. Nobody sees a gift skin in
# the wardrobe before entering its code.
# `pattern` picks a branch in shaders/snek_body.gdshader. The head comes from art/heads/<key>,
# and from art/heads/pixel/<key>.png for `pixel` skins. `rim` is the outline, `eye` the light
# in the iris, and `glow` how much the skin shines after dark. `tail_size` is
# the tail's width in body radii, and `trail` what drifts off the skin: "spark" or "bubble".

const SHED_SKINS := 10

const SKINS: Array[Dictionary] = [
	{key = "mint", name = "Sprout", body = Color("a3e2bd"), belly = Color("eefbe6"), mark = Color("7fcfa3"), rim = Color("509770"), eye = Color("78e6aa"), pattern = 0, tail = true},
	{key = "peach", name = "Peach", body = Color("ffc3a3"), belly = Color("fff1e2"), mark = Color("ff9f8c"), rim = Color("c0643b"), eye = Color("ffaa6e"), pattern = 0, tail = true},
	{key = "lilac", name = "Lilac Bun", body = Color("cdb9f3"), belly = Color("f8f2ff"), mark = Color("b79ce9"), rim = Color("714daf"), eye = Color("be96ff"), pattern = 3, tail = true},
	{key = "sky", name = "Cloudlet", body = Color("a9d6fa"), belly = Color("f6fbff"), mark = Color("ffffff"), rim = Color("4180ba"), eye = Color("6ebeff"), pattern = 11, tail = true},
	{key = "butter", name = "Honeybee", glow = 0.3, body = Color("ffe08a"), belly = Color("fffbe2"), mark = Color("b57f55"), rim = Color("a87a2c"), eye = Color("ffc850"), pattern = 1, tail = true},
	{key = "rose", name = "Rosebud", body = Color("ffb5cb"), belly = Color("fff3f6"), mark = Color("fff0f5"), rim = Color("c23d69"), eye = Color("ff82aa"), pattern = 3, tail = true},
	{key = "rainbow", name = "Unicorn", body = Color("ffd3e2"), belly = Color("fffdf8"), mark = Color("ffffff"), rim = Color("c44b79"), eye = Color("8cdcff"), pattern = 4, tail = true},
	{key = "berry", name = "Strawberry", body = Color("ff8d9b"), belly = Color("ffe1dd"), mark = Color("fff0a6"), rim = Color("bf2b42"), eye = Color("ff7878"), pattern = 5, tail = true},
	{key = "cocoa", name = "Cocoa Bear", body = Color("cda58d"), belly = Color("fff0df"), mark = Color("a87a64"), rim = Color("845f52"), eye = Color("e6a06e"), pattern = 2, tail = true},
	{key = "galaxy", name = "Stargazer", glow = 0.45, body = Color("8d7ddb"), belly = Color("d9cbff"), mark = Color("fff6c8"), mark2 = Color("b08cf0"), rim = Color("514090"), eye = Color("9682ff"), pattern = 6, tail = true},
	{key = "bit", name = "8-Bit", glow = 0.4, body = Color("74de63"), light = Color("b9f58a"), dark = Color("3fb45a"), belly = Color("f3ffcf"), mark = Color("3fb45a"), rim = Color("1f5a3a"), pattern = 1, pixel = true, stat = "snacks", goal = 50},
	{key = "calico", name = "Calico", body = Color("fff3e6"), belly = Color("ffffff"), mark = Color("ffb877"), mark2 = Color("8d6f78"), rim = Color("b98a63"), eye = Color("8cdc82"), pattern = 8, stat = "pets", goal = 1000},
	{key = "axolotl", name = "Axolotl", body = Color("ffc2d4"), belly = Color("fff6f4"), mark = Color("ff9ab8"), rim = Color("c3436e"), eye = Color("ff82be"), pattern = 0, tail = true, stat = "bubbles", goal = 150},
	{key = "boba", name = "Milk Tea", body = Color("e6bd94"), belly = Color("fff3e2"), mark = Color("6d4a4a"), rim = Color("a06e47"), eye = Color("dc965a"), pattern = 7, stat = "snacks", goal = 400},
	{key = "arcade", name = "Arcade Cat", glow = 0.8, body = Color("ff66bd"), light = Color("ff9fe0"), dark = Color("c63bb0"), belly = Color("ffdcf6"), mark = Color("35e8ff"), rim = Color("371560"), pattern = 12, pixel = true, stat = "best_combo", goal = 40},
	{key = "ghost", name = "Boo", glow = 0.85, body = Color("eeeafd"), belly = Color("ffffff"), mark = Color("d6caff"), rim = Color("8a76cc"), eye = Color("b4a0ff"), pattern = 10, tail = true, stat = "butterflies", goal = 15},
	{key = "dragon", name = "Dragonling", body = Color("8fe0d2"), belly = Color("fff6d2"), mark = Color("ffe3a0"), rim = Color("48938a"), eye = Color("5ae6d2"), pattern = 9, tail = true, stat = "best_level", goal = 30},
	{key = "pocket", name = "Pocket '89", body = Color("97b84a"), light = Color("b7cf5f"), dark = Color("648c3c"), belly = Color("d6e383"), mark = Color("648c3c"), rim = Color("23402c"), pattern = 5, pixel = true, tones = [Color("23402c"), Color("648c3c"), Color("97b84a"), Color("d6e383")], stat = "visits", goal = 7},
	{key = "gold_dragon", name = "Golden Dragon", glow = 0.75, body = Color("ffc93c"), light = Color("fff3a8"), dark = Color("e08a1e"), belly = Color("fff4c9"), mark = Color("e8622c"), mark2 = Color("fff9d8"), rim = Color("a8561a"), eye = Color("ffb52e"), pattern = 13, tail = true, tail_size = 3.1, trail = "spark", code = "30b6c0b73c2ba3315aacbbb45710ee8d0fcf8c8b20856afc6b7318330f779ec1"},
	{key = "mermaid", name = "Mermaid", glow = 0.45, body = Color("8fe6de"), light = Color("e2fffa"), dark = Color("6d9fe0"), belly = Color("fff3fa"), mark = Color("c9a6f5"), mark2 = Color("ffb3dc"), rim = Color("4a7fb5"), eye = Color("5fe0e8"), pattern = 14, tail = true, tail_size = 3.3, trail = "bubble", code = "5d21fee14f6280b07639cb58f2635bae3c7759f1603fd3b4f7601c2ce88ce569"},
]

# --- Hats: some cost Shimmer Scales, the rest are earned by reaching a `goal` ------------
# Spending scales never lowers their bonus. Art is drawn in place on the head, so a new hat
# needs only its row here and its shape in tools/make_snek_art.py.

const FRIEND_AT := 3
const BEST_FRIEND_AT := 6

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
	{key = "clover", name = "Lucky Clover", stat = "butterflies", goal = 5},
	{key = "cake", name = "Birthday Cake", stat = "snacks", goal = 150},
	{key = "duck", name = "Rubber Ducky", stat = "critters_met", goal = 4},
	{key = "cowboy", name = "Yeehaw", stat = "best_level", goal = 12},
	{key = "headphones", name = "Kitty Beats", stat = "bubbles", goal = 60},
	{key = "shroom", name = "Toadstool", stat = "decor", goal = 40},
	{key = "teacup", name = "Tea Time", stat = "visits", goal = 3},
	{key = "beret", name = "Berry Beret", stat = "tasted", goal = 6},
	{key = "star", name = "Shooting Star", stat = "bubbles", goal = 400},
	{key = "moon", name = "Moon Pillow", stat = "wish_days", goal = 3},
	{key = "nightcap", name = "Nightcap", stat = "sheds", goal = 2},
	{key = "pal_ladybug", name = "Spotty Bow", stat = "ladybug", goal = BEST_FRIEND_AT},
	{key = "pal_snail", name = "Swirl Shell", stat = "snail", goal = BEST_FRIEND_AT},
	{key = "pal_hedgehog", name = "Acorn Cap", stat = "hedgehog", goal = BEST_FRIEND_AT},
	{key = "pal_frog", name = "Lily Pad", stat = "frog", goal = BEST_FRIEND_AT},
	{key = "pal_duck", name = "Sailor Cap", stat = "duck", goal = BEST_FRIEND_AT},
	{key = "pal_bunny", name = "Bunny Ears", stat = "bunny", goal = BEST_FRIEND_AT},
	{key = "pal_moth", name = "Moon Wings", stat = "moth", goal = BEST_FRIEND_AT},
	{key = "pal_bird", name = "Sky Feather", stat = "bird", goal = BEST_FRIEND_AT},
]

## What each `stat` counts, for the wardrobe: "12/50 snacks".
const STAT_WORDS := {
	pets = "pets", snacks = "snacks", bubbles = "bubbles", best_combo = "streak", butterflies = "butterflies",
	best_level = "level", visits = "presents", wish_days = "wish days", critters_met = "critters", decor = "home items", tasted = "flavors", sheds = "sheds",
	ladybug = "Greet Dot",
	snail = "Greet Miso",
	hedgehog = "Greet Bramble",
	frog = "Greet Pip",
	duck = "Greet Puddle",
	bunny = "Greet Clover",
	moth = "Greet Lumi",
	bird = "Greet Echo",
}

# --- Bubble time: a short, calm game with nothing to lose ---------------------------------
# Bubbles rise for a while and every pop plays the next note of a tune. A pop is worth a pet.

const BUBBLE_UNLOCK := 2  # best level
const BUBBLE_SECONDS := 26.0
const BUBBLE_REST := 150.0  # while the wand refills
const BUBBLE_GOLD_PETS := 8.0
const BUBBLE_FINISH_PETS := 10.0
const BUBBLE_FINISH_SECONDS := 45.0  # of idle income, for popping BUBBLE_FULL or more
const BUBBLE_FULL := 40
const BUBBLE_MOOD := 20.0
const BUBBLE_STREAK_GAP := 1.6  # seconds between pops that still count as one streak

# --- Rain: a shower passes over now and then ------------------------------------------------
# It changes no numbers. Critters marked `rain` like it and visit more often.

const RAIN_FIRST_MIN := 90.0  # after starting the game
const RAIN_FIRST_MAX := 240.0
const RAIN_MIN_GAP := 240.0
const RAIN_MAX_GAP := 540.0
const RAIN_MIN_SECONDS := 45.0
const RAIN_MAX_SECONDS := 80.0
const RAIN_VISITS := 4  # how many times likelier a rain lover is in the rain

# Tasty! The first Warm Rock of a run always gets one; these are the surprise ones.
const TASTY_BOOP := 0.06
const TASTY_GOLDEN := 0.12
const TASTY_BUTTERFLY := 0.12
const TASTY_REST := 75.0  # a joke told twice in a row is half as funny

# --- Visiting critters: decor invites them, tapping them gives a gift -------------

const CRITTER_MIN_GAP := 55.0
const CRITTER_MAX_GAP := 130.0
const CRITTER_STAY := 26.0
const CRITTER_GIFT_SECONDS := 60.0
const CRITTER_MOOD := 12.0

const CRITTERS: Array[Dictionary] = [
	{key = "ladybug", friend_name = "Dot", routine = "We scatter fern leaves together.", name = "Ladybug", needs = "fern", count = 3, size = 30.0, night = false, blurb = "Counts her spots twice."},
	{key = "snail", friend_name = "Miso", routine = "We leave a trail of silver sparkles.", name = "Snail", needs = "pebble", count = 5, size = 42.0, night = false, rain = true, blurb = "Arrived right on time."},
	{key = "hedgehog", friend_name = "Bramble", routine = "We curl up for a tiny nap.", name = "Hedgehog", needs = "mush", count = 3, size = 48.0, night = false, blurb = "Soft on the inside."},
	{key = "frog", friend_name = "Pip", routine = "We make ripples with a big hop.", name = "Frog", needs = "pond", count = 1, size = 42.0, night = false, rain = true, blurb = "Reviews puddles."},
	{key = "duck", friend_name = "Puddle", routine = "We blow bubbles together.", name = "Duckling", needs = "pond", count = 5, size = 44.0, night = false, rain = true, blurb = "Lost, but having fun."},
	{key = "bunny", friend_name = "Clover", routine = "We bounce and shake down petals.", name = "Bunny", needs = "house", count = 1, size = 50.0, night = false, blurb = "Here about the garden."},
	{key = "moth", friend_name = "Lumi", routine = "We light up the garden together.", name = "Luna Moth", needs = "lantern", count = 1, size = 46.0, night = true, blurb = "Usually visits after dark."},
	{key = "bird", friend_name = "Echo", routine = "We trade a little song.", name = "Bluebird", needs = "tree", count = 1, size = 40.0, night = false, blurb = "Knows one good song."},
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
	{key = "bub1", name = "Bubble Buddy", stat = "bubbles", goal = 25, blurb = "Pop 25 bubbles"},
	{key = "bub2", name = "Maestro", stat = "best_combo", goal = 25, blurb = "Pop 25 bubbles in a row"},
	{key = "shed1", name = "Fresh Start", stat = "sheds", goal = 1, blurb = "Shed for the first time"},
	{key = "shed2", name = "New Snek, Who Dis", stat = "sheds", goal = 9, blurb = "Reveal every shed skin"},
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
