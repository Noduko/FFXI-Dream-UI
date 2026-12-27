# EquipViewerPlus

**Author:** Draylo — a rework of EquipViewer 3.3.1 by Tako and Rubenator<br>
**Version:** 1.4.1<br>
**Command:** `//evp`

Shows your current equipment as a grid of icons, with ammo count and encumbrance marks, like EquipViewer.
It is a separate addon, so Windower's updater never overwrites it. If you use the stock `equipviewer`, unload it first (`//lua unload equipviewer`), or you will see two panels. If it comes back on startup, untick it in Windower's plugin manager.

## What is new

* **Drag to move.** Hold the left mouse button on the panel and drag. No command or setup mode. `//evp lock` pins it.
* **Ctrl + mouse wheel to resize**, with the cursor over the panel.
* **Border, slot squares, padding and spacing**, all with their own colours.
* **Themes:** 31 to choose from, in three groups: the original look (`classic`), the plain ones (`slate`, `vanadiel`, `azure`, `gold`, `crimson`, `glass`) and the FFXI themes (`sandoria`, `bastok`, `windurst`, `jeuno`, `ahturhgan`, `adoulin`, `ffwindow`, `promathia`, `abyssea`, `dynamis`, `moghouse`, `crystal`, `fire`, `ice`, `wind`, `earth`, `lightning`, `water`, `light`, `dark`, `moogle`, `chocobo`, `mythril`, `tonberry`). `//evp theme next` and `//evp theme prev` step through them.
* **A theme per job:** `//evp job azure` gives the job you are on its own theme, `//evp job WAR fire` sets another job's. It switches by itself when you change main job; jobs without one keep your normal look.
* **Border off stays off:** after `//evp border off`, no theme brings the border back until `//evp border on`.
* **Layouts:** `grid` (4x4), `wide` (8x2), `row` (16x1), `column` (1x16).
* **Tooltips:** hover a slot to see the item's name, its augments and its description.
* **Gear change marks:** a slot marks a change of item in the style you pick, and can ignore quick swaps.
  * `glow` a thin outline that fades (default), `fade` the new icon fades in, `dot` a small corner marker that lingers,
    `tint` the square behind the icon warms to the border colour, `full` a white flash, `off`.
  * `flash delay <seconds>`: the item has to stay on this long before it is marked (default 1.5), so precast and midcast
    pieces pass without a mark. The same delay applies to every slot, weapons and ammo included.
  * `flash slots weapons` marks only those four slots; `flash combat off` shows no marks while engaged.
  * `flash test` plays the current style on every slot.
* **Per-character settings** in `data/<name>.lua`, so several game windows never write to the same file.
  The first time a character loads it, the position and size are copied from that character's EquipViewer settings.
* **Sync:** `//evp sync` copies this character's position, size and look to your other characters. Windows that are open
  change at once; characters that are logged out take it on the next time they load. Each character still has its own file.
* **Demo mode:** `//evp demo` fills the panel with a made-up set for testing and screenshots. Run it again to go back.

## Commands

```
//evp theme <name> | theme next | theme prev     (//evp theme lists all 31)
//evp job <theme>                //evp job <WAR|MNK|...> <theme>
//evp job [WAR|MNK|...] off      //evp job list                   //evp job clear
//evp layout <grid|wide|row|column>
//evp border [on|off]            //evp border <r> <g> <b> [a]       //evp border width <1-8>
//evp cells [on|off]             //evp cells <r> <g> <b> [a]        (the square behind each slot)
//evp bg <r> <g> <b> [a]         //evp bg <a>
//evp pad <0-16>                 //evp gap <0-16>
//evp size <16-96>               //evp scale <0.5-3>                //evp alpha <0-255>
//evp pos <x> <y>
//evp flash <off|glow|fade|dot|tint|full>       //evp flash delay <0-5>
//evp flash slots <all|weapons>                 //evp flash combat <on|off>          //evp flash test
//evp tooltip | colormode | lock | ammocount | encumbrance | justify | hideonzone | hideoncutscene
//evp show | hide | demo | reset | why | sync | help
//evp retire | retire undo | retire no    (rename the old EquipViewer folder to equipviewerOLD, or back)
```

Item icons are read from the game's own files the first time each item is seen and kept in `icons/`.
