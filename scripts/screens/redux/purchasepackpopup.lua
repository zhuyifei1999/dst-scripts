local Screen = require "widgets/screen"
local Widget = require "widgets/widget"
local Text = require "widgets/text"
local UIAnim = require "widgets/uianim"
local Image = require "widgets/image"
local Button = require "widgets/button"
local ItemImage = require "widgets/redux/itemimage"
local PopupDialogScreen = require "screens/redux/popupdialog"
local GenericWaitingPopup = require "screens/redux/genericwaitingpopup"
local ItemBoxOpenerPopup = require "screens/redux/itemboxopenerpopup"
local Puppet = require "widgets/skinspuppet"

local TEMPLATES = require("widgets/redux/templates")
require("misc_items")

-------------------------------------------------------------------

local add_details = function ( self, proot, titlesize, fontsize )

    self.purchase_dialog_root = proot:AddChild(Widget("purchase_dialog_root"))

    self.icon_root = self.purchase_dialog_root:AddChild(Widget("icon_root"))
	self.icon_root:SetPosition(-150, 0)

	self.icon_anim = self.icon_root:AddChild(UIAnim())
	self.icon_anim:GetAnimState():SetBuild("frames_comp")
	self.icon_anim:GetAnimState():SetBank("frames_comp")
	self.icon_anim:GetAnimState():Hide("frame")
	self.icon_anim:GetAnimState():Hide("NEW")
	self.icon_anim:GetAnimState():PlayAnimation("idle_on")
	self.icon_anim:SetScale(1.75)

    self.icon_glow = self.icon_root:AddChild(Image("images/global_redux.xml", "shop_glow.tex"))
    self.icon_glow2 = self.icon_root:AddChild(Image("images/global_redux.xml", "shop_glow.tex"))

    -- Prevent the glows from changing the hover hitbox on the PurchaseWidget as they rotate
    self.icon_glow.inst:AddTag("NOCLICK")
    self.icon_glow2.inst:AddTag("NOCLICK")

    self.icon_glow:RotateTo( 0, 0.8, 0.3, nil, true )
    self.icon_glow2:RotateTo( 0, -0.35, 0.3, nil, true )

    self.icon_image = self.icon_root:AddChild(Image())
    self.icon_image:SetScale(0.35)

    self.text_root = self.purchase_dialog_root:AddChild(Widget("text_root"))
    self.title = self.text_root:AddChild(Text(HEADERFONT, 44*titlesize, nil, UICOLOURS.GOLD_SELECTED))
    self.title:SetHAlign(ANCHOR_LEFT)
    self.collection = self.text_root:AddChild(Text(CHATFONT, 28*fontsize, nil, UICOLOURS.BLUE))
    self.collection:SetHAlign(ANCHOR_LEFT)
    self.desc = self.text_root:AddChild(Text(HEADERFONT, 27*fontsize, nil, UICOLOURS.GREY))
    self.desc:SetHAlign(ANCHOR_LEFT)
    self.contents_desc = self.text_root:AddChild(Text(HEADERFONT, 27*fontsize, nil, UICOLOURS.GOLD_UNIMPORTANT))
    self.contents_desc:SetHAlign(ANCHOR_LEFT)
    self.expire_txt = self.text_root:AddChild(Text(HEADERFONT, 27*fontsize, nil, UICOLOURS.GOLD_UNIMPORTANT))
    self.expire_txt:SetHAlign(ANCHOR_LEFT)


    -------------------------------------------------------------------
    -- ▼ price_root                                   
    -- ┌──────────────────────────────────────────────┐ 
    -- │            label_old              value_old  │ ◄ value_old is strikethrough with a line through it 
    -- │       label_discount         value_discount  │   (self.value_old_strikethrough)
    -- │           label_sale             value_sale  │ 
    -- │  label_totaldiscount    value_totaldiscount  │ 
    -- │                   ┌───────────────────────┐  │ 
    -- │  ┌───────────────┐│                       │  │ 
    -- │  │ label_percent ││      value_price      │  │  ◄ label_percent is just a -XX% label, and has a badge behind it
    -- │  └───────────────┘│                       │  │    (self.label_percent_badge)
    -- │                   └───────────────────────┼  │  ◄ the whole widget is aligned to this bottom right corner
    -- └──────────────────────────────────────────────┘ 

    self.price_colour = UICOLOURS.GOLD_FOCUS
    self.label_colour = RGB(121, 103, 60)
    self.discount_colour = RGB(155, 213, 80) -- Used on the last line of the price breakdown

    self.price_root = self.purchase_dialog_root:AddChild(Widget("price_root"))

    self.label_old                  = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))
    self.label_discount             = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))
    self.label_sale                 = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))
    self.label_totaldiscount        = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))

    self.value_old                  = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))
    self.value_discount             = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))
    self.value_sale                 = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))
    self.value_totaldiscount        = self.price_root:AddChild(Text(HEADERFONT, 18*fontsize, nil, self.label_colour ))
    self.value_old_strikethrough    = self.price_root:AddChild(Image("images/global_redux.xml", "shop_crossed_price.tex"))

    self.value_price                = self.price_root:AddChild(Text(HEADERFONT, 38*fontsize, nil, self.price_colour))

    self.label_percent_badge        = self.price_root:AddChild(Image("images/global_redux.xml", "shop_discount.tex"))
    self.label_percent              = self.price_root:AddChild(Text(HEADERFONT, 22*fontsize, nil, UICOLOURS.BLACK ))

    -------------------------------------------------------------------

    -- Corner badge shown on sale items
    self.sale_root = self.purchase_dialog_root:AddChild(Widget("sale_root"))
    self.sale_frame = self.sale_root:AddChild(Image("images/global_redux.xml", "shop_sale_tag.tex"))
    self.sale_txt = self.sale_root:AddChild(Text(HEADERFONT, 27*fontsize, nil, UICOLOURS.BLACK ))

    return self.purchase_dialog_root
end

local get_price_labels_height = function (self)
    local value_old_w, value_old_h = self.value_old:GetRegionSize()
    local value_discount_w, value_discount_h = self.value_discount:GetRegionSize()
    local value_sale_w, value_sale_h = self.value_sale:GetRegionSize()
    local value_totaldiscount_w, value_totaldiscount_h = self.value_totaldiscount:GetRegionSize()
    local value_price_w, value_price_h = self.value_price:GetRegionSize()

    local max_value_w = math.max(value_old_w, value_discount_w, value_sale_w, value_totaldiscount_w, value_price_w)
    local total_value_h = 0
    if self.value_old:IsVisible() then total_value_h = total_value_h + value_old_h + 5 end
    if self.value_discount:IsVisible() then total_value_h = total_value_h + value_discount_h + 5 end
    if self.value_sale:IsVisible() then total_value_h = total_value_h + value_sale_h + 5 end
    if self.value_totaldiscount:IsVisible() then total_value_h = total_value_h + value_totaldiscount_h + 5 end
    if self.value_price:IsVisible() then total_value_h = total_value_h + value_price_h end

    return total_value_h
end

-- Show breakdown is to show separate lines with the bundle discount, sale, and total discount.
-- We show that on the popup, but not on the purchase widget 
local update_price_labels = function (self, iap_def, show_breakdown)

    local value_old_str, value_discount_str, value_sale_str, value_totaldiscount_str, value_price_str, label_percent_str = "", "", "", "", "", ""
    local discount_percent, sale_percent, totaldiscount_percent = 0, 0, 0
    
    local is_pack_bundle, bundle_price = IsPackABundle(iap_def.item_type)   -- Original value of the pack contents
    local item_price = GetPriceFromIAPDef( iap_def, false )                 -- Price of the pack itself
    
    -- Set the original value of the contents, before any discounts
    if is_pack_bundle then
        value_old_str = BuildPriceStr( bundle_price, iap_def )
        local discount_amount = item_price - bundle_price
        value_discount_str = BuildPriceStr( discount_amount, iap_def, false )
        discount_percent = math.floor( (discount_amount / bundle_price) * 100 )
    else
        value_old_str = BuildPriceStr( item_price, iap_def, false )
    end

    -- Find sale price
    local is_sale_active, sale_duration = IsSaleActive(iap_def)
    local sale_price = 0
    if is_sale_active then
        sale_price = GetPriceFromIAPDef( iap_def, true )
        local sale_amount = sale_price - item_price
        value_sale_str = BuildPriceStr( sale_amount, iap_def, false )
        value_price_str = BuildPriceStr( sale_price, iap_def, true )
        sale_percent = -iap_def.sale_percent
    else
        value_price_str = BuildPriceStr( item_price, iap_def, false )
    end

    -- Calculate the total discount
    if discount_percent < 0 or sale_percent < 0 then
        local old_price = is_pack_bundle and bundle_price or item_price
        local final_price = is_sale_active and sale_price or item_price
        local total_totaldiscount = final_price - old_price
        totaldiscount_percent = math.floor( (total_totaldiscount / old_price) * 100 )
        label_percent_str = subfmt(STRINGS.UI.PURCHASEPACKSCREEN.PACK_SAVINGS, {savings = -totaldiscount_percent})
        value_totaldiscount_str = BuildPriceStr( total_totaldiscount, iap_def, false )
    end

    -- Update all the strings
    self.label_old:Hide()
    self.label_discount:Hide()
    self.label_sale:Hide()
    self.label_totaldiscount:Hide()
    self.label_percent:Hide()
    self.value_old:Hide()
    self.value_discount:Hide()
    self.value_sale:Hide()
    self.value_totaldiscount:Hide()
    self.value_price:Hide()
    self.value_old_strikethrough:Hide()
    self.label_percent_badge:Hide()

    -- Price on the bottom right
    self.value_price:Show()
    self.value_price:SetString(value_price_str)
    local price_w, price_h = self.value_price:GetRegionSize()
    self.value_price:SetPosition(-price_w/2, price_h/2)
    local price_x, price_y = self.value_price:GetPositionXYZ()
    local top_y = price_h

    if totaldiscount_percent < 0 then

        -- Calculate the maximum width of the value widgets, so we can align the labels to the left of them
        local max_value_w = 0

        -- Green badge next to the price, showing the total discount percentage
        -- Only show it if the discount is different than the sale discount (that one already shows on the sale_frame)
        if sale_percent ~= totaldiscount_percent then
            self.label_percent:Show()
            self.label_percent:SetString(label_percent_str)
            local percent_w, percent_h = self.label_percent:GetRegionSize()
            self.label_percent_badge:Show()
            local percent_badge_w, percent_badge_h = percent_w * 1.6, percent_h * 2.1
            self.label_percent_badge:ScaleToSize(percent_badge_w, percent_badge_h)
            local percent_badge_x, percent_badge_y = -price_w - percent_badge_w/2, price_y + price_h*0.1
            self.label_percent_badge:SetPosition(percent_badge_x, percent_badge_y)
            self.label_percent:SetPosition(percent_badge_x + percent_badge_w*0.03, percent_badge_y - percent_badge_h*0.05)
        end

        -- Total discount value above the price (only if there is a sale and bundle discount)
        local green_text_shown = false
        if discount_percent < 0 and sale_percent < 0 and show_breakdown then
            self.value_totaldiscount:Show()
            self.value_totaldiscount:SetString(value_totaldiscount_str)
            local totaldiscount_w, totaldiscount_h = self.value_totaldiscount:GetRegionSize()
            self.value_totaldiscount:SetPosition(-totaldiscount_w/2, top_y + totaldiscount_h/2 + 7)
            local totaldiscount_x, totaldiscount_y = self.value_totaldiscount:GetPositionXYZ()
            top_y = totaldiscount_y + totaldiscount_h/2

            -- The last line of the price breakdown is shown in green
            self.label_totaldiscount:SetColour(self.discount_colour)
            self.value_totaldiscount:SetColour(self.discount_colour)
            green_text_shown = true
        end

        -- Sale discount above
        if sale_percent < 0 and show_breakdown then
            self.value_sale:Show()
            self.value_sale:SetString(value_sale_str)
            local sale_w, sale_h = self.value_sale:GetRegionSize()
            if sale_w > max_value_w then max_value_w = sale_w end
            self.value_sale:SetPosition(-sale_w/2, top_y + sale_h/2 + 5)
            local sale_x, sale_y = self.value_sale:GetPositionXYZ()
            top_y = sale_y + sale_h/2

            -- The last line of the price breakdown is shown in green
            if not green_text_shown then
                self.label_sale:SetColour(self.discount_colour)
                self.value_sale:SetColour(self.discount_colour)
            green_text_shown = true
            end
        end

        -- Bundle discount above
        if discount_percent < 0 and show_breakdown then
            self.value_discount:Show()
            self.value_discount:SetString(value_discount_str)
            local discount_w, discount_h = self.value_discount:GetRegionSize()
            if discount_w > max_value_w then max_value_w = discount_w end
            self.value_discount:SetPosition(-discount_w/2, top_y + discount_h/2 + 5)
            local discount_x, discount_y = self.value_discount:GetPositionXYZ()
            top_y = discount_y + discount_h/2

            -- The last line of the price breakdown is shown in green
            if not green_text_shown then
                self.label_discount:SetColour(self.discount_colour)
                self.value_discount:SetColour(self.discount_colour)
                green_text_shown = true
            end
        end

        -- Original value at the top
        self.value_old:Show()
        self.value_old:SetString(value_old_str)
        local old_w, old_h = self.value_old:GetRegionSize()
        if old_w > max_value_w then max_value_w = old_w end
        if show_breakdown then -- Add some more space when showing the full breakdown of the pricing
            self.value_old:SetPosition(-old_w/2, top_y + old_h/2 + 5)
        else -- Make it more compact on the purchase widget
            self.value_old:SetPosition(-old_w/2, top_y + old_h/2 + 2)
        end
        local old_x, old_y = self.value_old:GetPositionXYZ()
        top_y = old_y + old_h/2

        -- Position the strikethrough line over the original value
        self.value_old_strikethrough:Show()
        self.value_old_strikethrough:ScaleToSize(old_w + 10, old_h * 0.15)
        self.value_old_strikethrough:SetPosition(old_x, old_y + 1)

        ----------------------------------------------------------------------------

        -- Spacing between labels and values
        max_value_w = max_value_w + 20

        -- Show the labels
        if self.value_totaldiscount:IsVisible() then
            self.label_totaldiscount:Show()
            self.label_totaldiscount:SetString(subfmt(STRINGS.UI.PURCHASEPACKSCREEN.TOTAL_DISCOUNT, {discount = totaldiscount_percent}))
            local totaldiscount_w, totaldiscount_h = self.label_totaldiscount:GetRegionSize()
            self.label_totaldiscount:SetPosition(-max_value_w -totaldiscount_w/2, self.value_totaldiscount:GetPosition().y)
        end

        if self.value_sale:IsVisible() then
            self.label_sale:Show()
            self.label_sale:SetString(subfmt(STRINGS.UI.PURCHASEPACKSCREEN.SALE_DISCOUNT, {discount = sale_percent}))
            local sale_w, sale_h = self.label_sale:GetRegionSize()
            self.label_sale:SetPosition(-max_value_w -sale_w/2, self.value_sale:GetPosition().y)
        end

        if self.value_discount:IsVisible() then
            self.label_discount:Show()
            self.label_discount:SetString(subfmt(STRINGS.UI.PURCHASEPACKSCREEN.BUNDLE_DISCOUNT, {discount = discount_percent}))
            local discount_w, discount_h = self.label_discount:GetRegionSize()
            self.label_discount:SetPosition(-max_value_w -discount_w/2, self.value_discount:GetPosition().y)
        end

        if show_breakdown then
            self.label_old:Show()
            self.label_old:SetString(STRINGS.UI.PURCHASEPACKSCREEN.CONTENTS_VALUE)
            local old_w, old_h = self.label_old:GetRegionSize()
            self.label_old:SetPosition(-max_value_w -old_w/2, self.value_old:GetPosition().y)
        end

    end
end


-------------------------------------------------------------------
-- A single row on the contents list
--                                                               
-- ▼ listitem_root                                                   
-- ┌─────────────────────────────────────────────────────────────────┐
-- │ ┌─────────┐ title                                               │
-- │ │         │ collection                                          │
-- │ │  image  │ desc                                                │
-- │ │         │ owned_info                                          │
-- │ └─────────┘                                                     │
-- └─────────────────────────────────────────────────────────────────┘

local PackContentsSingleWidgetWidth             = 340
local PackContentsSingleWidgetHeight            = 82
local PackContentsSingleWidgetPaddingH          = 6 -- On both sides
local PackContentsSingleWidgetPaddingV          = 4 -- Above and below the image

local PackContentsSingleWidgetImageSize         = PackContentsSingleWidgetHeight - PackContentsSingleWidgetPaddingV * 2
local PackContentsSingleWidgetImageMarginRight  = 5 -- Between the image and the text

local PackContentsSingleWidget = Class(Widget, function(self, screen_self, context, index)
	Widget._ctor(self, "PackContentsSingleWidget")

    self.screen_self = screen_self

    self.listitem_root = self:AddChild(Widget("root"))

    self.frame = self.listitem_root:AddChild(Image("images/frontend_redux.xml", "shop_item_row.tex"))
    self.frame:ScaleToSize(PackContentsSingleWidgetWidth, PackContentsSingleWidgetHeight)
    self.frame:SetFadeAlpha(0.5)
    self.frame:MoveToBack()

    self.image = self.listitem_root:AddChild(ItemImage(context.user_profile, context.screen))
    self.image:ScaleToSize(PackContentsSingleWidgetImageSize, PackContentsSingleWidgetImageSize)
    self.image:SetPosition(-PackContentsSingleWidgetWidth/2 + PackContentsSingleWidgetImageSize/2 + PackContentsSingleWidgetPaddingH, 1)

    self.title = self.listitem_root:AddChild(Text(HEADERFONT, 17, nil, UICOLOURS.GOLD_SELECTED))
    self.title:SetHAlign(ANCHOR_LEFT)
    self.collection = self.listitem_root:AddChild(Text(CHATFONT, 12, nil, UICOLOURS.BLUE))
    self.collection:SetHAlign(ANCHOR_LEFT)
    self.desc = self.listitem_root:AddChild(Text(CHATFONT, 15, nil, UICOLOURS.GREY))
    self.desc:SetHAlign(ANCHOR_LEFT)
    self.owned_info = self.listitem_root:AddChild(Text(CHATFONT, 12, nil, UICOLOURS.GOLD_FOCUS))
    self.owned_info:SetHAlign(ANCHOR_LEFT)

    self.image.OnGainFocus = function()
        self.image:SetScale(1.05)
        if screen_self.contents_scroll_list then
            screen_self.contents_scroll_list:OnWidgetFocus(self)
        end
    end

    self.image.OnLoseFocus = function()
        self.image:SetScale(1)
    end

    self.focus_forward = self.image
end)

function PackContentsSingleWidget:SetOnClickFn(onclickfn)
    self.onclickfn = onclickfn
    return self
end

function PackContentsSingleWidget:ApplyDataToWidget(context, widget, iap_def, index)
    if iap_def and not iap_def.is_blank then

        self.image:SetItem(iap_def.item_type, iap_def.item_name, iap_def.item_id, iap_def.timestamp)

        local is_selected = (self.screen_self.selected_item_name == iap_def.item_name)
        self.image:SetInteractionState(true, iap_def.is_owned, false, false, false)
        if is_selected then
            self.image.frame:SetStyle_Highlight()
            self.frame:SetFadeAlpha(1)
        else
            self.image.frame:SetStyle_Normal()
            self.frame:SetFadeAlpha(0.5)
        end

        self.image:SetOnClick( function()
            if self.onclickfn then self.onclickfn(self.image, iap_def) end
		end )

        -- Position text widgets left-aligned below the image
        local contentw = PackContentsSingleWidgetWidth
            - PackContentsSingleWidgetPaddingH*2
            - PackContentsSingleWidgetImageSize
            - PackContentsSingleWidgetImageMarginRight
        local text_left_x = -PackContentsSingleWidgetWidth/2 + PackContentsSingleWidgetPaddingH + PackContentsSingleWidgetImageSize + PackContentsSingleWidgetImageMarginRight
        local lowest_y = PackContentsSingleWidgetHeight/2 - PackContentsSingleWidgetPaddingV - 7

        local title = GetSkinName(iap_def.item_name)
        self.title:SetMultilineTruncatedString(title, 1, contentw, nil, false)
        local title_w, title_h = self.title:GetRegionSize()
        self.title:SetPosition(text_left_x + title_w/2, lowest_y - title_h/2)
        lowest_y = lowest_y - title_h

        local collection = GetItemCollectionName(iap_def.item_name) or ""
        self.collection:SetMultilineTruncatedString(collection, 1, contentw, nil, false)
        local collection_w, collection_h = self.collection:GetRegionSize()
        if collection_w > 0 then
            self.collection:SetPosition(text_left_x + collection_w/2, lowest_y - collection_h/2 - 1)
            lowest_y = lowest_y - collection_h - 1
        end

        -- local skin_desc = GetSkinDescription(iap_def.item_name)
        local usable_on_str = GetSkinUsableOnString_WithFallback(iap_def.item_name)
        self.desc:SetMultilineTruncatedString(usable_on_str, 3, contentw, nil, false)
        local desc_w, desc_h = self.desc:GetRegionSize()
        if desc_w > 0 then
            self.desc:SetPosition(text_left_x + desc_w/2, lowest_y - desc_h/2 - 3)
            lowest_y = lowest_y - desc_h - 3
        end

        -- Find out if this item is owned already
        local total_owned = iap_def.owned_count

        -- Display the count in the item image
        self.image.owned_count:SetString(total_owned > 1 and ("x"..tostring(total_owned)) or (total_owned == 1 and "x1" or ""))

        -- And below the description
        if total_owned > 0 then
            local spool_value = TheItems:GetBarterSellPrice(iap_def.item_name)
            if spool_value ~= 0 then
                self.owned_info:SetMultilineTruncatedString(subfmt(STRINGS.UI.PURCHASEPACKSCREEN.ITEM_OWNED, {spools = spool_value}), 1, contentw, nil, false)
            else
                self.owned_info:SetMultilineTruncatedString(STRINGS.UI.PURCHASEPACKSCREEN.ITEM_OWNED_NO_UNRAVEL, 1, contentw, nil, false)
            end
        else
            self.owned_info:SetString("")
        end
        local owned_w, owned_h = self.owned_info:GetRegionSize()
        if owned_w > 0 then
            self.owned_info:SetPosition(text_left_x + owned_w/2, lowest_y - owned_h/2 - 1)
            lowest_y = lowest_y - owned_h - 1
        end
        
        self.listitem_root:Show()
        self.ongainfocusfn = nil
    else
        -- Important that we hide a sub-element and not self because TrueScrollList manages our visiblity!
        self.listitem_root:Hide()

        if iap_def and iap_def.is_blank then
			--rather than focus forward, we don't know the widget from here, so manually do a FocusMove next frame.
			self.ongainfocusfn = function()
				self.inst:DoTaskInTime(0, function() TheFrontEnd:OnFocusMove(MOVE_LEFT, true) end )
			end
		end
    end
end


-------------------------------------------------------------------

local purchasefn = nil
purchasefn = function( screen, iap_def, sale_percent_purchased, accept_virtual_iap )
        local item_type_purchased = iap_def.item_type

        local value = GetPriceFromIAPDef( iap_def, sale_percent_purchased > 0 )

        local currency_needed = 0
        if iap_def.iap_type == IAP_TYPE_VIRTUAL then
            currency_needed = value - TheInventory:GetVirtualIAPCurrencyAmount()
        end
        if currency_needed > 0 then
            local warning = PopupDialogScreen(STRINGS.UI.PURCHASEPACKSCREEN.NOT_ENOUGH_TITLE, subfmt(STRINGS.UI.PURCHASEPACKSCREEN.NOT_ENOUGH_BODY, { currency_needed = currency_needed, chest_name = GetSkinName(item_type_purchased) }),
            {
                {text=STRINGS.UI.PURCHASEPACKSCREEN.OK, cb = function()
                    --screen.screen_self.view_mode = MODE_CURRENCY_PACKS
                    screen.refresh_bolt_count = true
                    screen.view_currency_for_def = iap_def
                    TheFrontEnd:PopScreen()
                end },
                {text=STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_CANCEL, cb = function()
                    TheFrontEnd:PopScreen()
                end },
            }, nil, "big", "dark_wide" )
            warning.owned_by_wardrobe = true
            TheFrontEnd:PushScreen( warning )
        else

            if not accept_virtual_iap and iap_def.iap_type == IAP_TYPE_VIRTUAL then
                local warning = PopupDialogScreen( STRINGS.UI.PURCHASEPACKSCREEN.VIRTUAL_IAP_CONFIRM_TITLE, subfmt(STRINGS.UI.PURCHASEPACKSCREEN.VIRTUAL_IAP_CONFIRM_BODY, { cost = value, chest_name = GetSkinName(item_type_purchased) }),
                {
                    {text=STRINGS.UI.PURCHASEPACKSCREEN.OK, cb = function()
                        TheFrontEnd:PopScreen()
                        purchasefn( screen, iap_def, sale_percent_purchased, true )
                    end },
                    {text=STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_CANCEL, cb = function()
                        --screen.view_mode = MODE_REGULAR
                        screen.view_currency_for_def = nil
                        TheFrontEnd:PopScreen()
                    end },
                })
            	warning.owned_by_wardrobe = true
                TheFrontEnd:PushScreen( warning )
            else
                TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/Together_HUD/collectionscreen/purchase")

                local commerce_popup = GenericWaitingPopup("ItemServerContactPopup", STRINGS.UI.ITEM_SERVER.CONNECT, nil, true)
                TheFrontEnd:PushScreen(commerce_popup)

                TheItems:StartPurchase(item_type_purchased, sale_percent_purchased, function(success, message)
                    screen.inst:DoTaskInTime(0, function()  --we need to delay a frame so that the popping of the screens happens at the right time in the frame.
                        commerce_popup:Close()
                        if success then
                            local currency = GetPurchasePackCurrencyOutput(item_type_purchased)
                            if currency == nil then
                                local display_items = GetPurchasePackDisplayItems(item_type_purchased)
                                local options = {
                                    allow_cancel = false,
                                    box_build = GetBoxBuildForItem(item_type_purchased),
                                }

                                local box_popup = ItemBoxOpenerPopup(options, function(success_cb)
                                    success_cb(display_items)
                                end)
            					box_popup.owned_by_wardrobe = true
                                TheFrontEnd:PushScreen(box_popup)

                                --screen.view_mode = MODE_REGULAR
                                screen.view_currency_for_def = nil
                                screen.refresh_bolt_count = true
                            else
                                local options = {
                                    allow_cancel = false,
                                    bolts_source = item_type_purchased,
                                }

                                local box_popup = ItemBoxOpenerPopup(options, function(success_cb)
                                    success_cb()
                                end)
            					box_popup.owned_by_wardrobe = true
                                TheFrontEnd:PushScreen(box_popup)

                                screen.refresh_bolt_count = true
                            end
                        elseif message == "CANCELLED" then
                            -- If the user just cancelled, then everything's fine.
                        else
                            local body_text = STRINGS.UI.ITEM_SERVER[message] or STRINGS.UI.ITEM_SERVER.FAILED_DEFAULT
                            local server_error = PopupDialogScreen(STRINGS.UI.ITEM_SERVER.FAILED_TITLE, body_text,
                                {
                                    {
                                        text=STRINGS.UI.TRADESCREEN.OK,
                                        cb = function()
                                            print("ERROR: Failed to contact the item server.", message )
                                            TheFrontEnd:PopScreen()
                                            if message == "FAILED_DEFAULT" then
                                                SimReset()
                                            end
                                        end
                                    }
                                }
                                )
                            TheFrontEnd:PushScreen( server_error )
                        end


                    end, screen)
                end)
            end
        end
    end

local onPurchaseClickFn2 = function( self, sale_percent_purchased, iap_def )
    if not IsPurchasePackCurrency(iap_def.item_type) and OwnsSkinPack(iap_def.item_type) then
        local warning = PopupDialogScreen(STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_TITLE, STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_DESC,
                    {
                        {text=STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_OK, cb = function()
                            TheFrontEnd:PopScreen()
                            purchasefn( self.screen_self, iap_def, sale_percent_purchased, false )
                        end },
                        {text=STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_CANCEL, cb = function()
                            TheFrontEnd:PopScreen()
                        end },
                    })
        warning.owned_by_wardrobe = true
        TheFrontEnd:PushScreen( warning )
    else
        purchasefn( self.screen_self, iap_def, sale_percent_purchased, false )
    end
end

local onPurchaseClickFn =
    function( self )
         --need to save a copy of these for the callback function because the UI could update on us, and sale_percent could change.
        local sale_percent_purchased = self.sale_percent
        local iap_def = self.iap_def

        local restricted_pack, missing_character = IsPackRestrictedDueToOwnership(self.iap_def.item_type)

        if restricted_pack == "error" or restricted_pack == "warning" then
            local body_str = subfmt(STRINGS.UI.PURCHASEPACKSCREEN.UNOWNED_CHARACTER_BODY, {character = STRINGS.CHARACTER_NAMES[missing_character] })
            local button_txt = subfmt(STRINGS.UI.PURCHASEPACKSCREEN.VIEW_REQUIRED, {character = STRINGS.CHARACTER_NAMES[missing_character] })

            local warning = PopupDialogScreen(STRINGS.UI.LOBBYSCREEN.UNOWNED_CHARACTER_TITLE, body_str,
            {
                {text=button_txt, cb = function()
                    self.screen_self:UpdateFilterToItem(missing_character.."_none")
                    TheFrontEnd:PopScreen()
                end},
                {text=STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_OK, cb = function()
                    TheFrontEnd:PopScreen()
                    onPurchaseClickFn2( self, sale_percent_purchased, iap_def )
                end },
                {text=STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_WARNING_CANCEL, cb = function()
                    TheFrontEnd:PopScreen()
                end },
            }, nil, nil, "dark_wide")
            warning.owned_by_wardrobe = true
            TheFrontEnd:PushScreen( warning )

        else
            onPurchaseClickFn2( self, sale_percent_purchased, iap_def )
        end
    end

local set_data = function ( self, iap_def, show_breakdown )
        self.iap_def = iap_def

        local title = GetSkinName(self.iap_def.item_type)
        self.title:SetString(title)

        local collection = GetPackCollection(self.iap_def.item_type)
        self.collection:SetString(collection)

        local sale_active, sale_duration = IsSaleActive(iap_def)

        if sale_active then
            self.sale_frame:Show()
            self.sale_txt:SetString( subfmt(STRINGS.UI.PURCHASEPACKSCREEN.SALE_TXT, { sale_percent = tostring(iap_def.sale_percent) }) )
            self.sale_txt:Show()

            self.sale_percent = iap_def.sale_percent

            local expire_str = ""
            local day_time   = 60 * 60 * 24 * 2
            local hours_time = 60 * 60 * 24
            local hour_time = 60 * 60 * 2
            local soon_time  = 60 * 60 * 1

            if sale_duration < soon_time then
                expire_str = STRINGS.UI.PURCHASEPACKSCREEN.EXPIRE_SOON_TXT

            elseif sale_duration < hour_time then
                expire_str = STRINGS.UI.PURCHASEPACKSCREEN.EXPIRE_HOUR_TXT

            elseif sale_duration < hours_time then
                local hours = math.floor( sale_duration / (60 * 60) )
                expire_str = subfmt(STRINGS.UI.PURCHASEPACKSCREEN.EXPIRE_HOURS_TXT, { hours = hours })

            elseif sale_duration < day_time then
                expire_str = STRINGS.UI.PURCHASEPACKSCREEN.EXPIRE_DAY_TXT

            else
                local days = math.floor( sale_duration / (60 * 60 * 24) )
                expire_str = subfmt(STRINGS.UI.PURCHASEPACKSCREEN.EXPIRE_DAYS_TXT, { days = days })
            end
            self.expire_txt:SetString( expire_str )
            self.expire_txt:Show()
        else
            self.sale_frame:Hide()
            self.sale_txt:Hide()
            self.expire_txt:Hide()
            self.sale_percent = 0
        end

        local currency = GetPurchasePackCurrencyOutput(self.iap_def.item_type)
        if currency == nil then
            local total_items = GetPackTotalItems(self.iap_def.item_type)
            local total_sets = GetPackTotalSets(self.iap_def.item_type)
            if total_sets > 1 then
                -- megapack!
                self.contents_desc:SetString( subfmt(STRINGS.UI.PURCHASEPACKSCREEN.MEGAPACK_SHORT_DESC, { total_items = total_items, total_sets = total_sets }) )
            else
                local is_clothing_pack = IsPackClothingOnly(self.iap_def.item_type)
                local is_belongings_pack = IsPackBelongingsOnly(self.iap_def.item_type)
                local src = STRINGS.UI.PURCHASEPACKSCREEN.PACK_SHORT_DESC
                if is_clothing_pack then
                    src = STRINGS.UI.PURCHASEPACKSCREEN.PACK_SHORT_DESC_CHAR
                elseif is_belongings_pack then
                    src = STRINGS.UI.PURCHASEPACKSCREEN.PACK_SHORT_DESC_ITEMS
                end
                self.contents_desc:SetString( subfmt( src, { total_items = total_items }) )
            end
        else
            self.contents_desc:SetString( subfmt( STRINGS.UI.PURCHASEPACKSCREEN.CURRENCY_SHORT_DESC, { currency = currency }) )
        end

        self.icon_image:Hide()
        self.icon_anim:Hide()
        local image = GetPurchaseDisplayForItem(self.iap_def.item_type)
        if image then
            self.icon_image:SetTexture(unpack(image))
            self.icon_image:Show()
        else
            self.icon_anim:GetAnimState():OverrideSkinSymbol("SWAP_ICON", GetBuildForItem(self.iap_def.item_type), "SWAP_ICON")
            self.icon_anim:Show()
        end

        -- Price
        update_price_labels(self, self.iap_def, show_breakdown)

    end

-------------------------------------------------------------------
-- Structure of the screen
--
-- ▼ proot                                                             
-- ┌──────────────────────────────────────────────────────────────────┐
-- │                                ▼ sale_root                       │
-- │          ┌───────────────────┬────┐                              │
-- │          │ main_dialog       │    ├────────────────────┐         │
-- │          │      ┌───────────┐└────┤ contents_dialog    │         │
-- │          │      │ icon_root │     │                    │         │
-- │          │      │  puppet   │     │                    │         │
-- │          │      └───────────┘     │                    │         │
-- │          │ ┌────────────────────┐ │                    │         │
-- │          │ │ text_root          │ │                    │         │
-- │          │ │                    │ │                    │         │
-- │          │ │                    │ │                    │         │
-- │          │ └────────────────────┘ │                    │         │
-- │          │              ┌───────┐ │                    │         │
-- │          │  price_root ►│       │ │                    │         │
-- │          │              └───────┘ ├────────────────────┘         │
-- │          └────────────────────────┘                              │
-- │           ▲ purchase_dialog_root    ▲ contents_dialog_root       │
-- └──────────────────────────────────────────────────────────────────┘

local PurchasePackPopup = Class(Screen, function(self, iap_def, screen_self)
    Screen._ctor(self, "PurchasePackPopup")

    self.screen_self = screen_self
    self.black = self:AddChild( TEMPLATES.BackgroundTint() )
    self.proot = self:AddChild( TEMPLATES.ScreenRoot() )

    self:_AddMainDialog()
    self:_AddContentsDialog()

    self:SetData( iap_def )
end)

-- Left side panel, displays the item image and details
function PurchasePackPopup:_AddMainDialog()
    add_details( self, self.proot, 1.1, 1.1 )

    self.glow = self.purchase_dialog_root:AddChild(Image("images/lobbyscreen.xml", "glow.tex"))
	self.glow:SetScale(3, 2.5)
	self.glow:SetTint(202/255, 174/255, 117/255, .45)
    self.glow:SetClickable(false)
    self.glow:MoveToBack()

    -- Left side, displays the item image and text
    self.main_dialog = self.purchase_dialog_root:AddChild( TEMPLATES.CurlyWindow( 500, 520 ) )
    self.main_dialog:MoveToBack()
    self.main_dialog:SetPosition(0, -15)

    self.title:SetSize(30)
    self.collection:SetSize(22)
    self.desc:SetSize(20)
    self.contents_desc:SetSize(18)
    self.contents_desc:SetColour(UICOLOURS.HIGHLIGHT_GOLD)
    self.icon_root:SetScale(0.54)

    -- Preview puppet
    self.puppet = self.purchase_dialog_root:AddChild(Puppet())
	self.puppet:AddShadow()
	self.puppet_base_offset = { 0, 90 }
	self.puppet:SetPosition(self.puppet_base_offset[1], self.puppet_base_offset[2])
    self.puppet:SetScale(1.8)
    self.puppet:SetClickable(false)
    self.puppet:Hide()

    self.divider = self.purchase_dialog_root:AddChild(Image("images/global_redux.xml", "item_divider.tex"))

    self.buy_button = self.purchase_dialog_root:AddChild(TEMPLATES.StandardButton(
            function()
                TheFrontEnd:PopScreen()
                onPurchaseClickFn( self )
            end,
            STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_BTN,
            {220, 80}
        )
    )

    if not TheInput:ControllerAttached() then
        self.back_button = self.proot:AddChild(TEMPLATES.BackButton(
                function()
                    self:Close()
                end
            ))
    end

	local onDLCGiftClickFn =
        function()
			local body_text = subfmt(STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_GIFT_INFO_BODY, {pack_name=GetSkinName(self.button_dlc.item_type) })
			local instructions = PopupDialogScreen(STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_GIFT_INFO_TITLE, body_text,
				{
					{text=STRINGS.UI.PURCHASEPACKSCREEN.OK, cb = function()
							TheFrontEnd:PopScreen()
							VisitURL("https://store.steampowered.com/app/"..tostring(self.button_dlc.steam_dlc_id))
						end
					},
				}
			)
            instructions.owned_by_wardrobe = true
            TheFrontEnd:PopScreen()
			TheFrontEnd:PushScreen( instructions )
		end
    self.button_dlc = self.purchase_dialog_root:AddChild(TEMPLATES.StandardButton(
			onDLCGiftClickFn,
			STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_GIFT,
			{214, 60}
		)
	)
end

-- Right side, displays the item contents
-- Hidden for currency items
function PurchasePackPopup:_AddContentsDialog()

    -- Contents
    self.contents_dialog_root = self.proot:AddChild(Widget("contents_dialog_root"))
    self.contents_dialog_root:MoveToBack()

    -- Background panel
    self.contents_dialog = self.contents_dialog_root:AddChild( TEMPLATES.CurlyWindow( 800, 480 ) )
    self.contents_dialog:MoveToBack()
    self.contents_dialog:SetPosition(100, -10)

    -- Hide crown elements from the second panel
    self.contents_dialog.top_crown_fg:Hide()
    self.contents_dialog.top_crown_bg:Hide()
    self.contents_dialog.bottom_crown:Hide()
    self.contents_dialog.top_left:Hide()

    -- Add a brighter background to make it visually distinct from the main panel
    self.contents_dialog_bg = self.contents_dialog_root:AddChild(Image("images/global_redux.xml", "shop_details_overlay.tex"))
    self.contents_dialog_bg:SetTint(119/255, 83/255, 44/255, .35)
    self.contents_dialog_bg:SetScale(3.36)
    self.contents_dialog_bg:SetPosition(316, 12)

    -- Header
    self.contents_title = self.contents_dialog_root:AddChild(Text(HEADERFONT, 26, STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_CONTENTS_TITLE, UICOLOURS.HIGHLIGHT_GOLD))
    self.contents_title:SetRegionSize(500, 40)
    self.contents_title:SetHAlign(ANCHOR_LEFT)
    self.contents_title:SetPosition(420, 255)
    self.contents_count = self.contents_dialog_root:AddChild(Text(HEADERFONT, 26, STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_CONTENTS_COUNT, UICOLOURS.HIGHLIGHT_GOLD))
    self.contents_count:SetRegionSize(500, 40)
    self.contents_count:SetHAlign(ANCHOR_RIGHT)
    self.contents_count:SetPosition(227, 255)

    -- List of contents
    local function ScrollWidgetsCtor(context, index)
        return PackContentsSingleWidget( self, context, index )
    end
    local function ScrollWidgetApply(context, widget, data, index)
        widget:ApplyDataToWidget(context, widget, data, index)
        widget:SetOnClickFn(function(btn_widget, item_data)
            self:OnContentItemClicked(btn_widget, item_data)
        end)
    end
    local list_height = 456 -- Space between the top divider and the bottom divider, with a few pixels overlap under them
    self.contents_scroll_list = self.contents_dialog_root:AddChild(TEMPLATES.ScrollingGrid(
        {}, -- contents
        {
            context = {},
            widget_width            = PackContentsSingleWidgetWidth,
            widget_height           = PackContentsSingleWidgetHeight,
            num_visible_rows        = list_height / PackContentsSingleWidgetHeight, -- Changing the list item height will maintain the list height
            num_columns             = 1,
            item_ctor_fn            = ScrollWidgetsCtor,
            apply_fn                = ScrollWidgetApply,
            scrollbar_offset        = -50,
            scrollbar_height_offset = -70,
            scissor_pad             = 140,
            scroll_per_click        = 0.5,
            start_padding           = 5,
            end_padding             = 27,
        }
    ))
    self.contents_scroll_list:SetPosition(315, -2)

    -- Override focus_forward so controller lands on the first visible list item
    self.contents_scroll_list.list_root.focus_forward = function()
        local grid = self.contents_scroll_list
        local itemfocus = grid.itemfocus or 1
        local currentindex = itemfocus - grid.displayed_start_index
        local target = grid.widgets_to_update[currentindex]
        if target and target:IsVisible() and target.focus_forward and target.focus_forward:IsVisible() then
            grid.itemfocus = itemfocus
            return target.focus_forward
        end
        for i = 1, #grid.widgets_to_update do
            local w = grid.widgets_to_update[i]
            if w and w:IsVisible() and w.focus_forward and w.focus_forward:IsVisible() then
                grid.itemfocus = i + grid.displayed_start_index
                return w.focus_forward
            end
        end
        return nil
    end

    -- List divider top
    self.contents_list_diviver_top = self.contents_dialog_root:AddChild( Image("images/frontend_redux.xml", "achievements_divider_top.tex") )
    self.contents_list_diviver_top:SetScale(0.63, 0.62)
    self.contents_list_diviver_top:SetPosition(325, 237)

    -- List divider bottom
    self.contents_list_diviver_bottom = self.contents_dialog_root:AddChild( Image("images/frontend_redux.xml", "achievements_divider_bottom.tex") )
    self.contents_list_diviver_bottom:SetScale(0.66, 0.65)
    self.contents_list_diviver_bottom:SetPosition(325, -240)

end

function PurchasePackPopup:SetData( iap_def )

    local show_breakdown = true
    set_data( self, iap_def, show_breakdown )

    -- Position pack image
    self.icon_image:SetScale(0.7)


    -- And glow
    self.icon_glow:SetScale(2.3)
    self.icon_glow2:SetScale(2.5)
    self.icon_root:SetPosition(0, 190)
    self.glow:SetPosition(0, 160)
    if IsPackFeatured(self.iap_def.item_type) then
        self.icon_glow:Show()
        self.icon_glow2:Show()
    else
        self.icon_glow:Hide()
        self.icon_glow2:Hide()
    end


    -- Sale badge on the top right corner
    self.sale_frame:SetRotation(1.5)
    self.sale_txt:SetScale(0.85)
    self.sale_txt:SetRegionSize(90, 90)
    self.sale_txt:SetPosition(18, 28)
    self.sale_txt:SetRotation(47)
    self.sale_root:SetPosition(238, 240)


    local contentw = 510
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
    self.desc:SetMultilineTruncatedString(GetSkinDescription( self.iap_def.item_type ), 200, contentw, nil, false)
    local desc_w, desc_h = self.desc:GetRegionSize()
    local desc_x, desc_y = self.desc:GetPositionXYZ()
    self.desc:SetPosition(desc_w/2, lowest_y - desc_h/2 - 5)
    desc_x, desc_y = self.desc:GetPositionXYZ()
    if desc_w > 0 then
        lowest_y = desc_y - desc_h/2 - 5
    end

    -- Pack text below the description, if any
    self.contents_desc:SetMultilineTruncatedString(self.contents_desc:GetString(), 200, contentw, nil, false)
    local text_w, text_h = self.contents_desc:GetRegionSize()
    local text_x, text_y = self.contents_desc:GetPositionXYZ()
    self.contents_desc:SetPosition(text_w/2, lowest_y - text_h/2 - 5)
    text_x, text_y = self.contents_desc:GetPositionXYZ()
    lowest_y = text_y - text_h/2 - 5
    self.text_root:SetPosition(-250, 70)

    self.expire_txt:Hide() --don't want this on the pack popup

    -- Position price on the bottom right
    self.price_root:SetPosition(260, -270)

    -- Position buy buttons on the bottom left
    self.buy_button:SetText(STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_BTN)
    self.buy_button:SetPosition(-150, -250)
    if IsSteam() and IsPackGiftable(self.iap_def.item_type) then
		self.button_dlc:Show()
        self.button_dlc:SetPosition(-150, -190)
		self.button_dlc.item_type = self.iap_def.item_type
		self.button_dlc.steam_dlc_id = GetPackGiftDLCID(self.iap_def.item_type)

        self.buy_button:SetFocusChangeDir(MOVE_UP, self.button_dlc)
        self.button_dlc:SetFocusChangeDir(MOVE_DOWN, self.buy_button)
	else
		self.button_dlc:Hide()
		self.button_dlc.item_type = nil
		self.button_dlc.steam_dlc_id = nil

        self.buy_button:SetFocusChangeDir(MOVE_UP, nil)
	end

    -- Position divider
    self.divider:SetScale(0.55, 0.8)
    local price_h = get_price_labels_height(self)
    local divider_y = -270 + price_h + 10
    if self.button_dlc:IsVisible() and divider_y < -155 then    -- If it goes lower, it overlaps with the gift button
        divider_y = -155
    elseif divider_y < -208 then                                -- If it goes lower, it overlaps with the buy button
        divider_y = -208
    end
    self.divider:SetPosition(0, divider_y)


    ----------------------------------------------------------------------------------

    -- Display contents on the list
    local item_names = GetPurchasePackOutputItems(self.iap_def.item_type)
    local item_list = {}
    for _, item_name in ipairs(item_names) do
        table.insert(item_list, {
            item_type = GetTypeForItem(item_name),
            item_name = item_name,
            item_id = item_name,
            is_owned = TheInventory:CheckOwnership(item_name),
            owned_count = TheInventory:GetOwnedItemCountForCommerce(item_name),
        })
    end
    self.contents_scroll_list:SetItemsData(item_list)
    self.contents_count:SetString(subfmt(STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_CONTENTS_COUNT, { total_items = tostring(#item_list) }))

    ----------------------------------------------------------------------------------
    -- Position panels
    if IsPurchasePackCurrency( self.iap_def.item_type ) then
        -- Currency purchase. Don't show the contents panel
        self.contents_dialog_root:Hide()
        self.purchase_dialog_root:SetPosition(0, 0)
    else
        self.contents_dialog_root:Show()
        self.purchase_dialog_root:SetPosition(-180, 0)
    end
    ----------------------------------------------------------------------------------

    self.default_focus = self.buy_button

    -- Controller focus navigation between buttons and contents list
    if not IsPurchasePackCurrency(self.iap_def.item_type) then
        self.buy_button:SetFocusChangeDir(MOVE_RIGHT, self.contents_scroll_list)
        self.contents_scroll_list:SetFocusChangeDir(MOVE_LEFT, self.buy_button)
        if self.button_dlc:IsVisible() then
            self.button_dlc:SetFocusChangeDir(MOVE_RIGHT, self.contents_scroll_list)
        end
    end
end

function PurchasePackPopup:Close()
    TheFrontEnd:PopScreen(self)
end

function PurchasePackPopup:OnContentItemClicked(btn_widget, item_def)
    local item_name = item_def.item_name
    local item_type = GetTypeForItem(item_name)
    local skin_data = GetSkinData(item_name)

    local is_reclick = (self.selected_item_name == item_name)

    if item_type == "beard" then
        -- Cycle through beard lengths and unselect
        local character = item_name:sub(1, string.find(item_name, "_") - 1)
        if is_reclick then
            self.beard_length = self.beard_length + 1
            if self.beard_length > 3 then
                self:_DeselectContentItem()
                return
            end
        else
            self.beard_length = 1
            self.puppet:SetSkins(character, character .. "_none", {}, true)
        end
        self.puppet:SetBeardLength(self.beard_length)
        self.puppet:SetBeard(item_name)
        self.puppet:Show()
        self.icon_root:Hide()
    elseif is_reclick then
        -- Clicking the same non-beard item again unselects it
        self:_DeselectContentItem()
        return
    elseif item_type == "base" and skin_data.base_prefab then
        -- Preview this skin
        self.puppet:SetSkins(skin_data.base_prefab, item_name, {}, true)
        self.puppet.beard_length = nil
        self.puppet.animstate:ClearOverrideSymbol("beard")
        self.puppet:Show()
        self.icon_root:Hide()
    elseif IsClothingItem(item_name) then
        -- Preview the clothing on the puppet
        local clothing = {}
        clothing[item_type] = item_name
        local character = "wilson"
        for _, char in ipairs(DST_CHARACTERLIST) do
            local filter = GetAffinityFilterForHero(char)
            if filter(item_name) then
                character = char
                break
            end
        end
        self.puppet:SetSkins(character, character .. "_none", clothing, true)
        self.puppet.beard_length = nil
        self.puppet.animstate:ClearOverrideSymbol("beard")
        self.puppet:Show()
        self.icon_root:Hide()
    else
        -- Show the pack icon if we can't preview the skin
        self.puppet.beard_length = nil
        self.puppet.animstate:ClearOverrideSymbol("beard")
        self.puppet:Hide()
        self.icon_root:Show()
    end

    -- Store selection and update visible widgets
    self.selected_item_name = item_name
    local widgets = self.contents_scroll_list:GetListWidgets()
    for _, w in ipairs(widgets) do
        if w.image == btn_widget then
            w.image.frame:SetStyle_Highlight()
            w.frame:SetFadeAlpha(1)
        else
            w.image.frame:SetStyle_Normal()
            w.frame:SetFadeAlpha(0.5)
        end
    end
end

function PurchasePackPopup:_DeselectContentItem()
    self.selected_item_name = nil
    self.puppet.beard_length = nil
    self.puppet.animstate:ClearOverrideSymbol("beard")
    self.puppet:Hide()
    self.icon_root:Show()
    local widgets = self.contents_scroll_list:GetListWidgets()
    for _, w in ipairs(widgets) do
        w.image.frame:SetStyle_Normal()
        w.frame:SetFadeAlpha(0.5)
    end
end

function PurchasePackPopup:GetHelpText()
    local controller_id = TheInput:GetControllerID()
    local t = {}
    table.insert(t, TheInput:GetLocalizedControl(controller_id, CONTROL_CANCEL) .. " " .. STRINGS.UI.HELP.BACK)
    return table.concat(t, "  ")
end

function PurchasePackPopup:OnControl(control, down)
    if PurchasePackPopup._base.OnControl(self, control, down) then return true end

    if not down and control == CONTROL_CANCEL then
        self:Close()
        return true
    end
end

return {
    PurchasePackPopup = PurchasePackPopup,
    add_details = add_details,
    set_data = set_data,
    purchasefn = purchasefn,
}
