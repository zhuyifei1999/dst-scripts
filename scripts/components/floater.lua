require("util/pool")

local function OnLandedServer(inst)
    inst.components.floater:OnLandedServer()
end

local function OnNoLongerLandedServer(inst)
    inst.components.floater:OnNoLongerLandedServer()
end

local function OnLandedDirty(inst)
    local self = inst.components.floater
    if self._is_landed:value() then
        self:OnLandedClient()
    else
        self:OnNoLongerLandedClient()
    end
end

local function OnErodeTimeDirty(inst)
    local self = inst.components.floater
	self._eroding = true
    local erode_time = self._erode_time:value()
    if self.front_fx ~= nil then
        ErodeAway(self.front_fx, erode_time)
    end
    if self.back_fx ~= nil then
        ErodeAway(self.back_fx, erode_time)
    end
end

local Floater = Class(function(self, inst)
    self.inst = inst

    self.ismastersim = TheNet:GetIsMasterSimulation()
    if self.ismastersim then
        self.inst:ListenForEvent("on_landed", OnLandedServer)
        self.inst:ListenForEvent("on_no_longer_landed", OnNoLongerLandedServer)
    end

    if not TheNet:IsDedicated() then
        self.inst:ListenForEvent("landeddirty", OnLandedDirty)
        self.inst:ListenForEvent("erodetimedirty", OnErodeTimeDirty)
    end

    self.size = "small"
    self.vert_offset = nil
    self.xscale = 1.0
    self.yscale = 1.0
    self.zscale = 1.0
    self.do_bank_swap = false
    self.float_index = 1
    self.swap_data = nil
    self.showing_effect = false
    self.bob_percent = 1
    self.splash = true

    self._is_landed = net_bool(inst.GUID, "floater._is_landed", "landeddirty")
    self._erode_time = net_float(inst.GUID, "floater._erode_time", "erodetimedirty")
end)

function Floater:OnRemoveEntity()
    if self.ismastersim then
        self:OnNoLongerLandedServer()
    end
	if not self._eroding then
		self:RecycleFloatFx()
	end
end

function Floater:SetIsObstacle()
	self.is_obstable = true
    self.splash = false
    self.bob_percent = 0
    if self.ismastersim then
        self.inst:RemoveEventCallback("on_landed", OnLandedServer)
        self.inst:RemoveEventCallback("on_no_longer_landed", OnNoLongerLandedServer)
    end
end

--small/med/large
function Floater:SetSize(size)
	self.size = size
end

function Floater:SetVerticalOffset(offset)
    self.vert_offset = offset
    if self.vert_offset ~= nil then
        if self.front_fx ~= nil then
            self.front_fx.Transform:SetPosition(0, self.vert_offset, 0)
        end
        if self.back_fx ~= nil then
            self.back_fx.Transform:SetPosition(0, self.vert_offset, 0)
        end
    end
end

function Floater:SetScale(scale)
    if scale ~= nil then
        if type(scale) == "table" then
            self.xscale = scale[1]
            self.yscale = scale[2]
            self.zscale = scale[3]
        else
            self.xscale = scale
            self.yscale = scale
            self.zscale = scale
        end

        if self.front_fx ~= nil then
            self.front_fx.Transform:SetScale(self.xscale, self.yscale, self.zscale)
        end
        if self.back_fx ~= nil then
            self.back_fx.Transform:SetScale(self.xscale, self.yscale, self.zscale)
        end
    end
end

function Floater:SetBankSwapOnFloat(should_bank_swap, float_index, swap_data)
    self.do_bank_swap = should_bank_swap
    self.float_index = float_index or 1
    self.swap_data = swap_data
end

function Floater:SetSwapData(swap_data)
    self.swap_data = swap_data
end

function Floater:ShouldShowEffect()
	local x, y, z = self.inst.Transform:GetWorldPosition()
    return TheWorld.Map:IsOceanAtPoint(x, 0, z, nil)
end

function Floater:AttachEffect(effect)
    effect.entity:SetParent(self.inst.entity)
    effect.Transform:SetPosition(0, self.vert_offset or 0, 0)
    effect.Transform:SetScale(self.xscale, self.yscale, self.zscale)
end

function Floater:IsFloating()
    return self.showing_effect
end

function Floater:SwitchToFloatAnim()
    if self.do_bank_swap then
        if self.float_index < 0 then
            self.inst.AnimState:SetBankAndPlayAnimation("floating_item", "left")
        else
            self.inst.AnimState:SetBankAndPlayAnimation("floating_item", "right")
        end
		self.inst.AnimState:SetFrame(math.abs(self.float_index))
        self.inst.AnimState:Pause()

        if self.swap_data ~= nil then
            local symbol = self.swap_data.sym_name or self.swap_data.sym_build
            local skin_build = self.inst:GetSkinBuild()
            if skin_build ~= nil then
                self.inst.AnimState:OverrideItemSkinSymbol("swap_spear", skin_build, symbol, self.inst.GUID, self.swap_data.sym_build)
            else
                self.inst.AnimState:OverrideSymbol("swap_spear", self.swap_data.sym_build, symbol)
            end
        end
    end
end


function Floater:OnLandedServer()
    if not self.showing_effect and self:ShouldShowEffect() then
        -- If something lands in a place where the water effect should be shown, and it has an inventory component,
        -- update the inventory component to represent the associated wetness.
        -- Don't apply the wetness to something held by someone, though.
        local hotsplash
        if self.inst.components.inventoryitem ~= nil and not self.inst.components.inventoryitem:IsHeld() then
			if not self.inst:HasTag("likewateroffducksback") then
                self.inst.components.inventoryitem:MakeMoistureAtLeast(TUNING.OCEAN_WETNESS)
            end
            local oldtemperature = self.inst.components.inventoryitem:GetTemperaturePercent()
            self.inst.components.inventoryitem:SetTemperaturePercentAtMost(TUNING.OCEAN_TEMPERATURE_PENALTY_PERCENT)
            local newtemperature = self.inst.components.inventoryitem:GetTemperaturePercent()
            if oldtemperature ~= nil and newtemperature ~= nil
                and oldtemperature - newtemperature > TUNING.FLOATER_HOT_SIZZLE_THRESHOLD then
                hotsplash = true
            end
        end

        if self.splash and not self.inst:IsAsleep() then
            if (not self.inst.components.inventoryitem or not self.inst.components.inventoryitem:IsHeld()) then
                local splash = SpawnPrefab(hotsplash and "hot_splash" or "splash")
                splash.Transform:SetPosition(self.inst.Transform:GetWorldPosition())
            end
        end

        self.inst:PushEvent("floater_startfloating")
        self._is_landed:set(true)
        self.showing_effect = true

        self:SwitchToFloatAnim()
    end
end

function Floater:OnLandedClient()
    self.showing_effect = true
    if self.front_fx == nil then
		self.front_fx = Floater.sSpawnPooledFloatFxFront()
        self:AttachEffect(self.front_fx)
        self.front_fx.AnimState:PlayAnimation("idle_front_" .. self.size, true)
    end

    if self.back_fx == nil then
		self.back_fx = Floater.sSpawnPooledFloatFxBack()
        self:AttachEffect(self.back_fx)
        self.back_fx.AnimState:PlayAnimation("idle_back_" .. self.size, true)
    end

    self.inst.AnimState:SetFloatParams(-0.05, 1.0, self.bob_percent)

end

function Floater:SwitchToDefaultAnim(force_switch)
    if self.do_bank_swap or force_switch then
        local bank = self.swap_data ~= nil and self.swap_data.bank or self.inst.prefab
        local anim = self.swap_data ~= nil and self.swap_data.anim or "idle"
        self.inst.AnimState:SetBankAndPlayAnimation(bank, anim)

        if self.swap_data ~= nil then
            self.inst.AnimState:ClearOverrideSymbol("swap_spear")
        end
    end
end

function Floater:Erode(erode_time)
    if self.ismastersim and self.showing_effect then
        self._erode_time:set(erode_time)
    end
end

function Floater:OnNoLongerLandedServer()
    if self.showing_effect then
        self.inst:PushEvent("floater_stopfloating")
        self._is_landed:set(false)
        self.showing_effect = false

        self:SwitchToDefaultAnim()
    end
end

function Floater:OnNoLongerLandedClient()
    self.showing_effect = false
    self.inst.AnimState:SetFloatParams(0.0, 0.0, 0.0)

	if not self._eroding then
		self:RecycleFloatFx()
	else
		if self.front_fx then
			if self.front_fx:IsValid() then
				self.front_fx:Remove()
			end
			self.front_fx = nil
		end
		if self.back_fx then
			if self.back_fx:IsValid() then
				self.back_fx:Remove()
			end
			self.back_fx = nil
		end
	end
end

function Floater:RecycleFloatFx()
	if self.front_fx then
		if self.front_fx:IsValid() then
			Floater.sRecycleFloatFx(self.front_fx)
		end
		self.front_fx = nil
	end
	if self.back_fx then
		if self.back_fx:IsValid() then
			Floater.sRecycleFloatFx(self.back_fx)
		end
		self.back_fx = nil
	end
end

--------------------------------------------------------------------------
--Using EntityPool instead of ClientSleepableEntityPool.
--Server FX should sleep when pooled or off-screen.
--Client FX should sleep when pooled.

local _frontpool, _backpool

local function _create_floatfxfront()
	local fx = SpawnPrefab("float_fx_front")
	if TheNet:GetIsClient() then
		fx.entity:AddClientSleepable() --need to sleep when pooled
	end
	return fx
end

local function _create_floatfxback()
	local fx = SpawnPrefab("float_fx_back")
	if TheNet:GetIsClient() then
		fx.entity:AddClientSleepable() --need to sleep when pooled
	end
	return fx
end

local function _floatfx_getfn(fx)
	fx.Transform:SetScale(1, 1, 1)
end

Floater.sSpawnPooledFloatFxFront = function()
	if _frontpool == nil then
		_frontpool = EntityPool(
			_create_floatfxfront,
			nil, --restartfn
			_floatfx_getfn
		)
	end
	return _frontpool:Get()
end

Floater.sSpawnPooledFloatFxBack = function()
	if _backpool == nil then
		_backpool = EntityPool(
			_create_floatfxback,
			nil, --restartfn
			_floatfx_getfn
		)
	end
	return _backpool:Get()
end

Floater.sRecycleFloatFx = function(fx)
	if fx.prefab == "float_fx_front" then
		_frontpool:Recycle(fx)
	elseif fx.prefab == "float_fx_back" then
		_backpool:Recycle(fx)
	else
		assert(BRANCH ~= "dev")
		fx:Remove()
	end
end

--------------------------------------------------------------------------

return Floater
