require("stategraphs/commonstates")

-- TODO: instruments mess with bugs, forces them down if heard.
 -- instrument component (hermit shell, beef horn, hound whistle, pan flute, rabbit king horn, wolfgang whistle)
 -- singingshell inst._activatefn
 -- one man band, wx music circuit (leaderrollcall)
 -- wx sonic circuit
 -- phonograph
 -- strident trident

local HitBox = require("util/hitbox")
local _dbg_draw = BRANCH == "dev"

local function ShouldRun(inst) -- keep in sync with wintersfeastbugbrain:ShouldRun
    -- NOTE: wasoncreep actually means we're on creep currently.
	local cooldownmult = inst.components.locomotor.wasoncreep and TUNING.WINTERSFEASTBUG_RUN_COOLDOWNTIME_CREEPMULT -- we're stuck on a web
		or 1
	return (inst.sg.mem.lastflytime == nil or GetTime() - inst.sg.mem.lastflytime > (inst.sg.mem.overrideflycooldown or TUNING.WINTERSFEASTBUG_RUN_COOLDOWNTIME) * cooldownmult)
end

local PATHCAPS, PATHCAPS_FLYING = nil, nil
local function ConfigureFlying(inst, enable)
    if PATHCAPS == nil then
        PATHCAPS = { ignorecreep = true }
        PATHCAPS_FLYING = { ignorecreep = true, ignorewalls = true, allowocean = true }
    end
    if enable then
        if not inst:HasTag("flying") then
            ChangeToFlyingCharacterPhysics(inst, 10, 0.5)
            RaiseFlyingCreature(inst)
            inst:AddTag("notraptrigger")
		    inst.components.locomotor:EnableGroundSpeedMultiplier(false)
            inst.components.locomotor.pathcaps = PATHCAPS_FLYING
            inst.components.drownable.enabled = false

            if not inst.SoundEmitter:PlayingSound("wingflap_lp") then
                inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/insect_flap_LP", "wingflap_lp")
            end
        end
    elseif inst:HasTag("flying") then
        inst.sg.mem.lastflytime = GetTime()
        inst.sg.mem.overrideflycooldown = nil

        ChangeToCharacterPhysics(inst, 10, 0.5)
        LandFlyingCreature(inst)
        inst:RemoveTag("notraptrigger")
        inst.components.locomotor:EnableGroundSpeedMultiplier(true)
        inst.components.locomotor.pathcaps = PATHCAPS
        inst.components.drownable.enabled = true
        -- platform hasn't caught the bug yet so we need to check here
        -- we could defer by a frame, but we don't want the visual of the bug on the ground to linger for a frame
        -- drowning checks could change in the future that this needs updating
        if not TheWorld.Map:GetPlatformAtPoint(inst.Transform:GetWorldPosition()) then
            inst.components.drownable:CheckDrownable()
        end

        inst.SoundEmitter:KillSound("wingflap_lp")
    end
end

local function TryRestoreGrounded(inst)
    if not inst.sg.statemem.keepflying and not inst.sg.mem.sleeping then
        ConfigureFlying(inst, false)
    end
end

local function GoToIdleKeepFlying(inst)
    inst.sg.statemem.keepflying = true
    inst.sg:GoToState("idle")
end

local WINTERBUG_TAGS = { "_combat", "wintersfeastbug" }

local function ChooseAttack(inst, target)
	target = target or inst.components.combat.target
	if target ~= nil and not target:IsValid() then
		target = nil
	end

    if target then
        local x, y, z = inst.Transform:GetWorldPosition()
        local angle = inst:GetAngleToInst(target)
        local ents = TheSim:FindEntities(x, y, z, 20, WINTERBUG_TAGS)
        for i, v in ipairs(ents) do
            if v ~= inst and not (v.components.health ~= nil and v.components.health:IsDead()) then
	            local guyangle = v:GetAngleToInst(target)
                if DiffAngle(angle, guyangle) <= 110 and (v.sg:HasStateTag("attack") or inst.sg.statemem.wantstoattack) then
                    -- HACK, similar to ChaseAndAttack snippet
                    -- we want to stop, but ChaseAndAttack has it so if running it tries to get right up in the face of the target,
                    -- when rlly we do want to stop at attack range
                    -- so we do it here, it's kind of similar place in the flow.
                    if not (inst.sg ~= nil and inst.sg:HasStateTag("jumping")) then
                        inst.components.locomotor:Stop({ keepflyingidle = true })
                        if inst.sg:HasStateTag("canrotate") then
                            inst:FacePoint(target.Transform:GetWorldPosition())
                        end
                    end
                    return
                end
            end
        end

        local isflying = inst:HasTag("flying")
        if isflying then
            inst.sg.statemem.keepflying = true
	        inst.sg:GoToState("fly_attack_pre", target)
            return true
        elseif ShouldRun(inst) and not isflying then
            inst.sg:GoToState("fly_attack_pre_pre", target)
            return true
        end
    end

    return false
end

local function _transfer_statemem_to_knockback(inst)
    inst.sg.statemem.keepflying = true
end

local events =
{
    CommonHandlers.OnSink(),
    CommonHandlers.OnFallInVoid(),
	CommonHandlers.OnSleepEx(),
	CommonHandlers.OnWakeEx(),
    CommonHandlers.OnFreeze(),
    CommonHandlers.OnElectrocute(),

    EventHandler("knockback", function(inst, data)
        if not (inst.components.health and inst.components.health:IsDead()) then
            CommonHandlers.TryKnockbackOnEvent(inst, data, _transfer_statemem_to_knockback)
        end
    end),

    EventHandler("locomote", function(inst, data)
        local is_moving = inst.sg:HasStateTag("moving")
        local is_running = inst.sg:HasStateTag("running")
        local is_idling = inst.sg:HasStateTag("idle")

        local should_move = inst.components.locomotor:WantsToMoveForward()
        local should_run = inst.components.locomotor:WantsToRun() and ShouldRun(inst)

        if is_moving and not should_move and not inst.sg.statemem.wantstoattack then
            inst.sg.statemem.keepflying = true
            inst.sg:GoToState(is_running and "idle" or "walk_stop")
            -- if data and data.keepflyingidle then
            --     GoToIdleKeepFlying(inst)
            -- else
            --     inst.sg:GoToState(is_running and "run_stop" or "walk_stop")
            -- end
        elseif (is_idling and should_move) or (is_moving and should_move and is_running ~= should_run) then
            if should_run then
                inst.sg.statemem.keepflying = true
                inst.sg:GoToState(inst:HasTag("flying") and "run" or "run_start")
            else
                inst.sg:GoToState("walk_start")
            end
        end
    end),

	EventHandler("attacked", function(inst, data)
        -- health check since corpse shares this SG
		if inst.components.health and not inst.components.health:IsDead() then
			if CommonHandlers.TryElectrocuteOnAttacked(inst, data) then
				return
			elseif not inst.sg:HasStateTag("busy") or inst.sg:HasAnyStateTag("caninterrupt", "frozen") then
                -- HACK not the best way of knowing an attack is from an aura
				local weakattack = data.attacker and data.attacker.components.aura and data.attacker.components.aura.active
                if inst:HasTag("flying") then
                    if weakattack then
                        inst.sg.statemem.keepflying = true
                        inst.sg:GoToState("hit")
                    else
                        local attacker = data and data.attacker
                        local knockbackdata = attacker and
                        {
                            knocker = attacker,
                            radius = math.huge,
                            strengthmult = 1.15,
                        }
                        inst:PushEventImmediate("knockback", knockbackdata)
                        if attacker and attacker:IsValid() and not attacker:HasAllTags(WINTERBUG_TAGS) then
                            inst.sg.statemem.setattackedflycooldown = true
                        end
                    end
                else
                    -- we can start flying in less time if we're getting stunlocked/attacked.
                    if inst.sg.mem.lastflytime then
                        inst.sg.mem.lastflytime = inst.sg.mem.lastflytime - TUNING.WINTERSFEASTBUG_RUN_REDUCECOOLDOWN_ONATTACKED
                    end
                    inst.sg:GoToState("hit")
                end
			end
		end
    end),
    EventHandler("doattack", function(inst, data)
        if not (inst.sg:HasStateTag("busy") or inst.components.health:IsDead()) then
            ChooseAttack(inst, data ~= nil and data.target or nil)
        end
    end),
    EventHandler("death", function(inst, data)
	    if not inst.sg:HasStateTag("dead") then
            local use_corpse_state = CommonHandlers.ShouldUseCorpseStateOnLoad(inst, data.cause)
            if use_corpse_state then
                inst.sg:GoToState("corpse", true)
            else
                inst.sg.statemem.keepflying = true
                inst.sg:GoToState("death", data)
            end
	    end
    end),

    EventHandler("flyaway", function(inst)
        if not (inst.sg:HasStateTag("busy") or inst.components.health:IsDead()) or inst.sg:HasStateTag("caninterrupt") then
            inst.sg:GoToState("flyaway")
        else
            inst.sg.mem.flyaway = true
        end
    end),
	EventHandler("flyback", function(inst, data)
		if not inst.components.health:IsDead() then
			inst.sg:GoToState("flyback")
		end
	end),

    EventHandler("hum", function(inst, data)
        if data and data.target and not inst.components.health:IsDead() then
            if not inst.sg:HasStateTag("humming") then
                inst.sg.statemem.keepflying = true
                inst.sg:GoToState("hum_pre", data.target)
            end
        end
    end),

    EventHandler("taunt", function(inst)
        if not inst.sg:HasStateTag("busy") then
	        inst.sg.statemem.keepflying = true
	        inst.sg:GoToState("taunt")
        end
    end),

	-- Corpse handlers
	CommonHandlers.OnCorpseChomped(),
}

local function GetFlyAttackHitBox(inst)
    local hitbox = inst.sg.mem.fly_attack_hitbox
    if hitbox == nil then
        hitbox = HitBox(inst)
        inst.sg.mem.fly_attack_hitbox = hitbox

        local halfbase = 0.75
        local height = 1.5
        local dist = inst:GetPhysicsRadius(0)
        hitbox:AddTriangle(dist, halfbase, dist, -halfbase, dist + height, 0)
    end
    return hitbox
end

local AOEUtil = require("aoeutil")

local AOE_TAGSET
local function GetAOEAttackTagSet()
	if AOE_TAGSET == nil then
		AOE_TAGSET = AOEUtil.AttackTagSet()
	end
	return AOE_TAGSET
end

local _temp_aoe_params =
{
	attack_filterfn = function(target, inst)
        return not (target:HasTag("wintersfeastbug") and not target:HasTag("flying"))
	end,
    radius = 1.5,
}
local function GetAOEParams(inst)
	_temp_aoe_params.hitbox = GetFlyAttackHitBox(inst)
    if _dbg_draw then
        _temp_aoe_params.hitbox:DebugDraw()
    end
	return _temp_aoe_params
end

local AOE_REPEAT_DELAY = 20 * FRAMES
local function DoFlyAttackCollide(inst)
    local statename = inst.sg.currentstate.name
    AOEUtil.Attack(inst, GetAOEParams(inst), GetAOEAttackTagSet(), inst.sg.statemem.targets, AOE_REPEAT_DELAY)
	if inst.sg.currentstate.name ~= statename then
		return
	end
    for target in pairs(inst.sg.statemem.targets) do
        local hitflyingbug = target:HasAllTags("flying", "wintersfeastbug")
        if hitflyingbug or not target:HasTag("smallcreature") then
            if hitflyingbug then
                target:PushEventImmediate("knockback",
                {
                    knocker = inst,
                    radius = math.huge,
                    strengthmult = 2/3,
                })
            end
            inst:PushEventImmediate("knockback",
            {
                knocker = target,
                radius = math.huge,
                strengthmult = 2/3,
            })
            return
        end
    end
end

local function SetShadowSize(inst, scale)
	if scale > 0 then
		inst.DynamicShadow:Enable(true)
		inst.DynamicShadow:SetSize(scale * 1.5, scale * 0.8)
	else
		inst.DynamicShadow:Enable(false)
	end
end

local states =
{
    State{
        name = "idle",
        tags = { "idle", "canrotate" },

        onenter = function(inst, pushanim)
            if inst.sg.mem.flyaway then
                inst.sg:GoToState("flyaway")
                return
            end
            inst.components.locomotor:Stop()

            if pushanim and not inst.AnimState:AnimDone() then
                inst.sg.statemem.pushanim = true
            else
                local anim = inst:HasTag("flying") and "fly_loop" or "idle_ground"
				if not inst.AnimState:IsCurrentAnimation(anim) then
					inst.AnimState:PlayAnimation(anim, true)
				end
				inst.sg:SetTimeout(inst.AnimState:GetCurrentAnimationLength() - inst.AnimState:GetCurrentAnimationTime())
            end
        end,

		events =
		{
			--NOTE: we may be have several anims still queued
			EventHandler("animqueueover", function(inst)
				if inst.sg.statemem.pushanim and inst.AnimState:AnimDone() then
                    GoToIdleKeepFlying(inst)
				end
			end),
		},

		ontimeout = GoToIdleKeepFlying,
        onexit = TryRestoreGrounded,
    },

    State{
        name = "taunt",
        tags = { "busy" },

        onenter = function(inst)
            inst.components.locomotor:StopMoving()
            inst.AnimState:PlayAnimation(inst:HasTag("flying") and "taunt_fly" or "taunt")
        end,

        timeline =
        {
			--#SFX
			FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/taunt") end),

            FrameEvent(15, function(inst) inst.sg:AddStateTag("caninterrupt") end),
            FrameEvent(30, function(inst) inst.sg:RemoveStateTag("busy") end),
        },

        events =
        {
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    GoToIdleKeepFlying(inst)
                end
            end),
        },

        onexit = TryRestoreGrounded,
    },

    State{
        name = "hit",
        tags = { "hit", "busy" },

        onenter = function(inst)
            inst.sg.statemem.flying = inst:HasTag("flying")
            inst.components.locomotor:Stop()
            inst.AnimState:PlayAnimation(inst.sg.statemem.flying and "fly_hit_weak" or "hit_ground")
            CommonHandlers.UpdateHitRecoveryDelay(inst)
        end,

        timeline =
        {
			--#SFX
			FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/hit") end),

            FrameEvent(1, function(inst)
                if not inst.sg.statemem.flying then
                    PlayFootstep(inst)
                end
            end),

            FrameEvent(14, function(inst)
                if inst.sg.statemem.doattack then
                    if not inst.components.health:IsDead() and ChooseAttack(inst) then
                        return
                    end
                    inst.sg.statemem.doattack = nil
                end
                inst.sg:RemoveStateTag("busy")
            end),
            FrameEvent(15, PlayFootstep),
        },

        events =
        {
            EventHandler("doattack", function(inst)
                inst.sg.statemem.doattack = true
            end),
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    if inst.sg.statemem.doattack and ChooseAttack(inst) then
                        return
                    end
                    GoToIdleKeepFlying(inst)
                end
            end)
        },

        onexit = TryRestoreGrounded,
    },

    State{
        name = "fly_attack_pre_pre", -- getting up from the ground : )
        tags = { "attack", "busy" },
        --tags = { "moving", "running", "canrotate" },

        onenter = function(inst, target)
            inst.sg.statemem.target = target
            inst.AnimState:PlayAnimation("fly_pre")
        end,

        events =
        {
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    inst.sg:GoToState("fly_attack_pre", inst.sg.statemem.target)
                end
            end),
        },
    },

    State{
        name = "fly_attack_pre",
        tags = { "attack", "busy", },

        onenter = function(inst, target)
            ConfigureFlying(inst, true)
            inst.components.locomotor:Stop()
            inst.components.combat:StartAttack()
			if target and target:IsValid() then
				inst.sg.statemem.target = target
			else
				target = inst.components.combat.target
			end
            if target then
				inst:ForceFacePoint(target.Transform:GetWorldPosition())
			end
            inst.Transform:SetEightFaced()
            inst.AnimState:PlayAnimation("fly_atk_pre", false)
            inst.sg.statemem.speed = TUNING.WINTERSFEASTBUG_FLY_ATTACK_MOVESPEED_BASE * inst.components.locomotor:GetSpeedMultiplier()
        end,

        timeline =
        {
			--#SFX
			FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/fly_atk_pre") end),
            FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/hit_bell_small") end),

            FrameEvent(1, function(inst)
                inst.sg:AddStateTag("jumping")
                inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.02, 0, 0)
            end),
            FrameEvent(2, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.05, 0, 0) end),
            FrameEvent(3, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.08, 0, 0) end),
            FrameEvent(4, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.1, 0, 0) end),
            FrameEvent(5, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.15, 0, 0) end),
            FrameEvent(6, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.2, 0, 0) end),
            FrameEvent(7, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.25, 0, 0) end),
            FrameEvent(8, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.3, 0, 0) end),
            FrameEvent(9, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.35, 0, 0) end),
            FrameEvent(10, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.4, 0, 0) end),
            FrameEvent(11, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.5, 0, 0) end),
            FrameEvent(12, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.3, 0, 0) end),
            FrameEvent(13, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * -0.2, 0, 0) end),

            FrameEvent(15, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * 0.1, 0, 0) end),
            FrameEvent(16, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * 0.2, 0, 0) end),
            FrameEvent(17, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * 0.4, 0, 0) end),
            FrameEvent(18, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.speed * 0.7, 0, 0) end),
        },

        onupdate = function(inst, dt)
            if inst:IsAsleep() then
                inst.sg:GoToState("idle")
            elseif dt > 0 then
                local target = inst.sg.statemem.target
                if target then
                    if target:IsValid() then
                        local rot = inst.Transform:GetRotation()
                        local targetrot = inst:GetAngleToPoint(target.Transform:GetWorldPosition())
                        local diff = ReduceAngle(targetrot - rot)
                        targetrot = rot + diff * (2.5) * dt
                        inst.Transform:SetRotation(targetrot)
                    else
                        inst.sg.statemem.target = nil
                    end
                end
            end
        end,

        events =
        {
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    inst.sg.statemem.keepflying = true
                    inst.sg.statemem.attackflying = true
                    inst.sg:GoToState("fly_attack_loop", {
                        target = inst.sg.statemem.target,
                    })
                end
            end),
        },

        onexit = function(inst)
            if not inst.sg.statemem.attackflying then
                inst.Transform:SetSixFaced()
                inst.Physics:ClearMotorVelOverride()
                inst.Physics:Stop()
                TryRestoreGrounded(inst)
            end
        end,
    },

    State{
        name = "fly_attack_loop",
        tags = { "attack", "busy", "jumping", "caninterrupt" },

        onenter = function(inst, data)
            ConfigureFlying(inst, true)
            -- ToggleOffCharacterCollisions(inst)
            inst.Transform:SetEightFaced()
            if not inst.AnimState:IsCurrentAnimation("fly_atk_loop") then
                inst.AnimState:PlayAnimation("fly_atk_loop", true)
            end
            if not inst.SoundEmitter:PlayingSound("atk_lp") then
                inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/fly_atk_lp", "atk_lp")
            end
            inst.sg:SetTimeout(inst.AnimState:GetCurrentAnimationLength())
            if data then
                inst.sg.statemem.target = data.target
                inst.sg.statemem.loops = data.loops or 1
                inst.sg.statemem.targets = data.targets or {}
            else
                inst.sg.statemem.targets = {}
            end
            inst.components.combat:RestartCooldown()
        end,

        onupdate = function(inst, dt)
            if inst:IsAsleep() then
                inst.sg:GoToState("idle")
            elseif dt > 0 then
                local loopcount = (inst.sg.statemem.loops - 1) -- cuz we start at 1, but we wanna start at 0 here
                local target = inst.sg.statemem.target
                if target then
                    local trackingarc = TUNING.WINTERSFEASTBUG_TRACKING_ARC + loopcount * TUNING.WINTERSFEASTBUG_TRACKING_ARC_LOSS
                    if target:IsValid() and DiffAngle(inst.Transform:GetRotation(), inst:GetAngleToPoint(target.Transform:GetWorldPosition())) < trackingarc then
                        local rot = inst.Transform:GetRotation()
                        local targetrot = inst:GetAngleToPoint(target.Transform:GetWorldPosition())
                        local diff = ReduceAngle(targetrot - rot)
                        local extrastrength = inst.sg.statemem.loops * 0.25
                        targetrot = rot + diff * (2.75 + extrastrength) * dt
                        inst.Transform:SetRotation(targetrot)
                    else
                        inst.sg.statemem.target = nil
                    end
                end

                local speed = (TUNING.WINTERSFEASTBUG_FLY_ATTACK_MOVESPEED_BASE + loopcount * TUNING.WINTERSFEASTBUG_FLY_ATTACK_MOVESPEED_GAIN)
                    * inst.components.locomotor:GetSpeedMultiplier()
                inst.Physics:SetMotorVelOverride(speed, 0, 0)
                DoFlyAttackCollide(inst)
            end
        end,

        timeline =
        {

        },

        ontimeout = function(inst)
            local maxloops = TUNING.WINTERSFEASTBUG_ATTACK_MAXLOOPS
            local loops = inst.sg.statemem.loops
            local target = inst.sg.statemem.target
            local trackingarc = TUNING.WINTERSFEASTBUG_TRACKING_ARC + (inst.sg.statemem.loops - 1) * TUNING.WINTERSFEASTBUG_TRACKING_ARC_LOSS
            if loops >= maxloops then
                inst.sg.statemem.attackflying = true
                inst.SoundEmitter:KillSound("atk_lp")
                inst.sg:GoToState("fly_attack_pst", {
                    targets = inst.sg.statemem.targets,
                })
            elseif loops < maxloops and (target and target:IsValid()
                and DiffAngle(inst.Transform:GetRotation(), inst:GetAngleToPoint(target.Transform:GetWorldPosition())) < trackingarc)
                and (target.sg == nil or not target.sg:HasStateTag("flight")) then
                inst.sg.statemem.attackflying = true
                inst.sg:GoToState("fly_attack_loop", {
                    target = target,
                    loops = loops + 1,
                    targets = inst.sg.statemem.targets,
                })
            else
                inst.sg.statemem.attackflying = true
                inst.sg:GoToState("fly_attack_loop", {
                    loops = maxloops,
                    targets = inst.sg.statemem.targets,
                })
            end
        end,

        onexit = function(inst)
            if not inst.sg.statemem.attackflying then
                inst.SoundEmitter:KillSound("atk_lp")
                inst.Transform:SetSixFaced()
				inst.Physics:ClearMotorVelOverride()
				inst.Physics:Stop()
                TryRestoreGrounded(inst)
            end
        end,
    },

    State{
        name = "fly_attack_pst",
        tags = { "busy", "jumping", },

        onenter = function(inst, data)
            inst.Transform:SetEightFaced()
            ConfigureFlying(inst, true)
            inst.AnimState:PlayAnimation("fly_atk_pst")
            inst.components.combat:RestartCooldown()
			local _
			inst.sg.statemem.vx, _, inst.sg.statemem.vz = inst.Physics:GetMotorVel()
			inst.Physics:SetMotorVelOverride(inst.sg.statemem.vx * 0.8, 0, 0)
            inst.sg.statemem.colliding = true
            inst.sg.statemem.targets = data and data.targets or {}
        end,

        timeline =
        {
			--#SFX
			--FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/knockback") end),
            --FrameEvent(14, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/bell_big_hit", nil, 0.6) end),


            FrameEvent(4, function(inst)
                inst.sg:AddStateTag("caninterrupt")
                inst.sg.statemem.colliding = nil
                inst.Physics:SetMotorVelOverride(inst.sg.statemem.vx * 0.4, 0, 0)
            end),
            FrameEvent(8, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.vx * 0.2, 0, 0) end),
            FrameEvent(10, function(inst) inst.sg:RemoveStateTag("busy") end),
            FrameEvent(11, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.vx * 0.1, 0, 0) end),
            FrameEvent(15, function(inst) inst.Physics:SetMotorVelOverride(inst.sg.statemem.vx * 0.05, 0, 0) end),
            FrameEvent(17, function(inst)
                inst.Physics:ClearMotorVelOverride()
                inst.Physics:Stop()
                inst.sg:RemoveStateTag("jumping")
            end),
        },

        onupdate = function(inst, dt)
            if inst:IsAsleep() then
                inst.sg:GoToState("idle")
            elseif dt > 0 and inst.sg.statemem.colliding then
                DoFlyAttackCollide(inst)
            end
        end,

        events =
        {
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    GoToIdleKeepFlying(inst)
                end
            end)
        },

        onexit = function(inst)
			if inst.sg:HasStateTag("jumping") then
				inst.Physics:ClearMotorVelOverride()
				inst.Physics:Stop()
			end
            TryRestoreGrounded(inst)
            inst.Transform:SetSixFaced()
        end,
    },

    State{
        name = "run_start",
        tags = { "moving", "running", "canrotate" },

        onenter = function(inst)
	        inst.components.locomotor:RunForward()
            inst.AnimState:PlayAnimation("fly_pre")
        end,

        events =
        {
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    local target = inst.components.combat.target
                    if inst.sg.statemem.wantstoattack and target then
                        inst.sg.statemem.keepflying = true
			            inst.sg:GoToState("fly_attack_pre", target)
                    else
                        inst.sg:GoToState("run")
                    end
                end
            end),
        },
    },

    State{
        name = "run",
        tags = { "moving", "running", "canrotate" },

        onenter = function(inst)
            ConfigureFlying(inst, true)
            inst.components.locomotor:RunForward()
            if not inst.AnimState:IsCurrentAnimation("fly_loop") then
                inst.AnimState:PlayAnimation("fly_loop", true)
            end
            inst.sg:SetTimeout(inst.AnimState:GetCurrentAnimationLength())
        end,

        ontimeout = function(inst)
            inst.sg.statemem.keepflying = true
            inst.sg:GoToState("run")
        end,

        onexit = TryRestoreGrounded,
    },

    State{
        name = "run_stop",
        tags = { "idle" },

        onenter = function(inst)
            ConfigureFlying(inst, true)
            inst.components.locomotor:StopMoving()
            inst.AnimState:PlayAnimation("fly_pst")
        end,

        timeline =
        {
            FrameEvent(5, function(inst) ConfigureFlying(inst, false) end),
            FrameEvent(6, PlayFootstep),
            FrameEvent(9, PlayFootstep),
        },

        events =
        {
            EventHandler("animqueueover", function(inst)
                if inst.AnimState:AnimDone() then
                    inst.sg:GoToState("idle")
                end
            end),
        },

        onexit = TryRestoreGrounded,
    },

    State{
        name = "death",
        tags = { "busy", "dead" },

        onenter = function(inst)
            inst.components.locomotor:StopMoving()
            inst.sg.statemem.flying = inst:HasTag("flying")
            inst.AnimState:PlayAnimation(inst.sg.statemem.flying and "death_fly" or "death")
            RemovePhysicsColliders(inst)
            inst:DropDeathLoot()
        end,

        timeline =
        {
			--#SFX
			FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/death") end),
            FrameEvent(6, function(inst) inst.SoundEmitter:KillSound("wingflap_lp") end),

            FrameEvent(18, function(inst)
                if inst.sg.statemem.flying then
                    ConfigureFlying(inst, false)
                end
            end),
        },

        events =
        {
            CommonHandlers.OnCorpseDeathAnimOver(),
        },
    },

	State{
		name = "flybackdelay",
		tags = { "busy", "noattack", "temp_invincible", "invisible", "noelectrocute" },

		onenter = function(inst, delay)
			inst:Hide()
			inst.DynamicShadow:Enable(false)
			inst.sg:SetTimeout(delay or 1)
			inst.components.sanityaura.aura = 0
		end,

		ontimeout = function(inst)
			inst.sg.statemem.spawning = true
			inst.sg:GoToState("flyback")
		end,

		onexit = function(inst)
			inst:Show()
			inst.DynamicShadow:Enable(true)
			if not inst.sg.statemem.spawning then
				inst.components.sanityaura.aura = -TUNING.SANITYAURA_SMALL
			end
		end,
	},

    State{
        name = "flyback",
        tags = { "flight", "busy", "noelectrocute", "noknockback", "noattack", "temp_invincible", "jumping" },

        onenter = function(inst)
            ConfigureFlying(inst, true)
			inst.components.locomotor:Stop()
			inst.components.locomotor:Clear()
			inst:ClearBufferedAction()

            inst.DynamicShadow:Enable(false)

            inst.AnimState:PlayAnimation("fly_appear")
            inst.AnimState:PushAnimation("fly_loop", true)

            local x, _, z = inst.Transform:GetWorldPosition()
            inst.Physics:Teleport(x, 12, z)
			inst.Physics:SetMotorVel(0, -6 + math.random() * 2, 0)
        end,

        onupdate = function(inst)
			local x, y, z = inst.Transform:GetWorldPosition()
			if y <= 0.1 or inst:IsAsleep() then
				inst.Physics:ClearMotorVelOverride()
				inst.Physics:Stop()
				inst.Physics:Teleport(x, 0, z)
				GoToIdleKeepFlying(inst)
				return
            elseif y <= 2 then
                SetShadowSize(inst, 1 - (y * 0.5))
			end
        end,

        onexit = function(inst)
			inst.Physics:ClearMotorVelOverride()
			inst.Physics:Stop()
            SetShadowSize(inst, 1)
        end,
    },

    State{
        name = "flyaway",
        tags = { "flight", "busy", "noelectrocute", "noknockback", "noattack", "temp_invincible", "jumping" },

        onenter = function(inst)
            ConfigureFlying(inst, true)
			inst.components.locomotor:Stop()
			inst.components.locomotor:Clear()
			inst:ClearBufferedAction()
            inst.persists = false

            inst.AnimState:PlayAnimation("fly_loop", true)
            inst.Physics:SetMotorVel(math.random() * 1 + 1, math.random() * 2 + 4, math.random() * 2 - 1)
        end,

        timeline =
        {
  			--#SFX
			--FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("SOUNDPATH") end),

            FrameEvent(1, function(inst) SetShadowSize(inst, 0.95) end),
            FrameEvent(2, function(inst) SetShadowSize(inst, 0.90) end),
            FrameEvent(3, function(inst) SetShadowSize(inst, 0.85) end),
            FrameEvent(4, function(inst) SetShadowSize(inst, 0.80) end),
            FrameEvent(5, function(inst) SetShadowSize(inst, 0.75) end),
            FrameEvent(6, function(inst) SetShadowSize(inst, 0.65) end),
            FrameEvent(7, function(inst) SetShadowSize(inst, 0.55) end),
            FrameEvent(8, function(inst) SetShadowSize(inst, 0.40) end),
            FrameEvent(9, function(inst) SetShadowSize(inst, 0.25) end),
            FrameEvent(10, function(inst) SetShadowSize(inst, 0.10) end),
            FrameEvent(11, function(inst) SetShadowSize(inst, 0.05) end),
            FrameEvent(12, function(inst) SetShadowSize(inst, 0) end),

            TimeEvent(8, function(inst)
                inst:Remove()
            end),
        },

        onexit = function(inst)
            inst.persists = true
            inst.DynamicShadow:Enable(true)
        end,
    },

    State{
        name = "hum_pre",
        tags = { "busy", "humming", "caninterrupt" },

        onenter = function(inst, target)
            ConfigureFlying(inst, true)
            inst.components.locomotor:StopMoving()
            inst.AnimState:PlayAnimation("bell_fly_pre")

            if target ~= nil and target:IsValid() then
                inst:ForceFacePoint(target.Transform:GetWorldPosition())
                inst.sg.statemem.target = target
            end
        end,

        events =
        {
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    inst.sg.statemem.keepflying = true
                    inst.sg:GoToState("hum_loop", inst.sg.statemem.target)
                end
            end),
        },

        onexit = TryRestoreGrounded,
    },

    State{
        name = "hum_loop",
        tags = { "busy", "humming", "caninterrupt", },

        onenter = function(inst, target)
            ConfigureFlying(inst, true)
            if target and target:IsValid() then
                inst.sg.statemem.target = target
                target:PushEvent("bugstartringing", { bug = inst })
            else
                inst.sg.statemem.keepflying = true
                inst.sg:GoToState("hum_pst")
                return
            end
            inst.components.locomotor:StopMoving()
            if not inst.AnimState:IsCurrentAnimation("bell_fly_loop") then
                inst.AnimState:PlayAnimation("bell_fly_loop", true)
            end
            if not inst.SoundEmitter:PlayingSound("bell_lp") then
                inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/bell_LP", "bell_lp")
            end
        end,

        onexit = function(inst)
            TryRestoreGrounded(inst)
            local target = inst.sg.statemem.target
            if target and target:IsValid() then
                target:PushEvent("bugstopringing", { bug = inst })
            end
            inst.SoundEmitter:KillSound("bell_lp")
        end,
    },

    State{
        name = "hum_pst",
        tags = { "busy", },

        onenter = function(inst)
            ConfigureFlying(inst, true)
            inst.AnimState:PlayAnimation("bell_fly_pst")
        end,

        timeline =
        {

        },

        events =
        {
            EventHandler("animover", function(inst)
                if inst.AnimState:AnimDone() then
                    GoToIdleKeepFlying(inst)
                end
            end),
        },
    }
}

CommonStates.AddInitState(states, "idle")
CommonStates.AddWalkStates(states,
{
    walktimeline =
    {
        FrameEvent(0, PlayFootstep),
        FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/walk") end),
        FrameEvent(4, PlayFootstep),
        FrameEvent(4, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/walk") end),
        FrameEvent(12, PlayFootstep),
        FrameEvent(12, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/walk") end),
    },
    endtimeline =
    {
        FrameEvent(0, PlayFootstep),
    }
})
CommonStates.AddFrozenStates(states)
CommonStates.AddSleepExStates(states,
{ -- timelines
    starttimeline =
    {
        SoundFrameEvent(0, "wintersfeast2026/humbug/sleep_pre"),

        FrameEvent(18, function(inst)
            if inst.sg.statemem.flying then
                ConfigureFlying(inst, false)
                PlayFootstep(inst, .6)
            end
        end),
        FrameEvent(24, function(inst)
            if inst.sg.statemem.flying then
                PlayFootstep(inst, .6)
            end
        end),
    },
    waketimeline =
    {
        SoundFrameEvent(0, "wintersfeast2026/humbug/sleep_pst"),
    },
},
{ -- fns
    onsleep = function(inst)
        if inst:HasTag("flying") then
            inst.sg.statemem.flying = true
            inst.AnimState:PlayAnimation("sleep_fly_pre")
        end
    end,
    onexitsleep = TryRestoreGrounded,
    onsleeping = function(inst)
        if not inst.SoundEmitter:PlayingSound("sleep_lp") then
            inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/sleep_LP", "sleep_lp")
        end
    end,
    onexitsleeping = function(inst)
        inst.SoundEmitter:KillSound("sleep_lp")
    end,
})
CommonStates.AddElectrocuteStates(states)

local function _stopwingflap(inst)
    inst.SoundEmitter:KillSound("wingflap_lp")
end
local function _knockbackgrounded(inst)
    inst.sg.statemem.dspeed = inst.sg.statemem.dspeed + 0.4
    inst.sg.statemem.keepflying = true -- this is just to not run configureflying again, we're not really staying flying
    ConfigureFlying(inst, false)
end
local function _knockbackonexit(inst)
    TryRestoreGrounded(inst)
    if inst.sg.statemem.setattackedflycooldown then
        inst.sg.mem.overrideflycooldown = TUNING.WINTERSFEASTBUG_RUN_COOLDOWNTIME_ONATTACKED
    end
end
CommonStates.AddKnockbackStates(states,
{ -- timelines
    knockback =
    {
		--#SFX
            FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/bell_big_hit", nil, 0.2) end),
			FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/knockback") end),
            FrameEvent(13, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/bell_big_hit", nil, 0.5) end),

        FrameEvent(6, _stopwingflap),
        FrameEvent(12, _knockbackgrounded),
        FrameEvent(13, PlayFootstep),
    },
    knockbacklanded =
    {
		--#SFX
                FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/bell_big_hit", nil, 0.2) end),
			FrameEvent(0, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/knockback") end),
            FrameEvent(13, function(inst) inst.SoundEmitter:PlaySound("wintersfeast2026/humbug/bell_big_hit", nil, 0.4) end),

        FrameEvent(6, _stopwingflap),
        FrameEvent(12, _knockbackgrounded),
        FrameEvent(13, PlayFootstep),
    },
},
{ -- anims
    knockback = function(inst) return inst:HasTag("flying") and "fly_hit" or "knockback" end,
    knockbacklanded = function(inst) return inst:HasTag("flying") and "fly_hit" or "hit_ground" end,
},
{ -- fns
    knockback_onexit = _knockbackonexit,
    knockbacklanded_onenter = _knockbackonexit,
})
CommonStates.AddSinkAndWashAshoreStates(states, { washashore = "hit_ground" })
CommonStates.AddVoidFallStates(states, { voiddrop = "hit_ground" })

_stopwingflap = nil
_knockbackgrounded = nil
_knockbackonexit = nil

return StateGraph("wintersfeastbug", states, events, "idle")
