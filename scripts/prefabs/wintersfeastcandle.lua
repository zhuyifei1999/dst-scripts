require("prefabutil")
local easing = require("easing")

local assets =
{
    Asset("ANIM", "anim/wintersfeastcandle.zip"),
    Asset("ANIM", "anim/wintersfeastfuel.zip"),
}

local HOLIDAYCHEERPREFAB = "wintersfeastfuel"

local prefabs =
{
    "collapse_small",
    "wintersfeastbug",
    "ash",
    HOLIDAYCHEERPREFAB,
    "gift",
    "giftsurprisenojiggle",
    "wintersfeastbug_ornament_blueprint",
    "wintersfeaststocking_blueprint",
    "armor_wintersfeastbug_blueprint",
    "wintersfeastbug_bugbell_blueprint",
    "singingshell_wintersfeastbug_item_blueprint",
    "chesspiece_wintersfeastbug_sketch",
    "iceskater_wfhat",
}

local sounds = {
    cheerpopped = "wintersfeast2026/candle/fuel/pop",
    placedcheer = "wintersfeast2026/candle/fuel/place",
    fanfare = "wintersfeast2026/candle/burndown_fanfare",
    extinguish = "wintersfeast2026/candle/extinguish_bybugs",
    hit = "dontstarve/wilson/hit_metal",
    place = "wintersfeast2026/candle/place",
    broke = "wintersfeast2026/candle/break",
}

local GIFTS = {
    BIGGIFT = "BIGGIFT", -- ice skater hat and chess piece figure
    GIFT = "GIFT",
    ORNAMENTBLUEPRINT = "ORNAMENTBLUEPRINT",
    STOCKINGBLUEPRINT = "STOCKINGBLUEPRINT",
    ARMORBLUEPRINT = "ARMORBLUEPRINT",
    BUGBELLBLUEPRINT = "BUGBELLBLUEPRINT",
    SINGINGSHELLBLUEPRINT = "SINGINGSHELLBLUEPRINT",
    BADGIFT = "BADGIFT",
}

local NIGHTSBURNT_GIFTS = {
    [1] = GIFTS.STOCKINGBLUEPRINT,
    [2] = GIFTS.ORNAMENTBLUEPRINT,
    [3] = GIFTS.ARMORBLUEPRINT,
    [4] = GIFTS.SINGINGSHELLBLUEPRINT,
    [5] = GIFTS.BUGBELLBLUEPRINT,
    -- [6] = GIFTS.BIGGIFT,
}

local EVENTSTATE = {
    NONE = nil,
    GOOD = "GOOD",
    FAIL = "FAIL",
    FINISH = "FINISH",
}

local COUNTER = {
    NIGHTSBURNT = "nights",
}

local TIMERS = {
    BUGSPAWN = "bugspawn",
    GIFTSPAWN = "giftspawn",
    LIGHTSOFF = "lightsoff",
    EVENT = "event",
}

local BUGS_MAX_SPAWNED_PER_CANDLE = TUNING.WINTERSFEASTCANDLE.BUGS_MAX_SPAWNED_PER_CANDLE
local BUGS_MAX_SPAWNED_INCREASE_NIGHT = TUNING.WINTERSFEASTCANDLE.BUGS_MAX_SPAWNED_INCREASE_NIGHT
local BUGS_SIMULTANEOUSLY_RINGING_TO_BREAK_FLAME = TUNING.WINTERSFEASTCANDLE.BUGS_SIMULTANEOUSLY_RINGING_TO_BREAK_FLAME
local BUGS_SECONDS_INITIAL_WAVE_DELAY = TUNING.WINTERSFEASTCANDLE.BUGS_SECONDS_INITIAL_WAVE_DELAY
local BUGS_SECONDS_INITIAL_WAVE_DELAY_VARIANCE = TUNING.WINTERSFEASTCANDLE.BUGS_SECONDS_INITIAL_WAVE_DELAY_VARIANCE
local BUGS_SECONDS_PER_WAVE = TUNING.WINTERSFEASTCANDLE.BUGS_SECONDS_PER_WAVE
local BUGS_SECONDS_PER_WAVE_VARIANCE = TUNING.WINTERSFEASTCANDLE.BUGS_SECONDS_PER_WAVE_VARIANCE
local SUBTRACT_BUG_SECONDS_PER_WAVE = TUNING.WINTERSFEASTCANDLE.SUBTRACT_BUG_SECONDS_PER_WAVE
local BUGS_PER_WAVE = TUNING.WINTERSFEASTCANDLE.BUGS_PER_WAVE
local BUGS_SPAWN_RADIUS_MAX = TUNING.WINTERSFEASTCANDLE.BUGS_SPAWN_RADIUS_MAX

local TARGET_TWEEN_TIME = 1.5 -- Candle burn time animation duration.
local GIFTS_SECONDS_PER_SPAWN = 2 * FRAMES -- Tied to the pop animation from wintersfeastfuel.
local GIFTS_SECONDS_FOR_FINAL_SPAWN = (12 + 2) * FRAMES -- Tied to the final animations from wintersfeastfuel and wintersfeastcandle.

local MAX_NIGHTSBURNT = TUNING.WINTERSFEASTCANDLE.MAX_NIGHTSBURNT
local TOTAL_DAY_TIME = TUNING.TOTAL_DAY_TIME
local MIN_TIME_NEEDED_TO_START_EVENT = TUNING.WINTERSFEASTCANDLE.MIN_TIME_NEEDED_TO_START_EVENT
local EVENT_TIME = TUNING.WINTERSFEASTCANDLE.EVENT_TIME

local BUG_EVENTS = {
    FLYBACK = "flyback",
    FLYAWAY = "flyaway",
    NOSCURRY = "noscurry",
}

local function OnHammered(inst, worker)
    local recipe = AllRecipes[inst.prefab]
    if recipe ~= nil then
        local recipeloot = inst.components.lootdropper:GetRecipeLoot(recipe)
        local hascheer = inst.hascheer:value()
        for _, prefab in ipairs(recipeloot) do
            if hascheer or prefab ~= HOLIDAYCHEERPREFAB then
                inst.components.lootdropper:SpawnLootPrefab(prefab)
            end
        end
    end

    local fx = SpawnPrefab("collapse_small")
    fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
    fx:SetMaterial("metal")

    inst:Remove()
end

local function OnHit(inst, worker)
    inst.AnimState:PlayAnimation("hit")
    inst.AnimState:PushAnimation("idle", true)
    inst.SoundEmitter:PlaySound(sounds.hit)
end

local function GetStatus(inst)
    if inst.suspendedevent:value() then
        if TheWorld:HasTag("cave") then
            return "CAVE"
        end
        return "SUSPENDED"
    end
    if not inst.hascheer:value() then
        return "UNLIT"
    end
    return nil
end

local function IsNotEnoughTimeToStartEvent()
    local remainingtime = TOTAL_DAY_TIME * (1 - TheWorld.state.time)
    local mintime = MIN_TIME_NEEDED_TO_START_EVENT
    return remainingtime < mintime
end

local function OnAcceptItem(inst, giver, item, count)
    inst.SoundEmitter:PlaySound(sounds.placedcheer)
    inst:SetHasCheer(true)
end

local function AbleToAcceptTest(inst, item)
    if item.prefab ~= HOLIDAYCHEERPREFAB then
        return false
    end
    if IsNotEnoughTimeToStartEvent() then
        return false, "WINTERSFEASTCANDLE_NOTIME"
    end
    return true
end

local function AddTrader(inst)
    if inst.components.trader == nil then
        inst:AddComponent("trader")
        inst.components.trader:SetAbleToAcceptTest(AbleToAcceptTest)
        inst.components.trader:SetOnAccept(OnAcceptItem)
        inst.components.trader.acceptnontradable = true
    end
end

local function OnBuilt(inst)
    inst.AnimState:PlayAnimation("place")
    inst.AnimState:PushAnimation("idle", true)
    inst.SoundEmitter:PlaySound(sounds.place)
    inst:SetHasCheer(true)
    inst:SetNightsBurnt(0)
end

-----------------------------------

local function CalcCameraOffset(dt, params, parent, dist_sq)
    local inst = params.source
    local range = params.maxrange - params.minrange
    local perc = (range ~= 0 and ((params.maxrange - math.sqrt(dist_sq)) / range))
    return Vector3(0, 1.5 + (1 + 0.5 * (1 - inst.candlefx.currentpercent)) * perc)
end

local function OnFocusCamera(inst)
    if inst._camerafocusvalue > FRAMES then
        inst._camerafocusvalue = inst._camerafocusvalue - FRAMES
        local k = math.min(1, inst._camerafocusvalue) / 1
        TheFocalPoint.components.focalpoint:StartFocusSource(inst, nil, nil, 16 * k, 32 * k, 3, nil, CalcCameraOffset)
    else
        inst._camerafocustask:Cancel()
        inst._camerafocustask = nil
        inst._camerafocusvalue = nil
        TheFocalPoint.components.focalpoint:StopFocusSource(inst)
    end
end

local function OnCameraFocusDirty(inst)
    inst._camerafocusvalue = 3.5
    if inst._camerafocustask == nil then
        inst._camerafocustask = inst:DoPeriodicTask(0, OnFocusCamera)
        OnFocusCamera(inst)
    end
end

local function PushCameraFocus(inst)
    inst._camerafocus:push()
    if not TheNet:IsDedicated() then
        OnCameraFocusDirty(inst)
    end
end

-----------------------------------

local function FailEvent(inst)
    inst.eventstate = EVENTSTATE.FAIL
    inst:StopEvent()
end

local function PushEventToTrackedBugs(inst, event)
    local persists = event ~= BUG_EVENTS.FLYAWAY
    for bug, _ in pairs(inst.bugs) do
        bug:PushEvent(event, {candle = inst})
        bug.persists = persists
    end
end

local function TrackBug(inst, bug)
    if inst.bugs[bug] == nil then -- inst.bugs is a tri state value of nil, false, and true.
        inst.bugs[bug] = false
        inst.bugcount = inst.bugcount + 1
    end
end

local function UntrackBug(inst, bug)
    if inst.bugs[bug] ~= nil then -- inst.bugs is a tri state value of nil, false, and true.
        inst:SetBugRinging(bug, false)
        inst.bugs[bug] = nil
        inst.bugcount = inst.bugcount - 1
    end
end

local function SetBugRinging(inst, bug, ringing)
    if inst.bugs[bug] ~= nil then -- inst.bugs is a tri state value of nil, false, and true.
        if inst.bugs[bug] ~= ringing then
            inst.bugs[bug] = ringing
            if ringing then
                inst.ringingbugcount = inst.ringingbugcount + 1
                local glowintensity = math.clamp(inst.ringingbugcount, 0, 3)
                inst.glowintensity:set(glowintensity)
                if not TheNet:IsDedicated() then
                    inst:UpdateGlowIntensity()
                end
                if inst.ringingbugcount >= BUGS_SIMULTANEOUSLY_RINGING_TO_BREAK_FLAME then
                    -- TODO camera focus?
                    if inst.ringingbugfailtask == nil then
                        inst.ringingbugfailtask = inst:DoTaskInTime(1, FailEvent)
                    end
                end
            else
                inst.ringingbugcount = inst.ringingbugcount - 1
                local glowintensity = math.clamp(inst.ringingbugcount, 0, 3)
                inst.glowintensity:set(glowintensity)
                if not TheNet:IsDedicated() then
                    inst:UpdateGlowIntensity()
                end
                if inst.ringingbugcount < BUGS_SIMULTANEOUSLY_RINGING_TO_BREAK_FLAME then
                    if inst.ringingbugfailtask then
                        inst.ringingbugfailtask:Cancel()
                        inst.ringingbugfailtask = nil
                    end
                end
            end
        end
    end
end

local function GetMaxBugs(inst)
    local nightsburnt = inst.components.counter:GetCount(COUNTER.NIGHTSBURNT)
    return BUGS_MAX_SPAWNED_PER_CANDLE + (BUGS_MAX_SPAWNED_INCREASE_NIGHT * nightsburnt)
end

local function NoHoles(pt)
    return not TheWorld.Map:IsPointNearHole(pt)
end

local function TryToSpawnBug(inst, delay)
    local maxbugs = GetMaxBugs(inst)
    if inst.bugcount >= maxbugs then
        return false -- false means we can do the full reschedule time
    end

    local x, y, z = inst.Transform:GetWorldPosition()
    local pt = Vector3(x, 0, z)
    local offset
    for radius = BUGS_SPAWN_RADIUS_MAX + math.random() * 4, 1, -1 do
        offset = FindWalkableOffset(pt, math.random() * TWOPI, radius, 8, false, true, NoHoles)
        if offset then
            pt = pt + offset
            break
        end
    end

    if not offset then
        return nil -- nil means reschedule for a short time
    end

    local bug = SpawnPrefab("wintersfeastbug")
    bug.Transform:SetPosition(pt:Get())
    inst:TrackBug(bug)
    bug.components.entitytracker:TrackEntity("candle", inst)
    bug.sg:GoToState("flybackdelay", delay or math.random())
    return bug
end

local function OnBugAdded(inst, data)
    if data and data.bug then
        inst:TrackBug(data.bug)
    end
end

local function OnBugRemoved(inst, data)
    if data and data.bug then
        inst:UntrackBug(data.bug)
    end
end

local function OnBugStartRinging(inst, data)
    if data and data.bug then
        inst:SetBugRinging(data.bug, true)
    end
end

local function OnBugStopRinging(inst, data)
    if data and data.bug then
        inst:SetBugRinging(data.bug, false)
    end
end

local function SpawnGift(inst, gifttype)
    local x, y, z = inst.Transform:GetWorldPosition()
    local gift = SpawnPrefab("gift")
    local items = {}
    if gifttype == GIFTS.BADGIFT then
        local surprise = SpawnPrefab("giftsurprisenojiggle")
        surprise:SetCreatureSurprise("hound")
        table.insert(items, surprise)
        for i = 1, 4 - #items do -- Padding to make the gift large visually
            table.insert(items, SpawnPrefab("giftsurprisenojiggle"))
        end
    else
        local fully_decorated = gifttype == GIFTS.BIGGIFT
        local loot = GetNiceWinterTreeGiftLoot(fully_decorated)

        for _, v in ipairs(loot) do
            local item = SpawnPrefab(v.prefab)
            if item then
                if item.components.stackable then
                    item.components.stackable:SetStackSize(math.max(1, v.stack or 1))
                end
                table.insert(items, item)
            end
        end

        table.insert(items, SpawnPrefab("wintersfeastfuel")) -- refund the fuel, good job for defending against the bugz

        if gifttype == GIFTS.STOCKINGBLUEPRINT then
            table.insert(items, SpawnPrefab("wintersfeaststocking_blueprint"))
        elseif gifttype == GIFTS.ORNAMENTBLUEPRINT then
            table.insert(items, SpawnPrefab("wintersfeastbug_ornament_blueprint"))
        elseif gifttype == GIFTS.ARMORBLUEPRINT then
            table.insert(items, SpawnPrefab("armor_wintersfeastbug_blueprint"))
        elseif gifttype == GIFTS.BUGBELLBLUEPRINT then
            table.insert(items, SpawnPrefab("wintersfeastbug_bugbell_blueprint"))
        elseif gifttype == GIFTS.SINGINGSHELLBLUEPRINT then
            table.insert(items, SpawnPrefab("singingshell_wintersfeastbug_item_blueprint"))
        elseif fully_decorated then -- gifttype == GIFTS.BIGGIFT
            table.insert(items, SpawnPrefab("chesspiece_wintersfeastbug_sketch"))
            table.insert(items, SpawnPrefab("iceskater_wfhat"))
        end
    end
    gift.components.unwrappable:WrapItems(items)
    for _, v in ipairs(items) do
        v:Remove()
    end
    gift.Transform:SetPosition(x, y, z)
    Launch2(gift, inst, 2, 0.5, 0.5, 1.2, 6)
end

-----------------------------------

local function OnSuspendedEventDirty(inst)
    inst:UpdateBurning()
end

local function PushMusic(inst)
    if ThePlayer ~= nil and ThePlayer:IsNear(inst, 30) then
        ThePlayer:PushEvent("triggeredevent", { name = "wintersfeastcandle", duration = .5 })
    end
end

local function OnEventActiveDirty(inst)
    inst:UpdateGlowVisible()

    if inst.eventactive:value() then
        if inst._musictask == nil then
            inst._musictask = inst:DoPeriodicTask(0.25, PushMusic)
            PushMusic(inst)
        end
    elseif inst._musictask then
        inst._musictask:Cancel()
        inst._musictask = nil
    end
end

local function OnGlowIntensityDirty(inst)
    inst:UpdateGlowIntensity()
end

local function UpdateSuspendedEvent(inst)
    if TheWorld:HasTag("cave") then
        inst.suspendedevent:set(true)
    elseif inst.hascheer:value() then
        inst.suspendedevent:set(IsNotEnoughTimeToStartEvent())
    else
        inst.suspendedevent:set(false)
    end
    if not TheNet:IsDedicated() then
        OnSuspendedEventDirty(inst)
    end
    inst:UpdateLight()
end

local function OnEntityWake(inst)
    if inst.fail_event_task then
        inst.fail_event_task:Cancel()
        inst.fail_event_task = nil
    end
end

local function OnEntitySleep(inst)
    if inst.eventstate == EVENTSTATE.GOOD and inst.fail_event_task == nil then
        inst.fail_event_task = inst:DoTaskInTime(8, FailEvent)
    end
end

local CANDLEEVENT = nil -- only one candle event at a time, set to an inst
function GetCurrentEventCandle() -- for wintersfeastbugbrain
    return CANDLEEVENT
end

local function TryToStartEvent(inst)
    if CANDLEEVENT then
        inst:SetEventActive(false)
        return false
    end

    if not inst.hascheer:value() then
        inst:SetEventActive(false)
        return false
    end

    if inst.eventstate ~= EVENTSTATE.NONE then
        inst:SetEventActive(false)
        return false
    end

    inst:UpdateSuspendedEvent()
    if inst.suspendedevent:value() then
        inst:SetEventActive(false)
        return false
    end

    CANDLEEVENT = inst
    inst:SetEventActive(true)
    PushCameraFocus(inst)
    local nightsburnt = inst.components.counter:GetCount(COUNTER.NIGHTSBURNT)
    local soundid = (nightsburnt >= 6 and "6") or (nightsburnt >= 3 and "3") or "1"
    inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/warning_night"..soundid)

    local x, y, z = inst.Transform:GetWorldPosition()
    for i, player in ipairs(FindPlayersInRange(x, y, z, BUGS_SPAWN_RADIUS_MAX + 4, true)) do
        if (i % 2 == 1) then
            player:DoTaskInTime(2 + 1.5 * math.random(), inst.PushEvent, "wintersfeastcandlebegin")
        end
    end

    inst.eventstate = EVENTSTATE.GOOD
    if inst:IsAsleep() then
        OnEntitySleep(inst)
    end

    PushEventToTrackedBugs(inst, BUG_EVENTS.NOSCURRY)

    if not inst.components.timer:TimerExists(TIMERS.BUGSPAWN) then
        inst.components.timer:StartTimer(TIMERS.BUGSPAWN, GetRandomWithVariance(BUGS_SECONDS_INITIAL_WAVE_DELAY, BUGS_SECONDS_INITIAL_WAVE_DELAY_VARIANCE))
    end
    if not inst.components.timer:TimerExists(TIMERS.EVENT) then
        inst.components.timer:StartTimer(TIMERS.EVENT, EVENT_TIME)
    end

    return true
end

local function StopEvent(inst)
    if inst.ringingbugfailtask then
        inst.eventstate = EVENTSTATE.FAIL
    end
    if inst.eventstate == EVENTSTATE.NONE or inst.eventstate == EVENTSTATE.FINISH then
        return
    end

    CANDLEEVENT = nil
    inst:SetEventActive(false)
    PushCameraFocus(inst)
    inst.components.timer:StopTimer(TIMERS.BUGSPAWN)
    inst.components.timer:StopTimer(TIMERS.EVENT)
    PushEventToTrackedBugs(inst, BUG_EVENTS.FLYAWAY)
    if inst.fail_event_task then
        inst.fail_event_task:Cancel()
        inst.fail_event_task = nil
    end

    local gifttype
    local successfulnight = inst.hascheer:value() and (inst.eventstate == EVENTSTATE.GOOD)
    local isfinalgift = false
    if successfulnight then
        inst.components.counter:Increment(COUNTER.NIGHTSBURNT)
        inst:SetNightsBurnt(inst.components.counter:GetCount(COUNTER.NIGHTSBURNT))

        -- SetNightsBurnt clamps the counter, so read it again.
        local nightsburnt = inst.components.counter:GetCount(COUNTER.NIGHTSBURNT)
        isfinalgift = nightsburnt >= MAX_NIGHTSBURNT
        gifttype = isfinalgift and GIFTS.BIGGIFT or NIGHTSBURNT_GIFTS[nightsburnt] or GIFTS.GIFT
        inst.SoundEmitter:PlaySound(sounds.fanfare)
    else
        gifttype = GIFTS.BADGIFT
        inst.SoundEmitter:PlaySound(sounds.extinguish)
    end

    table.insert(inst.pendinggifttypes, gifttype)
    if isfinalgift then
        inst.eventstate = EVENTSTATE.FINISH
        inst:SetFinalized()
    else
        inst.eventstate = EVENTSTATE.NONE
        if not inst.components.timer:TimerExists(TIMERS.GIFTSPAWN) then
            inst.components.timer:StartTimer(TIMERS.GIFTSPAWN, GIFTS_SECONDS_PER_SPAWN)
        end
        inst.SoundEmitter:PlaySound(sounds.cheerpopped)
    end
    inst:SetHasCheer(false)
end

local function SpawnPendingGifts(inst)
    local giftcount = #inst.pendinggifttypes
    if giftcount > 0 then
        for i = 1, giftcount do
            local gifttype = inst.pendinggifttypes[i]
            inst.pendinggifttypes[i] = nil
            inst:SpawnGift(gifttype)
        end
    end
end

local function OnIsNight(inst, isnight)
    if isnight then
        inst:TryToStartEvent()
    else
        inst:StopEvent()
    end
end

local function OnDayChange(inst)
    inst:StopEvent()
    inst:UpdateSuspendedEvent()
    if inst:IsValid() then
        -- In case we are in lights out world there is never a new night state.
        -- Defer to the next frame to avoid world state pending changes.
        inst:DoTaskInTime(0, inst.CheckNight)
    end
end

local function CheckNight(inst)
    inst:OnIsNight(TheWorld.state.isnight)
end

-----------------------------------

local function OnTimerDone(inst, data)
    if data.name == TIMERS.EVENT then
        inst:StopEvent()
    elseif data.name == TIMERS.BUGSPAWN then
        local succeswave = false

        local nightsburnt = inst.components.counter:GetCount(COUNTER.NIGHTSBURNT)
        local bugcount = BUGS_PER_WAVE + (nightsburnt >= 3 and TUNING.EXTRA_BUGS_COUNT or 0)
        for i = 1, bugcount do
            -- false means we couldn't find offset, but if capped, we should reschedule for the full time.
            if inst:TryToSpawnBug(i - math.random()) ~= nil then
                succeswave = true
            end
        end

        if succeswave then
            local bug_seconds_per_wave = BUGS_SECONDS_PER_WAVE + (SUBTRACT_BUG_SECONDS_PER_WAVE * nightsburnt)
            inst.components.timer:StartTimer(TIMERS.BUGSPAWN, GetRandomWithVariance(bug_seconds_per_wave, BUGS_SECONDS_PER_WAVE_VARIANCE))
        else
            -- Reschedule to try again shortly.
            inst.components.timer:StartTimer(TIMERS.BUGSPAWN, 1)
        end
    elseif data.name == TIMERS.GIFTSPAWN then
        inst:SpawnPendingGifts()
    elseif data.name == TIMERS.LIGHTSOFF then
        inst.Light:Enable(false)
    end
end

-----------------------------------

local function OnSave(inst, data)
    if inst.eventstate ~= EVENTSTATE.NONE then
        data.eventstate = inst.eventstate
    end
    if inst.hascheer:value() then
        data.hascheer = true
    end
    if #inst.pendinggifttypes > 0 then
        data.pendinggifttypes = inst.pendinggifttypes
    end
end

local function OnLoad(inst, data)
    inst:SetNightsBurnt(inst.components.counter:GetCount(COUNTER.NIGHTSBURNT))
    if data then
        if data.eventstate then
            inst.eventstate = EVENTSTATE[data.eventstate]
        end
        if data.pendinggifttypes then
            inst.pendinggifttypes = data.pendinggifttypes
        end
        if data.hascheer then -- This should be last since it calls inst:CheckNight to resume an event.
            inst:SetHasCheer(true)
        end
        if inst.eventstate == EVENTSTATE.GOOD then
            CANDLEEVENT = inst
            inst:SetEventActive(true)
        elseif inst.eventstate == EVENTSTATE.FINISH then -- Should be mutually exclusive to having cheer but save state safety in case a mod does something.
            inst:RemoveComponent("trader")
            inst:SetFinalized()
        end
    end
end

local function OnRemove(inst)
    PushEventToTrackedBugs(inst, BUG_EVENTS.FLYAWAY)
    if CANDLEEVENT == inst then
        CANDLEEVENT = nil
    end
end

-------

local function CreateGlowFX(inst, glowintensity)
    local fx = CreateEntity()

    fx:AddTag("CLASSIFIED")
    fx:AddTag("NOCLICK")
    --[[Non-networked entity]]
    fx.persists = false

    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:AddFollower()

    fx.AnimState:SetBank("wintersfeastcandle")
    fx.AnimState:SetBuild("wintersfeastcandle")
    fx.AnimState:PlayAnimation("glow_pre", false)
    if glowintensity == 0 then
        fx.AnimState:PushAnimation("glow_loop", true)
    else
        fx.AnimState:PushAnimation("glow_" .. tostring(glowintensity) .. "_loop", true)
    end
    fx.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
    fx.AnimState:SetLightOverride(1)

    fx.entity:SetParent(inst.entity)
    fx.Follower:FollowSymbol(inst.GUID, "flame_follow", 0, 0, 0, true)

    return fx
end

local function flame_OnRemoveEntity(inst)
	ClearRingDistortion(inst._fxguid)
end

local function flame_PostUpdate(inst)
    if inst.AnimState:IsCurrentAnimation("flame_fail") then
        local t = inst.AnimState:GetCurrentAnimationTime()
        local duration = 0.66
        if t < duration then
            local starttime = FRAMES * 3
            if t <= starttime then
                return
            end
	    	local w, h = TheSim:GetScreenSize()
	    	if w > 0 and h > 0 then
                local x, y, z = inst.Transform:GetWorldPosition()
	    		local px, py = TheSim:GetScreenPos(x, y + .25, z)
	    		px = px / w
	    		py = py / h

                local aspect_ratio = w / h
                local time = Remap(t, starttime, duration, 0, 1)
                local inner_radius, outer_radius, ring_width_inner, ring_width_outer, spacing_power, inner_fade_amount, strength, ring_count, phase = Effect_CandleFlameRipple(time)

                if inst._fxguid == nil then
                    inst._fxguid = GetNextVisualEffectGUID()
                end
                if PushRingDistortion(
                    inst._fxguid, px, py, px, py, aspect_ratio,
                    inner_radius, outer_radius, ring_width_inner, ring_width_outer,
                    spacing_power, inner_fade_amount, strength,
                    ring_count, phase
                )
                then
                    inst.OnRemoveEntity = flame_OnRemoveEntity
                    return
                end
            end
        end
    end

	if inst._fxguid then
		ClearRingDistortion(inst._fxguid)
	end
	inst.OnRemoveEntity = nil
    inst:RemoveComponent("updatelooper")
end

local function flame_PlayFail(inst)
    inst.AnimState:PlayAnimation("flame_fail")
    if not inst.components.updatelooper then
	    inst:AddComponent("updatelooper")
	    inst.components.updatelooper:AddPostUpdateFn(flame_PostUpdate)
    end
end

local function CreateFlameFX(inst, isplacer)
    local fx = CreateEntity()

    fx:AddTag("FX")
    --[[Non-networked entity]]
	fx.entity:SetCanSleep(not isplacer)
    fx.persists = false

    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:AddFollower()

    fx.AnimState:SetBank("wintersfeastcandle")
    fx.AnimState:SetBuild("wintersfeastcandle")
    fx.AnimState:SetRayTestOnBB(true)

    fx.entity:SetParent(inst.entity)
    fx.Follower:FollowSymbol(inst.GUID, "flame_follow", 0, 0, 0, true)

    if not isplacer then
        fx.PlayFail = flame_PlayFail
        fx.entity:AddSoundEmitter()
        fx.SoundEmitter:PlaySound("grotto/common/chandelier_LP", "fireloop")

        fx.AnimState:PlayAnimation("flame", true)
        fx.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
        fx.AnimState:SetTime(fx.AnimState:GetCurrentAnimationLength() * math.random())
        fx.AnimState:SetLightOverride(0.7)

        inst:ListenForEvent("onremove", function() inst.flame = nil end, fx)
    else
        fx.AnimState:SetPercent("flame", 0)
    end

    return fx
end

local function OnUpdateLoop_fx(inst, dt)
    inst.t = inst.t + dt
    local visualpercent
    if inst.t < TARGET_TWEEN_TIME then
        visualpercent = inst.currentpercent + easing.inOutQuad(inst.t, 0, inst.desiredpercent - inst.currentpercent, TARGET_TWEEN_TIME)
    else
        inst.currentpercent = inst.desiredpercent
        inst.desiredpercent = nil
        inst.t = nil
        inst.components.updatelooper:RemoveOnUpdateFn(OnUpdateLoop_fx)
        visualpercent = inst.currentpercent
        local parent = inst.entity:GetParent()
        if parent then
            parent:UpdateBurning(true)
        end
    end
    inst.currentpercent = visualpercent
    inst.AnimState:SetPercent("candle", visualpercent)
end

local function SetNightsBurnt_fx(inst, nightsburnt, instant)
    local percent = nightsburnt / MAX_NIGHTSBURNT
    if instant then
        if inst.t then
            inst.t = nil
            inst.components.updatelooper:RemoveOnUpdateFn(OnUpdateLoop_fx)
        end
        inst.desiredpercent = nil
        inst.currentpercent = percent
        inst.AnimState:SetPercent("candle", inst.currentpercent)
    else
        inst.desiredpercent = percent
        local parent = inst.entity:GetParent()
        if parent then
            parent:UpdateBurning()
        end
        if inst.flame then
            inst.flame.AnimState:PlayAnimation("flame_transition")
            inst.flame.AnimState:PushAnimation("flame", true)
            if inst.flame.AnimState:IsCurrentAnimation("flame_fail") then
                inst.flame:RemoveEventCallback("animover", inst.flame.Remove)
            end
        end
        if not inst.t then
            inst.t = 0
            inst.components.updatelooper:AddOnUpdateFn(OnUpdateLoop_fx)
            OnUpdateLoop_fx(inst, 0)
        end
    end
end

local function SetBurning_fx(inst, burning, successnight)
    if burning then
        if not inst.flame then
            inst.flame = CreateFlameFX(inst)
        end
        inst.AnimState:SetLightOverride(0.5)
    else
        if inst.flame then
            if successnight then
                inst.flame:Remove()
                inst.flame = nil
            else
                inst.flame:PlayFail()
                inst.flame:ListenForEvent("animover", inst.flame.Remove)
            end
        end
        inst.AnimState:SetLightOverride(0)
    end
end

local function CreateCandleFX(inst, isplacer)
    local fx = CreateEntity()

    fx:AddTag("FX")
    --[[Non-networked entity]]
	fx.entity:SetCanSleep(not isplacer)
    fx.persists = false

    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:AddFollower()

    fx.AnimState:SetBank("wintersfeastcandle")
    fx.AnimState:SetBuild("wintersfeastcandle")
    fx.AnimState:SetPercent("candle", 0)

    fx.entity:SetParent(inst.entity)
    fx.Follower:FollowSymbol(inst.GUID, "follow_candle", 0, 0, 0, true)

    if not isplacer then
        fx.currentpercent = 0
        --fx.desiredpercent = nil
        --fx.t = nil -- If t is not nil then updatelooper is active.
        fx:AddComponent("updatelooper")

        fx.SetNightsBurnt = SetNightsBurnt_fx
        fx.SetBurning = SetBurning_fx
    else
        fx.flame = CreateFlameFX(fx, true)
    end

    return fx
end

local function CreateHolidayCheerFX(inst, isplacer)
    local fx = CreateEntity()

    fx:AddTag("FX")
    --[[Non-networked entity]]
	fx.entity:SetCanSleep(not isplacer)
    fx.persists = false

    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:AddFollower()

    fx.AnimState:SetBank("wintersfeastfuel")
    fx.AnimState:SetBuild("wintersfeastfuel")
    fx.AnimState:HideSymbol("ground_shadow")
    fx.AnimState:HideSymbol("glow")

    if not isplacer then
        fx.AnimState:PlayAnimation("idle_loop", true)
    else
        fx.AnimState:SetPercent("idle_loop", 0)
    end

    fx.entity:SetParent(inst.entity)
    fx.Follower:FollowSymbol(inst.GUID, "follow_holidaycheer", 0, 0, 0, true)

    return fx
end

local function OnColourChanged(inst, r, g, b, a)
    for _, v in ipairs(inst.highlightchildren) do
        v.AnimState:SetAddColour(r, g, b, a)
    end
end

local function OnNightsBurntDirty(inst)
    local nightsburnt = inst.nightsburnt:value()
    local instant = (inst.nightsburnt_old + 1) ~= nightsburnt -- If the adjustment is more than 1 day consider it instant for display.
    inst.nightsburnt_old = nightsburnt
    for _, v in ipairs(inst.highlightchildren) do
        if v.SetNightsBurnt then
            v:SetNightsBurnt(nightsburnt, instant)
        end
    end
end

local function SetNightsBurnt(inst, nightsburnt)
    nightsburnt = math.min(nightsburnt, MAX_NIGHTSBURNT) -- The counter could be larger if TUNING is reduced after a saved state.
    inst.components.counter:Set(COUNTER.NIGHTSBURNT, nightsburnt)
    inst.nightsburnt:set(nightsburnt)
    if not TheNet:IsDedicated() then
        OnNightsBurntDirty(inst)
    end
end

local function OnHasCheerDirty(inst)
    local hascheer = inst.hascheer:value()
    if hascheer then
        if not inst.cheerfx then
            inst.cheerfx = CreateHolidayCheerFX(inst)
        end
    else
        if inst.cheerfx then
            if inst.finalizedcheerfx then
                inst.cheerfx:Remove()
            else
                inst.cheerfx.AnimState:PlayAnimation("pop")
                inst.cheerfx:ListenForEvent("animover", inst.cheerfx.OnRemove)
            end
            inst.cheerfx = nil
        end
    end
    inst:UpdateBurning()
end

local function SetHasCheer(inst, hascheer)
    if inst.hascheer:value() ~= hascheer then
        inst.hascheer:set(hascheer)
        if not TheNet:IsDedicated() then
            OnHasCheerDirty(inst)
        end

        if hascheer then
            inst:RemoveComponent("trader")
            inst:WatchWorldState("isnight", inst.OnIsNight)
            inst:WatchWorldState("cycles", inst.OnDayChange)
            inst:CheckNight()
        else
            inst:StopWatchingWorldState("isnight", inst.OnIsNight)
            inst:StopWatchingWorldState("cycles", inst.OnDayChange)
            inst:StopEvent() -- Just in case SetHasCheer is called externally.
            if inst.eventstate == EVENTSTATE.NONE then
                inst:AddTrader()
            end
        end
        inst:UpdateLight() -- After CheckNight and StopEvent for light status updates.
    end
end

local function UpdateLight(inst)
    inst.components.timer:StopTimer(TIMERS.LIGHTSOFF)
    local visibleflame = (not inst.suspendedevent:value() and inst.hascheer:value()) -- Not the same checks for client.
    if visibleflame then
        inst.Light:Enable(true)
    else --if inst.Light:IsEnabled() then
        inst.components.timer:StartTimer(TIMERS.LIGHTSOFF, TARGET_TWEEN_TIME)
    end
end

local function UpdateFinalizedCheerFX(inst)
    inst.AnimState:PlayAnimation("growandpop")
    inst:ListenForEvent("animover", inst.OnRemove)
end

local function OnFinalizedDirty(inst)
    if not inst.finalizedcheerfx then
        if inst.cheerfx then
            inst.cheerfx:Remove()
            inst.cheerfx = nil
        end

        inst.finalizedcheerfx = CreateHolidayCheerFX(inst)

        inst.finalizedcheerfx.AnimState:PlayAnimation("idle_loop", true)
        inst.finalizedcheerfx:DoTaskInTime(TARGET_TWEEN_TIME, UpdateFinalizedCheerFX)
    end
end

local function ForceFinalized(inst)
    inst:SpawnPendingGifts()
    inst:Remove()
end

local function StartFinalizedAnimation(inst)
    inst.AnimState:PlayAnimation("break")
    inst.SoundEmitter:PlaySound(sounds.broke)
    inst:ListenForEvent("animover", ForceFinalized)
    inst.components.timer:StopTimer(TIMERS.GIFTSPAWN)
    inst.components.timer:StartTimer(TIMERS.GIFTSPAWN, GIFTS_SECONDS_FOR_FINAL_SPAWN)
end

local function EnableActiveLight(inst, enable)
    if enable then
        inst.Light:SetRadius(12)
        inst.Light:SetFalloff(0.7)
        inst.Light:SetIntensity(.8)
    else
        inst.Light:SetRadius(2)
        inst.Light:SetFalloff(1.5)
        inst.Light:SetIntensity(.5)
    end
end

local function UpdateGlowVisible_Client(inst)
    local eventactive = inst.eventactive:value()
    EnableActiveLight(inst, eventactive)
    local glowintensity = inst.glowintensity:value()
    if eventactive then
        if not inst.glowfx then
            inst.glowfx = CreateGlowFX(inst.candlefx, glowintensity)
            inst:ListenForEvent("onremove", function() inst.glowfx = nil end, inst.glowfx)
        else
            inst.glowfx:RemoveEventCallback("animover", inst.Remove)
            inst.glowfx.AnimState:PushAnimation("glow_pre", false)
            if glowintensity == 0 then
                inst.glowfx.AnimState:PushAnimation("glow_loop", true)
            else
                inst.glowfx.AnimState:PushAnimation("glow_" .. tostring(glowintensity) .. "_loop", true)
            end
        end
    else
        if inst.glowfx then
            if glowintensity == 3 then
                inst.glowfx.AnimState:PlayAnimation("glow_3_pst")
            else
                inst.glowfx.AnimState:PlayAnimation("glow_pst")
            end
            inst.glowfx:ListenForEvent("animover", inst.Remove)
        end
    end
end

local function UpdateGlowIntensity_Client(inst)
    if inst.glowfx then
        local glowintensity = inst.glowintensity:value()
        local frame = inst.glowfx.AnimState:GetCurrentAnimationFrame()
        if inst.glowfx.AnimState:IsCurrentAnimation("glow_pre") then
            inst.glowfx.AnimState:PlayAnimation("glow_pre", false)
            inst.glowfx.AnimState:SetFrame(frame)
            if glowintensity == 0 then
                inst.glowfx.AnimState:PushAnimation("glow_loop", true)
            else
                inst.glowfx.AnimState:PushAnimation("glow_" .. tostring(glowintensity) .. "_loop", true)
            end
        elseif inst.glowfx.AnimState:IsCurrentAnimation("glow_pst") or inst.glowfx.AnimState:IsCurrentAnimation("glow_3_pst") then
            if not inst.ringingbugfailtask then -- Server is client hack check so it does not change the animation for the pst when the bugs are told to fly away.
                if glowintensity == 3 then
                    inst.glowfx.AnimState:PlayAnimation("glow_3_pst")
                else
                    inst.glowfx.AnimState:PlayAnimation("glow_pst")
                end
                inst.glowfx.AnimState:SetFrame(frame)
            end
        else -- Inside a glow loop anim.
            if glowintensity == 0 then
                inst.glowfx.AnimState:PlayAnimation("glow_loop", true)
            else
                inst.glowfx.AnimState:PlayAnimation("glow_" .. tostring(glowintensity) .. "_loop", true)
            end
            inst.glowfx.AnimState:SetFrame(frame)
        end
    end
end

local function SetEventActive(inst, active)
    if active ~= inst.eventactive:value() then
        inst.eventactive:set(active)
        if not TheNet:IsDedicated() then
            OnEventActiveDirty(inst)
        else
            EnableActiveLight(inst, active)
        end

        if active then
            inst.SoundEmitter:PlaySound("wintersfeast2026/candle/burning_nighttime_LP", "night_lp")
        else
            inst.SoundEmitter:KillSound("night_lp")
        end
    end
end

local function SetFinalized(inst)
    if inst:IsAsleep() then
        ForceFinalized(inst)
    else
        inst.finalized:set(true)
        if not TheNet:IsDedicated() then
            OnFinalizedDirty(inst)
        end
        inst:DoTaskInTime(TARGET_TWEEN_TIME, StartFinalizedAnimation)
        inst.OnEntitySleep = ForceFinalized
    end
end

local function UpdateBurning_Client(inst, nightsuccess)
    local visibleflame = inst:HasVisibleFlame()
    for _, v in ipairs(inst.highlightchildren) do
        if v.SetBurning then
            v:SetBurning(visibleflame, nightsuccess)
        end
    end
end

local function HasVisibleFlame_Client(inst)
    return (not inst.suspendedevent:value() and inst.hascheer:value())
        or (inst.candlefx and inst.candlefx.desiredpercent) -- transitioning
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.entity:AddLight()
    inst.entity:AddNetwork()

    inst:SetDeploySmartRadius(1.6) --recipe min_spacing/2
    MakeObstaclePhysics(inst, 0.6, 1.2)

    inst.MiniMapEntity:SetIcon("wintersfeastcandle.png")

    inst.Light:SetRadius(2)
    inst.Light:SetFalloff(1.5)
    inst.Light:SetIntensity(.5)
    inst.Light:SetColour(150/255, 150/255, 250/255)
    inst.Light:Enable(false)
    inst.Light:EnableClientModulation(true)

    inst:AddTag("structure")
    --trader, alltrader (from trader component) added to pristine state for optimization
    inst:AddTag("trader")
    inst:AddTag("alltrader")

    inst.AnimState:SetBank("wintersfeastcandle")
    inst.AnimState:SetBuild("wintersfeastcandle")
    inst.AnimState:PlayAnimation("idle", true)

    inst:AddComponent("colouraddersync")

    inst._camerafocus = net_event(inst.GUID, "wintersfeastcandle._camerafocus")
    inst._camerafocustask = nil
    inst.hascheer = net_bool(inst.GUID, "wintersfeastcandle.hascheer", "hascheerdirty")
    inst.suspendedevent = net_bool(inst.GUID, "wintersfeastcandle.suspendedevent", "suspendedeventdirty")
    inst.eventactive = net_bool(inst.GUID, "wintersfeastcandle.eventactive", "eventactivedirty")

    inst.glowintensity = net_tinybyte(inst.GUID, "wintersfeastcandle.glowintensity", "glowintensitydirty")

    local nightsburnt_net_enum = GetIdealUnsignedNetVarForCount(MAX_NIGHTSBURNT)
    inst.nightsburnt = nightsburnt_net_enum(inst.GUID, "wintersfeastcandle.nightsburnt", "nightsburntdirty")
    inst.nightsburnt_old = -2 -- set to -2 so that init nights burnt is always instant

    inst.finalized = net_bool(inst.GUID, "wintersfeastcandle.finalized", "finalizeddirty")

    if not TheNet:IsDedicated() then
        inst.candlefx = CreateCandleFX(inst, false)
        inst.highlightchildren = { inst.candlefx }
        inst.components.colouraddersync:SetColourChangedFn(OnColourChanged)
    end

    inst.UpdateBurning = UpdateBurning_Client
    inst.HasVisibleFlame = HasVisibleFlame_Client
    inst.UpdateGlowVisible = UpdateGlowVisible_Client
    inst.UpdateGlowIntensity = UpdateGlowIntensity_Client

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        inst:ListenForEvent("wintersfeastcandle._camerafocus", OnCameraFocusDirty)
        inst:ListenForEvent("hascheerdirty", OnHasCheerDirty)
        inst:ListenForEvent("suspendedeventdirty", OnSuspendedEventDirty)
        inst:ListenForEvent("eventactivedirty", OnEventActiveDirty)
        inst:ListenForEvent("glowintensitydirty", OnGlowIntensityDirty)
        inst:ListenForEvent("nightsburntdirty", OnNightsBurntDirty)
        inst:ListenForEvent("finalizeddirty", OnFinalizedDirty)
        return inst
    end

    if CREATING_SCRAPBOOK_DATA then
        inst.scrapbook_anim = "scrapbook"
    end

    inst.TryToStartEvent = TryToStartEvent
    inst.StopEvent = StopEvent
    inst.SpawnPendingGifts = SpawnPendingGifts
    inst.OnTimerDone = OnTimerDone
    inst.OnIsNight = OnIsNight
    inst.OnDayChange = OnDayChange
    inst.CheckNight = CheckNight
    inst.SetNightsBurnt = SetNightsBurnt
    inst.SetHasCheer = SetHasCheer
    inst.UpdateSuspendedEvent = UpdateSuspendedEvent
    inst.AddTrader = AddTrader
    inst.TrackBug = TrackBug
    inst.UntrackBug = UntrackBug
    inst.SetBugRinging = SetBugRinging
    inst.TryToSpawnBug = TryToSpawnBug
    inst.SpawnGift = SpawnGift
    inst.UpdateLight = UpdateLight
    inst.SetEventActive = SetEventActive
    inst.SetFinalized = SetFinalized

    inst.pendinggifttypes = {} -- Saved.
    inst.bugs = {} -- Not saved.
    inst.bugcount = 0 -- Not saved.
    inst.ringingbugcount = 0 -- Not saved.

    inst:AddTrader()

    inst:AddComponent("inspectable")
    inst.components.inspectable.getstatus = GetStatus

    inst:AddComponent("lootdropper")
    inst.components.lootdropper.droprecipeloot = false
    inst:AddComponent("workable")
    inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
    inst.components.workable:SetWorkLeft(4)
    inst.components.workable:SetOnFinishCallback(OnHammered)
    inst.components.workable:SetOnWorkCallback(OnHit)

    inst:AddComponent("hauntable")
    inst.components.hauntable:SetHauntValue(TUNING.HAUNT_TINY)

    inst:AddComponent("timer")
    inst:ListenForEvent("timerdone", inst.OnTimerDone)

    inst:AddComponent("counter")
    inst.components.counter:Set(COUNTER.NIGHTSBURNT, 0)

    inst.OnEntityWake = OnEntityWake
    inst.OnEntitySleep = OnEntitySleep
    inst.OnSave = OnSave
    inst.OnLoad = OnLoad

    inst:ListenForEvent("onbuilt", OnBuilt)
    inst:ListenForEvent("onbugadded", OnBugAdded)
    inst:ListenForEvent("onbugremoved", OnBugRemoved)
    inst:ListenForEvent("bugstartringing", OnBugStartRinging)
    inst:ListenForEvent("bugstopringing", OnBugStopRinging)
    inst:ListenForEvent("onremove", OnRemove)

    return inst
end

------------------------

local function placer_postinit(inst)
    inst.AnimState:SetPercent("idle", 0)
    inst.candlefx = CreateCandleFX(inst, true)
    inst.cheerfx = CreateHolidayCheerFX(inst, true)

    inst.components.placer:LinkEntity(inst.candlefx)
    inst.components.placer:LinkEntity(inst.candlefx.flame)
    inst.components.placer:LinkEntity(inst.cheerfx)
end

return Prefab("wintersfeastcandle", fn, assets, prefabs),
    MakePlacer("wintersfeastcandle_placer", "wintersfeastcandle", "wintersfeastcandle", "idle", nil, nil, nil, nil, nil, nil, placer_postinit)
