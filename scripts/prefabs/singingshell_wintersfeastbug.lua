--NOTE: not really a singingshell, considered renaming, but we'd be using all the same
-- functionality like singingshellmanager and singingshelltrigger, so, keeping it singingshell
local assets =
{
	Asset("ANIM", "anim/singingshell_wintersfeastbug.zip"),
}

local prefabs =
{
	"wintersfeastbug_shell",
}

SetSharedLootTable("singingshell_wintersfeastbug",
{
    {"wintersfeastbug_shell",   1.0},
})

local NOTES =
{
	"C",
	"C#",
	"D",
	"D#",
	"E",
	"F",
	"F#",
	"G",
	"G#",
	"A",
	"A#",
	"B",
}

local PLANT_TAGS = {"tendable_farmplant"}

local function PlaySound(inst, doer)
	if (POPULATING or inst:IsAsleep() or inst.sleepstatepending or (inst:GetTimeAlive() == 0)) then
		return
	end

	inst.SoundEmitter:PlaySoundWithParams("wintersfeast2026/singingshell_wintersfeastbug/ring", {note = inst.components.cyclable.step - 1 + 0.1})

	local varstr = tostring(inst._variation)
	inst.AnimState:PlayAnimation("music"..varstr)
	inst.AnimState:PushAnimation("idle"..varstr)

    local x,y,z = inst.Transform:GetWorldPosition()
    for _, v in pairs(TheSim:FindEntities(x, y, z, TUNING.SINGINGSHELL_FARM_PLANT_INTERACT_RANGE, PLANT_TAGS)) do
		if v.components.farmplanttendable ~= nil then
			v.components.farmplanttendable:TendTo(doer)
		end
	end
end

local function OnCycle(inst, step, doer)
	PlaySound(inst, doer)
end

local function OnFinishWork(inst, worker)
	inst.components.lootdropper:DropLoot()
	inst.SoundEmitter:PlaySound("dontstarve/common/destroy_pot")
	inst:Remove()
end

local function OnHaunt(inst, haunter)
	if haunter.isplayer and math.random() > TUNING.HAUNT_CHANCE_OCCASIONAL then
		inst.components.cyclable:Cycle(haunter, math.random() > 0.5)-- 50% chance to cycle backwards
	end
end

local function RegisterActiveShell(inst)
	if TheWorld.components.singingshellmanager == nil then
		TheWorld:AddComponent("singingshellmanager")
	end

	TheWorld.components.singingshellmanager:RememberActiveShell(inst)
end

local function UnregisterActiveShell(inst)
	if TheWorld.components.singingshellmanager ~= nil then
		TheWorld.components.singingshellmanager:ForgetActiveShell(inst)
	end
end

local function OnBuilt(inst)
	local varstr = tostring(inst._variation)
	inst.AnimState:PlayAnimation("place"..varstr)
	inst.AnimState:PushAnimation("idle"..varstr)

	--#SFX
	inst.SoundEmitter:PlaySound("wintersfeast2026/singingshell_wintersfeastbug/place")
end

local function getdescription(inst, viewer)
	return subfmt(GetDescription(viewer, inst, "GENERIC"), {note = NOTES[inst.components.cyclable.step]})
end

local function OnSave(inst, data)
	data.variation = inst._variation
end

local function OnLoad(inst, data)
	if data ~= nil and data.variation ~= nil then
		inst._variation = data.variation
		local varstr = tostring(inst._variation)
		inst.AnimState:PlayAnimation("idle"..varstr)
	end
end

local function fn()
	local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
	inst.entity:AddNetwork()

	inst:SetDeploySmartRadius(DEPLOYSPACING_RADIUS[DEPLOYSPACING.DEFAULT] / 2) --match kit item

    inst.AnimState:SetBank("singingshell_wintersfeastbug")
    inst.AnimState:SetBuild("singingshell_wintersfeastbug")
	inst.AnimState:PlayAnimation("idle1")

	inst:AddTag("singingshell")

	MakeInventoryFloatable(inst)

	inst.entity:SetPristine()

	if not TheWorld.ismastersim then
		return inst
	end

	-- Called from singingshelltrigger
	inst._activatefn = PlaySound

	inst._variation = math.random(3)
	if inst._variation ~= 1 then
		local varstr = tostring(inst._variation)
		inst.AnimState:PlayAnimation("idle"..varstr)
	end

	inst:AddComponent("inspectable")
	inst.components.inspectable.descriptionfn = getdescription

	inst:AddComponent("lootdropper")
	inst.components.lootdropper:SetChanceLootTable("singingshell_wintersfeastbug")

	inst:AddComponent("workable")
	inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
	inst.components.workable:SetWorkLeft(1)
	inst.components.workable:SetOnFinishCallback(OnFinishWork)

	inst:AddComponent("cyclable")
	inst.components.cyclable:SetOnCycleFn(OnCycle)
	inst.components.cyclable:SetNumSteps(12)
	inst.components.cyclable:SetStep(math.random(inst.components.cyclable.num_steps))

	inst:AddComponent("hauntable")
	inst.components.hauntable:SetHauntValue(TUNING.HAUNT_SMALL)
	inst.components.hauntable:SetOnHauntFn(OnHaunt)

	inst:ListenForEvent("onbuilt", OnBuilt)

	inst.OnSave = OnSave
	inst.OnLoad = OnLoad

	inst.OnEntityWake = RegisterActiveShell
	inst.OnEntitySleep = UnregisterActiveShell

	inst.OnRemoveEntity = UnregisterActiveShell

	return inst
end

--------------------

local function deployable_common_init(inst)
	inst.pickupsound = "metal"
end

return Prefab("singingshell_wintersfeastbug", fn, assets, prefabs),
	MakeDeployableKitItem("singingshell_wintersfeastbug_item", "singingshell_wintersfeastbug", "singingshell_wintersfeastbug", "singingshell_wintersfeastbug", "kit", assets, { size = "med", y_offset = 0.1, scale = { 0.8, 0.8, 0.8 } }, nil, nil, { common_postinit = deployable_common_init }, TUNING.STACK_SIZE_LARGEITEM),
	MakePlacer("singingshell_wintersfeastbug_item_placer", "singingshell_wintersfeastbug", "singingshell_wintersfeastbug", "idle1")