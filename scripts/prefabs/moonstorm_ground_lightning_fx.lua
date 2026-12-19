local assets =
{
    Asset("ANIM", "anim/moonstorm_groundlight.zip"),
}

local function checkspawn(inst)
	inst.task = nil

	if ThePlayer == nil then
        return
    end

	local x, _, z = inst.Transform:GetWorldPosition()
	local rot = inst.Transform:GetRotation()
    local radius = 8
	local anglemod = inst.anglemod or (math.random() * 40 - 20) * DEGREES
	local angle = rot * DEGREES + HALFPI + anglemod
	x = x + math.cos(angle) * radius
	z = z - math.sin(angle) * radius

	if not TheWorld.Map:IsVisualGroundAtPoint(x, 0, z) then
		return
    end

	local dsq = ThePlayer:GetDistanceSqToPoint(x, 0, z)
	if dsq >= 30 * 30 then
		return
	end

	local node_index = TheWorld.Map:GetNodeIdAtPoint(x, 0, z)
    local nodes = TheWorld.net.components.moonstorms._moonstorm_nodes:value()
	for _, node in pairs(nodes) do
        if node == node_index then
			local newfx = inst.pool and inst.pool:Get() or SpawnPrefab("moonstorm_ground_lightning_fx")
			newfx.Transform:SetPosition(x, 0, z)
			newfx.Transform:SetRotation(rot + anglemod * RADIANS)
			newfx.anglemod = anglemod
			newfx:PlaySoundFx()
            break
        end
    end
end

local function PlaySoundFx(inst)
	inst.OnEntityWake = nil
	inst.OnEntitySleep = nil
	inst.SoundEmitter:PlaySound("moonstorm/common/moonstorm/electricity")
end

local function RestartFx(inst)
	inst.AnimState:PlayAnimation(math.random() < 0.5 and "strike" or "strike2")
	inst.Transform:SetRotation(math.random() * 360)
	inst.anglemod = nil
	inst.task = inst:DoTaskInTime(13 * FRAMES, checkspawn)
end

local function OnRecycleFx(inst)
	if inst.task then
		inst.task:Cancel()
		inst.task = nil
	end
	inst.OnEntityWake = nil
	inst.OnEntitySleep = nil
end

local function RecycleOrRemove(inst)
	if inst.pool then
		inst.pool:Recycle(inst)
	else
		inst:Remove()
	end
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()

    inst.AnimState:SetBuild("moonstorm_groundlight")
    inst.AnimState:SetBank("moonstorm_groundlight")
    inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    inst.AnimState:SetLayer(LAYER_BACKGROUND)
    inst.AnimState:SetSortOrder(3)
    inst.AnimState:SetMultColour(0.5,0.5,1,1)
	inst.AnimState:SetBloomEffectHandle("shaders/anim.ksh")

	inst:AddTag("FX")
    inst:AddTag("NOCLICK")
	--[[Non-networked entity]]
	--inst.entity:SetCanSleep(false) --uses ClientSleepableEntityPool

	inst:ListenForEvent("animover", RecycleOrRemove)

    inst.persists = false

	inst.OnEntityWake = PlaySoundFx
	inst.OnEntitySleep = PlaySoundFx
	inst.PlaySoundFx = PlaySoundFx
	inst.RestartFx = RestartFx
	inst.OnRecycleFx = OnRecycleFx

	inst:RestartFx()

    return inst
end

return Prefab("moonstorm_ground_lightning_fx", fn, assets)
