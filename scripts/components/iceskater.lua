--V2C: This works directly with the iceskater_fx prefab, and most of
--     the networking and prediction is handled through that entity.

local function OnNewState(inst)--, data)
	local self = inst.components.iceskater
	if inst.sg:HasStateTag("running") then
		self:Start()
	elseif inst.sg.statemem.is_going_to_action_state then
		self:Stop()
	end
end

--V2C: This event and the one above (see is_going_to_action_state) forces Stop instantly
--     when an action is initiated while skating. This can happen on ice tiles, but will
--     also catch bad client RPC while over water.
--NOTE: see "pre_remotebufferedaction" for client prediction version.
local function OnPerformAction(inst, data)
	if not (inst.sg and inst.sg:HasAnyStateTag("idle", "running")) then
		inst.components.iceskater:Stop()
	end
end

local function ToggleEnabled(inst)
	local self = inst.components.iceskater
	self:SetEnabled(self:ShouldEnable())
end

local function ToggleEnabledFalse(inst)
	inst.components.iceskater:SetEnabled(false)
end

local function DoDeferredToggleEnabled(inst)
	local self = inst.components.iceskater
	self.deferredenabletask = nil
	self:SetEnabled(self:ShouldEnable())
end

local function DeferredToggleEnabled(inst)
	--defer for cases with special timing:
	--e.g. "losephysicsmodifiedexternally" event fired before component is fully removed
	local self = inst.components.iceskater
	if self.deferredenabletask == nil then
		self.deferredenabletask = inst:DoTaskInTime(0, DoDeferredToggleEnabled)
	end
end

local function CheckHeavyLifting(inst, data)
	if data and data.eslot == EQUIPSLOTS.BODY then
		ToggleEnabled(inst)
	end
end

local IceSkater = Class(function(self, inst)
	self.inst = inst
	self.enabled = false
	self.overwaterorice = nil
	self.stopoverwaterdelay = 1
	self.stoptime = 0
	self.minspeedsq = 9
	self.fx = nil
	--self.canenablefn = nil
	--self.deferredenabletask = nil

	inst:ListenForEvent("mounted", ToggleEnabled)
	inst:ListenForEvent("dismounted", ToggleEnabled)
	inst:ListenForEvent("death", ToggleEnabled)
	inst:ListenForEvent("ms_becameghost", ToggleEnabled)
	inst:ListenForEvent("ms_respawnedfromghost", ToggleEnabled)
	inst:ListenForEvent("gogglevision", ToggleEnabled)
	inst:ListenForEvent("stormlevel", ToggleEnabled)
	inst:ListenForEvent("miasmalevel", ToggleEnabled)
	inst:ListenForEvent("startchannelcast", ToggleEnabled)
	inst:ListenForEvent("stopchannelcast", ToggleEnabled)
	inst:ListenForEvent("ms_startgroggy", ToggleEnabled)
	inst:ListenForEvent("ms_stopgroggy", ToggleEnabled)
	inst:ListenForEvent("carefulwalking", ToggleEnabled)
	inst:ListenForEvent("equip", CheckHeavyLifting)
	inst:ListenForEvent("unequip", CheckHeavyLifting)

	--Timing issue with these events: checking inst.components.physicsmodifiedexternally
	--is not valid at the time these events are fired during construction/removal, so we
	--cannot use ShouldEnable() during these event handlers.
	inst:ListenForEvent("gainphysicsmodifiedexternally", ToggleEnabledFalse)
	inst:ListenForEvent("losephysicsmodifiedexternally", DeferredToggleEnabled)

	if TheWorld.components.wagpunk_arena_manager then
		self._worldtoggleenabled = function(world, player_or_bool)
			if type(player_or_bool) == "boolean" or player_or_bool == inst then
				self:SetEnabled(self:ShouldEnable())
			end
		end
		inst:ListenForEvent("ms_wagpunk_barrier_playerentered", self._worldtoggleenabled, TheWorld)
		inst:ListenForEvent("ms_wagpunk_barrier_playerleft", self._worldtoggleenabled, TheWorld)
		inst:ListenForEvent("ms_wagpunk_barrier_isactive", self._worldtoggleenabled, TheWorld)
	end

	if self:ShouldEnable() then
		self:SetEnabled(true)
	end
end)

function IceSkater:OnRemoveFromEntity()
	if self.deferredenabletask then
		self.deferredenabletask:Cancel()
		self.deferredenabletask = nil
	end
	self.inst:RemoveEventCallback("mounted", ToggleEnabled)
	self.inst:RemoveEventCallback("dismounted", ToggleEnabled)
	self.inst:RemoveEventCallback("death", ToggleEnabled)
	self.inst:RemoveEventCallback("ms_becameghost", ToggleEnabled)
	self.inst:RemoveEventCallback("ms_respawnedfromghost", ToggleEnabled)
	self.inst:RemoveEventCallback("gogglevision", ToggleEnabled)
	self.inst:RemoveEventCallback("stormlevel", ToggleEnabled)
	self.inst:RemoveEventCallback("miasmalevel", ToggleEnabled)
	self.inst:RemoveEventCallback("startchannelcast", ToggleEnabled)
	self.inst:RemoveEventCallback("stopchannelcast", ToggleEnabled)
	self.inst:RemoveEventCallback("ms_startgroggy", ToggleEnabled)
	self.inst:RemoveEventCallback("ms_stopgroggy", ToggleEnabled)
	self.inst:RemoveEventCallback("carefulwalking", ToggleEnabled)
	self.inst:RemoveEventCallback("equip", CheckHeavyLifting)
	self.inst:RemoveEventCallback("unequip", CheckHeavyLifting)
	self.inst:RemoveEventCallback("gainphysicsmodifiedexternally", ToggleEnabledFalse)
	self.inst:RemoveEventCallback("losephysicsmodifiedexternally", DeferredToggleEnabled)
	if self._worldtoggleenabled then
		self.inst:RemoveEventCallback("ms_wagpunk_barrier_playerentered", self._worldtoggleenabled, TheWorld)
		self.inst:RemoveEventCallback("ms_wagpunk_barrier_playerleft", self._worldtoggleenabled, TheWorld)
		self.inst:RemoveEventCallback("ms_wagpunk_barrier_isactive", self._worldtoggleenabled, TheWorld)
		self._worldtoggleenabled = nil
	end
	self:SetEnabled(false)
end

function IceSkater:OnRemoveEntity()
	if self.fx then
		self.fx:Remove()
	end
end

function IceSkater:SetStopOverWaterDelay(delay)
	self.stopoverwaterdelay = delay
end

function IceSkater:SetCanEnableFn(fn)
	self.canenablefn = fn
	self:SetEnabled(self:ShouldEnable())
end

function IceSkater:ShouldEnable()
	return not (	(self.inst.components.health and self.inst.components.health:IsDead()) or
					(self.inst.components.rider and self.inst.components.rider:IsRiding()) or
					(self.inst.components.inventory and self.inst.components.inventory:IsHeavyLifting()) or
					(self.inst.components.carefulwalker and self.inst.components.carefulwalker:IsCarefulWalking()) or
					self.inst:HasAnyTag("playerghost", "groggy") or
					(self.inst.components.channelcaster and self.inst.components.channelcaster:IsChanneling()) or
					(self.inst.isplayer and self.inst:IsInAnyStormOrCloud() and not self.inst.components.playervision:HasGoggleVision()) or
					TheWorld.Map:IsPointInWagPunkArenaAndBarrierIsUp(self.inst.Transform:GetWorldPosition()) or
					self.inst.components.physicsmodifiedexternally
				)
		and (self.canenablefn == nil or self.canenablefn(self.inst))
end

function IceSkater:SetEnabled(enable)
	if enable then
		if not self.enabled then
			self.enabled = true
			self.fx = SpawnPrefab("iceskater_fx")
			self.fx.entity:SetParent(self.inst.entity)
			if TheWorld.has_ocean then
				self.inst.Physics:ClearCollidesWith(COLLISION.LIMITS)
				if self.inst.sg and self.inst.sg.statemem.collisionmask then
					self.inst.sg.statemem.collisionmask = bit.band(self.inst.sg.statemem.collisionmask, bit.bnot(COLLISION.LIMITS))
				end
			end
			self.inst:ListenForEvent("newstate", OnNewState)
			if self.inst.sg and self.inst.sg:HasStateTag("running") then
				self:Start()
			end
		end
	elseif self.enabled then
		self.enabled = false
		self:Stop()
		self.fx:Remove()
		self.fx = nil
		self.inst:RemoveEventCallback("newstate", OnNewState)
		if TheWorld.has_ocean then
			self.inst.Physics:CollidesWith(COLLISION.LIMITS)
			if self.inst.sg and self.inst.sg.statemem.collisionmask then
				self.inst.sg.statemem.collisionmask = bit.bor(self.inst.sg.statemem.collisionmask, COLLISION.LIMITS)
			end
		end
		--self.inst.Physics:Teleport(self.inst.Transform:GetWorldPosition())
	end
end

function IceSkater:Start()
	if self.overwaterorice == nil then
		self.overwaterorice = false
		self.inst:ListenForEvent("performaction", OnPerformAction)
		self.inst.components.drownable.enabled = false
		self.inst:StartUpdatingComponent(self)
	end
end

function IceSkater:Stop()
	if self.overwaterorice ~= nil then
		self.overwaterorice = nil
		self.fx:SetEnabled(false)
		self.stoptime = 0
		self.inst.components.drownable.enabled = true
		self.inst:StopUpdatingComponent(self)
		self.inst:RemoveEventCallback("performaction", OnPerformAction)
		if not self.inst.sg:HasStateTag("jumping") then
			self.inst.components.drownable:CheckDrownable()
		end
	end
end

function IceSkater:IsEnabled()
	return self.enabled
end

function IceSkater:IsPhysicsWorldLimitsDisabled()
	return self.enabled and TheWorld.has_ocean == true
end

function IceSkater:IsStarted()
	return self.overwaterorice ~= nil
end

function IceSkater:IsSkating()
	return self.overwaterorice == true
end

local function _is_visual_ice(map, x, z, tx, ty)
	local cx, _, cz = map:GetTileCenterPoint(tx, ty)
	if cx == x and cz == z then
		return false
	end

	local txa, txb, tya, tyb

	if x > cx then
		txa, txb = tx, tx + 1
	elseif x < cx then
		txa, txb = tx - 1, tx
	else
		txa, txb = tx, tx
	end

	if z > cz then
		tya, tyb = ty, ty + 1
	elseif z < cz then
		tya, tyb = ty - 1, ty
	else
		tya, tyb = ty, ty
	end

	for tx1 = txa, txb do
		for ty1 = tya, tyb do
			if map:GetTile(tx1, ty1) == WORLD_TILES.OCEAN_ICE then
				return true
			end
		end
	end
	return false
end

function IceSkater:OnUpdate(dt)
	if dt <= 0 then
		return
	elseif self.inst.sg:HasStateTag("knockback") then
		self:Stop()
		return
	end

	local running = self.inst.sg:HasStateTag("running")

	local overice
	if self.inst:GetCurrentPlatform() then
		self.overwaterorice, overice = false, false
	else
		self.overwaterorice, overice = IsOceanOrIceAtPoint(self.inst.Transform:GetWorldPosition())
	end
	if not self.overwaterorice then
		if running then
			self.fx:SetEnabled(false)
			self.stoptime = 0
		else
			self:Stop()
		end
		return
	end

	local playercontroller = self.inst.components.playercontroller

	local tooslow = not (running or self.fx:IsEnabled()) --not (in running state or previously started (fx enabled))
	if not tooslow then
		local vx, _, vz
		vx = playercontroller and playercontroller.remote_predict_drift_vx
		if vx then
			vz = playercontroller.remote_predict_drift_vz
		else
			vx, _, vz = self.inst.Physics:GetVelocity()
		end
		tooslow = vx * vx + vz * vz < (overice and not running and 1 or self.minspeedsq)
	end

	if tooslow then
		if overice and not running then
			self:Stop()
			return
		end
		self.stoptime = self.stoptime + dt
		if self.stoptime >= self.stopoverwaterdelay then
			self:Stop()
			return
		end
	else
		self.stoptime = 0
	end

	self.fx:SetEnabled(true)
end

function IceSkater:GetDebugString()
	return string.format("enabled=%s started=%s skating=%s drowning=(%.2f/%.2f)", tostring(self.enabled), tostring(self:IsStarted()), tostring(self:IsSkating()), self.stoptime, self.stopoverwaterdelay)
end

return IceSkater
