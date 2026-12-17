local WAXED_PLANTS = require "prefabs/waxed_plant_common"
local easing = require "easing"

local DEBUG_MODE = BRANCH == "dev"

function DefaultIgniteFn(inst)
    if inst.components.burnable ~= nil then
        inst.components.burnable:StartWildfire()
    end
end

function DefaultBurnFn(inst)
    if not (inst:HasTag("tree") or inst:HasTag("structure")) then
        inst.persists = false
    end
end

function DefaultBurntFn(inst)
    if inst.components.growable ~= nil then
        inst:RemoveComponent("growable")
    end

    if inst.inventoryitemdata ~= nil then
        inst.inventoryitemdata = nil
    end

    if inst.components.workable ~= nil and inst.components.workable.action ~= ACTIONS.HAMMER then
        inst.components.workable:SetWorkLeft(0)
    end

    local my_x, my_y, my_z = inst.Transform:GetWorldPosition()

    -- Spawn ash everywhere except on the ocean
    if not TheWorld.Map:IsOceanAtPoint(my_x, my_y, my_z, false) then
        local ash = SpawnPrefab("ash")
        ash.Transform:SetPosition(inst.Transform:GetWorldPosition())

        if inst.components.stackable ~= nil then
			ash.components.stackable:SetStackSize(math.min(ash.components.stackable.maxsize, inst.components.stackable.stacksize))
        end
    end

    inst:Remove()
end

function DefaultExtinguishFn(inst)
    if not (inst:HasTag("tree") or inst:HasTag("structure")) then
        inst.persists = true
    end
end

function DefaultBurntStructureFn(inst)
    inst:AddTag("burnt")
    inst.components.burnable.canlight = false
    if inst.AnimState then
        inst.AnimState:PlayAnimation("burnt", true)
    end
    inst:PushEvent("burntup")
    if inst.SoundEmitter then
        inst.SoundEmitter:KillSound("idlesound")
        inst.SoundEmitter:KillSound("sound")
        inst.SoundEmitter:KillSound("loop")
        inst.SoundEmitter:KillSound("snd")
    end
    if inst.MiniMapEntity then
        inst.MiniMapEntity:SetEnabled(false)
    end
    if inst.components.workable then
        inst.components.workable:SetWorkLeft(1)
    end
    if inst.components.childspawner then
        if inst:GetTimeAlive() > 5 then inst.components.childspawner:ReleaseAllChildren() end
        inst.components.childspawner:StopSpawning()
        inst:RemoveComponent("childspawner")
    end
    if inst.components.dryingrack then -- New drying rack component (before container removal because we need it!)
        inst.components.dryingrack:OnBurnt()
        inst:RemoveComponent("dryingrack")
    end
    if inst.components.container then
        inst.components.container:DropEverything()
        inst.components.container:Close()
        inst:RemoveComponent("container")
    end
    if inst.components.dryer then --Old drying rack component
        inst.components.dryer:StopDrying("fire")
        inst:RemoveComponent("dryer")
    end
    if inst.components.stewer then
        inst.components.stewer:StopCooking("fire")
        inst:RemoveComponent("stewer")
    end
    if inst.components.harvestable then
        inst.components.harvestable:StopGrowing()
        inst:RemoveComponent("harvestable")
    end
    if inst.components.sleepingbag then
        inst:RemoveComponent("sleepingbag")
    end
    if inst.components.grower then
        inst.components.grower:Reset("fire")
        inst:RemoveComponent("grower")
    end
    if inst.components.spawner ~= nil then
        if inst:GetTimeAlive() > 5 and inst.components.spawner:IsOccupied() then
            inst.components.spawner:ReleaseChild()
        end
        inst:RemoveComponent("spawner")
    end
    if inst.components.prototyper ~= nil then
        inst:RemoveComponent("prototyper")
    end
    if inst.components.wardrobe ~= nil then
        inst:RemoveComponent("wardrobe")
    end
	if inst.components.constructionsite ~= nil then
		inst.components.constructionsite:DropAllMaterials()
		inst:RemoveComponent("constructionsite")
	end
	if inst.components.inventoryitemholder ~= nil then
		inst.components.inventoryitemholder:TakeItem()
		inst:RemoveComponent("inventoryitemholder")
	end
    if inst.Light then
        inst.Light:Enable(false)
    end
    if inst.components.burnable then
        inst:RemoveComponent("burnable")
    end
end

function DefaultBurntCorpseFn(inst)
	if not inst.components.burnable.nocharring then
		inst.AnimState:SetMultColour(.2, .2, .2, 1)
	end
	inst.components.burnable.fastextinguish = true
	inst:AddTag("NOCLICK")
	inst.persists = false
	ErodeAway(inst)
end

function DefaultExtinguishCorpseFn(inst)
	--NOTE: nil check burnable in case we reach here via removing burnable component
	if inst.persists and inst.components.burnable ~= nil then
		if not inst.components.burnable.nocharring then
			inst.AnimState:SetMultColour(.2, .2, .2, 1)
		end
		inst:AddTag("NOCLICK")
		inst.persists = false
		if inst.components.burnable.fastextinguish then
			ErodeAway(inst)
		else
			inst:DoTaskInTime(0.5 + math.random() * 0.5, ErodeAway)
		end
	end
end

local burnfx =
{
    character = "character_fire",
    generic = "fire",
}

local BURN_FX_OFFSET = Vector3(0, 0, 0) -- this won't ever be modified by burnable:AddBurnFX

function MakeSmallBurnable(inst, time, offset, structure, sym)
    local burnable = inst:AddComponent("burnable")
    burnable:SetFXLevel(2)
    burnable:SetBurnTime(time or 10)
    burnable:AddBurnFX(burnfx.generic, offset or BURN_FX_OFFSET, sym )
    burnable:SetOnIgniteFn(DefaultBurnFn)
    burnable:SetOnExtinguishFn(DefaultExtinguishFn)
    burnable:SetOnBurntFn((structure and DefaultBurntStructureFn) or DefaultBurntFn)

    return burnable
end

function MakeMediumBurnable(inst, time, offset, structure, sym)
    local burnable = inst:AddComponent("burnable")
    burnable:SetFXLevel(3)
    burnable:SetBurnTime(time or 20)
    burnable:AddBurnFX(burnfx.generic, offset or BURN_FX_OFFSET, sym )
    burnable:SetOnIgniteFn(DefaultBurnFn)
    burnable:SetOnExtinguishFn(DefaultExtinguishFn)
    burnable:SetOnBurntFn((structure and DefaultBurntStructureFn) or DefaultBurntFn)

    return burnable
end

function MakeLargeBurnable(inst, time, offset, structure, sym)
    local burnable = inst:AddComponent("burnable")
    burnable:SetFXLevel(4)
    burnable:SetBurnTime(time or 30)
    burnable:AddBurnFX(burnfx.generic, offset or BURN_FX_OFFSET, sym )
    burnable:SetOnIgniteFn(DefaultBurnFn)
    burnable:SetOnExtinguishFn(DefaultExtinguishFn)
    burnable:SetOnBurntFn((structure and DefaultBurntStructureFn) or DefaultBurntFn)

    return burnable
end

function MakeSmallPropagator(inst)
    local propagator = inst:AddComponent("propagator")
    propagator.acceptsheat = true
    propagator:SetOnFlashPoint(DefaultIgniteFn)
    propagator.flashpoint = 5 + math.random()*5
    propagator.decayrate = 0.5
    propagator.propagaterange = 3 + math.random()*2
    propagator.heatoutput = 3 + math.random()*2--8

    propagator.damagerange = 2
    propagator.damages = true

    return propagator
end

function MakeMediumPropagator(inst)
    local propagator = inst:AddComponent("propagator")
    propagator.acceptsheat = true
    propagator:SetOnFlashPoint(DefaultIgniteFn)
    propagator.flashpoint = 15+math.random()*10
    propagator.decayrate = 0.5
    propagator.propagaterange = 5 + math.random()*2
    propagator.heatoutput = 5 + math.random()*3.5--12

    propagator.damagerange = 3
    propagator.damages = true

    return propagator
end

function MakeLargePropagator(inst)
    local propagator = inst:AddComponent("propagator")
    propagator.acceptsheat = true
    propagator:SetOnFlashPoint(DefaultIgniteFn)
    propagator.flashpoint = 45+math.random()*10
    propagator.decayrate = 0.5
    propagator.propagaterange = 6 + math.random()*2
    propagator.heatoutput = 6 + math.random()*3.5--12

    propagator.damagerange = 3
    propagator.damages = true

    return propagator
end

-- these won't ever be modified directly by burnable:AddBurnFX
local BURN_CHARACTER_FX_OFFSET = Vector3(0, 0.1, 0)
local BURN_CHARACTER_FX_OFFSET_SYM = Vector3(0, 0, 0.1)

function MakeSmallBurnableCharacter(inst, sym, offset)
    local burnable = inst:AddComponent("burnable")
    burnable:SetFXLevel(1)
    burnable:SetBurnTime(6)
    burnable.canlight = false
	burnable:AddBurnFX(burnfx.character, offset or (sym and BURN_CHARACTER_FX_OFFSET_SYM or BURN_CHARACTER_FX_OFFSET), sym)

    local propagator = MakeSmallPropagator(inst)
    propagator.acceptsheat = false

    return burnable, propagator
end

function MakeMediumBurnableCharacter(inst, sym, offset)
    local burnable = inst:AddComponent("burnable")
    burnable:SetFXLevel(2)
    burnable.canlight = false
    burnable:SetBurnTime(8)
	burnable:AddBurnFX(burnfx.character, offset or (sym and BURN_CHARACTER_FX_OFFSET_SYM or BURN_CHARACTER_FX_OFFSET), sym)

    local propagator = MakeSmallPropagator(inst)
    propagator.acceptsheat = false

    return burnable, propagator
end

function MakeLargeBurnableCharacter(inst, sym, offset, scale)
    local burnable = inst:AddComponent("burnable")
    burnable:SetFXLevel(3)
    burnable.canlight = false
    burnable:SetBurnTime(10)
	burnable:AddBurnFX(burnfx.character, offset or (sym and BURN_CHARACTER_FX_OFFSET_SYM or BURN_CHARACTER_FX_OFFSET), sym, nil, scale)

    local propagator = MakeLargePropagator(inst)
    propagator.acceptsheat = false

    return burnable, propagator
end

function MakeSmallBurnableCorpse(inst, time, sym, offset, scale)
	local burnable = inst:AddComponent("burnable")
	burnable:SetFXLevel(1)
	burnable:SetBurnTime(time or 6)
	burnable:AddBurnFX(burnfx.character, offset or (sym and BURN_CHARACTER_FX_OFFSET_SYM or BURN_CHARACTER_FX_OFFSET), sym, nil, scale)
	burnable:SetOnExtinguishFn(DefaultExtinguishCorpseFn)
	burnable:SetOnBurntFn(DefaultBurntCorpseFn)

	local propagator = MakeSmallPropagator(inst)

	return burnable, propagator
end

function MakeMediumBurnableCorpse(inst, time, sym, offset, scale)
	local burnable = inst:AddComponent("burnable")
	burnable:SetFXLevel(2)
	burnable:SetBurnTime(time or 8)
	burnable:AddBurnFX(burnfx.character, offset or (sym and BURN_CHARACTER_FX_OFFSET_SYM or BURN_CHARACTER_FX_OFFSET), sym, nil, scale)
	burnable:SetOnExtinguishFn(DefaultExtinguishCorpseFn)
	burnable:SetOnBurntFn(DefaultBurntCorpseFn)

	local propagator = MakeSmallPropagator(inst)

	return burnable, propagator
end

function MakeLargeBurnableCorpse(inst, time, sym, offset, scale)
	local burnable = inst:AddComponent("burnable")
	burnable:SetFXLevel(3)
	burnable:SetBurnTime(time or 10)
	burnable:AddBurnFX(burnfx.character, offset or (sym and BURN_CHARACTER_FX_OFFSET_SYM or BURN_CHARACTER_FX_OFFSET), sym, nil, scale)
	burnable:SetOnExtinguishFn(DefaultExtinguishCorpseFn)
	burnable:SetOnBurntFn(DefaultBurntCorpseFn)

	local propagator = MakeMediumPropagator(inst)

	return burnable, propagator
end

local shatterfx =
{
    character = "shatter",
}

local SHATTER_FX_OFFSET = Vector3(0, 0, 0) -- these won't ever be modified by freezable:AddShatterFX

function MakeTinyFreezableCharacter(inst, sym, offset)
    local freezable = inst:AddComponent("freezable")
    freezable:SetShatterFXLevel(1)
    freezable:AddShatterFX(shatterfx.character, offset or SHATTER_FX_OFFSET, sym)

    return freezable
end

function MakeSmallFreezableCharacter(inst, sym, offset)
    local freezable = inst:AddComponent("freezable")
    freezable:SetShatterFXLevel(2)
    freezable:AddShatterFX(shatterfx.character, offset or SHATTER_FX_OFFSET, sym)

    return freezable
end

function MakeMediumFreezableCharacter(inst, sym, offset)
    local freezable = inst:AddComponent("freezable")
    freezable:SetShatterFXLevel(3)
    freezable:SetResistance(2)
    freezable:AddShatterFX(shatterfx.character, offset or SHATTER_FX_OFFSET, sym)

    return freezable
end

function MakeLargeFreezableCharacter(inst, sym, offset)
    local freezable = inst:AddComponent("freezable")
    freezable:SetShatterFXLevel(4)
    freezable:SetResistance(3)
    freezable:AddShatterFX(shatterfx.character, offset or SHATTER_FX_OFFSET, sym)

    return freezable
end

function MakeHugeFreezableCharacter(inst, sym, offset)
    local freezable = inst:AddComponent("freezable")
    freezable:SetShatterFXLevel(5)
    freezable:SetResistance(4)
    freezable:AddShatterFX(shatterfx.character, offset or SHATTER_FX_OFFSET, sym)

    return freezable
end

function MakeInventoryPhysics(inst, mass, rad)
    mass = mass or 1
    rad = rad or .5
	local phys = inst.entity:AddPhysics()
	phys:SetMass(mass)
	phys:SetFriction(.1)
	phys:SetDamping(0)
	phys:SetRestitution(.5)
	phys:SetCollisionGroup(COLLISION.ITEMS)
	phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.SMALLOBSTACLES
	)
	phys:SetSphere(rad)
    return phys
end

function MakeProjectilePhysics(inst, mass, rad)
    mass = mass or 1
    rad = rad or .5
	local phys = inst.entity:AddPhysics()
	phys:SetMass(mass)
	phys:SetFriction(.1)
	phys:SetDamping(0)
	phys:SetRestitution(.5)
	phys:SetCollisionGroup(COLLISION.ITEMS)
	phys:SetCollisionMask(COLLISION.GROUND)
	phys:SetSphere(rad)
    return phys
end

function MakeCharacterPhysics(inst, mass, rad)
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
	phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.SMALLOBSTACLES,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    phys:SetCapsule(rad, 1)
    return phys
end

function MakeFlyingCharacterPhysics(inst, mass, rad)
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.FLYERS)
	phys:SetCollisionMask(
		TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD,
		COLLISION.FLYERS
	)
    phys:SetCapsule(rad, 1)
    return phys
end

function MakeTinyFlyingCharacterPhysics(inst, mass, rad)
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.FLYERS)
	phys:SetCollisionMask(TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD)
    phys:SetCapsule(rad, 1)
    return phys
end

function MakeGiantCharacterPhysics(inst, mass, rad)
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.GIANTS)
	phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    phys:SetCapsule(rad, 1)
    return phys
end

function MakeFlyingGiantCharacterPhysics(inst, mass, rad)
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.GIANTS)
	phys:SetCollisionMask(
		TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD,
		--COLLISION.OBSTACLES,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    phys:SetCapsule(rad, 1)
    return phys
end

function MakeGhostPhysics(inst, mass, rad)
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
	phys:SetCollisionMask(
		TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD,
		--COLLISION.OBSTACLES,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    phys:SetCapsule(rad, 1)
    return phys
end

function MakeTinyGhostPhysics(inst, mass, rad)
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
    phys:SetCollisionMask(TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD)
    phys:SetCapsule(rad, 1)
    return phys
end

function ChangeToGhostPhysics(inst)
    local phys = inst.Physics
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
	phys:SetCollisionMask(
		TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD,
		--COLLISION.OBSTACLES,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    return phys
end

function ChangeToFlyingCharacterPhysics(inst, mass, rad)
    local phys = inst.Physics
    if mass then
        phys:SetMass(mass)
        phys:SetFriction(0)
        phys:SetDamping(5)
    end
    phys:SetCollisionGroup(COLLISION.FLYERS)
	phys:SetCollisionMask(
		TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD,
		COLLISION.FLYERS
	)
    if rad then
        phys:SetCapsule(rad, 1)
    end
    return phys
end

function ChangeToCharacterPhysics(inst, mass, rad)
    local phys = inst.Physics
    if mass then
        phys:SetMass(mass)
        phys:SetFriction(0)
        phys:SetDamping(5)
    end
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
	phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.SMALLOBSTACLES,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    if rad then
        phys:SetCapsule(rad, 1)
    end
    return phys
end

function ChangeToGiantCharacterPhysics(inst, mass, rad)
	local phys = inst.Physics
	if mass then
		phys:SetMass(mass)
		phys:SetFriction(0)
		phys:SetDamping(5)
	end
	phys:SetCollisionGroup(COLLISION.GIANTS)
	phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
	if rad then
		phys:SetCapsule(rad, 1)
	end
end

function ChangeToObstaclePhysics(inst, rad, height)
    local phys = inst.Physics
    phys:SetCollisionGroup(COLLISION.OBSTACLES)
    phys:SetMass(0)
	phys:SetCollisionMask(
		--COLLISION.GROUND,
		COLLISION.ITEMS,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    if rad then
        phys:SetCapsule(rad, height or 2)
    end
    return phys
end

function ChangeToWaterObstaclePhysics(inst)
	local phys = inst.Physics
	phys:SetCollisionGroup(COLLISION.OBSTACLES)
	phys:SetMass(0)
	phys:SetCollisionMask(
		--COLLISION.GROUND,
		COLLISION.ITEMS,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS,
		COLLISION.OBSTACLES
	)
    return phys
end

function ChangeToInventoryItemPhysics(inst, mass, rad)
    local phys = inst.Physics
    if mass then
        phys:SetMass(mass)
        phys:SetFriction(.1)
        phys:SetDamping(0)
        phys:SetRestitution(.5)
    end    
    phys:SetCollisionGroup(COLLISION.ITEMS)
	phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.SMALLOBSTACLES
	)
    if rad then
        phys:SetSphere(rad, 1)
    end    
    return phys
end

--
--NOTE(Omar): HACK!!!
-- Obstacles don't collide with ground, which our field is, and we have some obstacle shockables (imprisoned daywalker, brightshade, seaweed)
-- And there is no all encompassing collision group for every shockable...
-- And changing `MakeObstaclePhysics` for all to collide with ground would probably be silly
-- SO, let's jsut make those specific obstacles collide with ground
function MakeCollidesWithElectricField(inst)
    inst.Physics:CollidesWith(COLLISION.GROUND)
end

function ClearCollidesWithElectricField(inst)
    inst.Physics:ClearCollidesWith(COLLISION.GROUND)
end

-- USED FOR THE DEPTH WORM
function ChangeToInventoryPhysics(inst)
    local phys = inst.Physics
    phys:SetCollisionGroup(COLLISION.OBSTACLES)
	phys:SetCollisionMask(
		COLLISION.WORLD,
		COLLISION.OBSTACLES,
		COLLISION.SMALLOBSTACLES
	)
    return phys
end

function MakeObstaclePhysics(inst, rad, height)
    inst:AddTag("blocker")
    local phys = inst.entity:AddPhysics()
    phys:SetMass(0) --Bullet wants 0 mass for static objects
    phys:SetCollisionGroup(COLLISION.OBSTACLES)
	phys:SetCollisionMask(
		COLLISION.ITEMS,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    phys:SetCapsule(rad, height or 2)
    return phys
end

function MakeWaterObstaclePhysics(inst, rad, height, restitution)
    inst:AddTag("blocker")
    local phys = inst.entity:AddPhysics()
    phys:SetMass(0) --Bullet wants 0 mass for static objects
    phys:SetCollisionGroup(COLLISION.OBSTACLES)
	phys:SetCollisionMask(
		COLLISION.ITEMS,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS,
		COLLISION.OBSTACLES
	)
    phys:SetCapsule(rad, height)

    inst:AddComponent("waterphysics")
    inst.components.waterphysics.restitution = restitution

    return phys
end

function MakeSmallObstaclePhysics(inst, rad, height)
    inst:AddTag("blocker")
    local phys = inst.entity:AddPhysics()
    phys:SetMass(0) --Bullet wants 0 mass for static objects
    phys:SetCollisionGroup(COLLISION.SMALLOBSTACLES)
	phys:SetCollisionMask(
		COLLISION.ITEMS,
		COLLISION.CHARACTERS
	)
    phys:SetCapsule(rad, height or 2)
    return phys
end

--Heavy obstacles can be heavy lifted, changing to inventoryitem.
--Use this by pairing it with the heavyobstaclephysics component.
function MakeHeavyObstaclePhysics(inst, rad, height)
    inst:AddTag("blocker")
    local phys = inst.entity:AddPhysics()
    --inventory physics
    phys:SetFriction(.1)
    phys:SetDamping(0)
    phys:SetRestitution(0)
    --obstacle physics
    phys:SetMass(0)
    phys:SetCollisionGroup(COLLISION.OBSTACLES)
	phys:SetCollisionMask(
		COLLISION.ITEMS,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
    phys:SetCapsule(rad, height or 2)
    return phys
end

--Heavy obstacles can be heavy lifted, changing to inventoryitem.
--Use this by pairing it with the heavyobstaclephysics component.
function MakeSmallHeavyObstaclePhysics(inst, rad, height)
    inst:AddTag("blocker")
    local phys = inst.entity:AddPhysics()
    --inventory physics
    phys:SetFriction(.1)
    phys:SetDamping(0)
    phys:SetRestitution(0)
    --obstacle physics
    phys:SetMass(0)
    phys:SetCollisionGroup(COLLISION.SMALLOBSTACLES)
	phys:SetCollisionMask(
		COLLISION.ITEMS,
		COLLISION.CHARACTERS
	)
    phys:SetCapsule(rad, height or 2)
    return phys
end

function MakePondPhysics(inst, rad, height)
	inst:AddTag("blocker")
	local phys = inst.entity:AddPhysics()
	phys:SetMass(0) --Bullet wants 0 mass for static objects
	phys:SetCollisionGroup(COLLISION.OBSTACLES)
	phys:SetCollisionMask(
		COLLISION.ITEMS,
		COLLISION.CHARACTERS,
		COLLISION.GIANTS
	)
	phys:SetCapsule(rad, height or 2)
	return phys
end

function MakeGolfBallPhysics(inst, rad)
	local phys = inst.entity:AddPhysics()
	phys:SetMass(1)
	phys:SetFriction(0.06)
	phys:SetDamping(0)
	phys:SetRestitution(0.9)
	phys:SetCollisionGroup(COLLISION.ITEMS)
	phys:SetCollisionMask(COLLISION.WORLD)
	phys:SetSphere(rad or 0.2)
	return phys
end

local function GolfObstacle_OnEntityWake(inst)
	inst:RemoveEventCallback("entitywake", GolfObstacle_OnEntityWake)

	local fx = CreateEntity()

	fx:AddTag("CLASSIFIED")
	--[[Non-networked entity]]
	fx.entity:SetCanSleep(TheWorld.ismastersim)
	fx.persists = false

	fx.entity:AddTransform()
	fx.entity:AddPhysics()
	fx.Physics:SetMass(0)
	fx.Physics:SetFriction(0.1)
	fx.Physics:SetDamping(0)
	fx.Physics:SetRestitution(0.85)
	fx.Physics:SetCollisionGroup(COLLISION.BOAT_LIMITS)
	fx.Physics:SetCollisionMask(COLLISION.ITEMS)

	local r = inst.Physics:GetRadius()
	local r1 = inst._golfradoverride or r
	local ht
	if r1 < r then
		ht = r + math.sqrt(r * r - r1 * r1)
	else
		ht = r
	end
	fx.Physics:SetCylinder(r1, ht)
	inst._golfradoverride = nil

	fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
	fx:ListenForEvent("onremove", function() fx:Remove() end, inst)
end

function MakeGolfObstaclePhysics(inst, rad, golfradoverride)
	local phys = inst.entity:AddPhysics()
	phys:SetMass(0)
	phys:SetCollisionGroup(COLLISION.SMALLOBSTACLES)
	phys:SetCollisionMask(COLLISION.ITEMS)
	phys:SetSphere(rad or 0.2)

	inst._golfradoverride = golfradoverride
	inst:ListenForEvent("entitywake", GolfObstacle_OnEntityWake)

	return phys
end

function RemovePhysicsColliders(inst)
    local physics = inst.Physics
    if not physics then
        return
    end
    if physics:GetMass() > 0 then
		physics:SetCollisionMask(COLLISION.GROUND)
	else
		physics:ClearCollisionMask()
    end
end

local function TogglePickable(pickable, iswinter)
    if iswinter then
        pickable:Pause()
    else
        pickable:Resume()
    end
end

function MakeNoGrowInWinter(inst)
    inst.components.pickable:WatchWorldState("iswinter", TogglePickable)
    TogglePickable(inst.components.pickable, TheWorld.state.iswinter)
end

function MakeSnowCoveredPristine(inst)
    inst.AnimState:OverrideSymbol("snow", "snow", "snow")
    inst:AddTag("SnowCovered")

    inst.AnimState:Hide("snow")
end

function MakeSnowCovered(inst)
    if not inst:HasTag("SnowCovered") then
        MakeSnowCoveredPristine(inst)
    end

    if TheWorld.state.issnowcovered then
        inst.AnimState:Show("snow")
    else
        inst.AnimState:Hide("snow")
    end
    if TheWorld.ismastersim and inst.Network then
        MakeLunarHailBuildup(inst)
    end
end

function UpdateLunarHailBuildup(inst)
    inst.updatelunarhailbuilduptask = nil

    local issnowcovered = TheWorld.state.issnowcovered
    local isbuildupworkable = inst.components.lunarhailbuildup and inst.components.lunarhailbuildup:IsBuildupWorkable()
    local shouldshowsymbol = issnowcovered or isbuildupworkable

    local snowsymbol
    if isbuildupworkable then
        if issnowcovered then
            snowsymbol = "lunarhail_snow_buildup"
        else
            snowsymbol = "lunarhail_buildup"
        end
    else
        snowsymbol = "snow"
    end
    inst.AnimState:OverrideSymbol("snow", "snow", snowsymbol)

    if shouldshowsymbol then
        inst.AnimState:Show("snow")
    else
        inst.AnimState:Hide("snow")
    end
end

local function OnLunarHailBuildupWorkableStateChanged(inst, data)
    UpdateLunarHailBuildup(inst)
end

function MakeLunarHailBuildup(inst) -- Integrated into MakeSnowCovered.
    local lunarhailbuildup = inst:AddComponent("lunarhailbuildup")
    inst:ListenForEvent("lunarhailbuildupworkablestatechanged", OnLunarHailBuildupWorkableStateChanged)
    inst.updatelunarhailbuilduptask = inst:DoTaskInTime(0, UpdateLunarHailBuildup)
end
function RemoveLunarHailBuildup(inst)
    inst:RemoveComponent("lunarhailbuildup")
    inst:RemoveEventCallback("lunarhailbuildupworkablestatechanged", OnLunarHailBuildupWorkableStateChanged)
    if inst.updatelunarhailbuilduptask then
        inst.updatelunarhailbuilduptask:Cancel()
        inst.updatelunarhailbuilduptask = nil
    end
end

function SetLunarHailBuildupAmountSmall(inst)
    if inst.components.lunarhailbuildup then
        inst.components.lunarhailbuildup:SetTotalWorkAmount(TUNING.LUNARHAIL_BUILDUP_TOTAL_WORK_AMOUNT_SMALL)
        inst.components.lunarhailbuildup:SetMoonGlassAmount(TUNING.LUNARHAIL_BUILDUP_MOONGLASS_AMOUNT_SMALL)
    end
end

function SetLunarHailBuildupAmountMedium(inst)
    if inst.components.lunarhailbuildup then
        inst.components.lunarhailbuildup:SetTotalWorkAmount(TUNING.LUNARHAIL_BUILDUP_TOTAL_WORK_AMOUNT_MEDIUM)
        inst.components.lunarhailbuildup:SetMoonGlassAmount(TUNING.LUNARHAIL_BUILDUP_MOONGLASS_AMOUNT_MEDIUM)
    end
end

function SetLunarHailBuildupAmountLarge(inst)
    if inst.components.lunarhailbuildup then
        inst.components.lunarhailbuildup:SetTotalWorkAmount(TUNING.LUNARHAIL_BUILDUP_TOTAL_WORK_AMOUNT_LARGE)
        inst.components.lunarhailbuildup:SetMoonGlassAmount(TUNING.LUNARHAIL_BUILDUP_MOONGLASS_AMOUNT_LARGE)
    end
end

----------------------------------------------------------------------------------------
local function oneat(inst)
    if inst.components.perishable ~= nil then
        inst.components.perishable:SetPercent(1)
    end
end

local function onperish(inst)
    local owner = inst.components.inventoryitem.owner
    if owner ~= nil then
		local loots
        local container = owner.components.inventory or owner.components.container or nil
        if container ~= nil and inst.components.lootdropper ~= nil then
            local stacksize = inst.components.stackable ~= nil and inst.components.stackable.stacksize or 1
            if inst.components.health ~= nil then
                owner:PushEvent("murdered", { victim = inst, stackmult = stacksize, negligent = true }) -- NOTES(JBK): This is a special case event already adding onto it.
            end
			loots = {}
			local loots_stackable = {}
            for i = 1, stacksize do
				for i, v in ipairs(inst.components.lootdropper:GenerateLoot()) do
					local stackable = loots_stackable[v]
					if stackable then
						if stackable:IsFull() then
							stackable:SetIgnoreMaxSize(true)
						end
						stackable:SetStackSize(stackable:StackSize() + 1)
					else
						local loot = SpawnPrefab(v)
						loots_stackable[v] = loot.components.stackable
						table.insert(loots, loot)
					end
                end
            end
        end

        inst:Remove()

		if loots then
			for i, v in ipairs(loots) do
				container:GiveItem(v)
			end
		end
    end
end

function MakeSmallPerishableCreaturePristine(inst)
    inst:AddTag("show_spoilage")
end

function MakeSmallPerishableCreature(inst, starvetime, oninventory, ondropped)
    MakeSmallPerishableCreaturePristine(inst)

    --We want to see the warnings for duplicating perishable
    inst:AddComponent("perishable")
    inst.components.perishable:SetPerishTime(starvetime)
    inst.components.perishable:StopPerishing()
    inst.components.perishable:SetOnPerishFn(onperish)

    inst.components.inventoryitem:SetOnPutInInventoryFn(function(inst, owner)
        inst.components.perishable:StartPerishing()
        if oninventory ~= nil then
            oninventory(inst, owner)
        end
    end)

    inst.components.inventoryitem:SetOnDroppedFn(function(inst)
        inst.components.perishable:StopPerishing()
        if ondropped ~= nil then
            ondropped(inst)
        end
    end)
end

function MakeSmallPerishableCreatureAlwaysPerishing(inst, starvetime, oninventory, ondropped)
    MakeSmallPerishableCreaturePristine(inst)

    --We want to see the warnings for duplicating perishable
    inst:AddComponent("perishable")
    inst.components.perishable:SetPerishTime(starvetime)
    inst.components.perishable:StartPerishing()
    inst.components.perishable:SetOnPerishFn(onperish)

    inst.components.inventoryitem:SetOnPutInInventoryFn(function(inst, owner)
        if oninventory ~= nil then
            oninventory(inst, owner)
        end
    end)

    inst.components.inventoryitem:SetOnDroppedFn(function(inst)
        if ondropped ~= nil then
            ondropped(inst)
        end
    end)
end

function MakeFeedableSmallLivestockPristine(inst)
    MakeSmallPerishableCreaturePristine(inst)
    inst:AddTag("small_livestock")
end

function MakeFeedableSmallLivestock(inst, starvetime, oninventory, ondropped)
    MakeFeedableSmallLivestockPristine(inst)

    --This is acceptable.  Some eaters are added already to specify diets.
    if inst.components.eater == nil then
        inst:AddComponent("eater")
    end
    inst.components.eater:SetOnEatFn(oneat)

    MakeSmallPerishableCreature(inst, starvetime, oninventory, ondropped)
end

--Backward compatibility for mods
--The old "pets" are now "livestock", since
--DST will have an actual player pet system
MakeFeedablePetPristine = MakeFeedableSmallLivestockPristine
MakeFeedablePet = MakeFeedableSmallLivestock

--Backward compatibility for mods
--Dragonfly bait is not used in DST
function MakeDragonflyBait() end
MaybeMakeDragonflyBait = MakeDragonflyBait
RemoveDragonflyBait = MakeDragonflyBait

-- NOTE (OMAR):
--[[
A lot of these hauntable functions don't do anything or are missing functionality to their name(e.g. MakeHauntableLaunchAndSmash doesn't smash)
These were remnants of an old mechanic, theyre left in if modders want to hook and add back the original functionality.
]]
local function _hauntempty()
    return false
end

local function OnHauntLaunch(inst, haunter)
    Launch(inst, haunter, TUNING.LAUNCH_SPEED_SMALL)
    inst.components.hauntable.hauntvalue = TUNING.HAUNT_TINY

	if inst.components.inventoryitem ~= nil and inst.components.inventoryitem.is_landed then
		inst.components.inventoryitem:SetLanded(false, true)
	end
    return true
end

local function OnHauntFreeze(inst, haunter)
    inst.components.hauntable.cooldown = TUNING.HAUNT_COOLDOWN_MEDIUM
    if inst.components.freezable ~= nil and not inst.components.freezable:IsFrozen() and
        math.random() <= TUNING.HAUNT_CHANCE_HALF then
        inst.components.freezable:AddColdness(math.max(1, inst.components.freezable:ResolveResistance() - inst.components.freezable.coldness + 1))
        inst.components.hauntable.hauntvalue = TUNING.HAUNT_MEDIUM
        inst.components.hauntable.cooldown = TUNING.HAUNT_COOLDOWN_HUGE
        return true
    end
    return false
end

function MakeHauntable(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_SMALL
	hauntable:SetHauntValue(TUNING.HAUNT_TINY)
end

function MakeHauntableLaunch(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(OnHauntLaunch)
end

function MakeHauntableLaunchAndSmash(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(OnHauntLaunch)
end

function MakeHauntableWork(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(_hauntempty)
end

function MakeHauntableWorkAndIgnite(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_MEDIUM
    hauntable:SetOnHauntFn(_hauntempty)
end

function MakeHauntableFreeze(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable:SetOnHauntFn(OnHauntFreeze)
end

function MakeHauntableIgnite(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_MEDIUM
    hauntable:SetOnHauntFn(_hauntempty)
end

function MakeHauntableLaunchAndIgnite(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(OnHauntLaunch)
end

local function DoChangePrefab(inst, newprefab, haunter, nofx)
    local x, y, z = inst.Transform:GetWorldPosition()
    if not nofx then
        SpawnPrefab("small_puff").Transform:SetPosition(x, y, z)
    end
    local new = SpawnPrefab(type(newprefab) == "table" and newprefab[math.random(#newprefab)] or newprefab)
    if new ~= nil then
        new.Transform:SetPosition(x, y, z)
        if new.components.stackable ~= nil and inst.components.stackable ~= nil and inst.components.stackable:IsStack() then
            new.components.stackable:SetStackSize(math.min(new.components.stackable.maxsize, inst.components.stackable:StackSize()))
        end
        if new.components.inventoryitem ~= nil and inst.components.inventoryitem ~= nil then
            new.components.inventoryitem:InheritMoisture(inst.components.inventoryitem:GetMoisture(), inst.components.inventoryitem:IsWet())
        end
        if new.components.perishable ~= nil and inst.components.perishable ~= nil then
            new.components.perishable:SetPercent(inst.components.perishable:GetPercent())
        end
        if new.components.fueled ~= nil and inst.components.fueled ~= nil then
            new.components.fueled:SetPercent(inst.components.fueled:GetPercent())
        end
        if new.components.finiteuses ~= nil and inst.components.finiteuses ~= nil then
            new.components.finiteuses:SetPercent(inst.components.finiteuses:GetPercent())
        end
        local home = inst.components.homeseeker ~= nil and inst.components.homeseeker.home or nil
        inst:PushEvent("detachchild")
        if home ~= nil and home.components.childspawner ~= nil then
            home.components.childspawner:TakeOwnership(new)
        end
        new:PushEvent("spawnedfromhaunt", { haunter = haunter, oldPrefab = inst })
        inst:PushEvent("despawnedfromhaunt", { haunter = haunter, newPrefab = new })
        inst.persists = false
        inst.entity:Hide()
        inst:DoTaskInTime(0, inst.Remove)
    end
end

local HAUNT_CHANGE_PREFAB_FNS_CACHE = {} -- [newprefab] = fn,
local function GetOnHauntChangePrefab(newprefab)
    if HAUNT_CHANGE_PREFAB_FNS_CACHE[newprefab] then
        return HAUNT_CHANGE_PREFAB_FNS_CACHE[newprefab]
    end
    local fn = function(inst, haunter)
        if math.random() <= TUNING.HAUNT_CHANCE_HALF then
            DoChangePrefab(inst, newprefab, haunter)
            inst.components.hauntable.hauntvalue = TUNING.HAUNT_SMALL
            return true
        end
        return false
    end
    HAUNT_CHANGE_PREFAB_FNS_CACHE[newprefab] = fn
    return fn
end

function MakeHauntableChangePrefab(inst, newprefab)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown_on_successful_haunt = false
    if type(newprefab) == "string" then
        hauntable:SetOnHauntFn(GetOnHauntChangePrefab(newprefab))
    else
        hauntable:SetOnHauntFn(function(inst, haunter)
            if math.random() <= TUNING.HAUNT_CHANCE_HALF then
                DoChangePrefab(inst, newprefab, haunter)
                inst.components.hauntable.hauntvalue = TUNING.HAUNT_SMALL
                return true
            end
            return false
        end)
    end
end

-- Unused by us.
function MakeHauntableLaunchOrChangePrefab(inst, launchchance, prefabchance, speed, cooldown, newprefab, prefab_haunt_value, launch_haunt_value, nofx)
    if newprefab == nil or (type(newprefab) == "table" and #newprefab <= 0) then
        return
    elseif inst.components.hauntable == nil then
        inst:AddComponent("hauntable")
    end
    inst.components.hauntable.cooldown = cooldown or TUNING.HAUNT_COOLDOWN_SMALL
    inst.components.hauntable:SetOnHauntFn(function(inst, haunter)
        if math.random() <= (launchchance or TUNING.HAUNT_CHANCE_ALWAYS) then
            if math.random() <= (prefabchance or TUNING.HAUNT_CHANCE_OCCASIONAL) then
                DoChangePrefab(inst, newprefab, haunter, nofx)
                inst.components.hauntable.hauntvalue = prefab_haunt_value or TUNING.HAUNT_SMALL
            else
                Launch(inst, haunter, speed or TUNING.LAUNCH_SPEED_SMALL)
                inst.components.hauntable.hauntvalue = launch_haunt_value or TUNING.HAUNT_TINY
            end
            return true
        end
        return false
    end)
end

function MakeHauntablePerish(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(_hauntempty)
end

function MakeHauntableLaunchAndPerish(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable:SetOnHauntFn(OnHauntLaunch)
end

local function OnHauntPanic(inst, haunter)
    if inst.components.sleeper then -- Wake up, there's a ghost!
        inst.components.sleeper:WakeUp()
    end

    inst.components.hauntable.panic = true
    inst.components.hauntable.panictimer = TUNING.HAUNT_PANIC_TIME_SMALL
    inst.components.hauntable.hauntvalue = TUNING.HAUNT_SMALL
    return true
end

function MakeHauntablePanic(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
	hauntable.panicable = true
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_MEDIUM
    hauntable:SetOnHauntFn(OnHauntPanic)
end

function MakeHauntablePanicAndIgnite(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
	hauntable.panicable = true
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_MEDIUM
    hauntable:SetOnHauntFn(OnHauntPanic)
end

-- Do not use this. left in for mods
function MakeHauntablePlayAnim(inst, anim, animloop, pushanim, animduration, endanim, endanimloop, soundevent, soundname, soundduration, chance, cooldown, haunt_value)
    if not anim then return end

    if not inst.components.hauntable then inst:AddComponent("hauntable") end
    inst.components.hauntable.cooldown = cooldown or TUNING.HAUNT_COOLDOWN_SMALL
    inst.components.hauntable:SetOnHauntFn(function(inst, haunter)
        chance = chance or TUNING.HAUNT_CHANCE_ALWAYS
        if math.random() <= chance then

            local loop = animloop ~= nil and animloop or false
            if pushanim then
                inst.AnimState:PushAnimation(anim, loop)
            else
                inst.AnimState:PlayAnimation(anim, loop)
            end
            if animduration and endanim then
                inst:DoTaskInTime(animduration, function(inst) inst.AnimState:PlayAnimation(endanim, endanimloop) end)
            end

            if soundevent and inst.SoundEmitter then
                if soundname then
                    inst.SoundEmitter:PlaySound(soundevent, soundname)
                    if soundduration then
                        inst:DoTaskInTime(soundduration, function(inst) inst.SoundEmitter:KillSound(soundname) end)
                    end
                else
                    inst.SoundEmitter:PlaySound(soundevent)
                end
            end

            inst.components.hauntable.hauntvalue = haunt_value or TUNING.HAUNT_TINY
            return true
        end
        return false
    end)
end

--V2C: NOT SAFE TO USE WITH CREATURE STATEGRAPHS
function MakeHauntableGoToState(inst, state, chance, cooldown, haunt_value)
    if not (inst and inst.sg) or not state then return end
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = cooldown or TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(function(inst, haunter)
        chance = chance or TUNING.HAUNT_CHANCE_ALWAYS
        if math.random() <= chance then
            inst.sg:GoToState(state)
            inst.components.hauntable.hauntvalue = haunt_value or TUNING.HAUNT_TINY
            return true
        end
        return false
    end)
end

--V2C: NOT SAFE TO USE WITH CREATURE STATEGRAPHS
function MakeHauntableGoToStateWithChanceFunction(inst, state, chancefn, cooldown, haunt_value)
    if not (inst and inst.sg) or not state then return end
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = cooldown or TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(function(inst, haunter)
        local haunt_chance = (chancefn ~= nil and chancefn(inst)) or TUNING.HAUNT_CHANCE_ALWAYS
        if math.random() <= haunt_chance then
            inst.sg:GoToState(state)
            inst.components.hauntable.hauntvalue = haunt_value or TUNING.HAUNT_TINY
            return true
        end
        return false
    end)
end

function MakeHauntableDropFirstItem(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable:SetOnHauntFn(_hauntempty)
end

function MakeHauntableLaunchAndDropFirstItem(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable:SetOnHauntFn(OnHauntLaunch)
end

function AddHauntableCustomReaction(inst, fn, secondrxn, ignoreinitialresult, ignoresecondaryresult)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    local onhaunt = hauntable.onhaunt
    hauntable:SetOnHauntFn(function(inst, haunter)
        local result = false
        if secondrxn then -- Custom reaction to come after any existing reactions (i.e. additional effects that are conditional on existing reactions)
            if onhaunt then
                result = onhaunt(inst, haunter)
            end
            if not onhaunt or result or ignoreinitialresult then -- Can use ignore flags if we don't care about the return value of a given part
                local prevresult = result
                result = fn(inst, haunter)
                if ignoresecondaryresult then result = prevresult end
            end
        else -- Custom reaction to come before any existing reactions (i.e. conditions required for existing reaction to trigger)
            result = fn(inst, haunter)
            if (result or ignoreinitialresult) and onhaunt then -- Can use ignore flags if we don't care about the return value of a given part
                local prevresult = result
                result = onhaunt(inst, haunter)
                if ignoresecondaryresult then result = prevresult end
            end
        end
        return result
    end)
end

function AddHauntableDropItemOrWork(inst)
    local hauntable = inst.components.hauntable or inst:AddComponent("hauntable")
    hauntable.cooldown = TUNING.HAUNT_COOLDOWN_SMALL
    hauntable:SetOnHauntFn(_hauntempty)
end

--------------------------------------------------------------------------
--V2C: new for DST, useful for allowing creatures to jump or dash through things
--     (taken from lavaarena)
--NOTE: -prefab must call inst:SetPhysicsRadiusOverride(r) during construction
--      -must set inst.sg.mem.radius = inst.physicsradiusoverride after adding stategraph

local ONUPDATEPHYSICSRADIUS_MUST_TAGS = { "character", "locomotor" }
local ONUPDATEPHYSICSRADIUS_CANT_TAGS = { "INLIMBO" }
local function OnUpdatePhysicsRadius(inst)
    local x, y, z = inst.Transform:GetWorldPosition()
    local mindist = math.huge
    for i, v in ipairs(TheSim:FindEntities(x, y, z, 2, ONUPDATEPHYSICSRADIUS_MUST_TAGS, ONUPDATEPHYSICSRADIUS_CANT_TAGS)) do
        if v ~= inst and v.entity:IsVisible() then
            local d = v:GetDistanceSqToPoint(x, y, z)
            d = d > 0 and (v.Physics ~= nil and math.sqrt(d) - v.Physics:GetRadius() or math.sqrt(d)) or 0
            if d < mindist then
                if d <= 0 then
                    mindist = 0
                    break
                end
                mindist = d
            end
        end
    end
    local radius = math.clamp(mindist, 0, inst.physicsradiusoverride)
    if radius > 0 then
        if radius ~= inst.sg.mem.radius then
            inst.sg.mem.radius = radius
            inst.Physics:SetCapsule(radius, 1)
            inst.Physics:Teleport(x, y, z)
            if inst.sg:HasStateTag("idle") then
                inst.Physics:Stop()
            end
        end
        if inst.sg.mem.ischaracterpassthrough then
            inst.sg.mem.ischaracterpassthrough = nil
            inst.Physics:CollidesWith(COLLISION.CHARACTERS)
        end
        if radius >= inst.physicsradiusoverride then
            inst.sg.mem.physicstask:Cancel()
            inst.sg.mem.physicstask = nil
        end
    end
end

function ToggleOffCharacterCollisions(inst)
    if not inst.sg.mem.ischaracterpassthrough then
        inst.sg.mem.ischaracterpassthrough = true
		inst.Physics:ClearCollidesWith(COLLISION.CHARACTERS)
    end
    if inst.sg.mem.physicstask ~= nil then
        inst.sg.mem.physicstask:Cancel()
        inst.sg.mem.physicstask = nil
        inst.sg.mem.radius = inst.physicsradiusoverride
        inst.Physics:SetCapsule(inst.physicsradiusoverride, 1)
        inst.Physics:Teleport(inst.Transform:GetWorldPosition())
    end
end

function ToggleOnCharacterCollisions(inst)
    if inst.sg.mem.ischaracterpassthrough and inst.sg.mem.physicstask == nil then
        inst.sg.mem.physicstask = inst:DoPeriodicTask(.5, OnUpdatePhysicsRadius)
        OnUpdatePhysicsRadius(inst)
    end
end

function ToggleOffAllObjectCollisions(inst)
	local oldmask = inst.Physics:GetCollisionMask()
	local newmask = oldmask
	if not inst.sg.mem.ischaracterpassthrough and bit.band(newmask, COLLISION.CHARACTERS) ~= 0 then
		inst.sg.mem.ischaracterpassthrough = true
		newmask = bit.bxor(newmask, COLLISION.CHARACTERS)
	end
	if not inst.sg.mem.isobstaclepassthrough then
		local obstaclepassthroughmask = bit.band(newmask,
			bit.bor(COLLISION.OBSTACLES,
			bit.bor(COLLISION.SMALLOBSTACLES,
					COLLISION.GIANTS))
		)
		if obstaclepassthroughmask ~= 0 then
			newmask = bit.bxor(newmask, obstaclepassthroughmask)
			inst.sg.mem.isobstaclepassthrough = true
			inst.sg.mem.obstaclepassthroughmask = obstaclepassthroughmask
		end
	end
	if newmask ~= oldmask then
		inst.Physics:SetCollisionMask(newmask)
	end
    if inst.sg.mem.physicstask ~= nil then
        inst.sg.mem.physicstask:Cancel()
        inst.sg.mem.physicstask = nil
        inst.sg.mem.radius = inst.physicsradiusoverride
        inst.Physics:SetCapsule(inst.physicsradiusoverride, 1)
        inst.Physics:Teleport(inst.Transform:GetWorldPosition())
    end
end

function ToggleOnAllObjectCollisionsAt(inst, x, z)
    if inst.sg.mem.isobstaclepassthrough then
        inst.sg.mem.isobstaclepassthrough = nil
		inst.Physics:CollidesWith(inst.sg.mem.obstaclepassthroughmask or
			bit.bor(COLLISION.OBSTACLES,
			bit.bor(COLLISION.SMALLOBSTACLES,
					COLLISION.GIANTS))
		)
		inst.sg.mem.obstaclepassthroughmask = nil
    end
    inst.Physics:Teleport(x, 0, z)
    ToggleOnCharacterCollisions(inst)
end

--------------------------------------------------------------------------
--V2C: new for DST, useful for preventing player collisions when placing large objects
local function OnUpdatePlacedObjectPhysicsRadius(inst, data)
    local x, y, z = inst.Transform:GetWorldPosition()
    local mindist = math.huge
    for i, v in ipairs(TheSim:FindEntities(x, y, z, 2, ONUPDATEPHYSICSRADIUS_MUST_TAGS, ONUPDATEPHYSICSRADIUS_CANT_TAGS)) do
        if v.entity:IsVisible() then
            local d = v:GetDistanceSqToPoint(x, y, z)
            d = d > 0 and (v.Physics ~= nil and math.sqrt(d) - v.Physics:GetRadius() or math.sqrt(d)) or 0
            if d < mindist then
                if d <= 0 then
                    mindist = 0
                    break
                end
                mindist = d
            end
        end
    end
    local radius = math.clamp(mindist, 0, inst.physicsradiusoverride)
    if radius > 0 then
        if radius ~= data.radius then
            data.radius = radius
            inst.Physics:SetCapsule(radius, 2)
            inst.Physics:Teleport(x, y, z)
        end
        if data.ischaracterpassthrough then
            data.ischaracterpassthrough = false
            inst.Physics:CollidesWith(COLLISION.CHARACTERS)
        end
        if radius >= inst.physicsradiusoverride then
            inst._physicstask:Cancel()
            inst._physicstask = nil
        end
    end
end

function PreventCharacterCollisionsWithPlacedObjects(inst)
	inst.Physics:ClearCollidesWith(COLLISION.CHARACTERS)
    if inst._physicstask ~= nil then
        inst._physicstask:Cancel()
    end
    local data = { radius = inst.physicsradiusoverride, ischaracterpassthrough = true }
    inst._physicstask = inst:DoPeriodicTask(.5, OnUpdatePlacedObjectPhysicsRadius, nil, data)
    OnUpdatePlacedObjectPhysicsRadius(inst, data)
end

--------------------------------------------------------------------------
--V2C: new for DST, useful for allowing entities to prevent targeting players that attacked them

local function StopTargetingAttacker(inst, attacker)
    if inst.components.combat ~= nil and inst.components.combat:TargetIs(attacker) then
        inst.components.combat:DropTarget()
    end
end

function PreventTargetingOnAttacked(inst, attacker, tag)
    if attacker.WINDSTAFF_CASTER ~= nil and attacker.WINDSTAFF_CASTER:IsValid() then
        attacker = attacker.WINDSTAFF_CASTER
    end
    if attacker:HasTag(tag) then
        StopTargetingAttacker(inst, attacker)
        --V2C: fire darts and tornado staves may set target after, so do this again next frame
        inst:DoTaskInTime(0, StopTargetingAttacker, attacker)
        return true
    end
    return false
end

--------------------------------------------------------------------------

function AddDefaultRippleSymbols(inst, ripple, shadow)
    -- used if something has the ripple effects but it's an inventory item
	if ripple then
	    inst.AnimState:OverrideSymbol("water_ripple", "swimming_ripple", "water_ripple")
	end
	if shadow then
	    inst.AnimState:OverrideSymbol("water_shadow", "swimming_ripple", "water_shadow")
	end
end

function MakeInventoryFloatable(inst, size, offset, scale, swap_bank, float_index, swap_data)
    local floater = inst:AddComponent("floater")
    floater:SetSize(size or "small")

    if offset then
        floater:SetVerticalOffset(offset)
    end

    if scale then
        floater:SetScale(scale)
    end

    if swap_bank then
        floater:SetBankSwapOnFloat(swap_bank, float_index, swap_data)
    elseif swap_data then
        floater:SetSwapData(swap_data)
    end

    return floater
end

--------------------------------------------------------------------------

local FERTILIZER_DEFS = require("prefabs/fertilizer_nutrient_defs").FERTILIZER_DEFS

local function fertilizer_ondeploy(inst, pt, deployer)
    local tile_x, tile_z = TheWorld.Map:GetTileCoordsAtPoint(pt:Get())
    local nutrients = inst.components.fertilizer.nutrients
    TheWorld.components.farming_manager:AddTileNutrients(tile_x, tile_z, nutrients[1], nutrients[2], nutrients[3])
    
    inst.components.fertilizer:OnApplied(deployer)
    if deployer ~= nil and deployer.SoundEmitter ~= nil and inst.components.fertilizer.fertilize_sound ~= nil then
        deployer.SoundEmitter:PlaySound(inst.components.fertilizer.fertilize_sound)
    end

    if inst.ondeployed_fertilzier_extra_fn then
        inst.ondeployed_fertilzier_extra_fn(inst, pt, deployer)
    end
end

local function fertilizer_candeploy(inst, pt, mouseover, deployer)
    return TheWorld.Map:IsFarmableSoilAtPoint(pt:Get())
end

function MakeDeployableFertilizerPristine(inst)
    inst._custom_candeploy_fn = fertilizer_candeploy
    inst.overridedeployplacername = "gridplacer_farmablesoil"
    inst:AddTag("deployable")
    inst:AddTag("tile_deploy")
end

function MakeDeployableFertilizer(inst)
    local deployable = inst:AddComponent("deployable")
    deployable:SetDeployMode(DEPLOYMODE.CUSTOM)
    deployable.ondeploy = fertilizer_ondeploy
    deployable:SetUseGridPlacer(false)
    deployable.keep_in_inventory_on_deploy = true

    return deployable
end

--------------------------------------------------------------------------
local function OnStartRegrowth(inst, data)
    -- NOTES(JBK): inst will most likely be not valid right after this.
    TheWorld:PushEvent("beginregrowth", inst)
end
function RemoveFromRegrowthManager(inst)
    inst:RemoveEventCallback("onremove", OnStartRegrowth)
    inst:RemoveEventCallback("despawnedfromhaunt", RemoveFromRegrowthManager)
    inst.OnStartRegrowth = nil
end
function AddToRegrowthManager(inst)
    inst:ListenForEvent("onremove", OnStartRegrowth)
    inst:ListenForEvent("despawnedfromhaunt", RemoveFromRegrowthManager)
    inst.OnStartRegrowth = OnStartRegrowth -- For any special cases that need to call this.
end

--------------------------------------------------------------------------

function MakeForgeRepairable(inst, material, onbroken, onrepaired)
	local function _onbroken(inst)
		if inst.components.equippable ~= nil and inst.components.equippable:IsEquipped() then
			local owner = inst.components.inventoryitem.owner
			if owner ~= nil and owner.components.inventory ~= nil then
				local item = owner.components.inventory:Unequip(inst.components.equippable.equipslot)
				if item ~= nil then
					owner.components.inventory:GiveItem(item, nil, owner:GetPosition())
				end
			end
		end
		if onbroken ~= nil then
			onbroken(inst)
		end		
	end

	--V2C: asserts to prevent overwriting callbacks already setup by the prefab

	if inst.components.armor ~= nil then
		assert(not (DEBUG_MODE and inst.components.armor.onfinished ~= nil))
		inst.components.armor:SetKeepOnFinished(true)
		inst.components.armor:SetOnFinished(_onbroken)
	elseif inst.components.finiteuses ~= nil then
		assert(not (DEBUG_MODE and inst.components.finiteuses.onfinished ~= nil))
		inst.components.finiteuses:SetOnFinished(_onbroken)
	elseif inst.components.fueled ~= nil then
		assert(not (DEBUG_MODE and inst.components.fueled.depleted ~= nil))
		inst.components.fueled:SetDepletedFn(_onbroken)
	end

	inst:AddComponent("forgerepairable")
	inst.components.forgerepairable:SetRepairMaterial(material)
	inst.components.forgerepairable:SetOnRepaired(onrepaired)
end

--------------------------------------------------------------------------

function MakeWaxablePlant(inst)
    local waxable = inst:AddComponent("waxable")
    waxable:SetWaxfn(WAXED_PLANTS.WaxPlant)
    waxable:SetNeedsSpray()
end

--------------------------------------------------------------------------

local function GiveOrDropItem(item, inventory, pos)
    if inventory ~= nil then
        inventory:GiveItem(item, nil, pos)
    else
        item.Transform:SetPosition(pos:Get())
        item.components.inventoryitem:OnDropped(true)
    end
end

local function MaterialRecycler_OnBuilt(inst, builder) -- Give rewards after consuming ingredients for inventory organanization purposes.
    if inst._recycle_materials_data == nil then
        return
    end

    local pos = builder:GetPosition()

    for reward, data in pairs(inst._recycle_materials_data) do
        local prefab = SpawnPrefab(reward)

        if prefab ~= nil then
            if prefab.components.stackable ~= nil then
                prefab.components.stackable:SetStackSize(data.number)

                GiveOrDropItem(prefab, data.container, pos)
            else
                GiveOrDropItem(prefab, data.container, pos)

                for i = 2, data.number do
                    local addt_prefab = SpawnPrefab(reward)
                    GiveOrDropItem(addt_prefab, data.container, pos)
                end
            end
        end
    end

    inst._recycle_materials_data = nil
end

function MakeCraftingMaterialRecycler(inst, data)
    assert(not (DEBUG_MODE and inst.onPreBuilt ~= nil))
    assert(not (DEBUG_MODE and inst.OnBuiltFn ~= nil))
    assert(not (DEBUG_MODE and inst._recycle_materials_data ~= nil))

    local function OnPreBuilt(inst, builder, materials, recipe)
        inst._recycle_materials_data = {}

        for material, reward in pairs(data) do
            if materials ~= nil and materials[material] ~= nil then
                local total = 0
                local container
        
                for item, amount in pairs(materials[material]) do
                    total = total + amount

                    if container == nil then
                        container = item.components.inventoryitem:GetContainer() -- Also returns inventory component.
                    end
                end
        
                if total > 0 then
                    inst._recycle_materials_data[reward] = {
                        number = total,
                        container = container,
                    }
                end
            end
        end

        if not next(inst._recycle_materials_data) then
            inst._recycle_materials_data = nil
        end
    end

    inst.onPreBuilt = OnPreBuilt
    inst.OnBuiltFn  = MaterialRecycler_OnBuilt
end

--------------------------------------------------------------------------

function IsWithinHermitCrabArea(inst)
	local hermitcrabmanager = TheWorld.components.hermitcrab_relocation_manager
	local house = hermitcrabmanager and hermitcrabmanager:GetPearlsHouse()
	return house ~= nil
		and house.components.pearldecorationscore ~= nil
		and house.components.pearldecorationscore:IsEntityWithin(inst)
end

function MakeHermitCrabAreaListener(inst, callbackfn)
	if callbackfn == nil then
		return
	end

	local updateonspawn
    local function UpdateWithinStatus()
		if updateonspawn then
			inst:RemoveEventCallback("entitywake", UpdateWithinStatus)
			inst:RemoveEventCallback("entitysleep", UpdateWithinStatus)
			updateonspawn = nil
		end
		callbackfn(inst, IsWithinHermitCrabArea(inst))
    end
    inst:ListenForEvent("ms_updatepearldecorationscore_tiles", UpdateWithinStatus, TheWorld)
    inst:ListenForEvent("pearldecorationscore_updatestatus", UpdateWithinStatus, TheWorld)
	inst:ListenForEvent("onbuilt", UpdateWithinStatus)

	if not POPULATING then
		updateonspawn = true
		inst:ListenForEvent("entitywake", UpdateWithinStatus)
		inst:ListenForEvent("entitysleep", UpdateWithinStatus)
	end
end

--------------------------------------------------------------------------

local function fumarole_OnTemperatureDelta(inst, data)
    if not inst:HasTag("broken") then -- because repair and this callback can happen at the same event push
        return
    end
    local target_temp = inst.components.inventoryitemtemperature:GetTargetTemperature()
	local target_delta = target_temp - inst.components.inventoryitem:GetTemperature()
    if target_delta > TUNING.FUMAROLETOOL_HEATING_THRESHOLD and not inst._reheating then
        inst.AnimState:PlayAnimation("broken_reheating_pre")
        inst.AnimState:PushAnimation("broken_reheating_loop")
        inst._reheating = true
    elseif inst._reheating and target_delta <= TUNING.FUMAROLETOOL_HEATING_MINTHRESHOLD then
        inst.AnimState:PlayAnimation("broken_reheating_pst")
        inst.AnimState:PushAnimation("broken", false)
        inst._reheating = nil
    end
end

local function GetFumaroleHeatFn(inst)
    return inst.components.inventoryitem:GetTemperature()
end

local function GetFumaroleToolStatus(inst)
    local temprange = inst.components.fumaroletool:GetTempRange()
    return (temprange == 2 and "LUKEWARM")
        or (temprange == 3 and "WARM")
        or (temprange == 4 and "HOT")
end

local function GetFumaroleDamageMultFn(inst, target)
    local temprange = inst.components.fumaroletool:GetTempRange()
    if target:HasTag("frozen") then
        return TUNING.FUMAROLETOOL_FROZEN_DAMAGE_MULTS[temprange]
    elseif target.components.freezable ~= nil then
        if target.components.freezable:IsFrozen() then
            return TUNING.FUMAROLETOOL_FROZEN_DAMAGE_MULTS[temprange]
        elseif target.components.freezable.coldness > 0 then
            local percent = target.components.freezable:GetFreezePercent()
            return Lerp(1, TUNING.FUMAROLETOOL_FREEZING_DAMAGE_MULTS[temprange], percent)
        end
    end
end

local function fumarole_UpdateTemperatureModifier(inst)
    local heaterpower = math.clamp(inst.components.inventoryitemtemperature and inst.components.inventoryitemtemperature.externalheaterpower or 0, 0, 1)
    inst.components.inventoryitem:SetTemperatureModifier("fumaroletool_mod", easing.linear(heaterpower, TUNING.FUMAROLETOOL_TEMP_MODIFIER, math.abs(TUNING.FUMAROLETOOL_TEMP_MODIFIER), 1))
end

function MakeFumaroleToolPristine(inst)
    inst:AddTag("heatrock")
    --HASHEATER (from heater component) added to pristine state for optimization
    inst:AddTag("HASHEATER")
    --inventoryitemtemperature (from inventoryitem component) added to pristine state for optimization
	inst:AddTag("inventoryitemtemperature")
    inst:AddTag("show_broken_ui")
end

function MakeFumaroleTool(inst, heatonuse, onbroken, onrepaired, onupdatetemperature)
    inst.components.inspectable.getstatus = GetFumaroleToolStatus
    inst.components.inventoryitem:EnableTemperature(true)
    inst.components.inventoryitem:SetTemperatureModifier("fumaroletool_mod", TUNING.FUMAROLETOOL_TEMP_MODIFIER)
    inst.components.inventoryitem:SetMinTemperature(TUNING.FUMAROLETOOL_MINTEMP)
    inst.components.inventoryitem:SetMaxTemperature(TUNING.FUMAROLETOOL_MAXTEMP)
    inst.components.inventoryitemtemperature.inherentinsulation = TUNING.INSULATION_MED_LARGE
    inst:ListenForEvent("temperaturedelta", fumarole_UpdateTemperatureModifier)
    if inst.components.finiteuses ~= nil then
        inst.components.finiteuses:ClearAllConsumptions()
        inst.components.finiteuses:SetIgnoreCombatDurabilityLoss(true)
    end

	local function _onbroken(_, isloading)
        if inst.components.equippable:IsEquipped() then
		    local owner = inst.components.inventoryitem.owner
		    if owner ~= nil and owner.components.inventory ~= nil then
		    	local item = owner.components.inventory:Unequip(inst.components.equippable.equipslot)
		    	if item ~= nil then
		    		owner.components.inventory:GiveItem(item, nil, owner:GetPosition())
		    	end
		    	owner:PushEvent("toolbroke", { tool = inst })
		    end
        end

        if onbroken ~= nil then
			onbroken(inst)
		end

		inst.AnimState:PlayAnimation("broken")
		inst.components.inspectable.nameoverride = "BROKEN_FUMAROLETOOLITEM"
        inst:ListenForEvent("temperaturedelta", fumarole_OnTemperatureDelta)
        if inst.components.floater:IsFloating() then
            inst.components.floater:SwitchToDefaultAnim(true)
        end

        if not isloading then
            if inst.components.finiteuses ~= nil then
		    	inst.components.finiteuses:Use(1)
		    end
		end
	end

	local function _onrepaired(_)
        if onrepaired ~= nil then
			onrepaired(inst)
		end
        if not inst.components.inventoryitem:IsHeld() then
	        inst.AnimState:PlayAnimation("repair")
	        inst.AnimState:PushAnimation("idle_4")
        end
	    inst.components.inspectable.nameoverride = nil
        inst._reheating = nil
        inst:RemoveEventCallback("temperaturedelta", fumarole_OnTemperatureDelta)
	end

    local heater = inst:AddComponent("heater")
    heater.heatfn = GetFumaroleHeatFn
    heater.equippedheatfn = GetFumaroleHeatFn
    heater.carriedheatfn = GetFumaroleHeatFn

    local fumaroletool = inst:AddComponent("fumaroletool")
    fumaroletool:SetOnBroken(_onbroken)
    fumaroletool:SetOnRepaired(_onrepaired)
    fumaroletool:SetHeatOnUse(heatonuse)
    fumaroletool:SetOnUpdateTemperatureRange(onupdatetemperature)

    local damagetypebonus = inst.components.damagetypebonus or inst:AddComponent("damagetypebonus")
    damagetypebonus:AddBonusCallback(GetFumaroleDamageMultFn)
end