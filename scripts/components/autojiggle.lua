local AutoJiggle = Class(function(self, inst)
	self.inst = inst
	self.ismastersim = TheWorld.ismastersim
	self.owner = nil
	self.onjiggleloopfn = nil
	self.onjiggleoneshotfn = nil
	self.updating = false
	self.runanims = { "run_pre", "run_loop" }
	self.frozenanims = { "frozen", "frozen_loop_pst" }
	self.hitanims = { "hit", "shock_loop" }
	self.electrocuteanims = { "shock", "shock_loop" }
	self.iceskidanims = { "skate_ice_stop_r", "skate_ice_stop_l", "skate_ice_stop_m" }
	self.iceskating = false

	self._onstarticeskating = function() self.iceskating = true end
	self._onstopiceskating = function() self.iceskating = false end
end)

function AutoJiggle:OnRemoveFromEntity()
	if self.owner then
		self.inst:RemoveEventCallback("starticeskating", self._onstarticeskating, self.owner)
		self.inst:RemoveEventCallback("stopiceskating", self._onstopiceskating, self.owner)
	end
end

function AutoJiggle:SetOwner(owner)
	if self.owner ~= owner then
		if self.owner then
			self.inst:RemoveEventCallback("starticeskating", self._onstarticeskating, self.owner)
			self.inst:RemoveEventCallback("stopiceskating", self._onstopiceskating, self.owner)
		end
		self.owner = owner
		if owner then
			self.inst:ListenForEvent("starticeskating", self._onstarticeskating, owner)
			self.inst:ListenForEvent("stopiceskating", self._onstopiceskating, owner)
			if not (self.inst.sleepstatepending or self.inst:IsAsleep()) then
				self:OnEntityWake()
			end
		else
			self:OnEntitySleep()
		end
	end
end

function AutoJiggle:SetOnJiggleLoopFn(fn)
	self.onjiggleloopfn = fn
end

function AutoJiggle:SetOnJiggleOneShotFn(fn)
	self.onjiggleoneshotfn = fn
end

function AutoJiggle:OverrideRunAnims(anims)
	self.runanims = anims
end

function AutoJiggle:OverrideFrozenAnims(anims)
	self.frozenanims = anims
end

function AutoJiggle:OverrideHitAnims(anims)
	self.hitanims = anims
end

function AutoJiggle:OverrideElectrocuteAnims(anims)
	self.electrocuteanims = anims
end

function AutoJiggle:OnEntitySleep()
	if self.updating then
		self.updating = false
		self._wasmoving = nil
		self._wasrunning = nil
		self._wasnopredict = nil
		self._wasflyingbroom = nil
		self._wasiceskating = nil
		self.inst:StopUpdatingComponent(self)
	end
end

function AutoJiggle:OnEntityWake()
	if not self.updating and self.owner then
		self.updating = true
		self._wasmoving = false
		self._wasrunning = false
		self._wasnopredict = false
		self._wasflyingbroom = false
		self._wasiceskating = false
		self.inst:StartUpdatingComponent(self)
		self:OnUpdate(0)
	end
end

function AutoJiggle:OwnerMatchesAnimSet(anims)
	for _, v in ipairs(anims) do
		if self.owner.AnimState:IsCurrentAnimation(v) then
			return true
		end
	end
	return false
end

function AutoJiggle:OnUpdate(dt)
	local moving, running, nopredict
	local flyingbroom, iceskating, forceoneshot = false, false, false
	if self.owner.sg then
		moving = self.owner.sg:HasStateTag("moving")
	else
		moving = self.owner:HasTag("moving")
	end
	if moving then
		if self.owner.isplayer then
			if self.iceskating then
				if self.owner.AnimState:IsCurrentAnimation("skate_ice_pre") then
					iceskating = true
					if dt > 0 and self.owner.AnimState:GetCurrentAnimationFrame() == self.owner.AnimState:GetCurrentAnimationNumFrames() - 2 then
						forceoneshot = true
					end
				else
					if self.owner.AnimState:IsCurrentAnimation("skate_ice_loop") then
						iceskating = true
						if dt > 0 then
							local frame = self.owner.AnimState:GetCurrentAnimationFrame()
							if frame == 20 or frame == 42 then
								forceoneshot = true
							end
						end
					elseif self.owner.AnimState:IsCurrentAnimation("skate_ice_stop_to_loop") then
						iceskating = true
						if dt > 0 and self.owner.AnimState:GetCurrentAnimationFrame() == self.owner.AnimState:GetCurrentAnimationNumFrames() - 4 then
							forceoneshot = true
						end
					elseif self:OwnerMatchesAnimSet(self.iceskidanims) then
						iceskating = true
						if dt > 0 and self.owner.AnimState:GetCurrentAnimationFrame() == 1 then
							forceoneshot = true
						end
					end
					--NOTE: this case specifically excluded for "skate_ice_pre"
					if iceskating and not self._wasiceskating then
						forceoneshot = true
					end
				end
			elseif self.owner.AnimState:IsCurrentAnimation("run_witchbroom_pre") then
				flyingbroom = true
			elseif self.owner.AnimState:IsCurrentAnimation("run_witchbroom_loop") then
				flyingbroom = true
				if dt > 0 and self.owner.AnimState:GetCurrentAnimationFrame() == 2 then
					forceoneshot = true
				end
			end
			--players don't have "walk"
			running = not (flyingbroom or iceskating)
		else
			--only check for walk vs run if it's a "character" or "companion"
			running = not self.owner:HasAnyTag("character", "companion") or self:OwnerMatchesAnimSet(self.runanims)
		end
		nopredict = false
	elseif self:OwnerMatchesAnimSet(self.electrocuteanims) then
		--use running loop when electrocuted
		running = true
		nopredict = true
	else
		running = false
		if not self:OwnerMatchesAnimSet(self.frozenanims) then
			if self.ismastersim and self.owner.sg then
				nopredict = self.owner.sg:HasAnyStateTag("nopredict", "pausepredict")
			else
				nopredict = self.owner:HasAnyTag("nopredict", "pausepredict") or (self.owner.player_classified and self.owner.player_classified.pausepredictionframes:value() > 0)
			end
			nopredict = nopredict or self:OwnerMatchesAnimSet(self.hitanims)
		end
	end

	if running then
		if not self._wasrunning then
			if self.onjiggleloopfn then
				self.onjiggleloopfn(self.inst)
			end
		end
	elseif flyingbroom or iceskating then
		if forceoneshot and self.onjiggleoneshotfn then
			self.onjiggleoneshotfn(self.inst)
		end
	elseif self._wasrunning or --stopped running
		(self._wasmoving and not moving) or --stopped walking
		self._wasflyingbroom or
		self._wasiceskating or
		(nopredict and not self._wasnopredict) --hit?
	then
		if self.onjiggleoneshotfn then
			self.onjiggleoneshotfn(self.inst)
		end
	end

	self._wasmoving = moving
	self._wasrunning = running
	self._wasnopredict = nopredict
	self._wasflyingbroom = flyingbroom
	self._wasiceskating = iceskating
end

return AutoJiggle
