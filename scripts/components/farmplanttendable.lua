
local function ontendable(self)
	self.inst:AddOrRemoveTag("tendable_farmplant", self.tendable)
end

local FarmPlantTendable = Class(function(self, inst)
    self.inst = inst

	--self.ontendtofn = nil
	self.tendable = true
end,
nil,
{
    tendable = ontendable,
})

function FarmPlantTendable:SetTendable(tendable)
	self.tendable = tendable
end

function FarmPlantTendable:TendTo(doer)
	if self.tendable and self.ontendtofn ~= nil and self.ontendtofn(self.inst, doer) then
		self.tendable = false
		return true
	end
end

function FarmPlantTendable:OnSave()
	return { tendable = self.tendable }
end

function FarmPlantTendable:OnLoad(data)
	if data ~= nil then
		self.tendable = data.tendable
	end
end

return FarmPlantTendable
