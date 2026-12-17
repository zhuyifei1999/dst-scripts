local Widget = require "widgets/widget"
local Image = require "widgets/image"
local Text = require "widgets/text"
local TEMPLATES = require "widgets/redux/templates"

require("characterutil")
require("stringutil")

-- Used in the lobby screen and in the shop
-- Displays a character's details, including playing stats like health
local function BuildCharacterDetailsWidget(char)
	local root = Widget("char_root")
	root:SetPosition(85, -100)

	root.portrait = root:AddChild(Image())
	root.portrait:SetPosition(-100, 80)
	root.portrait:SetScale(.4)

	root.charactername = root:AddChild(Image())
	root.charactername:SetScale(.38)
	root.charactername:SetPosition(0, 260)

	local status_x = 100
	local status_y = 110
	root.health_status = root:AddChild(TEMPLATES.MakeUIStatusBadge("health"))
	root.health_status:SetPosition(status_x - 70, status_y)
	root.health_status:SetScale(0.9)
	root.hunger_status = root:AddChild(TEMPLATES.MakeUIStatusBadge("hunger"))
	root.hunger_status:SetPosition(status_x, status_y)
	root.hunger_status:SetScale(0.9)
	root.sanity_status = root:AddChild(TEMPLATES.MakeUIStatusBadge("sanity"))
	root.sanity_status:SetPosition(status_x + 70, status_y)
	root.sanity_status:SetScale(0.9)


	root.survivability_title = root:AddChild(Text(HEADERFONT, 25, STRINGS.CHARACTER_DETAILS.SURVIVABILITY_TITLE, UICOLOURS.GOLD_UNIMPORTANT))
	root.survivability_title:SetPosition(status_x, 25)
	root.survivability = root.survivability_title:AddChild(Text(HEADERFONT, 20, STRINGS.CHARACTER_DETAILS.SURVIVABILITY_TITLE, UICOLOURS.GREY))
	root.survivability:SetPosition(0, -22)

	root._perks_top = -80
	root._perks_left = -175

	root.perks_title = root:AddChild(Text(HEADERFONT, 25, "", UICOLOURS.GOLD_UNIMPORTANT))
	root.perks_title:SetHAlign(ANCHOR_LEFT)

	root.perks = root:AddChild(Text(HEADERFONT, 20, "", UICOLOURS.GREY))
	root.perks:SetHAlign(ANCHOR_LEFT)
	root.perks:SetVAlign(ANCHOR_TOP)

	root.inv = root:AddChild(TEMPLATES.MakeStartingInventoryWidget(nil, true))
	root.inv:SetPosition(root._perks_left, -200)

	root.SetPortrait = function(self, character)
		self.currentcharacter = character -- required because this is how the lobbyscreen determines which character is selected

		if character ~= nil then
			local success = SetHeroNameTexture_Gold(self.charactername, character)
			if not success then
				self.charactername:Hide()
			else
				self.charactername:Show()
			end
			SetOvalPortraitTexture(self.portrait, character)
			self.health_status:ChangeCharacter(character)
			self.hunger_status:ChangeCharacter(character)
			self.sanity_status:ChangeCharacter(character)
			self.inv:ChangeCharacter(character)

			self.survivability:SetString(tostring(STRINGS.CHARACTER_SURVIVABILITY[character] or STRINGS.CHARACTER_SURVIVABILITY.random))

			self.perks_title:SetString(STRINGS.CHARACTER_TITLES[character] or "")
			local w, h = root.perks_title:GetRegionSize()
			root.perks_title:SetPosition(root._perks_left + 0.5 * w, root._perks_top)

			local top = root._perks_top - 15

			self.perks:SetMultilineTruncatedString(GetCharacterDescription(character), 20, 375)
			w, h = self.perks:GetRegionSize()
			self.perks:SetPosition(root._perks_left + 0.5 * w, top - 0.5 * h)

			top = top - h - 20

			self.inv:SetPosition(root._perks_left, top)
		end
	end

	return root
end

return BuildCharacterDetailsWidget
