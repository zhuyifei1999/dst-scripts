require("util/pool")

local function RecycleOrRemove(inst)
	if inst.Follower then
		inst:Remove()
	else
		inst._pool:Recycle(inst)
	end
end

local function _recylefn(inst)
	if inst._soundtask1 then
		inst._soundtask1:Cancel()
		inst._soundtask1 = nil
	end
	if inst._soundtask2 then
		inst._soundtask2:Cancel()
		inst._soundtask2 = nil
	end
	if inst._fntask then
		inst._fntask:Cancel()
		inst._fntask = nil
	end
	inst:RemoveEventCallback("animover", RecycleOrRemove)
	inst:RemoveEventCallback("animqueueover", RecycleOrRemove)

	inst.SoundEmitter:KillAllSounds()

	if inst.onrecyclefn then
		inst:onrecyclefn()
	end
end

--reset things that may be set in t.fn
local function _getfn(inst)
	inst.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
	inst.AnimState:SetLayer(LAYER_WORLD)
	inst.AnimState:SetSortOrder(0)
	inst.AnimState:SetFinalOffset(0)
	inst.AnimState:SetLightOverride(0)
	inst.AnimState:SetOceanBlendParams(0)
end

local _basicfxpool = ClientSleepableEntityPool(
	function() --createfn
		local inst = CreateEntity()

		inst:AddTag("FX")
		--[[Non-networked entity]]
		--inst.entity:SetCanSleep(false) --uses ClientSleepableEntityPool
		inst.persists = false

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddSoundEmitter()

		return inst
	end,
	nil, --restartfn
	_getfn,
	_recylefn
)

local _inspectablefxpool = ClientSleepableEntityPool(
	function() --createfn
		local inst = CreateEntity()

		--[[Non-networked entity]]
		--inst.entity:SetCanSleep(false) --uses ClientSleepableEntityPool
		inst.persists = false

		inst.entity:AddTransform()
		inst.entity:AddAnimState()
		inst.entity:AddSoundEmitter()

		inst:AddComponent("inspectable")

		return inst
	end,
	nil, --restartfn
	_getfn,
	_recylefn
)

local function PlaySound(inst, sound, taskid)
	inst["_soundtask"..tostring(taskid)] = nil
    inst.SoundEmitter:PlaySound(sound)
end

local function DoStartLocalFx(proxy, t)
	local inst
	if t.nameoverride or t.description then
		inst = _inspectablefxpool:Get()
		inst._pool = _inspectablefxpool
		inst.name = t.nameoverride
		inst.components.inspectable.nameoverride = t.nameoverride
		inst.components.inspectable.descriptionfn = t.description
	else
		inst = _basicfxpool:Get()
		inst._pool = _basicfxpool
	end

	inst.onrecyclefn = t.onrecyclefn

	local parent = proxy.entity:GetParent()
	if parent then
		inst.entity:SetParent(parent.entity)
	end

	inst.Transform:SetFromProxy(proxy.GUID)

	if t.autorotate and parent then
		inst.Transform:SetRotation(parent.Transform:GetRotation())
	end

	if t.sound then
		local delay = t.sounddelay or 0
		if delay > 0 then
			inst._soundtask1 =
				t.update_while_paused and
				inst:DoStaticTaskInTime(delay, PlaySound, t.sound, 1) or
				inst:DoTaskInTime(delay, PlaySound, t.sound, 1)
		else
			inst.SoundEmitter:PlaySound(t.sound)
		end
	end

	if t.sound2 then
		local delay = t.sounddelay2 or 0
		if delay > 0 then
			inst._soundtask2 =
				t.update_while_paused and
				inst:DoStaticTaskInTime(delay, PlaySound, t.sound2, 2) or
				inst:DoTaskInTime(delay, PlaySound, t.sound2, 2)
		else
			inst.SoundEmitter:PlaySound(t.sound2)
		end
	end

	inst.AnimState:SetBuild(t.build)
	inst.AnimState:SetBankAndPlayAnimation(t.bank, FunctionOrValue(t.anim)) -- THIS IS A CLIENT SIDE FUNCTION
	inst.AnimState:AnimateWhilePaused(t.update_while_paused or false)
	if t.tint then
		inst.AnimState:SetMultColour(t.tint.x, t.tint.y, t.tint.z, t.tintalpha or 1)
	else
		inst.AnimState:SetMultColour(1, 1, 1, t.tintalpha or 1)
	end
	if t.transform then
		inst.AnimState:SetScale(t.transform:Get())
	else
		inst.AnimState:SetScale(1, 1)
	end
	if t.bloom then
		inst.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
	else
		inst.AnimState:ClearBloomEffectHandle()
	end

	inst:ListenForEvent(t.animqueue and "animqueueover" or "animover", RecycleOrRemove)

	if t.fn then
		if t.fntime then
			inst._fntask =
				t.update_while_paused and
				inst:DoStaticTaskInTime(t.fntime, t.fn, proxy) or
				inst:DoTaskInTime(t.fntime, t.fn, proxy)
		else
			t.fn(inst, proxy)
		end
	end

	return inst
end

--This pool doesn't create new entities, but fx from SpawnPrefab will be added to it for re-use.
local _proxyfxpool = EntityPool()

local function RestartFx(inst, t)
	--Dedicated server does not need to spawn the local fx
	if not TheNet:IsDedicated() then
		--Delay one frame so that we are positioned properly before starting the effect
		--or in case we are about to be removed
		inst._inittask =
			t.update_while_paused and
			inst:DoStaticTaskInTime(0, DoStartLocalFx, t) or
			inst:DoTaskInTime(0, DoStartLocalFx, t)
	end

	if t.twofaced then
		inst.Transform:SetTwoFaced()
	elseif t.eightfaced then
		inst.Transform:SetEightFaced()
	elseif t.sixfaced then
		inst.Transform:SetSixFaced()
	elseif t.nofaced then
		inst.Transform:SetNoFaced()
	else
		inst.Transform:SetFourFaced()
	end

	if TheWorld.ismastersim then
		inst:DoTaskInTime(1, _proxyfxpool.RecycleByObjContext)
	end
end

local function MakeFx(t)
    local assets
    if t.build_is_skin then
        assets = {
            Asset("DYNAMIC_ANIM", "anim/dynamic/"..t.build..".zip"),
            Asset("PKGREF", "anim/dynamic/"..t.build..".dyn"),
        }
    else
        assets = {
            Asset("ANIM", "anim/"..t.build..".zip", t.renderpath),
        }
    end

    local function fn()
        local inst = CreateEntity()

        inst.entity:AddTransform()
        inst.entity:AddNetwork()

        inst:AddTag("FX")
		inst:AddTag("nointerpolate")

		RestartFx(inst, t)

        inst.entity:SetPristine()
        inst.persists = false

        return inst
    end

    return Prefab(t.name, fn, assets)
end

local _fxdef_lookup = {}
local prefs = {}
local fx = require("fx")

for k, v in pairs(fx) do
    table.insert(prefs, MakeFx(v))
	_fxdef_lookup[v.name] = v
end

function TrySpawnServerPooledFx(prefab)
	local t = _fxdef_lookup[prefab]
	if t then
		local inst = _proxyfxpool:Get()
		if inst then
			inst:SetPrefabName(prefab)
			inst.Transform:SetRotation(0)
			inst.Transform:SetScale(1, 1, 1)
			RestartFx(inst, t)
		else
			inst = Ents[TheSim:SpawnPrefab(prefab)]
		end
		return inst
	end
end

return unpack(prefs)
