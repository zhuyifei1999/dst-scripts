local assets =
{
	Asset("ANIM", "anim/wintersfeastbug.zip"),
}

local prefabs =
{
	"monstermeat",
	"wintersfeastfuel",
	"wintersfeastbug_shell",
}

local brain = require("brains/wintersfeastbugbrain")
SetSharedLootTable("wintersfeastbug",
{
    { "monstermeat",  			1.0 },
    { "wintersfeastbug_shell",	0.34 },
    { "wintersfeastfuel",  		0.05 },
})

SetSharedLootTable("wintersfeastbug_friendly",
{
    { "monstermeat",  			1.0 },
    { "wintersfeastbug_shell",	0.05 },
    { "wintersfeastfuel",  		0.001 },
})

local function RetargetFn(inst)
	return nil
end

local function ShouldSleep(inst)
    return false
end

local function ShouldWake(inst)
    return true
end

local function IsFriendly(inst)
	return inst.components.follower ~= nil
end

local WINTERBUG_SHARE_TAGS = { "_combat", "wintersfeastbug" }
local function KeepTargetFn(inst, target)
	if not IsFriendly(inst) then
		local x, y, z = target.Transform:GetWorldPosition()
		local maxtargets = 3
		local numtargets = 1 -- counting ourself.
		for i, v in ipairs(TheSim:FindEntities(x, y, z, 24, WINTERBUG_SHARE_TAGS)) do
    		if v ~= inst -- we already counted ourself
    		    and not (v.components.health ~= nil and v.components.health:IsDead())
    		    and v.components.combat:TargetIs(target) then
				numtargets = numtargets + 1
				if numtargets >= maxtargets then
					return false -- too many targets, let's drop and return to trying to put out the candle
				end
			end
		end
	end
	return inst.components.combat:CanTarget(target)
end

local function ValidShareTarget(v, inst, target)
	local angle = inst:GetAngleToInst(target)
	local guyangle = v:GetAngleToInst(target)
	return DiffAngle(angle, guyangle) > 75
end

local function OnAttacked(inst, data)
	if data.attacker and not data.attacker:HasTag("wintersfeastbug") then
		local maxtargets = 2
		local numtargets = 1 -- counting ourself.
		if not IsFriendly(inst) then
			local x, y, z = data.attacker.Transform:GetWorldPosition()
			for i, v in ipairs(TheSim:FindEntities(x, y, z, 24, WINTERBUG_SHARE_TAGS)) do
        		if v ~= inst -- we already counted ourself
        		    and not (v.components.health ~= nil and v.components.health:IsDead())
        		    and v.components.combat:TargetIs(data.attacker) then
					numtargets = numtargets + 1
					if numtargets >= maxtargets then
						break
					end
				end
			end
		end
    	inst.components.combat:SetTarget(data.attacker)
		if IsFriendly(inst) then
			inst.components.combat:ShareTarget(data.attacker, 20, nil, 2, WINTERBUG_SHARE_TAGS)
		else
			local numtoshare = math.min(2, maxtargets - numtargets)
			if numtoshare > 0 then
				inst.components.combat:ShareTarget(data.attacker, 20, ValidShareTarget, 2, WINTERBUG_SHARE_TAGS)
			end
		end
	end
end

local function BattleCryFn(inst)
	inst:PushEvent("taunt")
end

local function MakeFriendly(inst, leader, summon)
	inst:RemoveTag("hostile")
	inst:AddComponent("follower")
	inst.components.lootdropper:SetChanceLootTable('wintersfeastbug_friendly')

	if leader then
		inst.components.followermemory:RememberAndSetLeader(leader)
	end

	if summon then
		inst:PushEventImmediate("flyback")
	end
end

local function MakeHostile(inst, candle)
	if inst.components.follower then
		inst:AddTag("hostile")
		inst.components.lootdropper:SetChanceLootTable('wintersfeastbug')
		inst.components.followermemory:ForgetLeader()
		inst.components.follower:SetLeader(nil)
		inst:RemoveComponent("follower")
		if inst.flyawaytask then
			inst.flyawaytask:Cancel()
			inst.flyawaytask = nil
		end
	end
	if candle then
		candle:PushEvent("onbugadded", { bug = inst })
		inst.components.entitytracker:TrackEntity("candle", candle)
	end
end

local function TryBefriend(inst, leader)
	if not inst.components.health:IsDead() and
		inst.components.follower and
		inst.components.follower:GetLeader() == nil and
		leader and leader:IsValid() and not IsEntityDeadOrGhost(leader) and
		leader.components.leader
	then
		if inst.flyawaytask then
			inst.flyawaytask:Cancel()
			inst.flyawaytask = nil

			leader:PushEvent("makefriend")
			inst.components.followermemory:RememberAndSetLeader(leader)
		end
	end
end

local function DoFlyAway(inst)
	if inst:IsAsleep() then
		inst:Remove()
	else
		inst.persists = false
		inst:ListenForEvent("entitysleep", inst.Remove)
		inst:PushEvent("flyaway")
	end
end

local function OnLeaderLost(inst)
	inst.flyawaytask = inst:DoTaskInTime(20, DoFlyAway)
end

local function GetStatus(inst)
	return (IsFriendly(inst) and "FRIENDLY") or nil
end

local function OnBugRemoved(inst, data)
    local candle = inst.components.entitytracker:GetEntity("candle")
    if candle then
        candle:PushEvent("onbugremoved", {bug = inst})
    end
end

local function OnPreLoad(inst, data)
	-- we're waiting on a leader we remember, so we can add follower component b4 load
	if data ~= nil and data.followermemory ~= nil and data.followermemory.char ~= nil then
		inst:MakeFriendly()
	end
end

local function OnLoadPostPass(inst, newents, data)
    local candle = inst.components.entitytracker:GetEntity("candle")
    if candle then
        candle:PushEvent("onbugadded", {bug = inst})
    end
end

local function fn()
	local inst = CreateEntity()

	inst.entity:AddTransform()
	inst.entity:AddAnimState()
	inst.entity:AddSoundEmitter()
	inst.entity:AddDynamicShadow()
	inst.entity:AddNetwork()

    MakeCharacterPhysics(inst, 10, 0.5)

	inst.Transform:SetSixFaced()
	inst.DynamicShadow:SetSize(1.5, 0.8)

	inst.AnimState:SetBank("wintersfeastbug")
	inst.AnimState:SetBuild("wintersfeastbug")
	inst.AnimState:PlayAnimation("idle_ground", true)

	inst:AddTag("character")
	inst:AddTag("monster")
	inst:AddTag("hostile")
	inst:AddTag("insect")
	inst:AddTag("wintersfeastbug")
	inst:AddTag("scarytoprey")
	inst:AddTag("smallcreature")

    --Sneak this into pristine state for optimization
    inst:AddTag("__follower")

	inst.entity:SetPristine()

	if not TheWorld.ismastersim then
		return inst
	end

	if CREATING_SCRAPBOOK_DATA then
		inst.scrapbook_anim = "idle_ground" -- because has sg defaults to "idle" otherwise
	end

    --Remove this tag so that they can be added properly when replicating below
    inst:RemoveTag("__follower")
    inst:PrereplicateComponent("follower")

	inst:AddComponent("inspectable")
	inst.components.inspectable.getstatus = GetStatus

    inst:AddComponent("locomotor") -- locomotor must be constructed before the stategraph
    inst.components.locomotor.walkspeed = TUNING.WINTERSFEASTBUG_WALKSPEED
    inst.components.locomotor.runspeed = TUNING.WINTERSFEASTBUG_RUNSPEED
    inst.components.locomotor.pathcaps = { ignorecreep = true }

    inst:AddComponent("sanityaura")
    inst.components.sanityaura.aura = -TUNING.SANITYAURA_SMALL

    inst:AddComponent("health")
    inst.components.health:SetMaxHealth(TUNING.WINTERSFEASTBUG_HEALTH)

    inst:AddComponent("combat")
    inst.components.combat.hiteffectsymbol = "bug_bod"
	inst.components.combat.playerdamagepercent = TUNING.WINTERSFEASTBUG_DAMAGE_PLAYER_PERCENT
    inst.components.combat:SetDefaultDamage(TUNING.WINTERSFEASTBUG_DAMAGE)
    inst.components.combat:SetRetargetFunction(1, RetargetFn)
	inst.components.combat:SetKeepTargetFunction(KeepTargetFn)
	inst.components.combat:SetRange(TUNING.WINTERSFEASTBUG_ATTACK_RANGE, TUNING.WINTERSFEASTBUG_HIT_RANGE)
	inst.components.combat:SetAttackPeriod(TUNING.WINTERSFEASTBUG_ATTACK_PERIOD)
	inst.components.combat.custombattlecryfn = BattleCryFn

    inst:AddComponent("lootdropper")
    inst.components.lootdropper:SetChanceLootTable('wintersfeastbug')

    inst:AddComponent("sleeper")
    inst.components.sleeper:SetResistance(1)
    inst.components.sleeper:SetSleepTest(ShouldSleep)
    inst.components.sleeper:SetWakeTest(ShouldWake)

	inst:AddComponent("followermemory")
	inst.components.followermemory:SetOnReuniteLeaderFn(TryBefriend)
	inst.components.followermemory:SetOnLeaderLostFn(OnLeaderLost)

	inst:AddComponent("entitytracker")
	inst:AddComponent("drownable")
	inst:AddComponent("timer")

    inst:ListenForEvent("attacked", OnAttacked)
    inst:ListenForEvent("onremove", OnBugRemoved)

	inst:SetStateGraph("SGwintersfeastbug")
	inst:SetBrain(brain)

	MakeHauntablePanic(inst)
    MakeMediumFreezableCharacter(inst, "bug_bod")
    MakeMediumBurnableCharacter(inst, "bug_bod")

	inst.MakeFriendly = MakeFriendly
	inst.MakeHostile = MakeHostile
	inst.OnPreLoad = OnPreLoad
    inst.OnLoadPostPass = OnLoadPostPass

	return inst
end

return Prefab("wintersfeastbug", fn, assets, prefabs)
