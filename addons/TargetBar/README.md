# TargetBar

A Windower4 addon for FFXI showing large HP bars for your target, sub-target, focus target and aggroed monsters, with buff/debuff timers, HP loss chunks, skillchain and weapon skill damage, a lock-on icon and the Treasure Hunter level on your target.

Based on enemybar by Mike McKee and enemybar2 by akaden. Buff/debuff rules, icons and the drain effect are adapted from Bars by Key (BSD 3-Clause). Treasure Hunter tracking is based on THTracker by Krizz (BSD 3-Clause).

### Commands:
target_frame = **t**arget/**s**ub**t**arget/**f**ocus**t**arget/**a**ggro/all. Specifies which target frame to update the settings for, or all of them.

| Command | Action |
| --- | --- |
| //tb setup/debug/demo/test | Activate setup mode. Enables dragging target frames and displays everything with your current settings. Ctrl-drag to snap to grid. |
| //tb focustarget/ft [target name] | Specifies a focus target. The focus target frame will display this target's hp and status. |
| //tb **s**et pos *target_frame* x y | Moves a target frame to a specified position |
| //tb **s**et color *target_frame* red green blue | Specifies the hp bar color for the given target frame |
| //tb **s**et count *target_frame* i | Specifies the number of aggro'd monsters to display in the aggro frame |
| //tb **s**et stack_dir *target_frame* up/down | Specifies the stack direction of the aggro frame. Up stacks upwards, down stacks downwards |
| //tb **s**et stack_padding *target_frame* i | Specifies the distance between the target bars in the aggro frame |
| //tb **s**et font *target_frame* font_name | Specifies the font name for the given target frame. |
| //tb **s**et font_size *target_frame* i | Specifies the font size for the given target frame. |
| //tb **s**et width *target_frame* i | Specifies the width of the hp bar for the given target frame. |
| //tb **s**et show *target_frame* **t**rue/**f**alse/on/off/**y**es/**n**o | Display the given target frame. |
| //tb **s**et show_target_icon *target_frame* **t**rue/**f**alse/on/off/**y**es/**n**o | Display whether the enemy is targeted or not in the given target frame. |
| //tb **s**et show_target *target_frame* **t**rue/**f**alse/on/off/**y**es/**n**o | Display the target of the target in the given target frame. |
| //tb **s**et show_debuff *target_frame* **t**rue/**f**alse/on/off/**y**es/**n**o | Display the debuffs on the target in the given target frame. |
| //tb **s**et show_action *target_frame* **t**rue/**f**alse/on/off/**y**es/**n**o | Display the current action of the target in the given target frame. |
| //tb **s**et show_dist *target_frame* **t**rue/**f**alse/on/off/**y**es/**n**o | Display the distance from the target in the given target frame. |
| //tb **s**et show_buff *target_frame* true/false | Display the buffs on the target. |
| //tb **s**et show_drain *target_frame* true/false | Display the chunk of HP just lost. |
| //tb **s**et icon_size *target_frame* i | Size of the buff/debuff icons. |
| //tb **s**et max_icons *target_frame* i | Maximum number of buff/debuff icons. |
| //tb help | Shows help text for this addon |

