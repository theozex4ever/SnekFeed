# Snek Feed in Godot

`godot/` holds version 2 of the game, made with Godot 4.8 (GDScript, Compatibility renderer). It runs in a
browser, on Linux and Windows, and on Android in either orientation. The Python game in `snekfeed/`
stays as the reference for the original rules.

## Everyday commands

Run these from the repository root with Godot 4.8 on your path.

```sh
godot --path godot                                          # play
SNEKFEED_DEBUG=1 godot --path godot                         # play with cheat keys
godot --headless --path godot --import                      # once after cloning, and after adding art
godot --headless --path godot -s res://tests/run.gd         # tests, fails on script errors too
mkdir -p godot/build/web
godot --headless --path godot --export-release Web build/web/index.html
python -m http.server -d godot/build/web                    # then open http://localhost:8000
```

Cheat keys: `H` hearts, `L` level up, `B` butterfly, `C` critter, `N` move the clock forward, `R` rain, `T` tasty.
The other presets are `Linux`, `Windows`, `Android` and `Android Play`.

A few "leaked at exit" lines after the tests are the music player being released on Godot's audio thread.
They appear only while quitting and do not affect the result.

## Layout

```
godot/
  scripts/data.gd        every balance table: start here
  scripts/game_state.gd  economy, shedding, collection, wishes and presents (no nodes)
  scripts/feeding.gd     snack lifecycle (no nodes)
  scripts/save_store.gd  saves, recovery, import from the Python game, backup codes
  scripts/game.gd        main loop that wires everything together
  scripts/garden.gd      the home: decor, sky, critters, present
  scripts/plot.gd        terrarium sizes and where every home piece stands (no nodes)
  scripts/arranger.gd    dragging home pieces around
  scripts/weather.gd     rain and the rainbow after it
  scripts/snek.gd        movement, moods and the body
  scripts/snek_face.gd   head, expressions and hats, for soft and pixel skins
  scripts/bubbles.gd     bubble time
  scripts/firefly_trail.gd   drawing, lights and flower progress
  scripts/play_scenery.gd   terrarium lighting for play and bath time
  scripts/game_ui.gd     HUD, shop, dialogs
  art/                   SVG sources, edited directly except heads, face, tails and hats (see below)
  tests/                 rules, saves and whole-game tests
  store/                 icons, banners, screenshots and store text; never bundled into the game
```

## What must stay true

- **The old rules still hold.** `tests/golden.json` records the Python rules playing random sessions, and the
  port replays them. Regenerate it with `python tools/make_godot_golden.py` only when a rule changes on purpose.
- **Pacing.** `test_rules.gd` simulates an attentive player through every shed. One more shed should never take
  absurdly long; the simulation prints minutes per shed.
- **Saves.** Version 2 lives in `user://save.json`. When it does not exist, the game imports the Python game's
  save and leaves the old file alone. The rules in [save-recovery.md](save-recovery.md) still apply.
- **Android version code.** It starts at 200000000 because the Python APKs already use large codes, and Android
  refuses to go backwards. Raise it by one for every upload, in both Android presets.

- **Places.** Until a player moves something, pieces spread out evenly by themselves. From the first move on, the
  save keeps every piece as an offset from the middle of the garden, so growth only adds land around them.

## Tuning the terrarium, the rain and Tasty

All of it is in `data.gd`.

- **Size:** `PLOTS` lists how many home items each size needs and its area, where 1.0 is the old fixed garden.
  A bigger garden zooms the camera out, so areas far above 1.8 make Snek hard to see on a phone.
- **Rain:** the `RAIN_` constants set the first shower, the gaps, how long it lasts and how much likelier
  rain-loving critters (`rain = true`) are. Rain changes no income.
- **Tasty!:** the first Warm Rock of a run always triggers it. The `TASTY_` constants set the chance on boops,
  golden bubbles and butterflies, and the rest between two of them.

The Tasty! pop-up pairs a short chirp with the word on screen. To replace Snek's face, save a square transparent
PNG at the original path `godot/art/toasty.png` and run the import. Edit `tasty()` in `tools/make_godot_audio.py`
to change the chirp.

## Playing in the garden

Tap the portrait or hearts for growth, tummy, mood and income. The portrait wears your chosen
skin and hat. The gear opens My Snek, Journal, Settings and the color switch. Dark mode is saved
separately from progress and leaves the garden’s day and night cycle unchanged.

Use the five shortcuts along the bottom to switch pages. Tap outside, press Back or swipe the title
down (right in landscape) to return to the garden. The camera stays put.

- Feed opens the pantry. Choose one, five or Max. The price covers what fits in the tummy, on the
  ground and in your budget. The tummy bar includes snacks on the way.
- In Home, choose Arrange. Drop a piece on the basket to store it or tap the basket to bring pieces back.
- Play opens Bubble time and Firefly Trail in your terrarium. The same lawn and decorations
  take on pastel colors for bubbles and violet twilight for fireflies. Tap Done to restore the
  current time of day and weather.
  - In Bubble time, swipe to blow smiling bubbles for Snek to chase. Tap or sweep through bubbles
    to pop them. A swipe borrows up to five upcoming bubbles. Automatic bubbles still rise while
    you rest. Reach 40 pops together for the full end bonus. The shortcut beside the gear
    starts Bubble time directly from level 2.
  - In Firefly Trail, draw through the buds and lift your finger. Snek follows the lights in order.
    A bud opens when Snek visits it. Use as many paths as you like. After all three bloom, the
    next stroke starts a fresh set. Every completed trail still lifts mood, even if it misses the buds.
- Care shows mood, cleanliness, the bath and upgrades. Tidy up appears when there’s a mess.
- Style opens the wardrobe with separate Skins, Hats and Shed tabs. Tap a worn hat to remove it.

## Virtual pet experiment

![The same terrarium at home, in Bubble time, on the Firefly Trail and at bath time](images/virtual-pet.webp)

The experiment starts a separate garden in `user://pet-experiment.json`. It leaves `user://save.json`
untouched and skips automatic imports from the Python game. Import a backup code in Settings to try
a copy of an existing garden. The pink bar beside the portrait
shows Mood. Tap the portrait for the exact heart multiplier.

- Each meal adds 12 dirt. After three meals, tap the little sparkly poo for 12 Mood. Only one can wait
  at a time. No mess accumulates while you are away.
- Open Care → Bath time to set the tub in the garden. Drag the sponge back and forth along Snek.
  When the first bar fills, sweep the shower over the foam to rinse it off. A finished bath gives
  half the accumulated dirt as Mood, up to 24. Leaving early is fine.
- Snacks give one Mood up to 50. Wishes still give extra growth. Pets, visitors, play and care can lift
  Mood to 100, where hearts earn the full 1.5× bonus.

## Save recovery in Godot

Each successful checkpoint also attempts an atomic spare copy next to the active save.
The experiment uses `user://pet-experiment.json.backup`. The regular game uses `user://save.json.backup`.
When the main file is missing or malformed, the game can restore this copy. It preserves malformed files
first and protects newer versions. Version 2 saves and backup codes now carry paid snacks awaiting credit.
They drop again on load, including a partly eaten snack, with no extra charge. Older saves default to an
empty queue. Free butterfly feasts are session-only.

## Regenerating files

```sh
python tools/make_godot_audio.py                                          # music and sounds, needs ffmpeg and numpy
python tools/make_snek_art.py                                             # Snek's heads, faces, tails and hats
godot --path godot -s res://tests/store_art.gd                            # icons, splash, banners, README banner
godot --path godot -s res://tests/shots.gd -- /tmp/shots                  # staged screenshots
godot --path godot -s res://tests/shots.gd -- /tmp/shots day bubbles     # only these scenes
```

`store_art.gd` and `shots.gd` need a real display, not `--headless`.

`store_art.gd` also draws the README banner. The README's screenshots are the `readme_*` scenes in `shots.gd`, copied to
`docs/images/` without the prefix. All of these show only Sprout, the first skin, so that nobody is spoiled.

## Adding a hat or a skin

- **Hat:** draw it in `hats()` in `tools/make_snek_art.py`, on the shared head canvas, so it needs no placement
  code. Then add a row to `HATS` in `data.gd` with either a `cost` in scales or a `stat` and `goal` to earn it.
  Pixel skins turn the same art into pixels on their own.
- **Soft skin:** draw `<key>`, and if it has them `<key>_back` and `<key>_top`, in `heads()`, then add a row to
  `SKINS`. The first `SHED_SKINS` rows are the shed rewards; everything after them needs a `stat` and `goal`, or
  a `code` (below).
- **Pixel skin:** copy a file in `godot/art/heads/pixel/src/` and repaint it in Aseprite. Each frame is one tagged
  part, in the order of `SnekFace.FRAMES`. Export with
  `aseprite -b src/<key>.aseprite --sheet <key>.png --sheet-type horizontal` from `godot/art/heads/pixel/`.

- **Gift skin:** give the row a `code` instead of a goal. It stays out of the wardrobe until the player enters the
  matching gift code in Settings. This repository is public, so store only the hash:
  `printf GOLDXXXXXXXX | sha256sum`, with the code in capitals and without dashes or spaces. Codes are checked on
  the device, so anyone who knows one can use it.

Earned rewards read statistics the save already holds, so new ones need no save changes and older players receive
theirs at once.

## Releasing

The **Godot release builds** workflow (run it by hand, or push a `godot-v*` tag) builds everything and stores
the results as artifacts. It publishes nothing. Before a release, raise the version in `project.godot` and
`export_presets.cfg`.

### itch.io (first)

1. Create a project, set *Kind of project* to **HTML**, and upload `snekfeed-web.zip`.
2. Tick *This file will be played in the browser*. Viewport 1280 x 720, tick *Mobile friendly* with orientation
   *Any*, and *Fullscreen button*. SharedArrayBuffer is not needed: the web build is single-threaded.
3. Add the desktop zips as downloads. They are not signed by Microsoft, so Windows warns on first launch.
4. Text, cover and screenshots are in `godot/store/`.
5. Keep the page as a draft, play it on a real phone in Chrome and Safari with sound on, then publish.

### Google Play (second)

1. Create the upload key once and back it up somewhere safe:

   ```sh
   keytool -genkeypair -keystore release.keystore -alias snekfeed -keyalg RSA -keysize 4096 -validity 10000
   ```

   Use the same password for the store and the key.
2. Add the repository secrets `ANDROID_RELEASE_KEYSTORE_BASE64` (`base64 -w0 release.keystore`),
   `ANDROID_RELEASE_KEY_ALIAS` and `ANDROID_RELEASE_KEY_PASSWORD`. The workflow then also builds
   `SnekFeed.aab`. Until those exist it builds only the tester APK.
3. In Play Console, create the app, upload the bundle to a closed test, and fill in the forms using
   `godot/store/google-play.md`.
4. Personal developer accounts created after 13 November 2023 need 12 testers opted in for 14 days in a row
   before production opens ([Google's rule](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)).

The tester APK is signed with the same key as the Python game's debug APK, so it installs over it and brings
that Snek along. The Play version uses another key, so moving from the tester APK to Play means uninstalling:
copy the backup code from Settings first.
