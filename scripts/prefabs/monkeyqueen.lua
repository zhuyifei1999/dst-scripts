local assets =
{
    Asset("ANIM", "anim/monkey_queen.zip"),
    Asset("MINIMAP_IMAGE", "monkey_queen"),
}

local prefabs =
{
    "dock_kit_blueprint",
    "boat_cannon_kit_blueprint",
    "cannonball_rock_item_blueprint",
    "dock_woodposts_item_blueprint",
    "turf_monkey_ground_blueprint",
    "mapscroll_pirate",
}

local WAKEUP_DIST = 10
local SLEEP_DIST = 15

local function on_accept_item(inst, giver, item)
    inst.sg:GoToState("getitem", { giver = giver, item = item })
    item:Remove()
end

local function on_refuse_item(inst, giver, item)
    inst.sg:GoToState("refuse")
end

local function able_to_accept_trade_test(inst, item, giver)
    local success = true
    local reason = nil

    if inst.sg:HasStateTag("busy") then
        success = false
        reason = "QUEENBUSY"
    end

    return success, reason
end

local function accept_trade_test(inst, item, giver)
    return item:HasTag("monkeyqueenbribe")
end

local function speech_override_fn(inst, speech)
    if not ThePlayer or ThePlayer:HasTag("wonkey") then
        return speech
    else
        return CraftMonkeySpeech()
    end
end

local function IsValidBribe(thing)
    return thing:HasTag("monkeyqueenbribe")
end
local function IsValidGivingMonkey(guy)
    return guy.components.inventory and guy.components.inventory:FindItem(IsValidBribe)
end

local MONKEY_MUST_TAGS = { "monkey", "pirate" }
local function FindGivingMonkey(inst, dist)
    return FindEntity(inst, dist, IsValidGivingMonkey, MONKEY_MUST_TAGS)
end

local function findwakereason(inst, dist)
    return FindClosestPlayerToInst(inst, dist, true) or FindGivingMonkey(inst, dist)
end

local function playerproxcheck(inst,dt)
    if findwakereason(inst, WAKEUP_DIST) then
        if inst.sg:HasStateTag("sleeping") then
            inst.sg:GoToState("wake")
        end
    elseif not findwakereason(inst, SLEEP_DIST) then
        if not inst.sg:HasAnyStateTag("sleeping", "channel", "busy") then
            inst.sg:GoToState("sleep")
        end
    end
end
local MONKEY_MUST = {"pirate"}
local function ontimerdone(inst, data)
    if data ~= nil then
        if data.name == "right_of_passage" then
            local x,y,z = inst.Transform:GetWorldPosition()
            local ents = TheSim:FindEntities(x, y, z, 40, MONKEY_MUST)
            for i, ent in ipairs(ents) do
                ent:DoTaskInTime(
                    math.random()* 2,
                    function() 
                        ent:PushEvent("victory",{say=STRINGS["MONKEY_BATTLECRY_TIME_UP"][math.random(1,#STRINGS["MONKEY_BATTLECRY_TIME_UP"])]} )
                    end)
            end
        end
    end
end

local function ontalk(inst, script)
    for i, text in ipairs(STRINGS.MONKEY_QUEEN_HAPPY) do
        if text == script then
            return nil
        end
    end

    for i, text in ipairs(STRINGS.MONKEY_QUEEN_BANANAS) do
        if text == script then
            return nil
        end
    end
    inst.SoundEmitter:PlaySound("monkeyisland/monkeyqueen/speak")
end

local function OnEntitySleep(inst)
    inst.SoundEmitter:KillSound("loop")
    inst:RemoveComponent("updatelooper")
end

local function OnEntityWake(inst)
    inst.SoundEmitter:PlaySound("monkeyisland/amb/island_amb_monkeys", "loop")
    inst:AddComponent("updatelooper")
    inst.components.updatelooper:AddOnUpdateFn(playerproxcheck)
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.entity:AddDynamicShadow()
    inst.entity:AddNetwork()

    inst.DynamicShadow:SetSize(6, 3.5)

    inst.MiniMapEntity:SetIcon("monkey_queen.png")
    inst.MiniMapEntity:SetPriority(1)

    inst.AnimState:SetBank("monkey_queen")
    inst.AnimState:SetBuild("monkey_queen")
    inst.AnimState:PlayAnimation("idle", true)

    --trader (from trader component) added to pristine state for optimization
    inst:AddTag("trader")
    inst:AddTag("shelter")
    inst:AddTag("monkey")
    inst:AddTag("monkeyqueen")

    inst:AddComponent("talker")
    inst.components.talker.fontsize = 35
    inst.components.talker.font = TALKINGFONT
    inst.components.talker.offset = Vector3(0, -1200, 0)
    inst.components.talker:MakeChatter()

    inst.speech_override_fn = speech_override_fn

    if not TheNet:IsDedicated() then
        inst:AddComponent("pointofinterest")
        inst.components.pointofinterest:SetHeight(-190)
    end

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst.components.talker.ontalk = ontalk

    if CREATING_SCRAPBOOK_DATA then
        inst.scrapbook_anim = "scrapbook"
    end

    inst:SetStateGraph("SGmonkeyqueen")

    inst:AddComponent("lootdropper")
    inst.components.lootdropper.min_speed = 2
    inst.components.lootdropper.max_speed = 4
    inst.components.lootdropper.y_speed = 10
    inst:AddComponent("inspectable")

    ------------------------------------------------------
    inst:AddComponent("trader")
    inst.components.trader:SetAbleToAcceptTest(able_to_accept_trade_test)
    inst.components.trader:SetAcceptTest(accept_trade_test)
    inst.components.trader.onaccept = on_accept_item
    inst.components.trader.onrefuse = on_refuse_item

    inst:AddComponent("timer")
    inst:ListenForEvent("timerdone", ontimerdone)

    inst.OnEntitySleep = OnEntitySleep
    inst.OnEntityWake = OnEntityWake

    TheWorld:PushEvent("ms_register_monkeyqueen", inst)

    return inst
end

return Prefab("monkeyqueen", fn, assets, prefabs)