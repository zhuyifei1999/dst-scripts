require("util/pool")

local _fxpool
local _numinstances = 0
local _clearpooltask

local function _fxpool_createfn()
	local fx = CreateEntity()

	fx:AddTag("FX")
	fx:AddTag("NOBLOCK")
	fx:AddTag("ignorewalkableplatforms")
	--[[Non-networked entity]]
	--fx.entity:SetCanSleep(false) --uses ClientSleepableEntityPool
	fx.persists = false

	fx.entity:AddTransform()
	fx.entity:AddAnimState()

	fx.AnimState:SetBank("boat_water_fx")
	fx.AnimState:SetBuild("boat_water_fx2")
	fx.AnimState:SetSortOrder(ANIM_SORT_ORDER_BELOW_GROUND.BOAT_TRAIL)
	fx.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
	fx.AnimState:SetLayer(LAYER_BELOW_GROUND)
	fx.AnimState:SetOceanBlendParams(TUNING.OCEAN_SHADER.EFFECT_TINT_AMOUNT)

	fx:AddComponent("boattrailmover")

	fx:ListenForEvent("animover", _fxpool.RecycleByObjContext)

	return fx
end

local function _fxpool_recyclefn(fx)
	fx.components.boattrailmover:Stop()
end

local function _fxpool_clear()
	_clearpooltask = nil
	_fxpool:Clear()
end

local function RegisterInstance(cmp)
	if _clearpooltask then
		_clearpooltask:Cancel()
		_clearpooltask = nil
	elseif _fxpool == nil then
		_fxpool = ClientSleepableEntityPool(
			_fxpool_createfn,
			nil, --restartfn
			nil, --getfn
			_fxpool_recyclefn
		)
	end
	_numinstances = _numinstances + 1
end

local function UnregisterInstance(cmp)
	if not cmp._already_unregistered then
		cmp._already_unregistered = true
		assert(_numinstances > 0)
		_numinstances = _numinstances - 1

		if _numinstances <= 0 and _clearpooltask == nil then
			_clearpooltask = TheWorld:DoTaskInTime(60, _fxpool_clear)
		end
	end
end

local BoatTrail = Class(function(self, inst)
    self.inst = inst

    self.anim_idx = 0 -- zero based index
    self.effect_spawn_rate = 1
    self.radius = 3
    self.scale_x = 1
    self.scale_y = 1
    self.scale_z = 1

	RegisterInstance(self)
end)

BoatTrail.OnRemoveFromEntity = UnregisterInstance
BoatTrail.OnRemoveEntity = UnregisterInstance

function BoatTrail:OnEntitySleep()
    self.inst:StopUpdatingComponent(self)
end

function BoatTrail:OnEntityWake()
    local x, y, z = self.inst.Transform:GetWorldPosition()
    self.total_distance_traveled = 0
    self.last_x = x
    self.last_z = z
    self.inst:StartUpdatingComponent(self)
end

local ANIMS = { "idle_loop_1", "idle_loop_2", "idle_loop_3" }
function BoatTrail:SpawnEffectPrefab(x, y, z, dir_x, dir_z)
	local fx = _fxpool:Get()

    fx.Transform:SetPosition(x - dir_x * self.radius, y, z - dir_z * self.radius)
    fx.Transform:SetScale(self.scale_x, self.scale_y, self.scale_z)

    self.anim_idx = (self.anim_idx + (math.random() > 0.5 and 1 or -1)) % #ANIMS
    fx.AnimState:PlayAnimation(ANIMS[self.anim_idx + 1])

	fx.components.boattrailmover:Setup(dir_x, dir_z, 0.5, -0.125)
end

function BoatTrail:OnUpdate(dt)
    local x, y, z = self.inst.Transform:GetWorldPosition()

    if not self.total_distance_traveled then
        self.last_x, self.last_z = x, z
        self.total_distance_traveled = 0
        return
    end

    local nx, nz, distance_traveled = VecUtil_NormalAndLength(x - self.last_x, z - self.last_z)

    local total_distance_traveled = self.total_distance_traveled + math.min(self.effect_spawn_rate, distance_traveled)

    if total_distance_traveled > self.effect_spawn_rate then
        self:SpawnEffectPrefab(x, y, z, nx, nz)
        total_distance_traveled = total_distance_traveled - self.effect_spawn_rate
    end

    self.total_distance_traveled = total_distance_traveled
    self.last_x = x
    self.last_z = z
    self.last_dir_x = nx
    self.last_dir_z = nz
end

return BoatTrail
