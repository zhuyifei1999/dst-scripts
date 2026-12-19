require("util/pool")

local function SpawnLightning(self, x, y, z)
	print(string.format("SpawnLightning %.2f, %.2f", x, z))
	local spark = self.fxpool:Get()
	spark.Transform:SetPosition(x, y, z)
	spark:PlaySoundFx()
end

local function checkground(self, map, x, y, z)
	if not map:IsVisualGroundAtPoint(x, y, z) then
		return false
	end
	local node_index = map:GetNodeIdAtPoint(x, 0, z)
	local nodes = TheWorld.net.components.moonstorms._moonstorm_nodes:value()
	for _, node in pairs(nodes) do
		if node == node_index  then
			return true
		end
	end
end

local function CreateFxPool(self)
	return ClientSleepableEntityPool(
		function()
			local fx = SpawnPrefab("moonstorm_ground_lightning_fx")
			fx.pool = self.fxpool
			return fx
		end,
		nil, --restartfn
		function(fx) fx:RestartFx() end, --getfn
		function(fx) fx:OnRecycleFx() end --recyclefn
	)
end

local MoonstormLightningManager = Class(function(self, inst)
	self.inst = inst

	self.fxpool = CreateFxPool(self)
	self.spark = {per_sec = 5, spawn_rate = 0, checkfn = checkground, spawnfn = SpawnLightning}

	self.sparks_per_sec = 1
	self.sparks_idle_time = 5

	self.sparks_per_sec_mod = 1.0

	self.inst:ListenForEvent("moonstorm_nodes_dirty_relay", function(w,data)
		if TheWorld.net.components.moonstorms._moonstorm_nodes:value() then
			self.inst:StartUpdatingComponent(self)
		else
			self.inst:StopUpdatingComponent(self)
			self.fxpool:Clear()
		end
	end, TheWorld)
end)

local function calcVisibleRadius()
	local percent = (math.clamp(TheCamera:GetDistance(), 30, 100) - 30) / (70)
	local radius = (75 - 30) * percent + 30
	return radius
end

local function calcPerSecMult(min, max)
	local percent = (math.clamp(TheCamera:GetDistance(), 30, 100) - 30) / (70)
	local mult = (1.5 - 1) * percent + 1
	return mult
end

function MoonstormLightningManager:OnUpdate(dt)
	if ThePlayer == nil then return end

	local map = TheWorld.Map
	if map == nil then return end

	local px, py, pz = ThePlayer.Transform:GetWorldPosition()
	local mult = calcPerSecMult()

	local radius = calcVisibleRadius()

	self.spark.spawn_rate = self.spark.spawn_rate + self.spark.per_sec * self.sparks_per_sec_mod * mult * dt
	while self.spark.spawn_rate > 1.0 do
		local dx, dz = radius * UnitRand(), radius * UnitRand()
		local x, y, z = px + dx, py, pz + dz
		if self.spark.checkfn(self, map, x, y, z) then
			self.spark.spawnfn(self, x, y, z)
		end
		self.spark.spawn_rate = self.spark.spawn_rate - 1.0
	end

	if self.sparks_per_sec_mod <= 0.0 then
		self.inst:StopUpdatingComponent(self)
		self.fxpool:Clear()
	end
end
--[[
function MoonstormLightningManager:GetDebugString()
	return nil
end
]]
return MoonstormLightningManager
