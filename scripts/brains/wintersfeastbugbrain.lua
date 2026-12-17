require("behaviours/chaseandattack")
require("behaviours/wander")
local BrainCommon = require("brains/braincommon")

local MAX_CHASE_TIME = 10
local MAX_CHASE_DIST = 16
local MAX_ATTACKS = 3

local REACHED_CANDLE_DIST = 2
local REACHED_CANDLE_DIST_SQ = REACHED_CANDLE_DIST*REACHED_CANDLE_DIST

local MIN_FOLLOW_LEADER = 2
local TARGET_FOLLOW_LEADER = 7.5
local MAX_FOLLOW_LEADER = 10

local function ShouldRun(inst) -- keep in sync with SGwintersfeastbug:ShouldRun
    -- NOTE: wasoncreep actually means we're on creep currently.
	local cooldownmult = inst.components.locomotor.wasoncreep and TUNING.WINTERSFEASTBUG_RUN_COOLDOWNTIME_CREEPMULT -- we're stuck on a web
		or 1
	return (inst.sg.mem.lastflytime == nil or GetTime() - inst.sg.mem.lastflytime > (inst.sg.mem.overrideflycooldown or TUNING.WINTERSFEASTBUG_RUN_COOLDOWNTIME) * cooldownmult)
end

local function ShouldWalk(inst)
	return not ShouldRun(inst)
end

local function GetLeader(inst)
    return inst.components.follower and inst.components.follower:GetLeader()
end

local function GetFaceLeaderFn(inst)
    return GetLeader(inst)
end

local function KeepFaceLeaderFn(inst, target)
    return GetLeader(inst) == target
end

local function GetCandle(inst)
	return inst.components.entitytracker:GetEntity("candle")
end

local function KeepFaceCandleFn(inst, target)
	return GetCandle(inst) == target
end

local function GetInvadeCandlePos(inst) -- spirals inwards
	local candle = GetCandle(inst)
	if candle ~= nil then
		if candle:GetDistanceSqToInst(inst) <= REACHED_CANDLE_DIST_SQ then
			return inst:GetPosition()
		end
		local x, y, z = inst.Transform:GetWorldPosition()
		local theta = inst:GetAngleToInst(candle) * DEGREES
		theta = theta + (HALFPI * 0.78)
		return Vector3(x + math.cos(theta), 0, z - math.sin(theta))
	end
end

local WANDER_DATA =
{
	should_run = ShouldRun,
}

local WANDER_TIMES = -- only really used when theyre idle, so when theyre waiting for their leader if friendly mode
{
	minwalktime = 1.5,
	randwalktime = 1,
	minwaittime = 3,
	randwaittime = 1,
}

local WintersFeastBugBrain = Class(Brain, function(self, inst)
	Brain._ctor(self, inst)
end)

function WintersFeastBugBrain:OnStart()
	local root = PriorityNode({
		WhileNode(
			function() return not self.inst.sg:HasStateTag("jumping") end, "<busy state guard>",
			PriorityNode({
				BrainCommon.PanicTrigger(self.inst),
				BrainCommon.ElectricFencePanicTrigger(self.inst),

				WhileNode(
					function() return GetLeader(self.inst) ~= nil end, "has leader",
					PriorityNode({
						-- betray our leader if we find a candle
						FailIfSuccessDecorator(ActionNode(function()
							local candle = GetCurrentEventCandle()
							if candle and self.inst:IsNear(candle, 25) then
								self.inst:MakeHostile(candle)
							end
						end))
					}, .33)),

				ChaseAndAttack(self.inst, MAX_CHASE_TIME, MAX_CHASE_DIST, MAX_ATTACKS, nil, ShouldWalk),

				IfNode(function() return GetCandle(self.inst) ~= nil end, "find candle",
					PriorityNode({
						FailIfSuccessDecorator(Leash(self.inst, GetInvadeCandlePos, 0.25, 0.25, ShouldRun)),
						IfNode(function() return not self.inst.components.combat:InCooldown() end, "humming",
							ActionNode(function() self.inst:PushEventImmediate("hum", { target = GetCandle(self.inst) }) end)),
						FaceEntity(self.inst, GetCandle, KeepFaceCandleFn),
					}, .33)),

            	Follow(self.inst, GetLeader, MIN_FOLLOW_LEADER, TARGET_FOLLOW_LEADER, MAX_FOLLOW_LEADER, ShouldRun),
            	FaceEntity(self.inst, GetFaceLeaderFn, KeepFaceLeaderFn),

				Wander(self.inst, nil, nil, WANDER_TIMES, nil, nil, nil, WANDER_DATA),
			}, .33)
		)
	}, .33)

	self.bt = BT(self.inst, root)
end

return WintersFeastBugBrain
