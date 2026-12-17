local easing = require("easing")

local function LaunchFish(inst, fish)
    if fish.components.oceanfishable then
        fish = fish.components.oceanfishable:MakeProjectile()
        -- similar logic to oceanfishingrod:_LaunchFishProjectile (why is it handled THERE?)
        local x, y, z = inst.Transform:GetWorldPosition()
        local targetpos = Vector3(x + math.random() * 5 - 2.5, y, z + math.random() * 5 - 2.5)
        fish.Transform:SetPosition(inst.Transform:GetWorldPosition())
	    fish:ForceFacePoint(targetpos:Get())

        fish.components.complexprojectile:SetHorizontalSpeed(12)
        fish.components.complexprojectile:SetGravity(-30)
        fish.components.complexprojectile:SetLaunchOffset(Vector3(0, 0.5, 0))
        fish.components.complexprojectile:SetTargetOffset(Vector3(0, 0.2, 0))
        fish.components.complexprojectile:Launch(targetpos, fish)
    end
end

local function LaunchBottle(inst, bottle)
    if bottle.components.complexprojectile then
        local x, y, z = inst.Transform:GetWorldPosition()
        local targetpos = Vector3(x + math.random() * 5 - 2.5, y, z + math.random() * 5 - 2.5)
        bottle.Transform:SetPosition(inst.Transform:GetWorldPosition())
	    bottle:ForceFacePoint(targetpos:Get())
        bottle.components.complexprojectile:Launch(targetpos, bottle)
        bottle.dropbottleonhit = true
    end
end

local function MakeWhirlpoolScroll(inst, item)
    item:MakeWhirlpoolScroll()
end

local function LaunchSquid(inst, squid)
    -- TODO launch ink blots
    squid:PushEventImmediate("knockback",
    {
        knocker = inst,
        radius = math.huge,
    })
end

local function LaunchExtraKelp(inst, kelp)
    inst.components.lootdropper:SpawnLootPrefab("kelp")
end

local loot_data =
{
    -- TODO respect world settings

    ["mapscroll_sharkboi"]          = { symbol = "swap_mapscroll_sharkboi", spawnfn = MakeWhirlpoolScroll, },

    ["oceanfishableflotsam_water"]  = { symbol = "swap_oceanfishableflotsam", spawnfn = LaunchFish, },

    ["oceanfish_small_1"]           = { symbol = "swap_oceanfish_small_1", spawnfn = LaunchFish, },
    ["oceanfish_small_2"]           = { symbol = "swap_oceanfish_small_2", spawnfn = LaunchFish, },
    ["oceanfish_small_3"]           = { symbol = "swap_oceanfish_small_3", spawnfn = LaunchFish, },
    ["oceanfish_small_4"]           = { symbol = "swap_oceanfish_small_4", spawnfn = LaunchFish, },

    ["oceanfish_medium_1"]          = { symbol = "swap_oceanfish_med_1", spawnfn = LaunchFish, },
    ["oceanfish_medium_2"]          = { symbol = "swap_oceanfish_med_2", spawnfn = LaunchFish, },
    ["oceanfish_medium_4"]          = { symbol = "swap_oceanfish_med_4", spawnfn = LaunchFish, },
    ["oceanfish_medium_8"]          = { symbol = "swap_oceanfish_med_8", spawnfn = LaunchFish, },

    ["messagebottle_throwable"]     = { symbol = "swap_messagebottle", spawnfn = LaunchBottle, },

    ["spoiled_fish"]                = { symbol = "swap_spoiled_fish", },
    ["spoiled_fish_small"]          = { symbol = "swap_spoiled_fish_small", },
    ["bullkelp_root"]               = { symbol = "swap_bullkelp_root", spawnfn = LaunchExtraKelp, },
    ["waterplant_planter"]          = { symbol = "swap_waterplant_planter", },
    ["dug_trap_starfish"]           = { symbol = "swap_dug_trap_starfish", },
    ["driftwood_log"]               = { symbol = "swap_driftwood_log", },
    ["squid"]                       = { symbol = "swap_squid", spawnfn = LaunchSquid, },
    ["palmcone_seed"]               = { symbol = "swap_palmcone_seed", },
}

local function GetFishWeight()
    if TUNING.SCHOOL_SPAWNER_FISH_OCEAN_PERCENT == 1.1 then -- this means fish are disabled
        return 0
    end
    return 1
end
local weighted_loot =
{
    oceanfish_small_1               = GetFishWeight,
    oceanfish_small_2               = GetFishWeight,
    oceanfish_small_3               = GetFishWeight,
    oceanfish_small_4               = GetFishWeight,
    oceanfish_medium_1              = GetFishWeight,
    oceanfish_medium_2              = GetFishWeight,
    oceanfish_medium_4              = GetFishWeight,
    oceanfish_medium_8              = GetFishWeight,
    oceanfishableflotsam_water      = 1,
    messagebottle_throwable         = 0.75,
    spoiled_fish                    = 2.5,
    spoiled_fish_small              = 2.5,
    bullkelp_root                   = 0.5,
    waterplant_planter              = 0.35,
    dug_trap_starfish               = 0.25,
    driftwood_log                   = 2.5,
    squid = function()
        return (TUNING.SQUID_MIN_COUNT == 0) and 0 or 0.75
    end,

    palmcone_seed           = function(inst)
        local x, y, z = inst.Transform:GetWorldPosition()
        if x == 0 and y == 0 and z == 0 then -- we're not positioned : )
            return 0
        end

        local piratespawner = TheWorld.components.piratespawner
        if piratespawner and piratespawner.queen then
            local disttoisland = piratespawner.queen:GetDistanceSqToPoint(x, y, z)
            local maxweight = 2.5 -- this is at absolute closest, but that won't ever rlly happen
            local minweight = 0
            local islandradius = TUNING.PIRATESPAWNER.OUTTER.MAX * TUNING.PIRATESPAWNER.OUTTER.MAX
            return math.max(0, easing.linear(disttoisland, maxweight, minweight - maxweight, islandradius))
        end

        return 0
    end,
}

local function RollForLoot(inst) -- like weighted_random_choice, but with inst and supporting function on weights
    local copiedchoices = {}
    local totalweight = 0
    for choice, weight in pairs(weighted_loot) do
        weight = FunctionOrValue(weight, inst)
        totalweight = totalweight + weight
        copiedchoices[choice] = weight
    end

    local threshold = math.random() * totalweight

    local last_choice
    for choice, weight in pairs(copiedchoices) do
        threshold = threshold - weight
        if threshold <= 0 then return choice end
        last_choice = choice
    end

    return last_choice
end

local function GetLootData(name)
    return loot_data[name]
end

return
{
    GetLootData = GetLootData,
    RollForLoot = RollForLoot,

    loot_data = loot_data,
    weighted_loot = weighted_loot,
}