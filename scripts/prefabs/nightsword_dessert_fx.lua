local ANIM_SMOKE_TEXTURE = "fx/animsmoke.tex"
local ANIM_FISH_TEXTURE = "fx/animfishfx.tex"

local REVEAL_SHADER = "shaders/vfx_particle_reveal.ksh"

local COLOUR_ENVELOPE_NAME_FISH = "nightsword_dessert_colourenvelope_fish"
local SCALE_ENVELOPE_NAME_FISH = "nightsword_dessert_scaleenvelope_fish"

local COLOUR_ENVELOPE_NAME_SMOKE = "nightsword_dessert_colourenvelope_smoke"
local SCALE_ENVELOPE_NAME_SMOKE = "nightsword_dessert_scaleenvelope_smoke"

local FISH_ANGLE_DEVIATION = 15
local FISH_VELOCITY = 0.25
local FISH_MAX_LIFETIME = 1.25

local SMOKE_MAX_LIFETIME = FISH_MAX_LIFETIME


local assets =
{
    Asset("IMAGE", ANIM_SMOKE_TEXTURE),
    Asset("IMAGE", ANIM_FISH_TEXTURE),
    Asset("SHADER", REVEAL_SHADER),
}

--------------------------------------------------------------------------

local function IntColour(r, g, b, a)
    return { r / 255, g / 255, b / 255, a / 255 }
end

local function InitEnvelope()
    -- SMOKE
    EnvelopeManager:AddColourEnvelope(
        COLOUR_ENVELOPE_NAME_SMOKE,
        {
            { 0.0, IntColour(100, 100, 100,   0) },
            { 0.2, IntColour( 50,  50,  50, 200) },
            { 1.0, IntColour(  0,   0,   0, 100) },
        }
    )

    local smoke_max_scale = 0.1
    EnvelopeManager:AddVector2Envelope(
        SCALE_ENVELOPE_NAME_SMOKE,
        {
            { 0,    { smoke_max_scale, smoke_max_scale } },
            { 1,    { smoke_max_scale * .5, smoke_max_scale * .5 } },
        }
    )


    -- FISH
    EnvelopeManager:AddColourEnvelope(
        COLOUR_ENVELOPE_NAME_FISH,
        {
            { 0.0, IntColour(100,  50,  50,   0) },
            { 0.2, IntColour( 50,  60,  50, 200) },
            { 1.0, IntColour(  0,   0,   0, 100) },
        }
    )
    local fish_max_scale = 0.65
    EnvelopeManager:AddVector2Envelope(
        SCALE_ENVELOPE_NAME_FISH,
        {
            { 0.0, { fish_max_scale * 0.4, fish_max_scale * 0.4 } },
            { 0.2, { fish_max_scale, fish_max_scale } },
            { 1.0, { fish_max_scale * 0.4, fish_max_scale * 0.4 } },
        }
    )

    InitEnvelope = nil
    IntColour = nil
end

--------------------------------------------------------------------------

local function emit_smoke_fn(effect, sphere_emitter, adjust_vec, angle_physics)
    local vy = .02 * UnitRand()
    local lifetime = SMOKE_MAX_LIFETIME * (.9 + math.random() * .1)
    local px, py, pz = sphere_emitter()
    if adjust_vec ~= nil then
        px = px + adjust_vec.x
        py = py + adjust_vec.y
        pz = pz + adjust_vec.z
    end

    local vx = 0.25 * UnitRand() - FISH_VELOCITY * 0.25 * math.cos(angle_physics * DEGREES)
    local vz = 0.25 * UnitRand() - FISH_VELOCITY * 0.25 * math.sin(angle_physics * DEGREES)
    px = px - vx * 1.5 * FISH_MAX_LIFETIME
    pz = pz - vz * 1.5 * FISH_MAX_LIFETIME

    effect:AddRotatingParticle(
        0,
        lifetime,           -- lifetime
        px, py + .5, pz,    -- position
        vx, vy, vz,         -- velocity
        math.random() * 360,-- angle
        UnitRand() * 2      -- angle velocity
    )
end

local function emit_fish_fn(effect, sphere_emitter, adjust_vec, angle_fish, angle_physics, flip_vertically)
    local vy = .05 * UnitRand()
    local lifetime = FISH_MAX_LIFETIME * (0.7 + math.random() * .3)
    local px, py, pz = sphere_emitter()
    if adjust_vec ~= nil then
        px = px + adjust_vec.x
        py = py + adjust_vec.y
        pz = pz + adjust_vec.z
    end

    local vx = FISH_VELOCITY * math.cos(angle_physics * DEGREES)
    local vz = FISH_VELOCITY * math.sin(angle_physics * DEGREES)
    px = px - vx * 1.5 * FISH_MAX_LIFETIME
    pz = pz - vz * 1.5 * FISH_MAX_LIFETIME

    -- NOTES(JBK): VFXEffect does not support flipping UVs so we will use the unused part of the atlas to flip the texture manually and make it UV segmented.
    local uv_offset = (flip_vertically and 1 or 0) / 2

    effect:AddRotatingParticleUV(
        1,
        lifetime,        -- lifetime
        px, py + .4, pz, -- position
        vx, vy, vz,      -- velocity
        angle_fish,      -- angle
        0,               -- angle velocity
        uv_offset, 0     -- UV offset
    )
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddNetwork()

    inst:AddTag("FX")

    inst.entity:SetPristine()

    inst.persists = false

    --Dedicated server does not need to spawn local particle fx
    if TheNet:IsDedicated() then
        return inst
    elseif InitEnvelope ~= nil then
        InitEnvelope()
    end

    local effect = inst.entity:AddVFXEffect()
    effect:InitEmitters(2)

    -- SMOKE
    effect:SetRenderResources(0, ANIM_SMOKE_TEXTURE, REVEAL_SHADER)
    effect:SetMaxNumParticles(0, 32)
    effect:SetRotationStatus(0, true)
    effect:SetMaxLifetime(0, SMOKE_MAX_LIFETIME)
    effect:SetColourEnvelope(0, COLOUR_ENVELOPE_NAME_SMOKE)
    effect:SetScaleEnvelope(0, SCALE_ENVELOPE_NAME_SMOKE)
    effect:SetBlendMode(0, BLENDMODE.AlphaBlended)
    effect:SetSortOrder(0, 0)
    effect:SetSortOffset(0, 0)
    effect:SetRadius(0, 3) --only needed on a single emitter
    effect:SetDragCoefficient(0, .1)

    -- FISH
    effect:SetRenderResources(1, ANIM_FISH_TEXTURE, REVEAL_SHADER)
    effect:SetMaxNumParticles(1, 8)
    effect:SetRotationStatus(1, true)
    effect:SetUVFrameSize(1, 1/2, 1)
    effect:SetMaxLifetime(1, FISH_MAX_LIFETIME)
    effect:SetColourEnvelope(1, COLOUR_ENVELOPE_NAME_FISH)
    effect:SetScaleEnvelope(1, SCALE_ENVELOPE_NAME_FISH)
    effect:SetBlendMode(1, BLENDMODE.AlphaBlended)
    effect:SetSortOrder(1, 0)
    effect:SetSortOffset(1, 0)
    effect:SetDragCoefficient(1, 0.1)

    -----------------------------------------------------

    local tick_time = TheSim:GetTickTime()

    local burst_state = 0

    local smoke_sphere_emitter = CreateSphereEmitter(.2)
    local fish_sphere_emitter = CreateSphereEmitter(.5)

    EmitterManager:AddEmitter(inst, nil, function()
        local parent = inst.entity:GetParent()
        if parent ~= nil then
            local mount = parent.components.rider ~= nil and parent.components.rider:GetMount() or nil
            if mount == nil then
                local attack_playing = parent.AnimState:IsCurrentAnimation("atk")
                local anim_time = parent.AnimState:GetCurrentAnimationTime()


                if attack_playing then
                    if anim_time > 0.13 and burst_state == 0 then
                        burst_state = 1 --do burst
                    end
                else
                    burst_state = 0 --wait for atk anim
                end

                if burst_state == 1 then
                    burst_state = 2 --wait for new atk
                    local num_to_emit_smoke = 10
                    local num_to_emit_fish = 1

                    local fdir = parent.AnimState:GetCurrentFacing()
                    
                    local adjust_vec = nil
                    local angle_fish = nil
                    local flip_vertically = false
                    if fdir == 0 then
                        angle_fish = 270
                    elseif fdir == 1 then
                        angle_fish = 0
                        adjust_vec = TheCamera:GetRightVec() * NIGHTSWORD_FX_OFFSETS.RIGHT - TheCamera:GetDownVec() * NIGHTSWORD_FX_OFFSETS.DOWN
                    elseif fdir == 2 then
                        angle_fish = 90
                        flip_vertically = true
                    elseif fdir == 3 then
                        angle_fish = 180
                        adjust_vec = TheCamera:GetDownVec() * NIGHTSWORD_FX_OFFSETS.RIGHT
                    end

                    if angle_fish ~= nil then
                        local angle_deviation = FISH_ANGLE_DEVIATION * UnitRand()
                        angle_fish = angle_fish + angle_deviation
                        local angle_camera = TheCamera:GetHeadingTarget() - 270 -- Rotated to world axis.
                        local angle_physics = angle_fish + angle_camera + 90 -- Physics and art are rotated 90 degrees.
                        while num_to_emit_smoke > 0 do
                            emit_smoke_fn(effect, smoke_sphere_emitter, adjust_vec, angle_physics)
                            num_to_emit_smoke = num_to_emit_smoke - 1
                        end

                        while num_to_emit_fish > 0 do
                            emit_fish_fn(effect, fish_sphere_emitter, adjust_vec, angle_fish, angle_physics, flip_vertically)
                            num_to_emit_fish = num_to_emit_fish - 1
                        end
                    else
                        print("Error: Unexpected facing angle for nightsword_dessert_fx.", fdir)
                    end
                end
            end
        end
    end)

    return inst
end

return Prefab("nightsword_dessert_fx", fn, assets)
