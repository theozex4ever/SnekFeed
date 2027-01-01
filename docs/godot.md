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
  scripts/web_page.gd    the browser side: saving when hidden, copying and typing on phones
  web/shell.html         the page around the web build: loading screen, typing sheet, lost graphics
  scripts/save_store.gd  saves, recovery, import from the Python game, backup codes
  scripts/title.gd       opening meadow and entry into the garden
  scripts/game.gd        main loop that wires everything together
  scripts/garden_life.gd quiet encounters with visitors, weather and furniture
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

Choose **Meet Snek** on the title screen, or **Continue** if you have a save. You can also press
Enter or Space. Pet Snek on the title screen for a smile. Hearts start counting in the garden.
Short speech bubbles introduce petting, Feed and Home as you play. They fade on their own and
let taps through.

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

## Daily Wishes

At level 2, tap Snek’s portrait or the gear and choose **Daily Wishes**. Progress counts
automatically, even before you open the list. Tap a wish’s counter to jump to its activity.
Each day brings three choices. One involves pets or nose boops, one involves Firefly Trail,
and the third asks for snacks, bubbles or a bath. The first two are always free to do.

Grant any two to receive hearts worth a minute of passive income plus 12 pets. The third
is optional. Complete two wishes on three separate days to earn the **Moon Pillow** hat
in Style. The days can be as far apart as you like. Wishes refresh at local midnight and
survive shedding. The daily present and Snek’s occasional snack cravings still work separately.

## Getting to know Snek

Open **My Snek** from the portrait to see up to two personality traits. Snek remembers recent
activities across visits and sheds. Older saves start with a clean slate. Time away never
erases a habit, and personality has no effect on income, growth or rewards.

| Trait | What encourages it | What Snek might do |
|---|---|---|
| Cuddly | Pet or stroke Snek | Follow your pointer or return to your last touch with heart eyes |
| Mischievous | Boop the nose | Dart sideways and stick out their tongue |
| Foodie | Order snacks yourself | Dream of the most eaten unlocked snack and show heart eyes after eating it |
| Curious | Greet visitors or catch butterflies | Investigate a visitor or nearby decoration |
| Playful | Pop bubbles or open all three Firefly Trail flowers | Chase their own tail |
| Sleepyhead | Finish baths | Take a short nap, preferably by a Warm Rock |

Even a new Snek can surprise you. These moments happen during quiet garden time. A pet,
snack order or activity interrupts them. Only a snack bubble **with a heart** is a wish
that grants extra growth.

## Visitor friendships

Tap a visitor to learn their name and greet them once per visit. Open **Menu → Journal →
Critters** to see who you’ve met, how close you are, and which decorations attract the
others. Each of the eight visitors remembers their own greetings, including those from
older saves. Friendships survive shedding and never fade while you’re away.

- **3 greetings** make a friend. They come over to Snek and stay longer after a greeting.
  Give them a quiet moment together to see their routine. Bramble naps with Snek,
  Pip splashes and Clover sends pink petals flying.
- **6 greetings** make a best friend. They give Snek a keepsake to wear under **Style →
  Hats**. Try wearing it when you greet them again.

Once a day, choose **Invite** on a friend’s card to bring them over, even after shedding
or during daylight for Lumi. Wait for any current visitor to leave first. The invitation
is shared across all friends and counts when you greet your guest. If you miss them,
you can try again. It refreshes at local midnight. Regular visits still follow the usual
decoration and time-of-day rules and don’t use the invitation.

## Garden stories

Open **Menu → Journal → Stories** for eight little memories told in Snek’s own words.
Undiscovered stories have hints. Snek can catch a raindrop, answer a visitor, or shake
petals from a Blossom Tree. Come back after more than a minute away for a special hello.
Leave a little quiet time between activities so Snek can explore.

Snek favors new discoveries and places that suit their personality. Only furniture out
in the garden counts. Some moments depend on daylight or darkness. Visitors and
butterflies wait during menus, arranging, baths and games. You can still tap a visitor
for their gift after a duet.

The first discovery saves immediately. Repeat visits add to a story’s count, and stories
survive shedding. There are no deadlines, income bonuses or penalties for interruptions.

## Caring for Snek

![The same terrarium at home, in Bubble time, on the Firefly Trail and at bath time](images/virtual-pet.webp)

The pink bar beside the portrait shows Mood. Tap the portrait for the exact heart multiplier.

- Each meal adds 12 dirt. After three meals, tap the little sparkly poo for 12 Mood. Only one can wait
  at a time. No mess accumulates while you are away.
- Open Care → Bath time to set the tub in the garden. Drag the sponge back and forth along Snek.
  When the first bar fills, sweep the shower over the foam to rinse it off. A finished bath gives
  half the accumulated dirt as Mood, up to 24. Leaving early is fine.
- Snacks give one Mood up to 50. Wishes still give extra growth. Pets, visitors, play and care can lift
  Mood to 100, where hearts earn the full 1.5× bonus.

## Save recovery in Godot

The game continues from `user://save.json`. Each successful checkpoint also attempts an atomic
spare copy at `user://save.json.backup`, which can restore a missing or malformed main file.
Recovery preserves malformed files first and protects saves from newer versions.
If both are absent, the game tries the experimental save (`user://pet-experiment.json` and its spare),
then the older Python save. It copies usable progress into `save.json` and leaves the source files
intact. Use a backup code in Settings to move a garden between devices or browser sites.

Version 2 saves and backup codes carry paid snacks awaiting meal credit. They drop again on load,
including a partly eaten snack, with no extra charge. Older saves default to an empty queue.
Free butterfly feasts are session-only.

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

1. Run `tools/build_itch.sh`. Create a project, set *Kind of project* to **HTML**, and upload
   `godot/build/snekfeed-web.zip`. To update a published game, replace the file in the same project: saves stay.
2. Tick *This file will be played in the browser*. Viewport 1280 x 720, tick *Mobile friendly* with orientation
   *Any*, and *Fullscreen button*. SharedArrayBuffer is not needed: the web build is single-threaded.
3. Add the desktop zips as downloads. They are not signed by Microsoft, so Windows warns on first launch.
4. Text, cover and screenshots are in `godot/store/`.
5. Keep the page as a draft, play it on a real phone in Chrome and Safari with sound on, then publish.

### Google Play (second)

1. The upload key lives outside the repository, in `~/Android/keys`, with its password beside it. Back that
   folder up: every later upload must be signed with the same key. To make one on a new machine:

   ```sh
   keytool -genkeypair -keystore snekfeed-upload.keystore -storetype PKCS12 -alias snekfeed -keyalg RSA -keysize 4096 -validity 10000
   ```

   Use the same password for the store and the key, and save it as `snekfeed-upload.password`. The script also
   wants a throwaway debug key there, `unused-debug.keystore`, alias `androiddebugkey`, password `android`.
2. Raise `version/code` by one in both Android presets (not for the first upload), then run
   `tools/build_android.sh`. It needs Java 17 and the Android SDK (`platform-tools`, `platforms;android-36`,
   `build-tools;36.1.0`). It writes to `godot/build/android`:
   - `SnekFeed.aab` is the file Google Play takes. Play has refused APKs for new apps since August 2021.
   - `SnekFeed.apk` is the same game, to install straight onto a phone.

   The workflow can build the bundle too, once it has the secrets `ANDROID_RELEASE_KEYSTORE_BASE64`
   (`base64 -w0 snekfeed-upload.keystore`), `ANDROID_RELEASE_KEY_ALIAS` and `ANDROID_RELEASE_KEY_PASSWORD`.
3. In Play Console, create the app, upload the bundle to a closed test, and fill in the forms using
   `godot/store/google-play.md`.
4. Personal developer accounts created after 13 November 2023 need 12 testers opted in for 14 days in a row
   before production opens ([Google's rule](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)).

The workflow's tester APK is signed with the same key as the Python game's debug APK, so it installs over it and brings
that Snek along. The Play version uses another key, so moving from any APK to Play means uninstalling:
copy the backup code from Settings first.
