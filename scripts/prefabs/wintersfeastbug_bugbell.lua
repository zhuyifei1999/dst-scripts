local assets =
{
    Asset("ANIM", "anim/wintersfeastbug_bugbell.zip"),
}

-----------------------------------------------------------------------------------------------------------------------------------------

local function OnHeard(inst, musician, instrument)
    if inst.components.farmplanttendable ~= nil then
        inst.components.farmplanttendable:TendTo(musician)
    end
end

local function NoHoles(pt)
    return not TheWorld.Map:IsPointNearHole(pt)
end

local function OnPlayed(inst, musician)
    if not musician.components.leader then
        return
    end

    local currentcount = musician.components.leader:CountFollowers("wintersfeastbug")
    local count = math.min(TUNING.WINTERSFEASTBUG_BUGBELL_MAXCOUNT - currentcount, TUNING.WINTERSFEASTBUG_BUGBELL_SUMMONCOUNT)
    if count <= 0 then
        if musician.components.talker then
            musician.components.talker:Say(GetString(musician, "ANNOUNCE_WINTERSFEASTBUG_BUGBELL_TOOMANYBUGS"))
        end
        return
    end

    if TheWorld:HasTag("cave") then
        if musician.components.talker then
            musician.components.talker:Say(GetString(musician, "ANNOUNCE_WINTERSFEASTBUG_BUGBELL_UNDERGROUND"))
        end
        return
    end

    local pos = musician:GetPosition()
    for i = 1, count do
        local offset = FindWalkableOffset(pos, math.random() * TWOPI, 6, 8, true, true, NoHoles, true, true)
        if offset ~= nil then
            local bug = SpawnPrefab("wintersfeastbug")
            bug.Transform:SetPosition(pos.x + offset.x, pos.y + offset.y, pos.z + offset.z)
            bug:MakeFriendly(musician, true)
        end
    end
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("wintersfeastbug_bugbell")
    inst.AnimState:SetBuild("wintersfeastbug_bugbell")
    inst.AnimState:PlayAnimation("idle1")

    MakeInventoryFloatable(inst, "small", 0.15)

    inst:AddTag("bell2") -- for use_beef_bell instead of play_bell :,)

    inst.pickupsound = "metal"
    inst._sound = "wintersfeast2026/humbug/shake_bell_small" -- used in stategraph

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("inspectable")
    inst:AddComponent("inventoryitem")

    inst:AddComponent("finiteuses")
    inst.components.finiteuses:SetMaxUses(TUNING.WINTERSFEASTBUG_BUGBELL_USES)
    inst.components.finiteuses:SetUses(TUNING.WINTERSFEASTBUG_BUGBELL_USES)
    inst.components.finiteuses:SetConsumption(ACTIONS.PLAY, 1)
    inst.components.finiteuses:SetOnFinished(inst.Remove)

    inst:AddComponent("instrument")
    inst.components.instrument:SetRange(TUNING.WINTERSFEASTBUG_BUGBELL_RANGE)
    inst.components.instrument:SetOnPlayedFn(OnPlayed)
    inst.components.instrument:SetOnHeardFn(OnHeard)

    MakeHauntableLaunch(inst)

    return inst
end

return Prefab("wintersfeastbug_bugbell", fn, assets)
