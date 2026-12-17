--V2C: This works directly with iceskater component, and most of the networking and
--     prediction is actually controlled in here rather than through the component.

local TEXTURE = "fx/snow.tex"
local SHADER = "shaders/vfx_particle.ksh"
local COLOUR_ENVELOPE_NAME = "iceskatercolourenvelope"
local SCALE_ENVELOPE_NAME = "iceskaterscaleenvelope"

local assets =
{
	Asset("ANIM", "anim/skate_ice.zip"),
	Asset("ANIM", "anim/splash_weregoose_fx.zip"),
	Asset("ANIM", "anim/splash_water_drop.zip"),
	Asset("IMAGE", TEXTURE),
	Asset("SHADER", SHADER),
}

local easing = require("easing")
require("util/pool")

--------------------------------------------------------------------------
--server & client

local DEFAULT_PREDICTED_SPEED_MULT_EPSILON = 0.999999 --non 1, otherwise SourceModifierList just removes it

local function SetPredictedSpeedMult(inst, parent, mult)
	if parent.components.playerspeedmult then
		if mult then
			parent.components.playerspeedmult:SetPredictedSpeedMult(inst, mult)
		elseif parent.components.locomotor and inst.enabled:value() then
			parent.components.playerspeedmult:SetPredictedSpeedMult(inst, DEFAULT_PREDICTED_SPEED_MULT_EPSILON)
		else
			parent.components.playerspeedmult:RemovePredictedSpeedMult(inst)
		end
	end
end

local function UpdateIceSkatingMusic(inst, player)
	player:PushEvent("playiceskatingmusic")
end

local function PushIceSkatingStarted(inst, parent, started)
	if started then
		if not inst._started then
			inst._started = true
			if parent.components.playeractionpicker then
				parent.components.playeractionpicker:PushBlockAllActionsFilter(inst, "iceskating")
			end
			if parent.components.locomotor then
				if TheWorld.has_ocean and parent.isplayer then
					parent.components.locomotor:SetAllowPlatformHopping(false)
				end
				local dest = parent.components.locomotor.dest
				if dest and parent.components.locomotor.bufferedaction then
					if parent.components.locomotor.bufferedaction.action == ACTIONS.WALKTO then
						parent.components.locomotor.arrive_dist = math.max(2, parent.components.locomotor.arrive_dist)
					else
						local x, y, z = dest:GetPoint()
						local map = TheWorld.Map
						local tile = map:GetTileAtPoint(x, y, z)
						if not (TileGroupManager:IsLandTile(tile) or
								TheWorld.Map:IsVisualGroundAtPoint(x, y, z) or
								(TheWorld.has_ocean and dest:GetPlatform()))
						then
							parent.components.locomotor:SetBufferedAction(nil)
						end
					end
				end
			end
			if parent.components.hunger then --server only
				parent.components.hunger.burnratemodifiers:SetModifier(inst, TUNING.ICESKATER_HUNGER_RATE_MULT, "iceskating")
			end
			if parent.HUD and inst._musictask == nil then
				inst._musictask = parent:DoPeriodicTask(1, parent.PushEvent, 0, "playiceskatingmusic")
			end
			parent:PushEvent("starticeskating")
		end
	elseif inst._started then
		inst._started = false
		if parent.components.playeractionpicker then
			parent.components.playeractionpicker:PopBlockAllActionsFilter(inst, "iceskating")
		end
		if TheWorld.has_ocean and parent.components.locomotor and parent.isplayer and not parent:HasTag("playerghost") then
			parent.components.locomotor:SetAllowPlatformHopping(true)
		end
		if parent.components.hunger then --server only
			parent.components.hunger.burnratemodifiers:RemoveModifier(inst, "iceskating")
		end
		if inst._musictask then
			inst._musictask:Cancel()
			inst._musictask = nil
		end
		parent:PushEvent("stopiceskating")
	end
end

local function PushSkidding(inst, parent, skidside)
	if parent.sg and parent.sg.statemem.skidside ~= skidside then
		if skidside then
			if inst._accel_t then
				inst._accel_t = nil
				SetPredictedSpeedMult(inst, parent, nil)
				if parent.components.locomotor then
					parent.components.locomotor:UsePredictDriftDir(false)
				end
			end
			parent:PushEvent("iceskating_skid", { skidside = skidside })
		else
			inst._accel_t = 0
			SetPredictedSpeedMult(inst, parent, 0)
			if parent.components.locomotor then
				parent.components.locomotor:UsePredictDriftDir(true)
			end
			parent:PushEvent("iceskating_skid")
		end
	end
end

--------------------------------------------------------------------------

local ICE_MIN_LIFETIME, ICE_MAX_LIFETIME = 0.5, 1 --how long each piece of ice fx lasts for

local _icepool --pool for individual pieces of ice in the hex grid
local _undericepool
local _ripplepool
local _instances = {} --tracking all active instances of the main fx container
local _clearpooltask
local CLEAR_POOL_DELAY = 60 --delay to clear pool after all instances are removed

local function _DoClearPool()
	_clearpooltask = nil
	_icepool:Clear()
	_undericepool:Clear()
	_ripplepool:Clear()
end

local function _AddInstance(inst)
	if _clearpooltask then
		_clearpooltask:Cancel()
		_clearpooltask = nil
	end
	_instances[inst] = true
end

local function _RemoveInstance(inst)
	_instances[inst] = nil
	if next(_instances) == nil and _clearpooltask == nil then
		_clearpooltask = TheWorld:DoTaskInTime(CLEAR_POOL_DELAY, _DoClearPool)
	end
end

_ripplepool = ClientSleepableEntityPool(
	function() --createfn
		local fx = CreateEntity()

		fx:AddTag("FX")
		fx:AddTag("NOCLICK")
		--[[Non-networked entity]]
		--fx.entity:SetCanSleep(false) --uses ClientSleepableEntityPool
		fx.persists = false

		fx.entity:AddTransform()
		fx.entity:AddAnimState()

		fx.AnimState:SetBank("splash_weregoose_fx")
		fx.AnimState:SetBuild("splash_water_drop")
		fx.AnimState:SetLayer(LAYER_BACKGROUND)
		fx.AnimState:SetOceanBlendParams(TUNING.OCEAN_SHADER.EFFECT_TINT_AMOUNT)

		fx:ListenForEvent("animover", _ripplepool.RecycleByObjContext)

		return fx
	end,
	function(fx) --restartfn
		local scale = 1 + math.random() * 0.2
		fx.AnimState:SetScale(scale, scale)
		fx.AnimState:SetDeltaTimeMultiplier(0.6 + 0.1 * math.random())
		fx.AnimState:PlayAnimation("no_splash")
	end
)

_undericepool = ClientSleepableEntityPool(
	function() --createfn
		local fx = CreateEntity()

		fx:AddTag("FX")
		fx:AddTag("NOCLICK")
		--[[Non-networked entity]]
		--fx.entity:SetCanSleep(false) --uses ClientSleepableEntityPool
		fx.persists = false

		fx.entity:AddTransform()
		fx.entity:AddAnimState()

		fx.AnimState:SetBank("skate_ice")
		fx.AnimState:SetBuild("skate_ice")
		fx.AnimState:Hide("over")
		fx.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
		fx.AnimState:SetLayer(LAYER_BACKGROUND)
		fx.AnimState:SetSortOrder(2)
		fx.AnimState:SetOceanBlendParams(TUNING.OCEAN_SHADER.EFFECT_TINT_AMOUNT * 0.25)

		return fx
	end
)

local function KillIceFx(fx)
	local anim = "disappear"..fx.variation
	fx.AnimState:PlayAnimation(anim)
	fx.under.AnimState:PlayAnimation(anim)
end

_icepool = ClientSleepableEntityPool(
	function() --createfn
		local fx = CreateEntity()

		fx:AddTag("FX")
		fx:AddTag("NOCLICK")
		--[[Non-networked entity]]
		--fx.entity:SetCanSleep(false) --uses ClientSleepableEntityPool
		fx.persists = false

		fx.entity:AddTransform()
		fx.entity:AddAnimState()

		fx.AnimState:SetBank("skate_ice")
		fx.AnimState:SetBuild("skate_ice")
		fx.AnimState:Hide("under")
		fx.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
		fx.AnimState:SetLayer(LAYER_BACKGROUND)
		fx.AnimState:SetSortOrder(3)

		fx:ListenForEvent("animqueueover", _icepool.RecycleByObjContext)

		fx.KillFx = KillIceFx

		return fx
	end,
	function(fx) --restartfn
		fx.under = _undericepool:Get()
		fx.under.entity:SetParent(fx.entity)

		fx.variation = tostring(math.random(3))

		local anim = "appear"..fx.variation
		fx.AnimState:PlayAnimation(anim)
		fx.under.AnimState:PlayAnimation(anim)

		anim = "idle"..fx.variation
		fx.AnimState:PushAnimation(anim)
		fx.under.AnimState:PushAnimation(anim)
	end,
	nil, --getfn
	function(fx) --recyclefn
		_undericepool:Recycle(fx.under)
		fx.under = nil
	end
)

--------------------------------------------------------------------------

local HEX_RAD = 1 --cell size, ie. single piece of ice fx
local HEX_ROW_HT = HEX_RAD / 2
local HEX_COL_WID = math.sqrt(3) * HEX_ROW_HT
local HEX_RANGE_SQ = 1.21 * HEX_RAD * HEX_RAD
HEX_RAD = nil --no longer needed

local _gridfx = {}

local function KillGridFx(fx, id)
	_gridfx[id] = nil
	fx._task = nil
	fx:KillFx()
end

local SetFxShown --forward declare

local DRIFT_STR_MIN = 6
local DRIFT_STR_MAX = 15
local SQRT6 = math.sqrt(6)

local function ResetDrifting(inst, parent)
	if parent then
		if parent.components.locomotor then
			parent.components.locomotor:ClearDriftVel()
			parent.components.locomotor:UsePredictDriftDir(false)
		end
		SetPredictedSpeedMult(inst, parent, nil)
	end
	inst._accel_t = nil
end

local function OnUpdateDrift(inst, dt)
	local parent = inst.entity:GetParent()
	if parent == nil or
		(	parent.components.playercontroller and
			(	parent.components.playercontroller:IsBusy() or
				parent.components.playercontroller:IsDoingOrWorking()
			)
		)
	then
		ResetDrifting(inst, parent)
	elseif parent.components.locomotor then
		local vx, _, vz
		vx = parent.components.playercontroller and parent.components.playercontroller.remote_predict_drift_vx
		if vx then
			vz = parent.components.playercontroller.remote_predict_drift_vz
			if vx ~= 0 or vz ~= 0 then
				parent.components.locomotor:SetDriftVelXZ(vx, vz)
			else
				parent.components.locomotor:ClearDriftVel()
			end
		else
			vx, _, vz = parent.Physics:GetVelocity()
			local spd = math.sqrt(vx * vx + vz * vz)
			local k = Remap(spd, 1, 6, 1, 0)
			local spd1 = spd - dt * Remap(k * k, 0, 1, DRIFT_STR_MIN, DRIFT_STR_MAX)
			if spd1 > 0 then
				k = spd1 / spd
				vx, vz = vx * k, vz * k
				parent.components.locomotor:SetDriftVelXZ(vx, vz)
			else
				vx, vz = 0, 0
				parent.components.locomotor:ClearDriftVel()
			end
		end
		if vx ~= 0 or vz ~= 0 then
			local rot = parent.Transform:GetRotation()
			local rot1 = math.atan2(-vz, vx) * RADIANS
			local diff = ReduceAngle(rot1 - rot)
			PushSkidding(inst, parent,
				(math.abs(diff) > 157.5 and "m") or
				(diff > 90.0001 and "r") or
				(diff < -90.0001 and "l") or
				nil
			)
		else
			PushSkidding(inst, parent, nil)
		end

		if inst._accel_t then
			inst._accel_t = inst._accel_t + dt

			--Keep sending drift dir for a bit after we're done
			--skidding to prevent facing flicker on server view
			parent.components.locomotor:UsePredictDriftDir(inst._accel_t < 0.1)

			if inst._accel_t < 1 then
				SetPredictedSpeedMult(inst, parent, easing.outCubic(inst._accel_t, 0, 1, 1))
			else
				inst._accel_t = nil
				SetPredictedSpeedMult(inst, parent, nil)
			end
		end
	end

	if inst._onnewstate == nil then --cheaper check than "TheWorld.ismastersim"
		local vx, _, vz = parent.Physics:GetVelocity()
		inst.vx:set(math.floor(vx * 500 + 0.5))
		inst.vz:set(math.floor(vz * 500 + 0.5))
	end
end

local function OnUpdate(inst, dt)
	local x, _, z = inst.Transform:GetWorldPosition()

	if inst._onnewstate then --cheaper check than "not TheWorld.ismastersim"
		local parent = inst.entity:GetParent()
		if parent and parent.sg then --client prediction
			local running = parent.sg:HasStateTag("running")
			if not (running or inst.enabled:value()) then
				SetFxShown(inst, false)
				return
			elseif parent:GetCurrentPlatform() or not IsOceanOrIceAtPoint(x, 0, z) then
				parent.sg.mem.predict_iceskating = false
				ResetDrifting(inst, parent)
				if not inst.enabled:value() then
					PushIceSkatingStarted(inst, parent, false)
				end
				if inst.localfx then
					inst.localfx:StopIceLoop()
				end
				return
			end

			parent.sg.mem.predict_iceskating = true
			PushIceSkatingStarted(inst, parent, true)
		end
	end

	if not TheWorld.has_ocean then
		--skip ice trail fx
	elseif math2d.DistSq(x, z, inst.lastx, inst.lastz) >= 0.25 then
		local parentonplatform = (inst.entity:GetParent() or inst):GetCurrentPlatform() ~= nil
		local map = TheWorld.Map
		local col0 = math.floor(x / HEX_COL_WID + 0.5)
		local row0 = math.floor(z / HEX_ROW_HT + 0.5)
		local d = bit.band(col0, 1) == bit.band(row0, 1) and 1 or 2
		local spawningice
		for col = col0 - 1, col0 + 1 do
			for row = row0 - d, row0 + d, 2 do
				local x1 = col * HEX_COL_WID
				local z1 = row * HEX_ROW_HT
				if math2d.DistSq(x, z, x1, z1) < HEX_RANGE_SQ then
					local overwater = not (parentonplatform and map:GetPlatformAtPoint(x1, z1) or map:IsVisualGroundAtPoint(x1, 0, z1))
					if overwater then
						local id = string.format("%d_%d", col, row)
						local fx = _gridfx[id]
						local lifetime = GetRandomMinMax(ICE_MIN_LIFETIME, ICE_MAX_LIFETIME)
						if fx == nil then
							fx = _icepool:Get()
							fx.Transform:SetPosition(x1, 0, z1)
							_gridfx[id] = fx
						elseif fx._task then
							lifetime = (lifetime + GetTaskRemaining(fx._task)) * 0.5
							fx._task:Cancel()
						end
						fx._task = fx:DoTaskInTime(lifetime, KillGridFx, id)
						spawningice = true
					end

					if col == col0 and row == row0 then
						if inst.nextripple0 > 1 then
							inst.nextripple0 = inst.nextripple0 - 1
						else
							if overwater then
								_ripplepool:Get().Transform:SetPosition(x1, 0, z1)
							end
							inst.nextripple0 = math.random(15, 19)
						end
					elseif inst.nextripple > 1 then
						inst.nextripple = inst.nextripple - 1
					else
						if overwater then
							_ripplepool:Get().Transform:SetPosition(x1, 0, z1)
						end
						inst.nextripple = math.random(7, 11)
					end
				end
			end
			d = bit.bxor(d, 3)
		end
		inst.lastx, inst.lastz = x, z

		if inst.localfx then
			if spawningice then
				inst.localfx:StartIceLoop()
			else
				inst.localfx:StopIceLoop()
			end
		end
	elseif inst.localfx then
		inst.localfx:StopIceLoop()
	end

	OnUpdateDrift(inst, dt)
end

SetFxShown = function(inst, show) --forward declared
	if show then
		if inst.lastx == nil then
			inst.lastx, inst.lastz = math.huge, math.huge
			if not TheNet:IsDedicated() then
				if inst._newstateparent then --client only
					inst:RemoveEventCallback("newstate", inst._onnewstate, inst._newstateparent)
					inst._newstateparent = nil
				end
				if inst._pre_remotebufferedaction then
					local parent = inst.entity:GetParent()
					if parent and parent.HUD then --client only
						inst._remotebaparent = parent
						inst:ListenForEvent("pre_remotebufferedaction", inst._pre_remotebufferedaction, parent)
					end
				end
				inst.nextripple0, inst.nextripple = math.random(7), math.random(3)
				inst.components.updatelooper:AddOnUpdateFn(OnUpdate)
				OnUpdate(inst, 0)
			else
				inst.components.updatelooper:AddOnUpdateFn(OnUpdateDrift)
			end
		end
	elseif inst.lastx then
		inst.lastx = nil
		local parent = inst.entity:GetParent()
		ResetDrifting(inst, parent)
		if inst.localfx then
			inst.localfx:StopIceLoop()
		end
		if TheNet:IsDedicated() then
			inst.components.updatelooper:RemoveOnUpdateFn(OnUpdateDrift)
		else
			inst.components.updatelooper:RemoveOnUpdateFn(OnUpdate)
			if inst._onnewstate and parent and parent.HUD then --client only
				inst._newstateparent = parent
				inst:ListenForEvent("newstate", inst._onnewstate, parent)
				if parent.sg then
					parent.sg.mem.predict_iceskating = nil
					PushIceSkatingStarted(inst, parent, false)
				end
			end
			if inst._remotebaparent then
				inst:RemoveEventCallback("pre_remotebufferedaction", inst._pre_remotebufferedaction, inst._remotebaparent)
				inst._remotebaparent = nil
			end
		end
		inst.vx:set_local(0)
		inst.vz:set_local(0)
	end
end

local function OnEntityWake(inst)
	if inst.enabled:value() then
		SetFxShown(inst, true)
	end
end

local function OnEntitySleep(inst)
	SetFxShown(inst, false)
end

local function OnRemoveEntity(inst)
	if not TheNet:IsDedicated() then
		_RemoveInstance(inst)
	end
	local parent = inst.entity:GetParent()
	ResetDrifting(inst, parent)
	if parent then
		if inst._onnewstate and parent.sg then --cheaper check than "not TheWorld.ismastersim"
			parent.sg.mem.predict_iceskating = nil
		end
		if TheWorld.has_ocean and parent.components.locomotor then
			parent.components.locomotor:AdjustPathCaps(false, "allowocean")
		end
		PushIceSkatingStarted(inst, parent, false)
	end
	if inst.localfx then
		local x, y, z = inst.localfx.Transform:GetWorldPosition()
		inst.localfx.entity:SetParent(nil)
		inst.localfx.Transform:SetPosition(x, y, z)
		inst.localfx:StopIceLoop(true)
	end
end

local function OnEntityReplicated(inst)
	local parent = inst.entity:GetParent()
	if parent and parent.HUD then
		if inst.lastx then
			if inst._remotebaparent == nil then
				inst._remotebaparent = parent
				inst:ListenForEvent("pre_remotebufferedaction", inst._pre_remotebufferedaction, parent)
			end
		elseif inst._newstateparent == nil then
			inst._newstateparent = parent
			inst:ListenForEvent("newstate", inst._onnewstate, parent)
		end
		if TheWorld.has_ocean and parent.components.locomotor then
			parent.components.locomotor:AdjustPathCaps(true, "allowocean")
		end
	end
end

local function OnEnabledDirty(inst)
	if inst._forceenableddirtytask then
		inst._forceenableddirtytask:Cancel()
		inst._forceenableddirtytask = nil
	end
	local parent = inst.entity:GetParent()
	if parent then
		SetPredictedSpeedMult(inst, parent, nil)
	end
	if inst.enabled:value() then
		if not inst:IsAsleep() then
			SetFxShown(inst, true)
		end
		PushIceSkatingStarted(inst, parent, true)
	elseif not (parent and parent.sg and parent.sg:HasStateTag("running")) then --client prediction
		SetFxShown(inst, false)
		PushIceSkatingStarted(inst, parent, false)
	end
end

local function InitPathCaps(inst)
	inst._initpathcapstask = nil
	if TheWorld.has_ocean then
		local parent = inst.entity:GetParent()
		if parent and parent.components.locomotor then
			parent.components.locomotor:AdjustPathCaps(true, "allowocean")
		end
	end
end

--NOTE: enablemovementprediction event comes BEFORE locomotor/sg config changes
local function OnEnableMovementPrediction(inst, enable)
	if enable then
		if inst._forceenableddirtytask then
			inst._forceenableddirtytask:Cancel()
			inst._forceenableddirtytask = nil
		end
		if inst._initpathcapstask == nil then
			inst._initpathcapstask = inst:DoStaticTaskInTime(0, InitPathCaps)
		end
	else
		if inst._initpathcapstask then
			inst._initpathcapstask:Cancel()
			inst._initpathcapstask = nil
		end
		if inst._forceenableddirtytask then
			inst._forceenableddirtytask = inst:DoStaticTaskInTime(0, OnEnabledDirty)
		end
	end
end

local function KillSound(parent)
	parent._iceskater_fx_killsound_task = nil
	parent.SoundEmitter:KillSound("iceskater_fx_loop")
end

local function IsEnabled(inst)
	return inst.enabled:value()
end

local function SetEnabled(inst, enabled)
	if inst.enabled:value() ~= enabled then
		inst.enabled:set(enabled)

		local parent = inst.entity:GetParent()
		if parent then
			SetPredictedSpeedMult(inst, parent, nil)
			PushIceSkatingStarted(inst, parent, enabled)
		end

		if not enabled then
			SetFxShown(inst, false)
		elseif not inst:IsAsleep() then
			SetFxShown(inst, true)
		end
	end
end

--------------------------------------------------------------------------

local PARTICLE_MAX_LIFETIME = 0.6

local function InitEnvelope()
	local transparent = RGBA(255, 255, 255, 0)
	EnvelopeManager:AddColourEnvelope(
		COLOUR_ENVELOPE_NAME,
		{
			{ 0,	transparent },
			{ 0.05,	RGBA(255, 255, 255, 63) },
			{ 1,	transparent },
		}
	)

	EnvelopeManager:AddVector2Envelope(
		SCALE_ENVELOPE_NAME,
		{
			{ 0,	{ 1.25, 1.25 } },
			{ 0.4,	{ 0.7, 0.7 } },
			{ 0.41,	{ 0.3, 0.3 } },
			{ 1,	{ 0.1, 0.1 } },
		}
	)

	InitEnvelope = nil
end

local function DoStopIceLoop(fx)
	fx._icelooptask = fx:StartThread(function()
		local endt = ICE_MAX_LIFETIME - ICE_MIN_LIFETIME
		local maxt = endt + FRAMES
		for t = FRAMES, endt, FRAMES do
			fx.SoundEmitter:SetVolume("iceloop", 1 - t / maxt)
			Yield()
		end
		if fx.kill then
			fx:Remove()
		else
			fx.SoundEmitter:KillSound("iceloop")
			fx._icelooptask = nil
		end
	end)
end

local function StopIceLoop(fx, kill)
	if fx._icelooptask == nil then
		if kill then
			fx:Remove()
		end
	else
		fx.kill = fx.kill or kill
		if fx._icelooptask == false then
			fx._icelooptask = fx:DoTaskInTime(ICE_MIN_LIFETIME, DoStopIceLoop)
		end
	end
end

local function StartIceLoop(fx)
	assert(not fx.kill)
	if fx._icelooptask then
		if fx._icelooptask:is_a(Periodic) then
			fx._icelooptask:Cancel()
		else
			scheduler:KillTask(fx._icelooptask)
			fx.SoundEmitter:SetVolume("iceloop", 1)
		end
		fx._icelooptask = false
	elseif fx._icelooptask == nil then
		fx._icelooptask = false
		fx.SoundEmitter:PlaySound("meta3/ice/path_grow_LP", "iceloop")
	end
end

local function PlaySoundId(fx, id)
	if id == 1 or id == 2 then
		id = "skate"..tostring(id)
		fx.SoundEmitter:KillSound(id)
		fx.SoundEmitter:PlaySound("dontstarve/wilson/ice_skate", id)
	elseif id == 3 then
		if not fx.SoundEmitter:PlayingSound("stop") then
			fx.SoundEmitter:KillSound("skate1")
			fx.SoundEmitter:KillSound("skate2")
			fx.SoundEmitter:PlaySound("dontstarve/wilson/ice_skate_stop", "stop")
		end
	elseif id == 4 then
		fx.SoundEmitter:KillSound("skate1")
		fx.SoundEmitter:KillSound("skate2")
		fx.SoundEmitter:KillSound("stop")
		fx.SoundEmitter:PlaySound("dontstarve/wilson/ice_skate_stop", "stop")
	end
end

local function _getvelandspd(base, parent)
	local vx, _, vz
	if parent.sg then
		vx, _, vz = parent.Physics:GetVelocity()
	else
		vx = base.vx:value() * 0.002
		vz = base.vz:value() * 0.002
	end
	return vx, vz, math.sqrt(vx * vx + vz * vz)
end

local function _calcskatemult(spd)
	return math.clamp(spd / 6, 1, 2)
end

local function _calcstopmult(spd)
	return math.clamp((spd - 2) / 6, 0, 2)
end

local function CreateLocalFx(base)
	local fx = CreateEntity()

	fx:AddTag("CLASSIFIED")
	--[[Non-networked entity]]
	fx.entity:SetCanSleep(TheWorld.ismastersim)
	fx.persists = false

	fx.entity:AddTransform()
	fx.entity:AddSoundEmitter()

	if InitEnvelope then
		InitEnvelope()
	end

	local effect = fx.entity:AddVFXEffect()
	effect:InitEmitters(1)

	effect:SetRenderResources(0, TEXTURE, SHADER)
	effect:SetMaxNumParticles(0, 256)
	effect:SetMaxLifetime(0, PARTICLE_MAX_LIFETIME)
	effect:SetColourEnvelope(0, COLOUR_ENVELOPE_NAME)
	effect:SetScaleEnvelope(0, SCALE_ENVELOPE_NAME)
	effect:SetBlendMode(0, BLENDMODE.Premultiplied)
	effect:SetSortOrder(0, -3)
	effect:SetRadius(0, 3)
	effect:SetDragCoefficient(0, 0.3)
	effect:SetAcceleration(0, 0, -0.1, 0)

	local sphere_emitter = CreateSphereEmitter(0.1)

	local last_t = -1
	local numskate, numstop, numskid = 0, 0, 0
	local skate_r = false
	local skate_lr_offs = 0.12
	local skate_lr_spd = 0.025
	local skid_r = false
	local skid_lrfr_offs = 0.12
	local skid_lrbk_offs = 0.26
	local skid_fr_offs = -0.1
	local skid_bk_offs = 0.25

	EmitterManager:AddEmitter(fx, nil, function()
		local parent = base.entity:GetParent()
		if not (parent and parent.AnimState and parent.Physics) then
			return
		end

		local vx, vz, spd
		local skatemult, stopmult
		local numskate2, numstop2, numskid2 = 0, 0, 0 --carry over

		if base._started then
			local t = GetTick()
			if t > last_t then
				last_t = t

				--Try skating steps
				local frame
				if parent.AnimState:IsCurrentAnimation("skate_ice_loop") then
					frame = parent.AnimState:GetCurrentAnimationFrame()
					--len is 44, start of "step" is at 21 (or 43)
					--adjusting so skateframe is 0 at start of either r or l "step"
					skate_r = frame >= 21 and frame < 43
					frame = (frame - 21 + 44) % 22
				elseif parent.AnimState:IsCurrentAnimation("skate_ice_pre") then
					local frame = parent.AnimState:GetCurrentAnimationFrame()
					skate_r = true
					frame = frame >= 2 and frame - 3 or 99
				elseif parent.AnimState:IsCurrentAnimation("skate_ice_stop_to_loop") then
					local frame = parent.AnimState:GetCurrentAnimationFrame()
					skate_r = true
					frame = frame >= 4 and frame - 6 or 99
				end
				if frame then
					if parent.AnimState:GetCurrentFacing() == FACING_LEFT then
						skate_r = not skate_r
					end
					local endframe = 6
					if frame < endframe then
						vx, vz, spd = _getvelandspd(base, parent)
						skatemult = _calcskatemult(spd)
						local n = math.floor((math.min(4, endframe - frame) * 2 - math.random(0, 1)) * skatemult + 0.5)
						if n > 0 then
							numskate2, numskate = numskate, n
						end
					end
				--Try stopping
				elseif parent.AnimState:IsCurrentAnimation("skate_ice_pst") then
					frame = parent.AnimState:GetCurrentAnimationFrame()
					local endframe = 6
					if frame < endframe then
						vx, vz, spd = _getvelandspd(base, parent)
						stopmult = _calcstopmult(spd)
						local n = math.floor((math.min(2, endframe - frame) * 2 - math.random(0, 1)) * stopmult + 0.5)
						if n > 0 then
							numstop2, numstop = numstop, n
						end
					end
				--Try skidding
				else
					local skidding
					if parent.AnimState:IsCurrentAnimation("skate_ice_stop_m") then
						skidding = true
						local facing = parent.AnimState:GetCurrentFacing()
						skid_r =
							facing ~= FACING_LEFT and
							facing ~= FACING_DOWNLEFT and
							facing ~= FACING_UPRIGHT
					elseif parent.AnimState:IsCurrentAnimation("skate_ice_stop_r") then
						skidding = true
						skid_r = parent.AnimState:GetCurrentFacing() ~= FACING_LEFT
					elseif parent.AnimState:IsCurrentAnimation("skate_ice_stop_l") then
						skidding = true
						skid_r = parent.AnimState:GetCurrentFacing() == FACING_LEFT
					end
					if skidding then
						vx, vz, spd = _getvelandspd(base, parent)
						stopmult = _calcstopmult(spd)
						local n = math.floor(math.random(14, 16) * stopmult + 0.5)
						if n > 0 then
							numskid2, numskid = numskid, n
						end
					end
				end
			end
		end

		if numskate > 0 then
			if spd == nil then
				vx, vz, spd = _getvelandspd(base, parent)
			end
			skatemult = skatemult or _calcskatemult(spd)

			local n = math.min(numskate, 8)
			numskate = numskate - n
			if spd > 0.5 then
				for i = 1, n + numskate2 do
					local lifetime = PARTICLE_MAX_LIFETIME * (0.4 + 0.6 * math.random())
					local speedmult = (-0.006 - 0.001 * math.random()) * skatemult
					local px, _, pz = sphere_emitter()
					local perpx = -vz / spd
					local perpz = vx / spd
					if skate_r then
						perpx, perpz = -perpx, -perpz
					end
					effect:AddParticle(
						0,
						lifetime,
						px + skate_lr_offs * perpx, 0, pz + skate_lr_offs * perpz,
						vx * speedmult + skate_lr_spd * perpx, 0.05 + skatemult * 0.175 * math.random(), vz * speedmult + skate_lr_spd * perpz
					)
				end
			end
		end

		if numstop > 0 then
			if spd == nil then
				vx, vz, spd = _getvelandspd(base, parent)
			end
			stopmult = stopmult or _calcstopmult(spd)

			local n = math.min(numstop, 8)
			numstop = numstop - n
			for i = 1, n + numstop2 do
				local lifetime = PARTICLE_MAX_LIFETIME * (0.4 + 0.6 * math.random())
				local px, _, pz = sphere_emitter()
				effect:AddParticle(
					0,
					lifetime,
					px, 0, pz,
					0, 0.05 + stopmult * 0.15 * math.random(), 0
				)
			end
		end

		if numskid > 0 then
			if spd == nil then
				vx, vz, spd = _getvelandspd(base, parent)
			end
			stopmult = stopmult or _calcstopmult(spd)

			local n = math.min(numskid, 16)
			numskid = numskid - n
			for i = 1, n + numskid2 do
				local lifetime = PARTICLE_MAX_LIFETIME * (0.4 + 0.6 * math.random())
				local px, _, pz = sphere_emitter()
				local nx = vx / spd
				local nz = vz / spd
				local perpx, perpz
				local offsx, offsz
				if skid_r then
					perpx, perpz = -skid_lrbk_offs * nz, skid_lrbk_offs * nx
					offsx, offsz = skid_bk_offs * nx, skid_bk_offs * nz
				else
					perpx, perpz = -skid_lrfr_offs * nz, skid_lrfr_offs * nx
					offsx, offsz = skid_fr_offs * nx, skid_fr_offs * nz
				end
				for j = 1, 2 do
					local speedmult = 0.17 * math.random()
					if speedmult < 0.04 then
						effect:AddParticle(
							0,
							lifetime,
							px + offsx + perpx, 0, pz + offsz + perpz,
							0, 0.05 + stopmult * 0.175 * math.random(), 0
						)
					else
						local k = math.max(1, stopmult)
						k = k * k * 0.3 + k * 0.7
						speedmult = math.clamp(speedmult, 0.06, 0.14) / k
						effect:AddParticle(
							0,
							lifetime,
							px + offsx + perpx, 0, pz + offsz + perpz,
							vx * speedmult, 0.05 + (stopmult + k) * 0.175 * math.random(), vz * speedmult
						)
					end
					if skid_r then
						perpx, perpz = skid_lrfr_offs * nz, -skid_lrfr_offs * nx
						offsx, offsz = skid_fr_offs * nx, skid_fr_offs * nz
					else
						perpx, perpz = skid_lrbk_offs * nz, -skid_lrbk_offs * nx
						offsx, offsz = skid_bk_offs * nx, skid_bk_offs * nz
					end
				end
			end
		end
	end)

	fx.PlaySoundId = PlaySoundId
	fx.StartIceLoop = StartIceLoop
	fx.StopIceLoop = StopIceLoop

	fx.entity:CallPrefabConstructionComplete()

	return fx
end

local function OnSfxIdDirty(inst)
	local parent = inst.entity:GetParent()
	if not (parent and parent.sg) then --ignore networked sounds on predicting client
		inst.localfx:PlaySoundId(inst.sfxid:value())
	end
end

local function InitSfx(inst)
	local parent = inst.entity:GetParent()
	if parent then
		inst:ListenForEvent("iceskating_sfx", function(parent, id)
			id = (id == "skate1" and 1) or
				(id == "skate2" and 2) or
				(id == "skid" and 3) or
				(id == "stop" and 4) or
				0

			if id > 0 then
				if TheWorld.ismastersim then
					inst.sfxid:set_local(id)
					inst.sfxid:set(id)
				end
				if inst.localfx then
					inst.localfx:PlaySoundId(id)
				end
			end
		end, parent)
	end

	if not TheWorld.ismastersim then
		inst:ListenForEvent("sfxiddirty", OnSfxIdDirty)
	end
end

--------------------------------------------------------------------------

local function fn()
	local inst = CreateEntity()

	inst.entity:AddTransform()
	inst.entity:AddNetwork()

	inst:AddTag("CLASSIFIED")

	inst.enabled = net_bool(inst.GUID, "iceskater_fx.enabled", "enableddirty")
	inst.sfxid = net_tinybyte(inst.GUID, "iceskater_fx.sfxid", "sfxiddirty")
	inst.vx = net_shortint(inst.GUID, "iceskater_fx.vx")
	inst.vz = net_shortint(inst.GUID, "iceskater_fx.vz")

	if not TheNet:IsDedicated() then
		_AddInstance(inst)

		inst.localfx = CreateLocalFx(inst)
		inst.localfx.entity:SetParent(inst.entity)
	end

	inst.OnEntityWake = OnEntityWake
	inst.OnEntitySleep = OnEntitySleep
	inst.OnRemoveEntity = OnRemoveEntity

	inst:AddComponent("updatelooper")

	inst:DoTaskInTime(0, InitSfx)

	inst.entity:SetPristine()

	if not TheWorld.ismastersim then
		inst:ListenForEvent("enableddirty", OnEnabledDirty)
		inst:ListenForEvent("enablemovementprediction", OnEnableMovementPrediction)

		inst._onnewstate = function(parent)--, data)
			if inst.lastx == nil and --not already showing
				parent and parent.sg and parent.sg:HasStateTag("running") --client prediction
			then
				SetFxShown(inst, true)
			end
		end

		inst._pre_remotebufferedaction = function(parent)--, buffaction)
			if inst.lastx and parent.sg then --client prediction and already showing
				if not inst.enabled:value() then
					SetFxShown(inst, false)
				else
					parent.sg.mem.predict_iceskating = false
					ResetDrifting(inst, parent)
					if inst.localfx then
						inst.localfx:StopIceLoop()
					end
				end
				SendRPCToServer(RPC.PredictStopIceSkating)
			end
		end

		inst.OnEntityReplicated = OnEntityReplicated

	    return inst
	end

	inst.persists = false

	inst.IsEnabled = IsEnabled
	inst.SetEnabled = SetEnabled

	inst._initpathcapstask = inst:DoStaticTaskInTime(0, InitPathCaps)

	return inst
end

return Prefab("iceskater_fx", fn, assets)
