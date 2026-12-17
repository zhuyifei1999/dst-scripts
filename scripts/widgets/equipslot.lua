local ItemSlot = require "widgets/itemslot"

local EquipSlot = Class(ItemSlot, function(self, equipslot, atlas, bgim, owner)
    ItemSlot._ctor(self, atlas, bgim, owner)
    self.owner = owner
    self.equipslot = equipslot
    self.highlight = false

    self.inst:ListenForEvent("newactiveitem", function(owner, data)
		if not (owner.components.playeractionpicker and owner.components.playeractionpicker:IsBlockingAllActions()) then
			local equippable = data.item and data.item.replica.equippable
			if equippable and equippable:EquipSlot() == equipslot and not equippable:IsRestricted(owner) then
				self:LockHighlight()
			else
				self:UnlockHighlight()
			end
        end
    end, owner)

	self.inst:ListenForEvent("blockallactions", function(owner, blocking)
		if blocking then
			self:UnlockHighlight()
		else
			local inventory = owner.replica.inventory
			local item = inventory and inventory:GetActiveItem()
			local equippable = item and item.replica.equippable
			if equippable and equippable:EquipSlot() == equipslot and not equippable:IsRestricted(owner) then
				self:LockHighlight()
			end
		end
	end, owner)

	self:SetOnTileChangedFn(function(self, tile)
		if tile ~= nil then
			tile:SetIsEquip(true)
		end
	end)
end)

function EquipSlot:Click()
    self:OnControl(CONTROL_ACCEPT, true)
end

function EquipSlot:OnControl(control, down)
	if self.tile ~= nil then
		self.tile:UpdateTooltip()
	end

	local isblockingallactions = self.owner ~= nil and self.owner.components.playeractionpicker ~= nil and self.owner.components.playeractionpicker:IsBlockingAllActions()

    if down then
        local inventory = self.owner.replica.inventory
        if control == CONTROL_ACCEPT then
            local active_item = inventory:GetActiveItem()
            if active_item ~= nil then
				local equippable = active_item.replica.equippable
				if equippable and
					self.equipslot == equippable:EquipSlot() and
					not equippable:IsRestricted(self.owner)
				then
					if isblockingallactions then
						TheFocalPoint.SoundEmitter:PlaySound("dontstarve/HUD/click_negative")
					elseif self.tile and self.tile.item then
						equippable = self.tile.item.replica.equippable
						if not (equippable and self.tile.item.replica.equippable:ShouldPreventUnequipping()) then
                            inventory:SwapEquipWithActiveItem()
                        end
                    else
                        inventory:EquipActiveItem()
                    end
                end
            elseif self.tile ~= nil and self.tile.item ~= nil and self.owner.replica.inventory:GetNumSlots() > 0 then
				local equippable = self.tile.item.replica.equippable
				if not (equippable and equippable:ShouldPreventUnequipping()) then
					if isblockingallactions then
						TheFocalPoint.SoundEmitter:PlaySound("dontstarve/HUD/click_negative")
					else
						inventory:TakeActiveItemFromEquipSlot(self.equipslot)
					end
                end
            end
            return true
        elseif control == CONTROL_SECONDARY and
			self.tile and self.tile.item
		then
			if TheInput:IsControlPressed(CONTROL_FORCE_TRADE) then
				local equippable = self.tile.item.replica.equippable
				if not (equippable and equippable:ShouldPreventUnequipping()) then
					if isblockingallactions then
						TheFocalPoint.SoundEmitter:PlaySound("dontstarve/HUD/click_negative")
					else
						inventory:DropItemFromInvTile(self.tile.item, TheInput:IsControlPressed(CONTROL_FORCE_STACK))
					end
				end
			else
				inventory:UseItemFromInvTile(self.tile.item)
			end
            return true
        end
    end
end

return EquipSlot