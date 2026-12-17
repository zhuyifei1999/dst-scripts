local function onpercent(self)
	if self.perishremainingtime ~= nil then
		local percent = self:GetPercent()
		if percent >= TUNING.PERISH_FRESH then
			if not self.inst:HasTag("fresh") then
				self.inst:RemoveTag("stale")
				self.inst:RemoveTag("spoiled")
				self.inst:AddTag("fresh")
				self.inst:PushEvent("forceperishchange")
			end
		elseif percent > TUNING.PERISH_STALE then
			if not self.inst:HasTag("stale") then
				self.inst:RemoveTag("fresh")
				self.inst:RemoveTag("spoiled")
				self.inst:AddTag("stale")
				self.inst:PushEvent("forceperishchange")
			end
		elseif not self.inst:HasTag("spoiled") then
			self.inst:RemoveTag("fresh")
			self.inst:RemoveTag("stale")
			self.inst:AddTag("spoiled")
			self.inst:PushEvent("forceperishchange")
		end
	end
    --V2C: force clients to refresh spoilage icons when tags change,
    --     since the percent value may not change enough to be dirty
end

local Perishable = Class(function(self, inst)
    self.inst = inst
    self.perishfn = nil
    --self.perishtime = nil

    self.frozenfiremult = false

    self.targettime = nil
    --self.perishremainingtime = nil
    self.updatetask = nil
    self.dt = nil
    self.onperishreplacement = nil

    self.localPerishMultiplyer = 1
end,
nil,
{
    perishtime = onpercent,
    perishremainingtime = onpercent,
})

function Perishable:OnRemoveFromEntity()
    self.inst:RemoveTag("fresh")
    self.inst:RemoveTag("stale")
    self.inst:RemoveTag("spoiled")
end

function Perishable:OnRemoveEntity()
	self:StopPerishing()
end

function Perishable:CalcModifier_Internal(owner, ambient_temperature)
	local modifier = 1

	if owner then
		local frozen = self.inst:HasTag("frozen")
		local fridge, checkequip
		local preserver = owner.components.preserver
		if preserver then
			modifier = preserver:GetPerishRateMultiplier(self.inst) or modifier

			--if we're cooling the same (or better) than a fridge, then consider us a fridge
			fridge =
				modifier <= TUNING.PERISH_FRIDGE_MULT and
				owner.components.heater ~= nil and
				owner.components.heater:IsEndothermic()

			--if we're already warming, then don't need to further check equipped heat
			checkequip =
				fridge or
				not (	modifier > 0 and
						owner.components.heater and
						owner.components.heater:IsExothermic()
					)
		elseif owner:HasTag("fridge") then
			fridge = true
			checkequip = false --ignore equipped heat
		else
			fridge = false
			checkequip = true --check if equipped heat provides fridge cooling
		end

		if checkequip and owner.components.inventory then
			for _, v in pairs(owner.components.inventory.equipslots) do
				if v ~= self.inst and v.components.heater and v.components.heater.equippedheataffectsinventory then
					local heat, carriedmult = v.components.heater:GetEquippedHeat()
					if heat then
						if v.components.heater:IsExothermic() then
							if heat * carriedmult > 0 then
								fridge = false
								break
							end
						elseif v.components.heater:IsEndothermic() and heat * carriedmult <= 0 then
							fridge = true
						end
					end
				end
			end
		end

		--fridge cooling special interaction with "frozen" items
		if fridge then
			modifier = math.min(modifier,
				frozen and not owner:HasAnyTag("nocool", "lowcool") and
				TUNING.PERISH_COLD_FROZEN_MULT or
				TUNING.PERISH_FRIDGE_MULT
			)
		end

		--keep legacy behaviour: skip the following checks if we had preserver component or "fridge" tag
		if preserver == nil and checkequip then
			if owner:HasTag("foodpreserver") then
				modifier = math.min(modifier, TUNING.PERISH_FOOD_PRESERVER_MULT)
			elseif owner:HasTag("cage") and self.inst:HasTag("small_livestock") then
				modifier = math.min(modifier, TUNING.PERISH_CAGE_MULT)
			end
		end

		if owner:HasTag("spoiler") then
			modifier = modifier * TUNING.PERISH_GROUND_MULT
		end
	else
		modifier = TUNING.PERISH_GROUND_MULT
	end

	if self.inst:GetIsWet() and not self.ignorewentness then
		modifier = modifier * TUNING.PERISH_WET_MULT
	end

	if ambient_temperature < 0 then
		if self.inst:HasTag("frozen") and not self.frozenfiremult then
			modifier = math.min(modifier, TUNING.PERISH_COLD_FROZEN_MULT)
		else
			modifier = modifier * TUNING.PERISH_WINTER_MULT
		end
	end

	if self.frozenfiremult then
		modifier = modifier * TUNING.PERISH_FROZEN_FIRE_MULT
	end

	if ambient_temperature > TUNING.OVERHEAT_TEMP then
		modifier = modifier * TUNING.PERISH_SUMMER_MULT
	end

	return modifier * self.localPerishMultiplyer * TUNING.PERISH_GLOBAL_MULT
end

function Perishable:CalcModifier()
	local owner =
		(self.inst.components.inventoryitem and self.inst.components.inventoryitem.owner) or
		(self.inst.components.occupier and self.inst.components.occupier:GetOwner())
	local ambient_temperature = owner and owner:HasTag("pocketdimension_container") and TheWorld.state.temperature or GetLocalTemperature(owner or self.inst)

	return self:CalcModifier_Internal(owner, ambient_temperature)
end

local function Update(inst, dt)
	local self = inst.components.perishable
    if self ~= nil then
		dt = self.start_dt or dt or (10 + math.random()*FRAMES*8)
		self.start_dt = nil

		local owner =
			(inst.components.inventoryitem and inst.components.inventoryitem.owner) or
			(inst.components.occupier and inst.components.occupier:GetOwner())
		local ambient_temperature = owner and owner:HasTag("pocketdimension_container") and TheWorld.state.temperature or GetLocalTemperature(owner or self.inst)

		local modifier = self:CalcModifier_Internal(owner, ambient_temperature)
		local additional_decay = 0
		if owner == nil and
			TheWorld.state.isacidraining and
			inst.components.rainimmunity == nil and
			TheWorld.Map:CanPointHaveAcidRain(inst.Transform:GetWorldPosition()) and
			(self.perishtime or 0) > 0
		then
			local rate = inst.components.moisture and inst.components.moisture:_GetMoistureRateAssumingRain() or TheWorld.state.precipitationrate
			local percent_to_reduce = rate * TUNING.ACIDRAIN_PERISHABLE_ROT_PERCENT * dt
			additional_decay = self.perishtime * percent_to_reduce
		end

		local old_val = self.perishremainingtime
		if self.perishremainingtime then
			self.perishremainingtime = math.min(self.perishtime, self.perishremainingtime - dt * modifier - additional_decay)
	        if math.floor(old_val*100) ~= math.floor(self.perishremainingtime*100) then
		        inst:PushEvent("perishchange", {percent = self:GetPercent()})
		    end
		end

        --Cool off hot foods over time (faster if in a fridge)
        --Skip and retain heat in containers with "nocool" tag
        if inst.components.edible ~= nil and inst.components.edible.temperaturedelta ~= nil and inst.components.edible.temperaturedelta > 0 and not (owner ~= nil and owner:HasTag("nocool")) then
            if owner ~= nil and owner:HasTag("fridge") then
                inst.components.edible:AddChill(1)
            elseif ambient_temperature < TUNING.OVERHEAT_TEMP - 5 then
                inst.components.edible:AddChill(.25)
            end
        end

        --trigger the next callback
        if self.perishremainingtime and self.perishremainingtime <= 0 then
			self:Perish()
        end
    end
end

function Perishable:IsFresh()
	return self.inst:HasTag("fresh")
end

function Perishable:IsStale()
	return self.inst:HasTag("stale")
end

function Perishable:IsSpoiled()
	return self.inst:HasTag("spoiled")
end

function Perishable:Dilute(number, timeleft)
	if self.inst.components.stackable then
        if self.perishremainingtime or self.perishtime then
            local perishtime = self.perishremainingtime or self.perishtime
            self.perishremainingtime = (self.inst.components.stackable.stacksize * perishtime + number * timeleft) / ( number + self.inst.components.stackable.stacksize )
        else
            self.perishremainingtime = timeleft
        end
		self.inst:PushEvent("perishchange", {percent = self:GetPercent()})
	end
end

function Perishable:AddTime(time)
	local old_val = self.perishremainingtime
	self.perishremainingtime = math.min(time + self.perishremainingtime, self.perishtime)
    if math.floor(old_val*100) ~= math.floor(self.perishremainingtime*100) then
		self.inst:PushEvent("perishchange", {percent = self:GetPercent()})
	end
end

function Perishable:SetPerishTime(time)
	self.perishtime = time
	self.perishremainingtime = time
    if self.updatetask ~= nil then
        self:StartPerishing()
    end
end

function Perishable:SetLocalMultiplier(newMult)
    self.localPerishMultiplyer = newMult
end

function Perishable:GetLocalMultiplier()
    return self.localPerishMultiplyer
end

function Perishable:SetNewMaxPerishTime(newtime)
    local percent = self:GetPercent()
    self.perishtime = newtime
    self:SetPercent(percent)
end

function Perishable:SetOnPerishFn(fn)
	self.perishfn = fn
end


function Perishable:GetPercent()
	if self.perishremainingtime and self.perishtime and self.perishtime > 0 then
		return math.min(1, self.perishremainingtime / self.perishtime)
	else
		return 0
	end
end

function Perishable:SetPercent(percent)
	if self.perishtime then
        percent = math.clamp(percent, 0, 1)
		self.perishremainingtime = percent*self.perishtime
	    self.inst:PushEvent("perishchange", {percent = self.inst.components.perishable:GetPercent()})
	end

    if self.updatetask then
        self:StartPerishing()
    end
end

function Perishable:ReducePercent(amount)
	local cur = self:GetPercent()
	self:SetPercent(cur - amount)
end

function Perishable:GetDebugString()
	if self.perishremainingtime and  self.perishremainingtime > 0 then
        return string.format("%s %2.2fs %s",
            self.updatetask and "Perishing" or "Paused",
            self.perishremainingtime,
            self.frozenfiremult and "frozenfiremult" or "")
	else
		return "perished"
	end
end

function Perishable:LongUpdate(dt)
    if self.updatetask ~= nil then
		self.start_dt = nil
		local remaining = GetTaskRemaining(self.updatetask)
        Update(self.inst, dt or 0)
		if self.updatetask and self.start_dt == nil and remaining >= 0 then
			self.start_dt = remaining
		end
    end
end

function Perishable:StartPerishing()
    if self.updatetask ~= nil then
        self.updatetask:Cancel()
        self.updatetask = nil
    end

    local dt = 10 + math.random()*FRAMES*8
	self.start_dt = math.random()*2
    self.updatetask = self.inst:DoPeriodicTask(dt, Update, self.start_dt, dt)
end

function Perishable:IsPerishing()
    return self.updatetask ~= nil
end

function Perishable:Perish()
    if self.updatetask ~= nil then
        self.updatetask:Cancel()
        self.updatetask = nil
    end

    if self.perishfn ~= nil then
        self.perishfn(self.inst)
    end

    if self.inst:IsValid() then
        self.inst:PushEvent("perished")
    end

    --NOTE: callbacks may have removed this inst!

    if self.inst:IsValid() and self.onperishreplacement ~= nil then
        local goop = SpawnPrefab(self.onperishreplacement)
        if goop ~= nil then
            if goop.components.stackable ~= nil and self.inst.components.stackable ~= nil then
				local stacksize = self.inst.components.stackable:StackSize()
				if stacksize > goop.components.stackable.maxsize then
					goop.components.stackable:SetIgnoreMaxSize(true)
				end
				goop.components.stackable:SetStackSize(stacksize)
            end
            local x, y, z = self.inst.Transform:GetWorldPosition()
            goop.Transform:SetPosition(x, y, z)

			if self.onreplacedfn ~= nil then
				self.onreplacedfn(self.inst, goop)
			end
            local owner = self.inst.components.inventoryitem ~= nil and self.inst.components.inventoryitem.owner or nil
            local holder = owner ~= nil and (owner.components.inventory or owner.components.container) or nil
            if holder ~= nil then
                local slot = holder:GetItemSlot(self.inst)
                self.inst:Remove()
                holder:GiveItem(goop, slot)
            else
                self.inst:Remove()
            end
        end
    end
end

function Perishable:StopPerishing()
    if self.updatetask ~= nil then
        self.updatetask:Cancel()
        self.updatetask = nil
    end
end

function Perishable:OnSave()
    return
    {
        paused = self.updatetask == nil or nil,
        time = self.perishremainingtime,
    }
end

function Perishable:OnLoad(data)
    if data ~= nil then
		if data.time ~= nil then
	        self.perishremainingtime = data.time
		end

        if data.paused then
            self:StopPerishing()
		elseif data.time ~= nil then
            self:StartPerishing()
        end
    end
end

return Perishable
