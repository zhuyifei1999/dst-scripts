local assets =
{
    Asset("ANIM", "anim/wintersfeastbug_shell.zip"),
}

local FLOATER_SCALE
local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("wintersfeastbug_shell")
    inst.AnimState:SetBuild("wintersfeastbug_shell")
    inst.AnimState:PlayAnimation("shell")

    inst:AddTag("cattoy")

    if FLOATER_SCALE == nil then
        FLOATER_SCALE = { 1.1, 1.25, 1.1 }
    end
    MakeInventoryFloatable(inst, "small", 0.25, FLOATER_SCALE)

    inst.pickupsound = "metal"

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("inspectable")
    inst:AddComponent("inventoryitem")

    inst:AddComponent("stackable")
    inst.components.stackable.maxsize = TUNING.STACK_SIZE_MEDITEM

    inst:AddComponent("tradable")

    MakeHauntableLaunch(inst)

    return inst
end

return Prefab("wintersfeastbug_shell", fn, assets)
