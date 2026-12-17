local assets =
{
    Asset("ANIM", "anim/wintersfeastbug_ornament.zip"),
}

local prefabs =
{
    "hermithouse_ornament_fx",
}

local function CloneAsFx(inst)
	local fx = SpawnPrefab("hermithouse_ornament_fx")
	fx.AnimState:SetBank("wintersfeastbug_ornament")
	fx.AnimState:SetBuild("wintersfeastbug_ornament")
    fx.soundpath = "hookline_2/characters/hermit/house/decor/saltcrystal_"
	return fx
end

local function OnWinterBugOrnamentSkinChanged(inst, skin_build)
	local owner = inst.components.inventoryitem.owner
	if owner and owner.RefreshDecor then
		owner:RefreshDecor(inst)
	end
end

local FLOATER_SCALE
local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst:AddTag("winter_ornament")
    inst:AddTag("hermithouse_ornament")
	inst:AddTag("molebait")
	inst:AddTag("cattoy")

    inst.AnimState:SetBank("wintersfeastbug_ornament")
    inst.AnimState:SetBuild("wintersfeastbug_ornament")
    inst.AnimState:PlayAnimation("grounded")

    inst.pickupsound = "metal"
    if FLOATER_SCALE == nil then
        FLOATER_SCALE = { 1.25, 1.25, 1.25 }
    end
    MakeInventoryFloatable(inst, "small", 0.25, FLOATER_SCALE)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("inspectable")
    inst:AddComponent("inventoryitem")

	inst:AddComponent("stackable")
	inst.components.stackable.maxsize = TUNING.STACK_SIZE_SMALLITEM

	inst:AddComponent("tradable")
	inst.components.tradable.goldvalue = TUNING.GOLD_VALUES.HERMITHOUSE_ORNAMENT

    MakeHauntableLaunch(inst)

	inst.CloneAsFx = CloneAsFx
	inst.OnWinterBugOrnamentSkinChanged = OnWinterBugOrnamentSkinChanged

    return inst
end

return Prefab("wintersfeastbug_ornament", fn, assets, prefabs)
