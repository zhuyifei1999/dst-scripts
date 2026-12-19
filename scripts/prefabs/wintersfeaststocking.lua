local assets =
{
	Asset("ANIM", "anim/wintersfeaststocking.zip"),
    Asset("INV_IMAGE", "wintersfeaststocking_full"),
}

local prefabs =
{
    "ash",
    "charcoal",
    "potato",
    "onion",
    "garlic",
    "acorn_cooked",
    "trailmix",
}
for i = 1, NUM_WINTERFOOD do
    table.insert(prefabs, "winter_food"..i)
end
for i = 1, NUM_TRINKETS do
    table.insert(prefabs, i)
end

local function MakeNiceLoot(inst, fully_decorated)
    if inst.components.unwrappable.itemdata then
        return
    end

    local loot = {}

    local food = SpawnPrefab("winter_food"..math.random(NUM_WINTERFOOD))
    if food.components.stackable then
        food.components.stackable:SetStackSize(math.random(2) + (fully_decorated and 2 or 1))
    end
    table.insert(loot, food)

    if math.random() < .5 then
        table.insert(loot, SpawnPrefab(PickRandomTrinket()))
    else
        if fully_decorated and math.random() < .6 then
            table.insert(loot, SpawnPrefab("trailmix"))
        end
        local acorn = SpawnPrefab("acorn_cooked")
        if acorn.components.stackable then
            acorn.components.stackable:SetStackSize(1 + math.random(1))
        end
        table.insert(loot, acorn)
    end

    inst.components.unwrappable:WrapItems(loot)
    for _, v in ipairs(loot) do
        v:Remove()
    end
end

local function MakeNaughtyLoot(inst)
    if inst.components.unwrappable.itemdata then
        return
    end

    local loot = { SpawnPrefab("charcoal") }

    if math.random() < .7 then
        local veggie = SpawnPrefab(GetRandomItem({"potato", "onion", "garlic"}))
        if veggie.components.perishable then
            veggie.components.perishable:SetPercent(.2)
        end
        table.insert(loot, veggie)
    else
        table.insert(loot, SpawnPrefab("winter_food4")) -- eternal fruit cake
    end

    inst.components.unwrappable:WrapItems(loot)
    for _, v in ipairs(loot) do
        v:Remove()
    end
end

local function RefreshDecor(inst)
	local owner = inst.components.inventoryitem.owner
	if owner and owner.RefreshDecor then
		owner:RefreshDecor(inst)
	end
end

local function UpdateStocking(inst, full)
    if full then
        if not inst.full then
            inst.full = true
            inst.winter_ornamentid = "stocking_full"
            inst.AnimState:PlayAnimation("idle_full")
            inst.components.inventoryitem:ChangeImageName((inst:GetSkinName() or "wintersfeaststocking").."_full")
            inst.components.unwrappable.canbeunwrapped = true
            RefreshDecor(inst)
        end
    elseif inst.full then
        inst.full = nil
        inst.winter_ornamentid = "stocking_empty"
        inst.AnimState:PlayAnimation("idle")
        inst.components.inventoryitem:ChangeImageName(inst:GetSkinName())
        inst.components.unwrappable.canbeunwrapped = false
        RefreshDecor(inst)
    end
end

local function OnWrapped(inst)
    UpdateStocking(inst, true)
end

local function OnUnwrapped(inst, pos, doer)
    if inst.burnt then
        SpawnPrefab("ash").Transform:SetPosition(pos:Get())
        inst:Remove()
    else
        UpdateStocking(inst, false)
        if doer ~= nil and doer.SoundEmitter ~= nil then
            doer.SoundEmitter:PlaySound("yotr_2023/common/pillow_hit_beefalowool", nil, 0.4)
        end
    end
end

local function GetStatus(inst)
    return inst.full and "FULL" or nil
end

local function OnBurnt(inst)
    inst.burnt = true
	inst.components.unwrappable:Unwrap(nil, true)
end

local function OnIgnite(inst)
    inst.components.unwrappable.canbeunwrapped = false
end

local function OnExtinguish(inst)
    inst.components.unwrappable.canbeunwrapped = inst.full
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("wintersfeaststocking")
    inst.AnimState:SetBuild("wintersfeaststocking")
    inst.AnimState:PlayAnimation("idle")

    inst:AddTag("winter_stocking")
    inst:AddTag("molebait")
    inst:AddTag("cattoy")

    inst.pickupsound = "cloth"
    inst.wet_prefix = STRINGS.WET_PREFIX.CLOTHING
    MakeInventoryFloatable(inst, "med", .2)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    if CREATING_SCRAPBOOK_DATA then
        inst.scrapbook_anim = "idle" -- tries to use winter_ornamentid for anim name which is incorrect
    end
    inst.winter_ornamentid = "stocking_empty"
    inst.winter_ornament_build = "wintersfeaststocking"

    inst:AddComponent("inspectable")
    inst.components.inspectable.getstatus = GetStatus

    inst:AddComponent("inventoryitem")

    inst:AddComponent("unwrappable")
    inst.components.unwrappable:SetOnWrappedFn(OnWrapped)
    inst.components.unwrappable:SetOnUnwrappedFn(OnUnwrapped)
    inst.components.unwrappable.canbeunwrapped = false

    MakeSmallBurnable(inst, TUNING.SMALL_BURNTIME)
    MakeSmallPropagator(inst)
    inst.components.propagator.flashpoint = 10 + math.random() * 5
    inst.components.burnable:SetOnBurntFn(OnBurnt)
    inst.components.burnable:SetOnIgniteFn(OnIgnite)
    inst.components.burnable:SetOnExtinguishFn(OnExtinguish)

    MakeHauntableLaunch(inst)

    inst.MakeNiceLoot = MakeNiceLoot
    inst.MakeNaughtyLoot = MakeNaughtyLoot

    return inst
end

return Prefab("wintersfeaststocking", fn, assets)
