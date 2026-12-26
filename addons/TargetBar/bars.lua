-- Meta class
bars = {x_res = windower.get_windower_settings().ui_x_res}

-- HP chunk lost on the last hit: held briefly, then shrinks and fades.
-- Based on the "bar drain" animation in Bars (Copyright (c) 2026 Key, BSD 3-Clause).
local DRAIN_HOLD = 0.2   -- seconds the chunk stays still
local DRAIN_FADE = 0.3   -- seconds it takes to disappear
-- Lock-on icon, shown left of the main target bar
local LOCK_ICON = "¤"
local LOCK_COLOR = {red=252, green=110, blue=65}
local LOCK_SIZE = 18

local hp_drain = {}       -- per mob id, so it survives aggro bars re-sorting

-- DMG & Skillchain part of the chunk
local HP_COLOR = {red=220, green=60, blue=60}   -- chunk removed by normal damage
local SC_COLOR = {red=255, green=255, blue=255}
local SC_HOLD = 0.8       -- seconds a skillchain chunk stays still
local skillchains = {}    -- per mob id: skillchain damage waiting for the HP to drop
local SC_MESSAGES = S{288,289,290,291,292,293,294,295,296,297,298,299,300,301,302,732,767,768}

-- Damage numbers for your own weapon skills, shown above the lost HP
local WS_ICON = ""        -- the game's numbers have no icon; try "🗡"
local SC_ICON = ""        -- try "✷"
local WS_TEXT_COLOR = {red=255, green=180, blue=180}
local SC_TEXT_COLOR = {red=255, green=255, blue=255}
local DMG_FONT = "Arial Black"
local DMG_SIZE = 11       -- weapon skill number
local SC_SIZE = 11        -- skillchain number
local DMG_Y = -8          -- pixels above the top of the bar (negative = lower)
local DMG_HOLD = 1.5      -- seconds on screen
local DMG_FADE = 0.15     -- seconds to disappear afterwards
local DMG_BOUNCE = 12     -- height of the first bump in pixels
local DMG_POP = 0.35      -- extra size on impact (0 = none)
local SC_DELAY = 0.25     -- the skillchain number lands this long after
local WS_MESSAGES = S{185,187,264}
local damage = nil        -- the number currently on screen
local ws_text, sc_text = nil, nil

local function commas(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function coloured(c, text)
	return string.format("\\cs(%d,%d,%d)%s\\cr", c.red, c.green, c.blue, text)
end

local function new_damage(mob_id, ws, sc)
	damage = {id = mob_id, ws = WS_ICON .. commas(ws), sc = sc > 0 and SC_ICON .. commas(sc) or nil, time = os.clock()}
end

-- The game only sends HP%, so remember how the damage was divided between
-- the weapon skill and the skillchain, then split the next HP drop the same way.
windower.register_event('incoming chunk', function(id, data)
	if id ~= 0x028 then return end
	local act = windower.packets.parse_action(data)
	local player = windower.ffxi.get_player()
	local my_ws = player and act.actor_id == player.id and act.category == 3
	for i, t in ipairs(act.targets) do
		local ws, sc = 0, 0
		for _, a in ipairs(t.actions) do
			if SC_MESSAGES:contains(a.add_effect_message) then
				ws, sc = ws + a.param, sc + a.add_effect_param
			end
		end
		if sc > 0 then
			skillchains[t.id] = {share = sc / (ws + sc), time = os.clock()}
		end
		-- area weapon skills: only show the main target
		if my_ws and i == 1 then
			local dealt, chain = 0, 0
			for _, a in ipairs(t.actions) do
				if WS_MESSAGES:contains(a.message) then
					dealt = dealt + a.param
					if SC_MESSAGES:contains(a.add_effect_message) then
						chain = chain + a.add_effect_param
					end
				end
			end
			if dealt > 0 then new_damage(t.id, dealt, chain) end
		end
	end
end)

function reset_drain()
	hp_drain = {}
	skillchains = {}
	damage = nil
end

local function drain_state(id, hpp)
	local now = os.clock()
	local d = hp_drain[id]
	-- new mob, or one we stopped looking at: don't animate old damage
	if not d or now - d.seen > 0.5 then
		d = {hpp = hpp, from = hpp, hit = 0}
		hp_drain[id] = d
	end
	local p = math.max(0, math.min((now - d.hit - (d.hold or DRAIN_HOLD)) / DRAIN_FADE, 1))
	local shown = d.hpp + math.max(d.from - d.hpp, 0) * (1 - p)
	if hpp < d.hpp then
		d.from, d.hit = math.max(shown, d.hpp), now
		shown, p = d.from, 0
		d.hold = nil
		d.drop_hi, d.drop_lo, d.drop_time = d.hpp, hpp, now
		local sc = skillchains[id]
		if sc and now - sc.time < 1.5 then
			-- weapon skill comes off first (right side), then the skillchain
			d.sc_lo, d.sc_hi = hpp, hpp + (d.hpp - hpp) * sc.share
			d.hold = SC_HOLD
			skillchains[id] = nil
		elseif d.sc_hi then
			d.hold = SC_HOLD   -- a later hit shouldn't cut the skillchain colour short
		end
	elseif hpp > d.hpp then
		d.from, shown = hpp, hpp
		d.sc_lo, d.sc_hi = nil, nil
	end
	if d.sc_lo and shown <= d.sc_lo then d.sc_lo, d.sc_hi, d.hold = nil, nil, nil end
	d.hpp, d.seen = hpp, now
	return math.max(shown, hpp), 1 - p * 0.2, d.sc_lo, d.sc_hi
end

-- one big bump, one small one, then it sits still
local function bump(t)
	if t < 0.22 then return DMG_BOUNCE * math.sin(math.pi * t / 0.22)
	elseif t < 0.36 then return DMG_BOUNCE * 0.35 * math.sin(math.pi * (t - 0.22) / 0.14)
	end
	return 0
end

local function new_number()
	return texts.new('', {
		text = {size=DMG_SIZE,font=DMG_FONT,stroke={width=2,alpha=255,red=20,green=20,blue=20}},
		flags = {bold=true,italic=false,draggable=false},
		bg = {visible=false}
	})
end

local function hide_damage()
	if ws_text then ws_text:hide() sc_text:hide() end
end

-- sets up one number and returns its width; t is the time since it landed
local function prepare_number(object, value, color, base_size, t)
	local size = math.floor(base_size * (1 + DMG_POP * math.max(0, 1 - t / 0.12)) + 0.5)
	object:size(size)
	object:text(value)
	object:color(color.red, color.green, color.blue)
	local width = object:extents()
	if not width or width == 0 then width = #value * size * 0.75 end
	return width
end

local function draw_number(object, x, y, t, fade)
	object:pos(x, y - bump(t))
	object:alpha(255 * (1 - fade))
	object:stroke_alpha(255 * (1 - fade))
	object:show()
end

-- Drawn separately from the bar, so it stays up if the weapon skill kills the mob
windower.register_event('prerender', function()
	local age = damage and os.clock() - damage.time
	local player = windower.ffxi.get_player()
	local in_cutscene = player and player.status == 4
	if not damage or age > DMG_HOLD + DMG_FADE or not target_bar or in_cutscene then
		hide_damage()
		if age and age > DMG_HOLD + DMG_FADE then damage = nil end
		return
	end

	local mob = windower.ffxi.get_mob_by_id(damage.id)
	local current = windower.ffxi.get_mob_by_target('t')
	-- hide it if you've switched to another living target
	if current and current.id ~= damage.id and mob and mob.hpp > 0 then
		hide_damage()
		return
	end

	-- centre over the chunk of HP that was removed
	local d = hp_drain[damage.id]
	if not damage.centre and d and d.drop_time and d.drop_time >= damage.time - 0.1 then
		damage.centre = (d.drop_hi + d.drop_lo) / 2
	end
	local centre = damage.centre or (mob and mob.hpp) or 0

	if not ws_text then ws_text, sc_text = new_number(), new_number() end

	local fade = math.max(0, math.min((age - DMG_HOLD) / DMG_FADE, 1))
	local show_sc = damage.sc and age >= SC_DELAY
	local ws_width = prepare_number(ws_text, damage.ws, WS_TEXT_COLOR, DMG_SIZE, age)
	local sc_width = show_sc and prepare_number(sc_text, damage.sc, SC_TEXT_COLOR, SC_SIZE, age - SC_DELAY) or 0

	local total = ws_width + (show_sc and sc_width + 10 or 0)
	local x = target_bar.x + target_bar.width * centre / 100 - ws_width / 2
	x = math.max(target_bar.x, math.min(x, target_bar.x + target_bar.width - total))
	local y = target_bar.y - DMG_Y

	draw_number(ws_text, x, y, age, fade)
	if show_sc then
		draw_number(sc_text, x + ws_width + 10, y + (DMG_SIZE - SC_SIZE), age - SC_DELAY, fade)
	else
		sc_text:hide()
	end
end)

-- Base class method new

function bars.new(bar_settings)
   o = {}
   o.width = bar_settings.width 
   o.color = bar_settings.color 
   o.font = bar_settings.font
   o.font_size = bar_settings.font_size
   o.show_dist = bar_settings.show_dist
   o.show_target = bar_settings.show_target
   o.show_target_icon = bar_settings.show_target_icon
   o.show_action = bar_settings.show_action
   o.show_debuff = bar_settings.show_debuff
   o.show_buff = bar_settings.show_buff
   o.show_drain = bar_settings.show_drain
   o.icon_size = bar_settings.icon_size
   o.max_icons = bar_settings.max_icons
   o.icons = {}
   bars.initialize(o)
   bars.move(o, bar_settings.pos.x, bar_settings.pos.y)
   return o
end

function bars.destroy(o)
	if not o then return end
	o.target_indicator_image:destroy()
	o.left_cap_image:destroy()
	o.background_body_image:destroy()
	o.foreground_body_image:destroy()
	o.right_cap_image:destroy()
	o.name_text:destroy()
	o.action_text:destroy()
	o.attention_arrow_image:destroy()
	o.target_name_text:destroy()
	o.distance_text:destroy()
	o.lock_text:destroy()
	o.drain_image:destroy()
	o.drain_sc_image:destroy()
	for _, slot in ipairs(o.icons) do
		slot.image:destroy()
		slot.timer:destroy()
	end
end

function bars.initialize(o)
	o.target_indicator_image = images.new({
			pos = {x=0,y=0},
			visible = true,
			color = {alpha=o.color.alpha,red=255,green=50,blue=50},
			size = {width=12,height=8},
			texture = {path=windower.addon_path.. 'target.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false
		})
	o.left_cap_image = images.new({
			pos = {x=0,y=0},
			visible = true,
			color = {alpha=o.color.alpha,red=o.color.red,green=o.color.green,blue=o.color.blue},
			size = {width=1,height=8},
			texture = {path=windower.addon_path.. 'bg_cap_l.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false
		})
	o.background_body_image = images.new({
			pos = {x=0,y=0},
			visible = true,
			color = {alpha=o.color.alpha,red=o.color.red,green=o.color.green,blue=o.color.blue},
			size = {width=o.width,height=8},
			texture = {path=windower.addon_path.. 'bg_body.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false		
		})
	o.drain_image = images.new({
			pos = {x=0,y=0},
			visible = false,
			color = {alpha=o.color.alpha,red=HP_COLOR.red,green=HP_COLOR.green,blue=HP_COLOR.blue},
			size = {width=1,height=8},
			texture = {path=windower.addon_path.. 'fg_body.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false
		})
	o.drain_sc_image = images.new({
			pos = {x=0,y=0},
			visible = false,
			color = {alpha=o.color.alpha,red=SC_COLOR.red,green=SC_COLOR.green,blue=SC_COLOR.blue},
			size = {width=1,height=8},
			texture = {path=windower.addon_path.. 'fg_body.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false
		})
	o.foreground_body_image = images.new({
			pos = {x=0,y=0},
			visible = true,
			color = {alpha=o.color.alpha,red=o.color.red,green=o.color.green,blue=o.color.blue},
			{alpha=o.color.alpha,red=o.color.red,green=o.color.green,blue=o.color.blue},
			size = {width=o.width,height=8},
			texture = {path=windower.addon_path.. 'fg_body.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false		
		})
	o.right_cap_image = images.new({
			pos = {x=0,y=0},
			visible = true,
			color = {alpha=o.color.alpha,red=o.color.red/2,green=o.color.green/2,blue=o.color.blue/2},
			size = {width=1,height=8},
			texture = {path=windower.addon_path.. 'bg_cap_r.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false		
		})
	o.name_text = texts.new('${name|(Name)}: ${hpp|(100)}%', {
			pos = {x=0,y=0},
			text = { size=o.font_size,font=o.font,stroke={width=1.5,alpha=255,red=40,green=40,blue=40}},
			flags = {bold=true,draggable=true,italic=false},
			bg = {visible=false}
		})
	o.action_text = texts.new('${action|(Action)}', {
			pos = {x=0,y=3},
			text = { size=o.font_size*1.1,font="Segoe UI Emoji",stroke={width=1.5,alpha=255,red=40,green=40,blue=40}},
			flags = {bold=true,draggable=true},
			bg = {visible=false}
		})
	o.attention_arrow_image = images.new({
			pos = {x=0,y=0},
			visible = true,
			color = {alpha=o.color.alpha,red=o.color.red,green=o.color.green,blue=o.color.blue},
			size = {width=12,height=12},
			texture = {path=windower.addon_path.. 'attention.png',fit=true},
			repeatable = {x=1,y=1},
			draggable = false		
		})
	o.target_name_text = texts.new('${pc|(Target)}', {
			pos = {x=0,y=0},
			text = { size=o.font_size,font=o.font,stroke={width=2,alpha=180,red=50,green=50,blue=50}},
			flags = {bold=true,draggable=false},
			bg = {visible=false}
		})
	o.lock_text = texts.new(LOCK_ICON, {
			pos = {x=0,y=0},
			text = { size=LOCK_SIZE,font="Segoe UI Emoji",red=LOCK_COLOR.red,green=LOCK_COLOR.green,blue=LOCK_COLOR.blue,stroke={width=1.5,alpha=255,red=40,green=40,blue=40}},
			flags = {bold=true,draggable=false},
			bg = {visible=false}
		})
	o.lock_text:hide()
	o.distance_text = texts.new('${dist|(0.0)}\'', {
			pos = {x=0,y=0},
			text = { size=o.font_size*0.9,font=o.font,stroke={width=2,alpha=180,red=50,green=50,blue=50}},
			flags = {bold=true,draggable=false,right=true},
			bg = {visible=false}
		})
end

function bars.move(o,x,y)
	if not o then return end
	o.x = x
	o.y = y
	o.target_indicator_image:pos(x-16,y)
	o.left_cap_image:pos(x,y)
	o.background_body_image:pos(x+1,y)
	o.foreground_body_image:pos(x+1,y)
	o.right_cap_image:pos(x+1+o.width,y)
	o.name_text:pos(x+math.floor(o.width/40), y-20+(14-o.font_size)/4)
	-- o.action_text:pos(-(bars.x_res-(x+o.width-math.floor(o.width/100))),y-o.font_size+2)
	o.action_text:pos(x, y + 12)
	o.attention_arrow_image:pos(x+o.width+8, y-2)
	o.target_name_text:pos(x+o.width+24,y-math.floor(o.font_size/2)-2)
	-- above the right end of the bar, so it doesn't sit under the icons
	o.distance_text:pos(-(bars.x_res-(x+o.width)),y-20)
	o.drain_image:pos(x+1,y)
	o.lock_text:pos(x-5, y-28)
	for i, slot in ipairs(o.icons) do
		bars.place_icon(o, slot, i)
	end
end

function bars.show(o)
	if not o then return end
	if o.show_dist then	o.distance_text:show() end
	o.left_cap_image:show()
	o.background_body_image:show()
	o.foreground_body_image:show()
	o.right_cap_image:show()
	o.name_text:show()
	local player = windower.ffxi.get_player()
	if o == target_bar and player and player.target_locked then
		o.lock_text:show()
	else
		o.lock_text:hide()
	end
end

function bars.hide(o)
	if not o then return end
	o.distance_text:hide()
	o.lock_text:hide()
	o.target_indicator_image:hide()
	o.left_cap_image:hide()
	o.background_body_image:hide()
	o.foreground_body_image:hide()
	o.right_cap_image:hide()
	o.name_text:hide()
	o.action_text:hide()
	o.attention_arrow_image:hide()
	o.target_name_text:hide()
	o.drain_image:hide()
	o.drain_sc_image:hide()
	bars.hide_icons(o, 1)
end

function bars.set_value(o, v)
	if not o then return end
	o.foreground_body_image:width(v*o.width
)
	o.background_body_image:width(o.width)
end

function bars.update_drain(o, id, hpp)
	if not o then return end
	local shown, fade, sc_lo, sc_hi = drain_state(id, hpp)
	if o.show_drain and shown > hpp then
		bars.draw_drain(o, hpp, shown, fade, sc_lo, sc_hi)
	else
		o.drain_image:hide()
		o.drain_sc_image:hide()
	end
end

local function draw_segment(o, image, from, to, fade)
	if to <= from then
		image:hide()
		return
	end
	image:pos(o.x + 1 + o.width * from / 100, o.y)
	image:width(o.width * (to - from) / 100)
	image:alpha(o.color.alpha * fade)
	image:show()
end

function bars.draw_drain(o, hpp, shown, fade, sc_lo, sc_hi)
	draw_segment(o, o.drain_image, hpp, shown, fade)
	-- skillchain colour is drawn on top of the normal chunk
	if sc_lo then
		draw_segment(o, o.drain_sc_image, math.max(sc_lo, hpp), math.min(sc_hi, shown), fade)
	else
		o.drain_sc_image:hide()
	end
end

function bars.set_name_color(o, color, bar_color)
	if not o then return end
	o.name_text:color(color.red, color.green, color.blue)
	o.action_text:color(color.red, color.green, color.blue)
	
	if bar_color then
                       
		o.left_cap_image:color(bar_color.red, bar_color.green, bar_color.blue)
		o.background_body_image:color(bar_color.red, bar_color.green, bar_color.blue)
		o.foreground_body_image:color(bar_color.red, bar_color.green, bar_color.blue)
		o.right_cap_image:color(bar_color.red/2, bar_color.green/2, bar_color.blue/2)
					   
        end
end

function bars.update_target(o, name, hpp, dist, target_type)
	if not o then return end
	o.name_text.name = name
	o.name_text.hpp = hpp
	bars.set_value(o, hpp/100)
	
	o.distance_text.dist = string.format('%.1f', dist)

	if target_type == 1 and o.show_target_icon then
		o.target_indicator_image:color(255,100,100,255)
		o.target_indicator_image:show()
	elseif target_type == 2 and o.show_target_icon then
		o.target_indicator_image:color(100,100,255,255)
		o.target_indicator_image:show()
	else
		o.target_indicator_image:hide()
	end
end

function bars.update_action(o, a)
	if not o then return end
	if a and o.show_action then
		o.action_text.action = ("💢 " .. a)
		o.action_text:show()
	else
		-- hide action text
		o.action_text:hide()
	end
end

function bars.update_enmity(o, name, color, bar_color)
 if not o then return end
    if name and o.show_target then
        if color then
            o.attention_arrow_image:color(color.red, color.green, color.blue)
            o.target_name_text:color(color.red, color.green, color.blue)
        end
                if bar_color then
                       
					o.left_cap_image:color(bar_color.red, bar_color.green, bar_color.blue)
					o.background_body_image:color(bar_color.red, bar_color.green, bar_color.blue)
					o.foreground_body_image:color(bar_color.red, bar_color.green, bar_color.blue)
					o.right_cap_image:color(bar_color.red/2, bar_color.green/2, bar_color.blue/2)
					   
                end
        o.target_name_text.pc = name
        o.target_name_text:show()
        o.attention_arrow_image:show()
    else
        o.target_name_text:hide()
        o.attention_arrow_image:hide()
    end
end

-- icons sit under the bar, filling from the right end towards the left
local BUFF_GAP = 30   -- extra pixels between the debuffs and the buffs

function bars.place_icon(o, slot)
	local x = o.x + o.width + 2 - slot.offset - o.icon_size
	local y = o.y + 15 + slot.row * (o.icon_size + 12)
	slot.image:pos(x, y)
	slot.timer:pos(x, y + math.floor(o.icon_size * 0.85))
end

local function new_icon_slot(o)
	local slot = {
		image = images.new({
			color = {alpha=255,red=255,green=255,blue=255},
			size = {width=o.icon_size,height=o.icon_size},
			texture = {fit=false},
			draggable = false
		}),
		timer = texts.new('', {
			text = {size=math.max(6, math.floor(o.icon_size*0.4)),font='Arial',stroke={width=1.5,alpha=255,red=0,green=0,blue=0}},
			flags = {bold=true,draggable=false},
			bg = {visible=false}
		})
	}
	slot.image:hide()
	slot.timer:hide()
	return slot
end

function bars.hide_icons(o, first)
	if not o then return end
	for i = first, #o.icons do
		o.icons[i].image:hide()
		o.icons[i].timer:hide()
	end
end

function bars.update_status(o, list)
	if not o then return end
	local n, offset, row, after_debuff = 0, 0, 0, false
	for _, item in ipairs(list or {}) do
		if n >= o.max_icons then break end
		local wanted
		if item.debuff then wanted = o.show_debuff else wanted = o.show_buff end
		if wanted and item.path then
			n = n + 1
			local slot = o.icons[n]
			if not slot then
				slot = new_icon_slot(o)
				o.icons[n] = slot
			end
			-- leave a gap where the debuffs end and the buffs start
			if after_debuff and not item.debuff then offset = offset + BUFF_GAP end
			if offset > 0 and offset + o.icon_size > o.width + 2 then
				offset, row = 0, row + 1
			end
			slot.offset, slot.row = offset, row
			bars.place_icon(o, slot)
			offset = offset + o.icon_size + 2
			after_debuff = item.debuff

			if slot.path ~= item.path then
				slot.image:path(item.path)
				slot.path = item.path
			end
			slot.timer:text(item.text)
			slot.timer:color(item.color[1], item.color[2], item.color[3])
			slot.image:show()
			slot.timer:show()
		end
	end
	bars.hide_icons(o, n + 1)
end

function bars.hover(o, x, y)
	if not o then return false end
	return o.foreground_body_image:hover(x,y) or 
		   o.background_body_image:hover(x,y) or 
		   o.left_cap_image:hover(x,y) or 
		   o.right_cap_image:hover(x,y) or
		   o.distance_text:hover(x,y) or
		   o.target_indicator_image:hover(x,y) or
		   o.name_text:hover(x,y) or
		   o.action_text:hover(x,y) or
		   o.attention_arrow_image:hover(x,y) or
		   o.target_name_text:hover(x,y)
end

--[[
Treasure Hunter level for TargetBar, shown left of the distance on the main target bar.
Message IDs and reset rules are based on THTracker, Copyright (c) 2017, Krizz.
All rights reserved. BSD 3-Clause License. THIS SOFTWARE IS PROVIDED "AS IS",
WITHOUT ANY EXPRESS OR IMPLIED WARRANTIES; KRIZZ IS NOT LIABLE FOR ANY DAMAGES.
]]

-- Treasure Hunter settings
local TH_FONT = "Arial"
local TH_SIZE = 11
local TH_COLOR = {red=154, green=210, blue=120}
local TH_ICON_SIZE = 25
local TH_SPACING = 10      -- pixels between this and the distance
local TH_Y = 28            -- pixels above the top of the bar

local th_levels = {}          -- [mob id] = TH level
local th_demo_seen = 0
local th_icon, th_label = nil, nil
local DEATH_MESSAGES = S{6,20,113,406,605,646}

windower.register_event('incoming chunk', function(id, data)
	if id == 0x028 then
		local act = windower.packets.parse_action(data)
		for _, t in ipairs(act.targets) do
			for _, a in ipairs(t.actions) do
				if a.add_effect_message == 603 then        -- proc on a hit
					th_levels[t.id] = a.add_effect_param
				elseif a.message == 608 then               -- proc from an ability
					th_levels[t.id] = a.param
				end
			end
		end
	elseif id == 0x029 then
		local message = data:unpack('H', 0x19)
		if message and DEATH_MESSAGES:contains(message % 0x8000) then
			th_levels[data:unpack('I', 0x09)] = nil
		end
	elseif id == 0x038 then                                -- mob despawns
		local p = packets.parse('incoming', data)
		if p['Type'] == 'kesu' then th_levels[p['Mob']] = nil end
	elseif id == 0x00E and next(th_levels) then               -- mob reset to idle
		local p = packets.parse('incoming', data)
		if p['Status'] == 0 and p['HP %'] == 100 then th_levels[p['NPC']] = nil end
	end
end)

windower.register_event('zone change', function() th_levels = {} end)

local function hide_th()
	if th_icon then th_icon:hide() th_label:hide() end
end

local function build_th()
	th_icon = images.new({
		color = {alpha=255,red=255,green=255,blue=255},
		size = {width=TH_ICON_SIZE,height=TH_ICON_SIZE},
		texture = {path=windower.addon_path..'th.png',fit=false},
		draggable = false
	})
	th_label = texts.new('', {
		text = {size=TH_SIZE,font=TH_FONT,red=TH_COLOR.red,green=TH_COLOR.green,blue=TH_COLOR.blue,
			stroke={width=2,alpha=180,red=50,green=50,blue=50}},
		flags = {bold=true,draggable=false,right=true},
		bg = {visible=false}
	})
end

windower.register_event('prerender', function()
	local player = windower.ffxi.get_player()
	local demoing = os.clock() - th_demo_seen < 0.2
	local target = windower.ffxi.get_mob_by_target('t')
	local level = demoing and 8 or (target and th_levels[target.id])

	if not level or not target_bar or not player or player.status == 4
		or not settings.target_bar.show then
		hide_th()
		return
	end
	if not th_icon then build_th() end

	-- sit just left of the distance, or at the end of the bar if distance is off
	local right = target_bar.x + target_bar.width
	if target_bar.show_dist then
		local width = target_bar.distance_text:extents()
		if not width or width == 0 then width = target_bar.font_size * 3 end
		right = right - width - TH_SPACING
	end

	local y = target_bar.y - TH_Y
	th_label:text('T.H. Lv. '..level)
	th_label:pos(-(bars.x_res - right), y)
	local width = th_label:extents()
	if not width or width == 0 then width = TH_SIZE * 7 end
	th_icon:pos(right - width - TH_ICON_SIZE - 3, y)
	th_label:show()
	th_icon:show()
end)

-- Demo mode: replays a weapon skill + skillchain every few seconds
local DEMO_ANIMATE = true   -- false = freeze the chunks and damage on screen
local DEMO_LOOP = 4         -- seconds between replays

function bars.demo(o)
	if not o then return end
	local now = os.clock()
	local hit = not DEMO_ANIMATE or now % DEMO_LOOP >= 1
	local hpp = hit and 40 or 80
	local id = 'demo'..tostring(o)

	o.name_text.hpp = hpp
	bars.set_value(o, hpp/100)

	if DEMO_ANIMATE then
		local cycle = math.floor(now / DEMO_LOOP)
		if hit and o.demo_cycle ~= cycle then
			o.demo_cycle = cycle
			skillchains[id] = {share = 0.55, time = now}
			if o == target_bar then
				new_damage(0, 54562, 72546)
				damage.centre = 60
			end
		end
		bars.update_drain(o, id, hpp)
	else
		bars.draw_drain(o, 40, 80, 1, 40, 62)
		if o == target_bar then
			new_damage(0, 54562, 72546)
			damage.centre = 60
			damage.time = now - 1
		end
	end

	if o == target_bar then
		o.lock_text:show()
		th_demo_seen = os.clock()   -- shows a sample T.H. level
	end
end