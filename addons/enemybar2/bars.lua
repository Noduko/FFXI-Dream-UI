
-- Meta class
bars = {x_res = windower.get_windower_settings().ui_x_res,y_res = windower.get_windower_settings().ui_y_res}

-- HP chunk lost on the last hit: held briefly, then shrinks and fades.
-- Based on the "bar drain" animation in Bars (Copyright (c) 2026 Key, BSD 3-Clause).
local DRAIN_HOLD = 0.2   -- seconds the chunk stays still
local DRAIN_FADE = 0.3   -- seconds it takes to disappear
-- Lock-on icon, shown left of the main target bar
local LOCK_ICON = "¤"
local LOCK_COLOR = {red=252, green=110, blue=65}
local LOCK_SIZE = 18

local hp_drain = {}       -- per mob id, so it survives aggro bars re-sorting

-- Skillchain part of the chunk
local SC_COLOR = {red=255, green=200, blue=40}
local SC_HOLD = 0.8       -- seconds a skillchain chunk stays still
local skillchains = {}    -- per mob id: skillchain damage waiting for the HP to drop
local SC_MESSAGES = S{288,289,290,291,292,293,294,295,296,297,298,299,300,301,302,732,767,768}

-- The game only sends HP%, so remember how the damage was divided between
-- the weapon skill and the skillchain, then split the next HP drop the same way.
windower.register_event('incoming chunk', function(id, data)
	if id ~= 0x028 then return end
	local act = windower.packets.parse_action(data)
	for _, t in ipairs(act.targets) do
		local ws, sc = 0, 0
		for _, a in ipairs(t.actions) do
			if SC_MESSAGES:contains(a.add_effect_message) then
				ws, sc = ws + a.param, sc + a.add_effect_param
			end
		end
		if sc > 0 then
			skillchains[t.id] = {share = sc / (ws + sc), time = os.clock()}
		end
	end
end)

function reset_drain()
	hp_drain = {}
	skillchains = {}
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
			color = {alpha=o.color.alpha,red=220,green=60,blue=60},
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

function bars.update_action(o, a, debug)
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

render_target_bar = function (...)
    if visible == true and is_hidden_by_cutscene == false then
        old_target = target
        target = windower.ffxi.get_mob_by_target('t')

        local subtarget = windower.ffxi.get_mob_by_target('st')
        if subtarget ~= nil and target == nil then
          target = subtarget
        end

        if target ~= nil then
            tbg_cap_l:show()
            tbg_cap_r:show()
            tbg_body:show()
            tfg_body:show()
            tfgg_body:show()
            t_text:show()

            local player = windower.ffxi.get_mob_by_target('me')
            local i = target.hpp / 100
            local new_width = math.floor(targetBarWidth * i)
            local old_width = tfgg_body:width()
            if (old_target ~= nil and target.id == old_target.id) and new_width ~= nil and new_width > 0 then
                if new_width < old_width then
                    local x = old_width + math.floor(((new_width - old_width) * 0.1))
                    tfgg_body:width(x)
                    tfg_body:width(new_width)
                elseif new_width >= old_width then
                    local zx = old_width + math.ceil(((new_width - old_width) * 0.1))
                    tfg_body:width(zx)
                    tfgg_body:width(new_width)
                end
            else
                tfgg_body:width(new_width)
                tfg_body:width(new_width)
            end
            tfgg_body:height(targetBarHeight)
            tbg_body:width(targetBarWidth) -- I still have no idea why removing this breaks the bg.
            tbg_cap_l:height(targetBarHeight)
            tbg_cap_r:height(targetBarHeight)

            t_text.name = target.name
            t_text.hpp = target.hpp
            t_text.debug = debug_string

            --Check claim_id with player and party_id
            if target.spawn_type == 2 or target.spawn_type == 34 then
              --npc
				tbg_cap_l:color(0, 100, 166)
				tbg_cap_r:color(0, 100, 166)
				tbg_body:color(80,160,105)
				tfg_body:color(80,160,105)
				tfgg_body:color(80,160,105)
				t_text:stroke_color(33,39,29,200)
				t_text:color(200,255,200)
            elseif target.spawn_type == 16 then
              --monster
              if check_claim(target.claim_id,player.id) then
                tbg_cap_l:color(255,64,65)
                tbg_cap_r:color(255,64,65)
                tbg_body:color(255,64,65)
                tfg_body:color(255,103,127)
                tfgg_body:color(215,63,87)
                t_text:stroke_color(49,17,19,200)
                t_text:color(255,143,138)
              elseif target.claim_id ~= 0 then
                tbg_cap_l:color(81,80,178)
                tbg_cap_r:color(81,80,178)
                tbg_body:color(81,80,178)
                tfg_body:color(245,122,245)
                tfgg_body:color(81,80,178)
                t_text:stroke_color(44,19,44,200)
                t_text:color(255,132,255)
              else
                tbg_cap_l:color(181,131,59)
                tbg_cap_r:color(181,131,59)
                tbg_body:color(181,131,59)
                tfg_body:color(252,232,166)
                tfgg_body:color(212,192,126)
                t_text:stroke_color(51,47,38,200)
                t_text:color(255,255,193)
              end
            else
              --pc
              if target.in_party == true then
                tbg_cap_l:color(0, 100, 166)
                tbg_cap_r:color(0, 100, 166)
                tbg_body:color(0, 100, 166)
                tfg_body:color(163, 209, 245)
                tfgg_body:color(123, 189, 205)
                t_text:stroke_color(50,50,50,200)
                t_text:color(255, 255, 255)
              else
				tbg_cap_l:color(52, 200, 200)
                tbg_cap_r:color(52, 200, 200)
                tbg_body:color(52, 200, 200)
                tfg_body:color(128, 255, 255)
                tfgg_body:color(88, 215, 215)
                t_text:stroke_color(38,43,46,200)
                t_text:color(201, 255, 255)
              end
            end
        end

    else
        tbg_cap_l:hide()
        tbg_cap_r:hide()
        tbg_body:hide()
        tfg_body:hide()
        tfgg_body:hide()
        tfgg_body:width(0)
        t_text:hide()
    end
end