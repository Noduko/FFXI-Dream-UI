-- Extras for the main target bar: fading "damage chunk" and status list
local res = require('resources')

targetfx = {}

local FADE_HOLD = 0.5      -- seconds the lost chunk stays solid
local FADE_TIME = 0.7      -- seconds it takes to fade out
local CHUNK_COLOR = {255, 235, 170}
local STATUS_Y = 34        -- distance below the bar (clears action and distance text)
local ICON_SIZE = 20
local MAX_STATUS = 32
local BAR_HEIGHT = 12      -- height of fg_body.png

local ghost, icons, labels = nil, {}, {}
local mob_id, last_hpp, ghost_hpp, ghost_time = nil, 0, 0, 0
local party = {}           -- [player id] = exact status list from packet 0x076
local signature = ''

local function hide_statuses()
    for i = 1, MAX_STATUS do
        if icons[i] then icons[i]:hide() end
        if labels[i] then labels[i]:hide() end
    end
    signature = ''
end

function targetfx.hide()
    if ghost then ghost:hide() end
    hide_statuses()
    mob_id = nil
end

-- call after the bars are (re)built so these are drawn on top of the background
function targetfx.reset()
    targetfx.hide()
    if ghost then ghost:destroy() end
    for i = 1, MAX_STATUS do
        if icons[i] then icons[i]:destroy() end
        if labels[i] then labels[i]:destroy() end
    end
    ghost, icons, labels = nil, {}, {}
end

local function build(bar)
    ghost = images.new({draggable = false})
    ghost:fit(false)
    ghost:color(CHUNK_COLOR[1], CHUNK_COLOR[2], CHUNK_COLOR[3])
    ghost:hide()
    for i = 1, MAX_STATUS do
        icons[i] = images.new({draggable = false})
        icons[i]:fit(false)
        icons[i]:hide()
        labels[i] = texts.new({flags = {draggable = false, bold = true}, bg = {visible = false}})
        labels[i]:font(bar.font)
        labels[i]:size(math.floor(bar.font_size * 0.8))
        labels[i]:stroke_width(2)
        labels[i]:stroke_color(40, 40, 40)
        labels[i]:stroke_alpha(200)
        labels[i]:hide()
    end
end

local function statuses_of(mob)
    local me = windower.ffxi.get_player()
    local exact = (me and me.id == mob.id and me.buffs) or party[mob.id]
    local list = {}
    if exact then
        for i = 1, 32 do
            if exact[i] and exact[i] ~= 255 then list[#list + 1] = exact[i] end
        end
    elseif tracked_debuff[mob.id] then
        for status in pairs(tracked_debuff[mob.id]) do list[#list + 1] = status end
        table.sort(list)
    end
    return list
end

-- first status sits at the bottom-right of the bar, the rest go left, then wrap
local function draw_statuses(bar, list)
    local key = table.concat(list, ',') .. '@' .. bar.x .. ',' .. bar.y
    if key == signature then return end
    hide_statuses()
    signature = key

    local has_icons = windower.file_exists(windower.addon_path .. 'icons/134.png')
    local cell_w = has_icons and ICON_SIZE + 2 or 80
    local cell_h = has_icons and ICON_SIZE + 2 or 16
    local per_row = math.max(1, math.floor(bar.width / cell_w))
    local right = bar.x + 1 + bar.width

    for i = 1, math.min(#list, MAX_STATUS) do
        local status = list[i]
        local x = right - (((i - 1) % per_row) + 1) * cell_w
        local y = bar.y + STATUS_Y + math.floor((i - 1) / per_row) * cell_h
        local file = windower.addon_path .. 'icons/' .. status .. '.png'
        if has_icons and windower.file_exists(file) then
            icons[i]:path(file)
            icons[i]:size(ICON_SIZE, ICON_SIZE)
            icons[i]:pos(x, y)
            icons[i]:show()
        else
            local name = res.buffs[status] and res.buffs[status].en or tostring(status)
            labels[i]:text(name:sub(1, has_icons and 3 or 11))
            labels[i]:pos(x, y)
            labels[i]:show()
        end
    end
end

local function draw_chunk(bar, from_hpp, to_hpp, alpha)
    local from = math.floor(from_hpp / 100 * bar.width)
    local to = math.floor(to_hpp / 100 * bar.width)
    ghost:pos(bar.x + 1 + to, bar.y)
    ghost:size(from - to, BAR_HEIGHT)
    ghost:alpha(alpha)
    ghost:show()
end

function targetfx.update(bar, mob)
    if not ghost then build(bar) end
    local now = os.clock()

    if mob.id ~= mob_id then
        -- new target: ignore HP lost before we were looking at it
        mob_id, last_hpp, ghost_hpp = mob.id, mob.hpp, mob.hpp
    elseif mob.hpp < last_hpp then
        -- hits that land while a chunk is visible are merged into it
        ghost_hpp = math.max(ghost_hpp, last_hpp)
        ghost_time = now
    end
    last_hpp = mob.hpp

    local age = now - ghost_time
    if ghost_hpp > mob.hpp and age < FADE_HOLD + FADE_TIME then
        local alpha = 255
        if age > FADE_HOLD then
            alpha = math.floor(255 * (1 - (age - FADE_HOLD) / FADE_TIME))
        end
        draw_chunk(bar, ghost_hpp, mob.hpp, alpha)
    else
        ghost_hpp = mob.hpp
        ghost:hide()
    end

    draw_statuses(bar, bar.show_debuff and statuses_of(mob) or {})
end

-- sample data for //eb setup
function targetfx.preview(bar)
    if not ghost then build(bar) end
    mob_id = nil
    draw_chunk(bar, 95, 79, 255)
    draw_statuses(bar, bar.show_debuff and {2, 11, 13, 134} or {})
end

windower.register_event('incoming chunk', function(id, data)
    if id ~= 0x076 then return end -- party buffs (method from PartyBuffs / XivParty)
    for k = 0, 4 do
        local player_id = data:unpack('I', k*48+5)
        if player_id ~= 0 then
            local list = {}
            for i = 1, 32 do
                list[i] = data:byte(k*48+5+16+i-1) + 256 * (math.floor(data:byte(k*48+5+8 + math.floor((i-1)/4)) / 4^((i-1)%4)) % 4)
            end
            party[player_id] = list
        end
    end
end)

windower.register_event('zone change', function() party = {} end)
