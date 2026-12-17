--Track "tick" or update rate of something such as RPC message received.
--Measured in simticks.
--e.g. GetIntervalSimTicks() will return the average number of simticks between each tracked tick/update/packet.

local TickRate = Class(function(self)
	self.ticks = {}
	self.minsamples = 3 --min numdt before we return any interval or rate
	self.maxsamples = 30 --max size of ticks array
	self.resetthreshold = 60 --reset if older than [int] simticks since last tick
	self.dropthreshold = 6 --drop dt >= [int] simticks
	self.numdt = 0
	self.totaldt = 0
	self.avgdt = nil
	self.rate = nil
end)

function TickRate:SetMinSamples(min)
	assert(min > 0)
	self.minsamples = min
end

function TickRate:SetMaxSamples(max)
	assert(max > 1)
	if max < self.maxsamples then
		self:_TruncateSamples(max)
	end
	self.maxsamples = max
end

function TickRate:SetResetThreshold(simticks)
	self.resetthreshold = simticks
end

function TickRate:SetDropThreshold(simticks)
	self.dropthreshold = simticks
	local n = #self.ticks
	if n > 1 then
		self.numdt, self.totaldt = 0
		local t1 = self.ticks[1]
		for i = 2, n do
			local t2 = self.ticks[i]
			local dt = t2 - t1
			if dt < simticks then
				self.numdt = self.numdt + 1
				self.totaldt = self.totaldt + dt
			end
			t1 = t2
		end
	end
end

function TickRate:AddTick()
	local t = GetTick()
	local n = #self.ticks
	if n <= 0 then
		self.ticks[1] = t
	else
		local tlast = self.ticks[n]
		if t > tlast then
			local dt = t - tlast
			if dt >= self.resetthreshold then
				self.ticks[1] = t
				for i = 2, n do
					self.ticks[i] = nil
				end
				self.numdt, self.totaldt = 0, 0
			else
				self.ticks[n + 1] = t
				if dt < self.dropthreshold then
					self.numdt = self.numdt + 1
					self.totaldt = self.totaldt + dt
				end
				self:_TruncateSamples(self.maxsamples)
			end
		end
	end
end

function TickRate:_TruncateSamples(max)
	local n = #self.ticks
	if n > max then
		local numtoremove = n - max
		local t2 = self.ticks[1]
		for i = 1, numtoremove do
			local t1 = t2
			t2 = self.ticks[i + 1]
			local dt = t2 - t1
			if dt < self.dropthreshold then
				self.numdt = self.numdt - 1
				self.totaldt = self.totaldt - dt
				assert(self.numdt >= 0)
			end
			self.ticks[i] = self.ticks[i + numtoremove]
		end
		for i = numtoremove + 1, max do
			self.ticks[i] = self.ticks[i + numtoremove]
		end
		for i = math.max(numtoremove, max) + 1, n do
			self.ticks[i] = nil
		end
	end
end

function TickRate:_CheckReturnValues()
	local n = #self.ticks
	if n > 0 and GetTick() - self.ticks[n] >= self.resetthreshold then
		for i = 1, n do
			self.ticks[i] = nil
		end
		self.numdt, self.totaldt = 0, 0
	end
	return self.numdt >= self.minsamples
end

function TickRate:GetIntervalSimTicks()
	return self:_CheckReturnValues() and self.totaldt / self.numdt or nil
end

function TickRate:GetIntervalSeconds()
	return self:_CheckReturnValues() and self.totaldt / self.numdt * FRAMES or nil
end

function TickRate:GetRate() --ticks/s
	return self:_CheckReturnValues() and 30 * self.numdt / self.totaldt or nil
end

return TickRate
