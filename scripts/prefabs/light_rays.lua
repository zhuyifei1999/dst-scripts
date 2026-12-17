local assets =
{
    Asset("ANIM", "anim/lightrays.zip"),
}

local function RefreshLightRays(inst)
    local rays = {1,2,3,4,5,6,7,8,9,10,11}
    for i = 1, #rays do
        inst.AnimState:Hide("lightray"..i)
    end

    for i = 1, math.random(2, 3) do
        local selection = math.random(1, #rays)
        inst.AnimState:Show("lightray"..rays[selection])
        table.remove(rays, selection)
    end
end

local function UpdateIntensity(inst)
    local inc = 0.5 / (5 * 30)

    if inst.intensity < inst.intensity_target then
        inst.intensity = math.min(inst.intensity + inc, inst.intensity_target)
    elseif inst.intensity > inst.intensity_target then
        inst.intensity = math.max(inst.intensity - inc, inst.intensity_target)
    end

    if inst.intensity == inst.intensity_target then
        inst:RemoveComponent("updatelooper")
    end
end

local function SetIntensityTarget(inst, intensitytarget)
    inst.intensity_target = intensitytarget
    if inst.intensity_target ~= inst.intensity and inst.components.updatelooper == nil then
        inst:AddComponent("updatelooper")
        inst.components.updatelooper:AddOnUpdateFn(UpdateIntensity)
    end
end

local function OnPhase(inst, phase)
    -- because TheWorld.state.isfullmoon hasn't updated yet from the watcher.
    local isfullmoon = phase == "night" and TheWorld.state.moonphase == "full"
    SetIntensityTarget(inst,
        (phase == "day" or isfullmoon) and 1 or
        (phase == "dusk") and 0.3 or
        0
    )
end

local function ServerOnPhase(inst, phase)
    -- state.isfullmoon is previous fullmoon state
    if phase == "day" and not TheWorld.state.isfullmoon then
        RefreshLightRays(inst)
    end
end

local function OnEntityWake(inst)
    inst:WatchWorldState("phase", ServerOnPhase)
    ServerOnPhase(inst, TheWorld.state.phase)
    if not TheNet:IsDedicated() then
        inst:WatchWorldState("phase", OnPhase)
        OnPhase(inst, TheWorld.state.phase)
    end
end

local function OnEntitySleep(inst)
    inst:StopWatchingWorldState("phase", ServerOnPhase)
    if not TheNet:IsDedicated() then
        inst:StopWatchingWorldState("phase", OnPhase)
    end
end

local function getintensity(inst)
    return inst.intensity or 1
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddNetwork()

    inst.Transform:SetEightFaced()
    inst.Transform:SetRotation(45)

    inst.AnimState:SetBank("lightrays")
    inst.AnimState:SetBuild("lightrays")
    inst.AnimState:PlayAnimation("idle_loop", true)

    inst:AddTag("ignorewalkableplatforms")
    inst:AddTag("NOBLOCK")
    inst:AddTag("NOCLICK")

    inst.intensity = 1
    inst.intensity_target = 1

    if not TheNet:IsDedicated() then
        -- forest host handles a little above in entity wake
        if not TheWorld.ismastersim then
            inst:WatchWorldState("phase", OnPhase)
            OnPhase(inst, TheWorld.state.phase)
        end

        inst:AddComponent("distancefade")
        inst.components.distancefade:Setup(15, 25)
        inst.components.distancefade:SetExtraFn(getintensity)
    end

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst.OnEntityWake = OnEntityWake
    inst.OnEntitySleep = OnEntitySleep
    RefreshLightRays(inst)
    inst.persists = false

    return inst
end

return Prefab("lightrays_canopy", fn, assets)
