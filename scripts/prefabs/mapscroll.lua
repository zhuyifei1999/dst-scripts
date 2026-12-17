local assets =
{
    Asset("ANIM", "anim/mapscroll.zip"),
    Asset("ANIM", "anim/mapscroll_cave.zip"),
    Asset("INV_IMAGE", "mapscroll_cave"),
}

local sharkboiassets =
{
    Asset("ANIM", "anim/mapscroll.zip"),
    Asset("ANIM", "anim/mapscroll_sharkboi.zip"),
}

local crabkingassets =
{
    Asset("ANIM", "anim/mapscroll.zip"),
    Asset("ANIM", "anim/mapscroll_crabking.zip"),
}

local pirateassets =
{
    Asset("ANIM", "anim/mapscroll.zip"),
    Asset("ANIM", "anim/mapscroll_pirate.zip"),
}

local function OnBuilt(inst, builder)
    inst.components.maprecorder:RecordMap(builder)
end

local function OnTeach(inst, learner)
    learner:PushEvent("learnmap", { map = inst })
end

local function OnDataChanged(inst)
    local maprecorder = inst.components.maprecorder

    inst.components.inspectable:SetDescription(
        maprecorder:HasData() and
        subfmt(STRINGS.MAPRECORDER.MAPDESC, {
            author = maprecorder.mapauthor or STRINGS.MAPRECORDER.UNKNOWN_AUTHOR,
            day = maprecorder.mapday ~= nil and tostring(maprecorder.mapday) or STRINGS.MAPRECORDER.UNKNOWN_DAY,
            location = maprecorder.maplocation ~= nil and STRINGS.MAPRECORDER.LOCATION[string.upper(maprecorder.maplocation)] or STRINGS.MAPRECORDER.LOCATION.DEFAULT,
        }) or
        nil
    )

    if maprecorder.maplocation == "cave" then
        inst.AnimState:SetBuild("mapscroll_cave")
        inst.components.inventoryitem:ChangeImageName("mapscroll_cave")
    else
        inst.AnimState:SetBuild("mapscroll")
        if inst.prefab == "mapscroll" then
            inst.components.inventoryitem:ChangeImageName()
        else
            inst.components.inventoryitem:ChangeImageName("mapscroll")
        end
    end
end

local function common_clientfn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("mapscroll")
    inst.AnimState:SetBuild("mapscroll")
    inst.AnimState:PlayAnimation("idle")

    MakeInventoryFloatable(inst, "med", nil, 0.85)

    inst:AddTag("mapscroll")

    inst.pickupsound = "paper"

    return inst
end

local function common_serverfn(inst)
    inst:AddComponent("tradable")
    inst:AddComponent("inspectable")
    inst:AddComponent("erasablepaper")

    inst:AddComponent("maprecorder")
    inst.components.maprecorder:SetOnTeachFn(OnTeach)
    inst.components.maprecorder:SetOnDataChangedFn(OnDataChanged)

    inst:AddComponent("inventoryitem")

    inst:AddComponent("fuel")
    inst.components.fuel.fuelvalue = TUNING.SMALL_FUEL

    MakeSmallBurnable(inst, TUNING.SMALL_BURNTIME)
    MakeSmallPropagator(inst)

    MakeHauntableLaunch(inst)

    inst.OnBuiltFn = OnBuilt
end

local function fn()
    local inst = common_clientfn()

    inst.AnimState:SetBuild(TheWorld.worldprefab == "cave" and "mapscroll_cave" or "mapscroll")

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    if CREATING_SCRAPBOOK_DATA then
    	inst.scrapbook_tex = "mapscroll" --in case we're generating scrapbook from caves, still want the default version.
    end

    common_serverfn(inst)
    if TheWorld.worldprefab == "cave" then
        inst.components.inventoryitem:ChangeImageName("mapscroll_cave")
    end

    return inst
end

local function fn_tricker()
    local inst = common_clientfn()

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    common_serverfn(inst)
    inst.components.inspectable.nameoverride = "mapscroll"
    inst.components.inventoryitem:ChangeImageName("mapscroll")

    return inst
end

local function GetWhirlportalLocation(inst)
    local whirlportal = TheSim:FindFirstEntityWithTag("oceanwhirlbigportal")
    if whirlportal then
        if whirlportal:IsEnabled() then
            return whirlportal:GetPosition()
        end
        -- whirlpool isn't active.
        return false, "WHIRLPOOL_NOT_FOUND"
    end

    -- if we're trying to read in the caves, (this fail string works here too)
    return false, "MESSAGEBOTTLEMANAGER_NOT_FOUND"
end

local function MakeWhirlpoolScroll(inst)
    inst:AddTag("whirlpoolscroll")
    inst.components.inspectable.nameoverride = "mapscroll_whirlpool"
    inst:RemoveComponent("maprecorder")

	inst:AddComponent("mapspotrevealer")
	inst.components.mapspotrevealer:SetGetTargetFn(GetWhirlportalLocation)

    inst:ListenForEvent("on_reveal_map_spot_pst", inst.Remove)
end

local function GetWhirlpoolDisplayNameFn(inst)
    return inst:HasTag("whirlpoolscroll") and STRINGS.NAMES.MAPSCROLL_WHIRLPOOL
        or STRINGS.NAMES.MAPSCROLL
end

local function WhirlPoolOnSave(inst, data)
    data.whirlpoolscroll = inst:HasTag("whirlpoolscroll")
end

local function WhirlPoolOnLoad(inst, data)
    if data ~= nil then
        if data.whirlpoolscroll then
            inst:MakeWhirlpoolScroll()
        end
    end
end

local function fn_sharkboi()
    local inst = common_clientfn()

    inst.AnimState:SetBuild("mapscroll_sharkboi")

    inst.displaynamefn = GetWhirlpoolDisplayNameFn

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    if CREATING_SCRAPBOOK_DATA then
        inst.scrapbook_adddeps = { "sharkboi" }
    end

    common_serverfn(inst)
    inst.components.inspectable.nameoverride = "mapscroll"
    inst.MakeWhirlpoolScroll = MakeWhirlpoolScroll
    inst.OnSave = WhirlPoolOnSave
    inst.OnLoad = WhirlPoolOnLoad

    return inst
end

local function fn_crabking()
    local inst = common_clientfn()

    inst.AnimState:SetBuild("mapscroll_crabking")

    inst.displaynamefn = GetWhirlpoolDisplayNameFn

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    common_serverfn(inst)
    inst.components.inspectable.nameoverride = "mapscroll"
    inst.MakeWhirlpoolScroll = MakeWhirlpoolScroll
    inst.OnSave = WhirlPoolOnSave
    inst.OnLoad = WhirlPoolOnLoad

    return inst
end

local function fn_pirate()
    local inst = common_clientfn()

    inst.AnimState:SetBuild("mapscroll_pirate")

    inst.displaynamefn = GetWhirlpoolDisplayNameFn

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    common_serverfn(inst)
    inst.components.inspectable.nameoverride = "mapscroll"
    inst.MakeWhirlpoolScroll = MakeWhirlpoolScroll
    inst.OnSave = WhirlPoolOnSave
    inst.OnLoad = WhirlPoolOnLoad

    return inst
end

return Prefab("mapscroll", fn, assets),
    Prefab("mapscroll_tricker", fn_tricker, assets),
    Prefab("mapscroll_sharkboi", fn_sharkboi, sharkboiassets),
    Prefab("mapscroll_crabking", fn_crabking, crabkingassets),
    Prefab("mapscroll_pirate", fn_pirate, pirateassets)
