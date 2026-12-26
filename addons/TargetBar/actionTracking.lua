res = require('resources')
require('statusTracking')

tracked_actions = {}
tracked_enmity = {}
framerate = 75
clean_actions_delay = framerate
clean_actions_tick = clean_actions_delay

tracked_message_ids = S{8,4,7,11,3,6,9,5}
starting_message_ids = S{8,7,9}
completed_message_ids = S{4,11,3,5,6}
spell_message_ids = S{8,4}
item_message_ids = S{5,9}
weapon_skill_message_ids = S{3,7,11}
function handle_action_packet(id, data)
    if id == 0x028 then
        local ai = windower.packets.parse_action(data)

        track_enmity(ai)
        track_actions(ai)
        track_status(ai)
    elseif id == 0x029 then
        handle_action_message(data)
    elseif id == 0x076 then
        handle_party_buffs(data)
    end
end

function track_enmity(ai)
    local actor_id = ai.actor_id

    for i,t in ipairs(ai.targets) do
        local target_id = t.id

        local pc = nil
        local mob = nil
        if is_party_member_or_pet(actor_id) then
            pc = actor_id
        elseif is_npc(actor_id) then
        	mob = actor_id
        end
        if is_party_member_or_pet(target_id) then
            pc = target_id
        elseif is_npc(target_id) then
        	mob = target_id
        end

        if pc and mob then
            -- we have npc/pc interaction
            -- if the actor is the npc, then we know there's enmity. Otherwise, if the target of the pc spell isn't tracked, it definitely hates the pc now.
            if actor_id == mob or not tracked_enmity[mob] then
                tracked_enmity[mob] = {pc=pc, mob=mob, time=os.time()}

                -- if the actor is the npc, we don't care about the other targets. The first target is the one they targeted.
                if actor_id == mob then return end
            end
        end
    end
end

-- what an action is called; monsters and players number their moves differently
local function find_action(category, id, actor_id)
    if category == 4 or category == 8 then
        return res.spells[id]
    elseif category == 5 or category == 9 then
        return res.items[id]
    elseif category == 6 then
        return res.job_abilities[id]
    end
    -- weapon skills and monster moves (3, 7, 11). Humanoid monsters use
    -- ordinary weapon skills, which are not in the monster ability list.
    local mob = windower.ffxi.get_mob_by_id(actor_id)
    if category == 11 or (mob and mob.spawn_type == 16) then
        return res.monster_abilities[id] or res.weapon_skills[id]
    end
    return res.weapon_skills[id] or res.monster_abilities[id]
end

function track_actions(ai)
    local actor_id = ai.actor_id

    -- if the category is not casting magic, jas, items or ws, don't bother.
    if not tracked_message_ids:contains(ai.category) then return end

    local target = ai.targets[1]
    if not target or not target.actions[1] then return end

    -- if it's a starting packet, the id is in param2
    local starting = starting_message_ids:contains(ai.category)
    local action_id = ai.param
    if starting then
        -- interrupted casts and moves are flagged by this value
        if ai.param == 28787 then
            tracked_actions[actor_id] = nil
            return
        end
        action_id = target.actions[1].param
    end
    if action_id == 0 then return end

    local action = find_action(ai.category, action_id, actor_id)
    local name = action and action.name or 'Unknown (id:'..action_id..')'

    tracked_actions[actor_id] = {actor_id=actor_id, target_id=target.id, ability={name=name},
        complete=completed_message_ids:contains(ai.category), time=os.time()}
end

function clean_tracked_actions()
    clean_actions_tick = clean_actions_tick - 1

    if clean_actions_tick > 0 then return end

    local player = windower.ffxi.get_mob_by_target("me")
    local time = os.time()
    for id,action in pairs(tracked_actions) do
        -- for incomplete items, timeout at 30s.
        if not action.complete and time - action.time > 30 then
            tracked_actions[id] = nil

        -- for complete actions, timeout at 3s.
        elseif action.complete and time - action.time > 3 then
            tracked_actions[id] = nil
        end
    end

    for id,enmity in pairs(tracked_enmity) do
        if time - enmity.time > 3 then
            local mob = windower.ffxi.get_mob_by_id(enmity.mob)
            if not mob or mob.hpp == 0 then
                tracked_enmity[id] = nil
            elseif mob.status == 0 then
                tracked_enmity[id] = nil
            elseif enmity.pc and not looking_at(mob, windower.ffxi.get_mob_by_id(enmity.pc)) then
                tracked_enmity[id].pc = nil
            elseif get_distance(player, mob) > 50 then
                tracked_enmity[id] = nil
            end
        end
    end

    clean_status()

    clean_actions_tick = clean_actions_delay
end

function reset_tracked_actions()
    tracked_actions = {}
    tracked_enmity = {}
    reset_status()
    reset_drain()
end
