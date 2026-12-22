require("class")

local DEBUG_MODE = BRANCH == "dev" and rawget(_G, "TheSim") ~= nil

Pool = Class(function(self, createfn, restartfn, getfn, recyclefn, removefn)
	self.pool = {}
	self.createfn = createfn
	self.restartfn = restartfn
	self.getfn = getfn
	self.recyclefn = recyclefn
	self.removefn = removefn

	self.RecycleByObjContext = function(obj) self:Recycle(obj) end
end)

--------------------------------------------------------------------------

local _dbg_make_invalid
local _dbg_make_valid
local _dbg_check_valid

dbg_IsInPool = nil --NOTE: forward declare; this does not check anything in release

if DEBUG_MODE then
	local _recycled_mt =
	{
		__index = function(t, k)
			print("[WARNING] Reading from recycled object.")
			print(debugstack())
		end,
		__newindex = function(t, k, v) assert(false, "Writing to recycled object.") end,
	}

	--Defer changing the meta table in case Recycle was triggered via event handling loop
	local function _dbg_deferred_make_invalid(obj)
		if obj.updatecomponents then
			for cmp in pairs(obj.updatecomponents) do
				if StopUpdatingComponents[cmp] then
					obj._dbg_pending_invalid_in_pool = obj:DoStaticTaskInTime(0, _dbg_deferred_make_invalid)
					return
				end
			end
		end
		obj._dbg_pending_invalid_in_pool = nil
		setmetatable(obj, _recycled_mt)
	end

	_dbg_make_invalid = function(self, obj)
		local mt = getmetatable(obj)
		if self._mt == nil then
			self._mt = mt
		else
			assert(self._mt == mt)
		end
		if EntityScript.is_instance(obj) then
			assert(obj._dbg_pending_invalid_in_pool == nil)
			obj._dbg_pending_invalid_in_pool = obj:DoStaticTaskInTime(0, _dbg_deferred_make_invalid)
		else
			setmetatable(obj, _recycled_mt)
		end
	end

	_dbg_make_valid = function(self, obj)
		if getmetatable(obj) == _recycled_mt then
			setmetatable(obj, self._mt)
		else
			obj._dbg_pending_invalid_in_pool:Cancel() --intentional crash if this doesn't exist
			obj._dbg_pending_invalid_in_pool = nil
		end
	end

	_dbg_check_valid = function(self, obj)
		assert(getmetatable(obj) == self._mt)
	end

	dbg_IsInPool = function(obj)
		return getmetatable(obj) == _recycled_mt
			or (EntityScript.is_instance(obj) and obj._dbg_pending_invalid_in_pool ~= nil)
	end
else
	local function _empty() end
	_dbg_make_invalid = _empty
	_dbg_make_valid = _empty
	_dbg_check_valid = _empty
	dbg_IsInPool = _empty
end

--------------------------------------------------------------------------

function Pool:GetSize()
	return #self.pool
end

function Pool:Get()
	local n = #self.pool
	local obj = self:_GetExistingObj()
	if obj then
		if self.getfn then
			self.getfn(obj)
		end
		_dbg_check_valid(self, obj)
	else
		obj = self:_CreateNewObj()
	end
	if obj then
		self:_RestartObj(obj)
		return obj
	end
end

function Pool:_GetExistingObj()
	local n = #self.pool
	if n > 0 then
		local obj = self.pool[n]
		self.pool[n] = nil
		_dbg_make_valid(self, obj)
		return obj
	end
end

function Pool:_CreateNewObj()
	return self.createfn and self.createfn()
end

function Pool:_RestartObj(obj)
	if self.restartfn then
		self.restartfn(obj)
	end
end

function Pool:Recycle(obj)
	self.pool[#self.pool + 1] = obj
	if self.recyclefn then
		self.recyclefn(obj)
	end
	_dbg_make_invalid(self, obj)
end

function Pool:Clear()
	for i = 1, #self.pool do
		local obj = self.pool[i]
		self.pool[i] = nil
		self:_RemoveObj(obj)
	end
	assert(next(self.pool) == nil)
end

function Pool:_RemoveObj(obj)
	_dbg_make_valid(self, obj)
	if self.removefn then
		self.removefn(obj)
	end
end

--------------------------------------------------------------------------
--Useful for:
-- -server entities
-- -server handles sleep/wake normally based on position

EntityPool = Class(Pool, Pool._ctor)

function EntityPool:_GetExistingObj()
	for n = #self.pool, 1, -1 do
		local obj = self.pool[n]
		self.pool[n] = nil
		_dbg_make_valid(self, obj)
		if obj:IsValid() then
			obj.Transform:SetPosition(0, 0, 0)
			obj.Transform:ClearTransformationHistory()
			obj:ReturnToScene()
			return obj
		end
	end
end

function EntityPool:Recycle(obj)
	obj:RemoveFromScene()
	if obj.Follower then
		obj.Follower:StopFollowing()
	end
	if obj.parent then
		obj.parent:RemoveChild(obj)
	else
		obj.entity:SetParent(nil)
	end
	obj.Transform:SetPosition(99999, 0, 99999) --force offscreen and/or sleep
	if GetDebugEntity() == obj then
		SetDebugEntity(nil)
	end
	Pool.Recycle(self, obj)
end

function EntityPool:_RemoveObj(obj)
	Pool._RemoveObj(self, obj)
	obj:Remove()
end

--------------------------------------------------------------------------
--Useful for:
-- -entities that can also be pooled on clients
-- -fx that shouldn't sleep when live
-- -automatically put them to sleep when going into pool

ClientSleepableEntityPool = Class(EntityPool, EntityPool._ctor)

function ClientSleepableEntityPool:_CreateNewObj()
	local obj = EntityPool._CreateNewObj(self)
	if obj and TheNet:GetIsClient() and obj.ClientSleepable == nil then
		obj.entity:AddClientSleepable()
	end
	return obj
end

function ClientSleepableEntityPool:_RestartObj(obj)
	obj.entity:SetCanSleep(false)
	EntityPool._RestartObj(self, obj)
end

function ClientSleepableEntityPool:Recycle(obj)
	obj.entity:SetCanSleep(true)
	EntityPool.Recycle(self, obj)
end

--------------------------------------------------------------------------

SimpleTablePool = Class(Pool, function(self) Pool._ctor(self) end)

function SimpleTablePool:_CreateNewObj()
	return {}
end

if DEBUG_MODE then
	function SimpleTablePool:_RestartObj(obj)
		assert(next(obj) == nil, "Recycled table is not empty.")
	end
else
	function SimpleTablePool:_RestartObj(obj)
	end
end

function SimpleTablePool:Recycle(obj)
	for k in pairs(tbl) do
		tbl[k] = nil
	end
	Pool.Recycle(self, obj)
end
