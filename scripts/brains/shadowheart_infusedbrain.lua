require "behaviours/runaway"
require "behaviours/standstill"

local AVOID_PLAYER_DIST = 4.0
local AVOID_PLAYER_STOP = 6.0

local RUN_AWAY_FROM_PLAYER_PARAMS =
{
	getfn = function(inst)
		local x, y, z = inst.Transform:GetWorldPosition()
		return FindClosestPlayer(x, y, z)
	end,
}

local ShadowheartInfusedBrain = Class(Brain, function(self, inst)
    Brain._ctor(self, inst)
end)

local UPDATE_RATE = 0.25
function ShadowheartInfusedBrain:OnStart()
    local root = PriorityNode({
        WhileNode(function() return self.inst.components.inventoryitem.is_landed end, "<landed guard>",
            PriorityNode({
                RunAway(self.inst, RUN_AWAY_FROM_PLAYER_PARAMS, AVOID_PLAYER_DIST, AVOID_PLAYER_STOP),
                StandStill(self.inst),
            }, UPDATE_RATE)
        )
    }, UPDATE_RATE)

    self.bt = BT(self.inst, root)
end

return ShadowheartInfusedBrain