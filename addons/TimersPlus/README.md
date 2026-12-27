# TimersPlus

Buff, recast, target debuff and party buff timers for Windower 4: a Lua replacement for the Timers plugin that you can set up with the mouse.

**Author:** Draylo
**Commands:** `//tmr` or `//timersplus`

![TimersPlus](../../previews/timersplus_preview.gif)

## With BuffBar

TimersPlus goes well with [BuffBar](../BuffBar), which shows your status icons bigger, with the important ones big. BuffBar is your icons; TimersPlus is everything else: recasts, debuffs on your target, party buffs, shadow counts and buff strengths. If you use BuffBar, turn off the game's own status timers (**Config > Misc. 3 > Timer Display: Off**).

TimersPlus never uses a see-through status icon file (BuffBar's HideStatus pack, for example) for its icons: it skips it and uses the next one (another XIPivot pack, XivParty's icons, or the game's).

## What it shows

| Kind | What it times |
|---|---|
| **Buffs** | Your own buffs, with the game's own end times. Timers made with `timers create` (GearSwap) show here too. |
| **Party** | What you cast on other people: songs, Haste, Refresh, Phalanx, Entrust Indi... A spell that lands on several people is one line, e.g. `Victory March (x5)`. Corsair rolls show their number (and follow Double-Up). A Geo- luopan shows until it's gone. |
| **Target** | Debuffs on your current target: spells (every mob of an AoE like Dream Flower), blue magic, Dancer steps (Daze level), weapon skills (Armor Break...), job abilities (Angon...), and added effects. Yours and your pet's are bright; other players', trusts' and their pets' are greyed. They go when they wear off, the mob dies or the time is up. |
| **Recasts** | Spell and job ability recasts. |

## Setting it up

* **`//tmr setup`** (or just `//tmr`) opens the settings window. It has four tabs:
  * **Look:** theme, size, width, opacity, bars, icons, and which way the main panel grows.
  * **Boxes:** for each kind of timer, where it goes, its direction, how many are shown and the sorting. Click a name for that box's own theme, size and layout.
  * **Options:** switches for what is shown, alerts and game menus. Point at one and it's explained at the bottom.
  * **Lists:** hidden timers or your whitelist, missing buffs, READY alerts and shared timers. Click a name to take it off.
* **Skins** (1.8.0): how the timers are built up, apart from the colours, so each one works with every theme. Pick one under
  *Skin* in the Look tab (each has a small picture), or `//tmr skin <name>`. An own box can have a skin of its own
  (Boxes tab, or `//tmr skin <name> <box>`).
  * **Panel**: one background round everything, as before. **Cards**: each timer on its own small card.
  * **Original**: the old Timers plugin's look. No background, a tall icon, and the name and time over a bar that goes green,
    orange and red with the plugin's own colours (recasts fill up, the rest runs down). **Original Dark** adds a see-through plate.
  * **No background:** Floating, Words Only, Ribbon, Glossy, Pill, Fade, Candy, Blocks, Neon, Gauge, Twin.
  * **Icons** and **Icon Cards**: only the icon and its time. Point at one for its name. Good with Direction: Right.
* **Bar colours:** per kind, the theme's, or **By Time** (green, orange, red by the time left), with any skin.
* **Drag** any panel or box to move it, any time (no setup mode). **Ctrl + mouse wheel** over it resizes it. The settings window drags and resizes the same way.
* **Right-click** a timer to hide it (bring it back from the Hidden list in the window).
* Each kind of timer goes in the **main panel**, in an **own box** (moved and sized on its own), or is **hidden**. The `^` buttons change their order in the panel.
* Bars: **under** the names, **full** (behind the row), or **none**. Colours per kind or from the theme.
* **Songs on you are named by the song**: two Marches show as `Honor March` and `Victory March`, minuets as `Valor Minuet V`, each with its own time. Each song that lands on you is remembered, and the oldest is paired with the one that ends first.
* **Buff sources** (on by default): a buff on you shows what gave it when that has a different name, e.g. `Blink (Occultation)`, `Colure Active (Indi-Fury)`, `Haste (Haste II)`. Taken from the spell or item that landed it on you, yours or someone else's.
* **Songs/rolls together** (on by default): your songs stay together in the list, and your rolls together, in Buffs and Party. Each bunch sits where its first one would be in the sort order.
* Timers turn orange near the end (red under 3s) and their bar blinks; the warning time is adjustable.
* **Direction:** boxes can grow down, up, right, left or diagonally (down right, down left, up right, up left), each box its own way or the same as the main panel. The corner it starts from stays where you put it. *Timers per column / line* starts a new column or line after that many; *Step to the side* is how far each timer moves over on a diagonal.

## Alerts and extras (1.1)

* **Menu recasts**: while a game menu is open (magic, abilities...), a small box lists what's on recast with its MP cost and `Next 0:12`, and goes away when the menu closes. It opens with any game menu out of battle; in battle the game keeps its command menu open the whole time, so there it shows when you press Enter to go into Magic/Abilities (or Ctrl+M/J/W/B) and hides when you cast, press Esc or the menu closes (Windower can't tell which menu is open); *Menu box: Ctrl+M/J/W/B only* limits it to menus opened with the game's shortcuts Ctrl+M (magic), Ctrl+J (job abilities), Ctrl+W (weapon skills) or Ctrl+B (pet commands). Windower can't tell which spell the menu cursor is on, so it lists them all. It's an own box by default (drag it next to your menus); `//tmr menu hide` turns it off.
* **Sleeping mobs** (off by default: set it to Panel or Own box in the window, or `//tmr sleep panel`): every mob you or your party put to sleep, with its time left, not just your target. When one wakes early it shows **AWAKE** in red and you get a chat line (*Sleep wake-up warning*).
* **Immunities**: when a debuff spell gets "no effect" on a mob that didn't already have it, that mob type is remembered as immune and its target box shows `Immune: Sleep, Silence`. If the debuff lands on that mob type later, it's forgotten again. `//tmr immune` lists them, `//tmr immune clear [mob]` forgets.
* **Missing buffs**: Shift + right-click a buff (or `//tmr want <buff>`) and it shows in red as *missing* whenever it's not on, per job. *Missing only in battle* limits it to when you're engaged.
* **READY alerts**: Shift + right-click a recast (or `//tmr ready <name>`) and it shows a blinking **READY** line when it comes back (*READY in chat too* adds a chat line).
* **Other characters' timers**: Ctrl + right-click a timer (or `//tmr share <name>`) on one character and the others show it in an *Other characters* box. Each game window sends its own over Windower's messages between windows; no shared files.
* **Debuff names say what they do**: `Sluggish Daze 3 (Def. Down)`, `Water Bomb (Silence)`, `Dia III (Def. Down, DoT)`. Dazes go to level 10; each step adds 30s up to 2 minutes.
* **Debuff icons** come from XivParty (switchable), buffs from your chosen icon set.
* **Opacity**: overall and background, in the window or `//tmr opacity <10-100> [background 0-100]`.
* **Hide clutter**: Atma, Ensphere, Signet, Sanction, Sigil, Ionis, Voidwatcher, Reive Mark, Level Restriction and similar are hidden (on by default; `//tmr clutter off`).
* **A theme per box**: each own box can have its own theme (window: *Box themes*, or `//tmr theme <name>|main <box>`).
* Debuffs from your party and alliance (your other characters, trusts, pets) show in the normal colour; other players' are grey (*Grey party's debuffs* greys your party's too).

## Durations

Your buffs use the game's real times. Party buffs and target debuffs start from the game data's base time, and then:

* **Learned:** when a song, buff or debuff wears off, how long it really lasted is remembered for next time (so song and gear bonuses are picked up on their own). Turn this off with *Learn durations* in the window.
* **On others:** the game only sends real end times for buffs on you. So what you cast on others (Regen V, songs...) uses how long your own cast lasted when it landed on you (gear and job points in); until it has seen that once, its base time plus your duration gear.
* **Stratagems:** shown as charges used and left ("Stratagems: 2 Used, 3 Left"), counting down to the next charge, by your Scholar level (main or sub) and the 550 job points gift.
* **Blue magic:** the game data has no durations for most blue magic, so TimersPlus starts from rough base times for the debuffs it lands (Sheep Song, Frightful Roar, Filamented Hold, Bad Breath, Sweeping Gouge...; anything not listed gets 60s). Debuffs from added effects count too, and a spell that lands several (Bad Breath) shows each one. These get corrected by learning the first time they wear off.
* **Your own:** `//tmr dur Victory March 240` sets it yourself; `//tmr dur Victory March reset` forgets it; `//tmr dur` lists them.

## Stoneskin strength (1.3.1)

Your Stoneskin shows how strong it was when it landed, like "Stoneskin (380)". The game never says, so TimersPlus
works it out from your MND and Enhancing Magic skill in the gear you cast it in (capped at 350), plus your
"Stoneskin"+ gear on top (augments count). There's no countdown: hits Stoneskin absorbs show as 0 damage, so the
game gives no way to know how much is left.
`//tmr ss` shows what the last one was worked out from; `//tmr ss watch` reports each cast and when it wears off.

## Shadows and buff strength (1.3.4)

Shadow spells you cast on yourself show how many shadows are left, like "Occultation (11)" or "Utsusemi: Ni (4)",
going down by one each time the log says a shadow absorbed a hit:
* **Occultation:** Floor(Blue Magic skill / 50), with the skill you're wearing when it lands.
* **Zephyr Mantle:** 4. **Blink:** 2.
* **Utsusemi:** Ichi 3, Ni 3 (4 with NIN main), San 5, +1 for each piece of "Utsusemi" shadow gear. Copy Image's
  own icon count (1, 2, 3, 4+) also corrects it.

Some buffs show their strength when they landed (no countdown, the game doesn't report their use):
* **Phalanx** (your own cast): damage cut per hit, from Enhancing Magic skill (cap 35) plus "Phalanx"+ gear.
* **Aquaveil** (your own cast): interruptions blocked: 1, 2 above 300 skill, 3 above 500, plus "Aquaveil"+ gear.
* **Elemental Barspells** (your own cast): 40 + Floor(skill / 5) resistance, cap 150 (gear and merits not counted).
* **Blue Magic** (your own cast): Magic Barrier = your Blue Magic skill in magic damage absorbed; Diamondhide =
  (skill / 3) x 2, skill capped at 500; Metallic Body = skill x 0.375 + 12.5; Carcharian Verve's Aquaveil = 10;
  Barrier Tusk = -15% damage taken.
* **Fixed by tier** (whoever cast it): Protect/Protectra I-V +20/+50/+90/+140/+220 defense; Shell/Shellra I-V
  -11/-16/-22/-26/-29% magic damage taken; Haste 15%, Haste II 30%, Erratic Flutter 30%, Refueling 10%,
  Animating Wail 15%, Mighty Guard 15% magic haste.
* **From your skill or INT** (your own cast): Temper (Double Attack %), Temper II (Triple Attack %), Enspells I and II
  (base damage), Gain- and Boost- spells (+5 to +25), Blaze/Ice/Shock Spikes (base damage from INT).
* **More Blue Magic:** Cocoon +50% DEF, Harden Shell +100% DEF, Reactor Cool +12% DEF, Nat. Meditation +20% ATT,
  Pyric Bulwark 1 hit; Saline Coat +50 Magic Defense Bonus counting down 50, 37, 27, 20, 15, 11, 8 (approximate,
  shown with ~, since the timing of the steps isn't known exactly).
* **Whitelist mode** (`//tmr list white`, or "Only my whitelist" in the settings window): only the timers on your
  list show, everything else is left out. Add and remove with `//tmr add <name>` / `//tmr remove <name>`, or open
  `//tmr setup`: while it's open every timer shows, the ones not on your list greyed out, and right-clicking one adds
  it or takes it off. `//tmr list black` goes back to the usual way (everything except what you've hidden). The two
  lists are kept apart, so switching doesn't lose either one.
* **Details on hover** (on by default): point at a timer and a small box beside the panel shows its full name, time
  left, every effect, and how the value was worked out (skill, gear counted...). The second line is cut short with ".."
  when it doesn't fit, and the hover box has the rest. Switch: "Details on hover" in the settings, or `//tmr hover on|off`.
  Mouse moves are only looked at while it's on, and the box only redraws when you point at a different timer.
* **A list for one box** (1.9.0): on the Lists page, pick a box (Buffs On You, Recasts...) instead of All Boxes, then
  **Own: All But Hidden** or **Own: Only Whitelist**. That box then goes by its own list and the other boxes keep the
  main ones; **Same As All Boxes** puts it back. A double right-click on a timer adds it to (or hides it from) the list of
  the box it's in. Example: only the missing buffs you pick in "Buffs on you", everything else untouched.
* **Hiding takes a double right-click** (one right-click can happen by mistake); the same goes for adding or taking
  a timer off your whitelist. Shift and Ctrl + right-click stay single clicks.
* **Every value says what it is:** "+220 DEF", "-29% MDT", "30% haste", "-61 dmg/hit", "11 MP/tick", "+150 resist"...
  Mighty Guard shows all four of its effects: +25% DEF, +15 MDB, 30 HP/tick and 15% haste.
* **Coming from the Timers plugin?** `//tmr import` (or "Import from the Timers plugin" in the settings window) reads
  `plugins/settings/timers.xml` and brings its list over: whitelist or blacklist mode, and every name in its four
  filters (AbilityRecastFilter, AbilityBuffFilter, SpellRecastFilter, SpellBuffFilter), `*` wildcards included.
  Older files with buffList/recastList numbers work too. Your own file somewhere else: `//tmr import <full path>`.
  Several names at once: `//tmr add Haste|Refresh|*Spikes`.
* **Values on a second line** (on by default): buff values like Phalanx "-61 dmg", Refresh "11/t" or
  Victory March "22.3%" go on a small line of their own under the buff, so the buff name is no longer cut short.
  Turn it off with "Values on a second line" in the settings window or `//tmr lines off` to have them after the name again.
* **Warm-Up and Amplification** show a value on each of their two buffs: Accuracy Boost +10 ACC and Evasion Boost
  +10 EVA, Magic Atk. Boost +10 MAB and Magic Def. Boost +10 MDB.
* **Refresh/Regen gear** is counted for Battery Charge and Regeneration too, worded "potency +N" or "effect +N".
* **Still more Blue Magic:** Triumphant Roar +15% ATT, Warm-Up +10 ACC/EVA, Memento Mori +20 MAB, Feather Barrier +25 EVA,
  Orcish Counterstance ~+10% counter, Plasma Charge (as Shock Spikes), Fantod (stacks per cast up to +29.7% ATT +20 MAB).
* **BRD songs** (Marches, Minuets, Madrigals, Minnes, Ballads, Paeons): worked out in the Bard's window from capped
  skill plus "All songs" / "<song>" gear (+10% per point; Ballad and Paeon +1 per point), merits and job points not
  counted, and sent to your other windows, so each song row shows its value, like "Victory March (22.3%)".
* **GEO** (Indi- and Geo- buffs): worked out in the Geomancer's window from combined Geomancy + Handbell skill and the
  best Geomancy+ piece, and sent to your other windows.
* **Your characters' buffs on each other:** when one of your characters casts Refresh, Regen and the like on another,
  the caster's window sends the value with its own gear counted, instead of the base.
* **Phantom Roll:** the number rolled, from the roll itself, updated by Double-Up.
* **Refresh, Refresh II, III, Battery Charge:** 3, 6, 9, 3 MP per tick. **Regen I-V, Regeneration:** 5, 12, 20,
  30, 40, 25 HP per tick. Your own casts add "Refresh potency" / "Regen potency" gear; from someone else it shows
  the base, since their gear can't be seen. Merits and Light Arts aren't counted.

Everything is recorded the moment the cast finishes, while your midcast gear is on.
Gear is counted in all the ways the game words it: "Phalanx +4" and "Phalanx" received +5, "Elemental resistance
spells +15" for Barspells, and pieces that only say "Enhances ... effect" (Aquaveil +1 each; Stoneskin pieces by their
known amounts, like Siegel Sash +20 and Shedir Seraweels +35). `//tmr sh` and `//tmr ss` list every piece counted.
`//tmr sh` shows what each was worked out from; `//tmr sh watch` reports each cast (with the game's message
number), each shadow used, and hits on you while shadows are up.

## Abyssea: Atma and Cruor boosts (1.6.0)

**Atma:** each Atma you have on gets its own line, named, with what it does underneath (for example *Atma of the Lion* -
Triple Attack +7%, Phys. Dmg. Taken -10%, Lightning Magic Atk. +30). The game gives every Atma the same buff with no
name, so TimersPlus learns which ones you have from the Atma Infusionist: its lines when you infuse or purge, and the
menu itself when you talk to it (this also covers "previous configuration" and history sets). Kept per character, so a
reload keeps them. If it doesn't know yet, the line says so: talk to an Atma Infusionist once. `//tmr atma` lists them.

**Cruor boosts:** the Cruor Prospector's boosts (HP, MP, STR ... CHR) are separate buffs with no timer; in Abyssea they
are shown together on one *Cruor Boosts* line with the amounts, worked out from your abyssites of merit and furtherance.

## Commands

```
//tmr setup  (or //tmr)       open or close the settings window
//tmr theme <name>|next|prev  colour theme (31, the same set as the other addons)
//tmr border on|off           the border round the boxes (off stays off when you change theme)
//tmr windows on|off          hide while a game window is open: items, search, trade, macros, the AH... (on)
//tmr buffs|party|target|recasts panel|own|hide
//tmr dur <name> <seconds>    | dur <name> reset | dur
//tmr hide <name> | unhide <name> | unhide (all)
//tmr create <name> <seconds> [up] | delete <name>
//tmr size <10-48> | width <120-500> | bars under|full|none
//tmr grow down|up|right|left|downright|downleft|upright|upleft [box]   which way timers go (box: buffs, target...)
//tmr wrap <0-20> [box]      timers per column or line (0 = all)
//tmr step <0-300> [box]     how far each timer moves over on a diagonal
//tmr lock | unlock | show | hide | pos <x> <y>
//tmr demo                    made-up timers and names, for testing and screenshots (closing the settings window ends it)
//tmr sync                    copy this character's setup to your other characters
//tmr reset                   back to default (learned durations kept)
//tmr plugin on|off           unload the Timers plugin and take its commands (on by default)
```

`//adm theme <name>` in AddonManager switches TimersPlus along with the other themed addons.

## The Timers plugin

TimersPlus draws the same things as Windower's Timers plugin, so it unloads the plugin when it starts. It also takes over the plugin's commands (`timers create "Name" 60 down`, `timers delete "Name"`), so GearSwap files that make timers keep working. `//tmr plugin off` brings the plugin back and stops all this.

## Multibox

* Settings are kept per character in `data/<name>.lua`; no two game windows write the same file.
* Each window only reads and acts for its own character. `//tmr sync` copies one character's setup to the others (each still keeps its own file; learned durations stay with each character).
* Icons (`//tmr icons auto|xipivot|xivparty|game`, or the Icons buttons in the window): *auto* uses an XIPivot pack that has its own status icons (`XIPivot/data/DATs/<pack>/ROM/119/57.DAT`, a pack named "Icons" first), then XivParty's icons, then the game's own. Recasts show the icon the game's magic and ability menus use (`menu_icons.bin`, made from the XIPivot Icons pack), so every ability has one; where that picture is shared by a whole family (blue magic, songs) the status icon is used instead when there is one. `//tmr icons status` goes back to status icons only, `//tmr icons menu` undoes that. Icons read from a DAT are saved into `icons/`; each window writes its own temporary file and moves it into place.

## Credits

* Status icons: from your XIPivot icon pack, XivParty's icons ([KenshiDRK](https://github.com/KenshiDRK)'s) or the game's own files.
* Recast icons (`menu_icons.bin`): the game's menu icons as drawn in KenshiDRK's [XiView](https://github.com/KenshiDRK/XiView) icon pack.
* `icon_extractor.lua` by Rubenator (as in EquipViewer).
* `libs/_TimersMenu3.dll` reads which spell the game's magic menu cursor is on; it only reads, and its source is in `src/TimersMenu.cpp`.
