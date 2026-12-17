local assets =
{
    Asset("ANIM", "anim/armor_wintersfeastbug.zip"),
}

local prefabs =
{
    "armor_wintersfeastbug_hit",
}

local SCARE_MUST_TAGS
local SCARE_CANT_TAGS
local function OnBlocked(owner, data)
    if SCARE_MUST_TAGS == nil then
        SCARE_MUST_TAGS = { "_combat", "_health" }
        SCARE_CANT_TAGS = { "INLIMBO", "epic", "wintersfeastbug" }
    end
    local delayedwake = function(v)
        if v.components.sleeper then
            v.components.sleeper:WakeUp()
        end
    end

    local fx = SpawnPrefab("armor_wintersfeastbug_hit")
    fx.Transform:SetPosition(owner.Transform:GetWorldPosition())
    owner.SoundEmitter:PlaySound("dontstarve/wilson/hit_bell")

    local panickedanyone = false
    local x, y, z = owner.Transform:GetWorldPosition()
    local rad = TUNING.ARMORWINTERSFEASTBUG_SCARERADIUS + owner:GetPhysicsRadius(0)
    for i, v in ipairs(TheSim:FindEntities(x, y, z, rad, SCARE_MUST_TAGS, SCARE_CANT_TAGS)) do
        if v ~= owner and not (IsEntityDead(v) or v:IsInLimbo()) then
            if v.components.hauntable and v.components.hauntable.panicable then
                if v.components.sleeper then
                    v:DoTaskInTime(math.random(), delayedwake)
                end
                v.components.hauntable:Panic(TUNING.ARMORWINTERSFEASTBUG_PANICTIME)
			    if v.brain then
			    	v.brain:ForceUpdate()
			    end
                panickedanyone = true
            end
        end
    end

    if panickedanyone then
        owner:PushEvent("ms_wintersfeastbugarmorring")
    end
end

local function OnEquip(inst, owner)
    local skin_build = inst:GetSkinBuild()
    if skin_build ~= nil then
        owner:PushEvent("equipskinneditem", inst:GetSkinName())
        owner.AnimState:OverrideItemSkinSymbol("swap_body", skin_build, "swap_body", inst.GUID, "armor_wintersfeastbug")
    else
		owner.AnimState:OverrideSymbol("swap_body", "armor_wintersfeastbug", "swap_body")
    end

    inst:ListenForEvent("blocked", OnBlocked, owner)
    inst:ListenForEvent("attacked", OnBlocked, owner)
end

local function OnUnequip(inst, owner)
    owner.AnimState:ClearOverrideSymbol("swap_body")
    inst:RemoveEventCallback("blocked", OnBlocked, owner)
    inst:RemoveEventCallback("attacked", OnBlocked, owner)

    local skin_build = inst:GetSkinBuild()
    if skin_build ~= nil then
        owner:PushEvent("unequipskinneditem", inst:GetSkinName())
    end
end

local FLOATER_SWAP_DATA
local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("armor_wintersfeastbug")
    inst.AnimState:SetBuild("armor_wintersfeastbug")
    inst.AnimState:PlayAnimation("anim")

    inst.pickupsound = "metal"
    inst.foleysound = "dontstarve/movement/foley/bell_armor"

    if FLOATER_SWAP_DATA == nil then
        FLOATER_SWAP_DATA = { bank = "armor_wintersfeastbug", anim = "anim" }
    end
    MakeInventoryFloatable(inst, "small", 0.2, 0.80, nil, nil, FLOATER_SWAP_DATA)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("inspectable")
    inst:AddComponent("inventoryitem")

    inst:AddComponent("armor")
    inst.components.armor:InitCondition(TUNING.ARMORWINTERSFEASTBUG, TUNING.ARMORWINTERSFEASTBUG_ABSORPTION)

    inst:AddComponent("equippable")
    inst.components.equippable.equipslot = EQUIPSLOTS.BODY
    inst.components.equippable:SetOnEquip(OnEquip)
    inst.components.equippable:SetOnUnequip(OnUnequip)

    inst:AddComponent("insulator")
    inst.components.insulator:SetInsulation(TUNING.INSULATION_SMALL)

    MakeHauntableLaunch(inst)

    return inst
end

return Prefab("armor_wintersfeastbug", fn, assets, prefabs)
