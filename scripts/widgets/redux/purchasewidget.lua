local Widget = require "widgets/widget"
local Button = require "widgets/button"
local Text = require "widgets/text"
local Image = require "widgets/image"

local PurchasePackPopupModule = require "screens/redux/purchasepackpopup"
local PurchasePackPopup = PurchasePackPopupModule.PurchasePackPopup
local add_details = PurchasePackPopupModule.add_details
local set_data = PurchasePackPopupModule.set_data
local purchasefn = PurchasePackPopupModule.purchasefn

-------------------------------------------------------------------
-- A single purchaseable item widget within the scroll list
--
--    ▼ The whole PurchaseWidget is a button
--   ┌───────────────────────────────────────────────────────────────────────┐
-- ┌─┴────────────────────────────┐ ┌──────────────────────────────────────┐ │
-- │                              │ │ title                                │ │ ◄ text_root 
-- │                              │ │ collection                           │ │
-- │                              │ │ desc                                 │ │
-- │                              │ │ expire                               │ │
-- │           icon_root          │ │                                      │ │
-- │                              │ └──────────────────────────────────────┘ │
-- │                              │                        ┌───────────────┐ │
-- │                              │                        │               │ │ ◄ price_root
-- │                              │                        │               │ │
-- └─┬────────────────────────────┘                        └───────────────┘ │
--   └───────────────────────────────────────────────────────────────────────┘

local PurchaseWidget = Class(Button, function(self, screen_self)
	Button._ctor(self, "PurchaseWidget")

    self.screen_self = screen_self
    self.iap_def = nil
    self.sale_percent = 0

	self.root = add_details( self, self, 0.46, 0.5 )

    self.frame = self.root:AddChild(Image("images/fepanels_redux.xml", "shop_panel.tex"))
    self.frame:MoveToBack()

    self.purchased = self.root:AddChild(Image("images/global_redux.xml", "shop_checkmark.tex"))
    self.purchased:SetScale(0.54)
    self.purchased:SetPosition(-170,53)

    self.OnGainFocus = function()
        self:SetScale(1.01)
        if self.screen_self and self.screen_self.purchase_root and self.screen_self.purchase_root.scroll_window then
            self.screen_self.purchase_root.scroll_window.grid:OnWidgetFocus(self)
        end
    end

    self.OnLoseFocus = function()
        self:SetScale(1)
    end
end)

function PurchaseWidget:ApplyDataToWidget(iap_def)
    if iap_def and not iap_def.is_blank then

        local show_breakdown = false
        set_data( self, iap_def, show_breakdown )

        self:SetOnClick( function()
			local scr = PurchasePackPopup( iap_def, self.screen_self )
			scr.owned_by_wardrobe = true
			TheFrontEnd:PushScreen(scr)
			end )


        local contentw = 215
        local lowest_y = 0

        -- Item title aligned to the top left
        self.title:SetMultilineTruncatedString(self.title:GetString(), 200, contentw, nil, false)
        local title_w, title_h = self.title:GetRegionSize()
        local title_x, title_y = self.title:GetPositionXYZ()
        self.title:SetPosition(title_w/2, -title_h/2)
        title_x, title_y = self.title:GetPositionXYZ()
        lowest_y = -title_h

        -- Collection below it
        self.collection:SetMultilineTruncatedString(self.collection:GetString(), 200, contentw, nil, false)
        local collection_w, collection_h = self.collection:GetRegionSize()
        local collection_x, collection_y = self.collection:GetPositionXYZ()
        self.collection:SetPosition(collection_w/2 - 1, lowest_y - collection_h/2 - 3)
        collection_x, collection_y = self.collection:GetPositionXYZ()
        if collection_w > 0 then
            lowest_y = collection_y - collection_h/2 - 3
        end

        -- Description below the collection, if any
        self.contents_desc:SetMultilineTruncatedString(self.contents_desc:GetString(), 200, contentw, nil, false)
        local text_w, text_h = self.contents_desc:GetRegionSize()
        local text_x, text_y = self.contents_desc:GetPositionXYZ()
        self.contents_desc:SetPosition(text_w/2, lowest_y - text_h/2 - 2)
        text_x, text_y = self.contents_desc:GetPositionXYZ()
        lowest_y = text_y - text_h/2 - 2

        -- Sale expiration text, if any
        self.expire_txt:SetMultilineTruncatedString(self.expire_txt:GetString(), 200, contentw, nil, false)
        local expire_w, expire_h = self.expire_txt:GetRegionSize()
        local expire_x, expire_y = self.expire_txt:GetPositionXYZ()
        self.expire_txt:SetPosition(expire_w/2, lowest_y - expire_h/2 + 2)
        expire_x, expire_y = self.expire_txt:GetPositionXYZ()
        lowest_y = expire_y - expire_h/2 + 2

        -- Sale discount tag on the top right corner
        self.sale_frame:SetScale(0.4)
        self.sale_txt:SetRegionSize(50, 40)
        self.sale_txt:SetPosition(7, 10)
        self.sale_txt:SetRotation(45)

        -- Position each content block within the button
        self.text_root:SetPosition(-35, 60)
        self.price_root:SetPosition(contentw - 40, -60)
        self.sale_root:SetPosition(164.5, 45)

        if OwnsSkinPack(self.iap_def.item_type) then
            self.purchased:Show()
		else
            self.purchased:Hide()
		end

        local panel_tex = ""
        if IsPackFeatured(self.iap_def.item_type) then
            panel_tex = "shop_panel_feat.tex"

            self.icon_root:SetPosition(-110, 5)
            self.icon_image:SetScale(0.20)
            self.icon_glow:SetScale(0.8)
            self.icon_glow:Show()
            self.icon_glow2:SetScale(0.9)
            self.icon_glow2:Show()
		else
            panel_tex = "shop_panel.tex"

            self.icon_root:SetPosition(-110, 10)
            self.icon_image:SetScale(0.21)
            self.icon_glow:Hide()
            self.icon_glow2:Hide()
        end

        if IsSaleActive( iap_def ) then
            panel_tex = "shop_panel_sale.tex"
        end

        self.frame:SetScale(0.56, 0.64)
        self.frame:SetTexture("images/fepanels_redux.xml", panel_tex)

        self.root:Show()
        self:Enable()

        self.ongainfocusfn = nil
    else
        -- Important that we hide a sub-element and not self because TrueScrollList manages our visiblity!
        self.root:Hide()

        if iap_def and iap_def.is_blank then
			self:Enable()
			--rather than focus forward, we don't know the widget from here, so manually do a FocusMove next frame.
			self.ongainfocusfn = function()
				self.inst:DoTaskInTime(0, function() TheFrontEnd:OnFocusMove(MOVE_LEFT, true) end )
			end
		else
			self:Disable() -- Prevent receiving focus from the Grid
			self.ongainfocusfn = nil
		end
    end
end

return PurchaseWidget
