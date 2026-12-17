local assets =
{
    Asset("ANIM", "anim/sharkboi_arena_shadows.zip"),
    Asset("SCRIPT", "scripts/prefabs/sharkboi_arena_shadow_data.lua"),
}

local prefabs =
{
    "ice",
}

local SHARKBOI_ARENA_SHADOW_DATA = require("prefabs/sharkboi_arena_shadow_data")
local GetLootData = SHARKBOI_ARENA_SHADOW_DATA.GetLootData
local RollForLoot = SHARKBOI_ARENA_SHADOW_DATA.RollForLoot
for k, v in pairs(SHARKBOI_ARENA_SHADOW_DATA.loot_data) do
    table.insert(prefabs, k)
end
SHARKBOI_ARENA_SHADOW_DATA = nil

local function DoSyncAnim(inst)
    if inst.AnimState:IsCurrentAnimation("idle_object3") then
        inst.icelayer:Show()
        inst.icelayer.AnimState:PlayAnimation("icecrack2")
    elseif inst.AnimState:IsCurrentAnimation("idle_object2") then
        inst.icelayer:Show()
        inst.icelayer.AnimState:PlayAnimation("icecrack1")
    else
        inst.icelayer:Hide()
    end

	if inst.postupdating then
		inst.postupdating = nil
		inst.components.updatelooper:RemovePostUpdateFn(DoSyncAnim)
	end
end

local function OnSyncAnim(inst)
	if not inst.postupdating then
		inst.postupdating = true
		inst.components.updatelooper:AddPostUpdateFn(DoSyncAnim)
	end
end

local function PushSyncAnim(inst)
	inst.syncanim:push()
	if inst.icelayer then
		DoSyncAnim(inst)
	end
end

-----------------

local function SetWorkArt(inst, workleft)
    inst.AnimState:PlayAnimation(
        workleft == 1 and "idle_object3" or
        workleft == 2 and "idle_object2" or
        "idle_object"
    )
    PushSyncAnim(inst)
end

local function OnWorkCallback(inst, worker, workleft, numworks)
    if numworks > 0 then
        inst._lastworktime = GetTime()
        inst.SoundEmitter:PlaySoundWithParams("dontstarve_DLC001/common/iceboulder_hit", { intensity = 0.1 }, 0.4)
        SetWorkArt(inst, workleft)
    end
end

local function OnWorkLoad(inst)
    SetWorkArt(inst, inst.components.workable.workleft)
end

local function OnWorkFinishCallback(inst, worker)
    inst:AddComponent("lootdropper")
    inst.components.lootdropper.min_speed = 2
    inst.components.lootdropper.max_speed = 3
    inst.components.lootdropper.y_speed = 16
    inst.components.lootdropper.y_speed_variance = 2
    inst.components.lootdropper.spawn_loot_inside_prefab = true
    local lootdata = GetLootData(inst.item)
    local item = inst.components.lootdropper:SpawnLootPrefab(inst.item)
    if lootdata.spawnfn then
        lootdata.spawnfn(inst, item)
    end
    inst.components.lootdropper:SpawnLootPrefab("ice")
    if TryLuckRoll(worker, 0.2, LuckFormulas.LootDropperChance) then
        inst.components.lootdropper:SpawnLootPrefab("ice")
    end
    inst.SoundEmitter:PlaySound("meta3/sharkboi/ice_spike_break")

    -- turn into effect and rid of.
    inst:RemoveComponent("workable")
    inst.persists = false
    inst:AddTag("FX")
	inst.AnimState:SetLayer(LAYER_WORLD)
	inst.AnimState:SetSortOrder(0)
    inst.AnimState:SetBuild("sharkboi_iceplow_fx")
	local variation = math.random(2)
	inst.AnimState:SetBankAndPlayAnimation("sharkboi_iceplow_fx", "iceplow"..tostring(variation).."_pre")
	inst.AnimState:PushAnimation("iceplow"..tostring(variation).."_pst", false)
	if math.random() < 0.5 then
		inst.AnimState:SetScale(-1, 1)
	end
    inst.OnEntitySleep = inst.Remove
    inst:ListenForEvent("animqueueover", inst.Remove)
    PushSyncAnim(inst)
end

local function WorkMultiplierFn(inst, worker, numworks)
    if not worker:HasAllTags("shark", "epic") then
        return 0
    end

    local delayworktime = 1
    if inst._lastworktime and GetTime() - inst._lastworktime <= delayworktime then
        return 0
    end

    return 1 / numworks -- always do only ONE work at a time.
end

local function SetItem(inst, itemprefab)
    local lootdata = GetLootData(itemprefab)
    assert(lootdata, "No data found for "..itemprefab.." to use in sharkboi_arena_shadow")

    local overridebuild = lootdata.build or "sharkboi_arena_shadows"
    local overridesymbol = type(lootdata.symbol) == "table" and lootdata.symbol[#lootdata.symbol] or lootdata.symbol
    inst.item = itemprefab
    inst.AnimState:OverrideSymbol("swap_shadow", overridebuild, overridesymbol)

    if math.random() < .5 then
        inst.AnimState:SetScale(-1, 1)
    end
    -- it would be really nice to flip it on the y for easy visual variety, but that makes it appear ABOVE the ground of course
    --inst.AnimState:SetScale(math.random() < .5 and -1 or 1, math.random() < .5 and -1 or 1)
end

local function RollItem(inst)
    inst:SetItem(RollForLoot(inst))
end

local function OnSave(inst, data)
    data.item = inst.item
end

local function OnLoad(inst, data)
    if data ~= nil and data.item ~= nil then
        inst:SetItem(data.item)
    end
end

local function CreateIceLayer(inst)
	local fx = CreateEntity()

	fx:AddTag("FX")
	--[[Non-networked entity]]
	--fx.entity:SetCanSleep(false) --commented out; follow parent sleep instead
	fx.persists = false

	fx.entity:AddTransform()
	fx.entity:AddAnimState()
	fx.entity:AddFollower()

	fx.AnimState:SetBank("sharkboi_arena_shadows")
	fx.AnimState:SetBuild("sharkboi_arena_shadows")
    fx.AnimState:SetSortOrder(-1)
    fx:Hide()
	fx.entity:SetParent(inst.entity)

	return fx
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddNetwork()

    inst.AnimState:SetBank("sharkboi_arena_shadows")
    inst.AnimState:SetBuild("sharkboi_arena_shadows")
    inst.AnimState:PlayAnimation("idle_object")
	inst.AnimState:SetLayer(LAYER_BACKGROUND)
	inst.AnimState:SetSortOrder(2)

    inst:AddTag("NOCLICK")
    inst:AddTag("NOBLOCK")

    if not TheNet:IsDedicated() then
        inst.icelayer = CreateIceLayer(inst)
        inst.highlightchildren = { inst.icelayer }
    end

	inst.syncanim = net_event(inst.GUID, "sharkboi_arena_shadow.syncanim")

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
		inst:AddComponent("updatelooper")
		inst:ListenForEvent("sharkboi_arena_shadow.syncanim", OnSyncAnim)
        return inst
    end

	inst:AddComponent("workable")
	inst.components.workable:SetWorkAction(ACTIONS.DIG)
    inst.components.workable:SetOnWorkCallback(OnWorkCallback)
	inst.components.workable:SetOnFinishCallback(OnWorkFinishCallback)
    inst.components.workable:SetWorkMultiplierFn(WorkMultiplierFn)
    inst.components.workable:SetOnLoadFn(OnWorkLoad)
    inst.components.workable:SetMaxWork(TUNING.SHARKBOI_ARENA_SHADOW_WORK)
	inst.components.workable:SetWorkLeft(TUNING.SHARKBOI_ARENA_SHADOW_WORK)
    inst.components.workable.savestate = true

    inst.SetItem = SetItem
    inst.RollItem = RollItem
    if not POPULATING then -- for when debug spawned
        RollItem(inst)
    end

    inst:ListenForEvent("enteredicefloe", inst.Remove)
    inst:ListenForEvent("onsink", inst.Remove)

    inst.OnSave = OnSave
    inst.OnLoad = OnLoad

    return inst
end

return Prefab("sharkboi_arena_shadow", fn, assets, prefabs)
