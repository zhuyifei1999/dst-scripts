local Screen = require "widgets/screen"
local Widget = require "widgets/widget"
local Text = require "widgets/text"
local UIAnim = require "widgets/uianim"
local Image = require "widgets/image"
local Button = require "widgets/button"
local OnlineStatus = require "widgets/onlinestatus"
local PopupDialogScreen = require "screens/redux/popupdialog"
local GenericWaitingPopup = require "screens/redux/genericwaitingpopup"
local ItemBoxOpenerPopup = require "screens/redux/itemboxopenerpopup"
local Stats = require("stats")
local ImageButton = require "widgets/imagebutton"
local Puppet = require "widgets/skinspuppet"
local BuildCharacterDetailsWidget = require "widgets/redux/characterdetailswidget"
local PurchaseWidget = require "widgets/redux/purchasewidget"
local SpinnerOptionsPopup = require "screens/redux/spinneroptionspopup"
local PurchaseBoltsPopup = require "screens/redux/purchaseboltspopup"

local TEMPLATES = require("widgets/redux/templates")
require("misc_items")

local PurchasePackPopupModule = require "screens/redux/purchasepackpopup"
local PurchasePackPopup = PurchasePackPopupModule.PurchasePackPopup
local add_details = PurchasePackPopupModule.add_details
local set_data = PurchasePackPopupModule.set_data
local purchasefn = PurchasePackPopupModule.purchasefn

-------------------------------------------------------------------

local FILTER_OWNED_INDEX = 1
local FILTER_SURVIVOR_INDEX = 2
local FILTER_ITEM_INDEX = 3
local FILTER_COLLECTION_INDEX = 4
local FILTER_SORT_INDEX = 5

-- Values of the old Type filter. The main menu promo boxes send them as initial_item_key.
local MENU_ITEM_KEYS = { NEW = "new_button", ITEMS = "belongings_button", ALL = "all_button" }

local SUPPORT_VIRTUAL_IAP = false --IsConsole()

local PurchasePackScreen = nil

local function itemKeyIsCharacter(initial_item_key)
    return table.contains(DST_CHARACTERLIST, initial_item_key)
end

local function itemKeyIsUnlockableCharacter(initial_item_key)
    if initial_item_key == nil then return false end
    local character = string.match(initial_item_key, "^(.+)_none$")
    return character ~= nil and table.contains(DST_CHARACTERLIST, character)
end

-------------------------------------------------------------------
-- Resets the filters, and switches the selected menu to All
-- Looks like the Back button
--
ResetButton = Class(ImageButton, function(self, onclick)
    ImageButton._ctor(self, "images/frontend.xml", "reset_icon.tex", "reset_icon_over.tex", nil, nil, nil, {1,1}, {0,0})

    self.image:SetScale(.55)
    self:SetOnClick(onclick)

    self:SetTextColour(UICOLOURS.GOLD)
    self:SetTextFocusColour(PORTAL_TEXT_COLOUR)
    self:SetFont(NEWFONT_OUTLINE)
    self:SetDisabledFont(NEWFONT_OUTLINE)
    self:SetTextDisabledColour(UICOLOURS.GOLD)

    -- Make a clickable area and scale to actual text size.
    self.bg = self.text:AddChild(Image("images/ui.xml", "blank.tex"))

    self:SetText(STRINGS.UI.PURCHASEPACKSCREEN.RESET_FILTERS)
    local text_w, text_h = self.text:GetRegionSize()
    self.bg:ScaleToSize(text_w+50, text_h+15)
    
    local img_w, img_h = self.image:GetSize()
    img_w, img_h = self.image:GetScaledSize()
    self.image:SetPosition(-img_w/2 -text_w/2 - 5, 0)

    self:SetOnGainFocus(function()
        self:SetScale(1.05)
    end)
    self:SetOnLoseFocus(function()
        self:SetScale(1)
    end)
end)

-------------------------------------------------------------------
-- Displays IAP items
--
-- v root
-- ┌────────────────────┬──────────────────────────────────────────┐
-- │ title              │ purchase_ss.scroll_window                │ < If purchases aren't possible, a curly window displays a  
-- │┌──────────────────┐│                                          │   message instead of the scroll list
-- ││    menu_root     ││                                          │
-- ││                  ││                                          │
-- ││                  ││                                          │
-- │└──────────────────┘│                                          │
-- │                    │                                          │
-- │                    │                                          │
-- │┌──────────────────┐│                                          │
-- ││    side_panel    ││                                          │
-- ││┌────────────────┐││                                          │
-- │││filter_container│││                                          │
-- │││                │││                                          │
-- │││                │││                                          │
-- ││└────────────────┘││                                          │
-- │└──────────────────┘│                                          │
-- │ back     reset     │                                          │
-- └────────────────────┴──────────────────────────────────────────┘
--                      ^ sidebar

PurchasePackScreen = Class(Screen, function(self, prev_screen, user_profile, filter_info)
    
    TheSim:QueryServer( "https://items.kleientertainment.com/iap/dst/GetShopEpoch",
		function(result, isSuccessful, resultCode)
			if isSuccessful and resultCode == 200 then
                local res = json.decode(result)
                if res.Time ~= nil then
                    if math.abs(res.Time - os.time()) > 60 then
                        print("Shop epoch time is offset!!!", res.Time - os.time())

                        local warning = PopupDialogScreen(STRINGS.UI.PURCHASEPACKSCREEN.SHOP_EPOCH_WRONG_TITLE, STRINGS.UI.PURCHASEPACKSCREEN.SHOP_EPOCH_WRONG_BODY,
                        {
                            {text=STRINGS.UI.PURCHASEPACKSCREEN.OK, cb = function()
                                TheFrontEnd:PopScreen()
                            end },
                        }, nil, "big" )
                        TheFrontEnd:PushScreen( warning )
                    end
                end
            end
		end,
		"POST")


    self.prev_screen = prev_screen
    self.user_profile = user_profile

    --track where in the UI we came from
    local screen_flow_path = "ScreenFlow"
    for i,screen_in_stack in pairs(TheFrontEnd.screenstack) do
        screen_flow_path = screen_flow_path .. "_" .. screen_in_stack.name
    end
    Stats.PushMetricsEvent("PurchasePackScreen.entered", TheNet:GetUserID(), { url = screen_flow_path }, "is_only_local_users_data")

    Screen._ctor(self, "PurchasePackScreen")

    if filter_info == nil then filter_info = {} end --in-case we get given a nil filter_info

    self.filter_iap_type = IAP_TYPE_VIRTUAL

    if itemKeyIsUnlockableCharacter(filter_info.initial_item_key) then
        self.initial_character_key = string.match(filter_info.initial_item_key, "^(.+)_none$")
    elseif MENU_ITEM_KEYS[filter_info.initial_item_key] ~= nil then
        self.initial_menu_key = filter_info.initial_item_key
    else
        self.initial_item_key = filter_info.initial_item_key
    end
    self.initial_discount_key = filter_info.initial_discount_key
    self.refresh_bolt_count = false
    self.screen_self = self --so screens itself can pretend to be a sub-widget with a ref to the screen

    self:DoInit()

	Profile:SetShopHash( CalculateShopHash() )

	self.default_focus = self.purchase_root
end)

function PurchasePackScreen:DoInit()
    self.root = self:AddChild(TEMPLATES.ScreenRoot())

    self.bg = self.root:AddChild(TEMPLATES.PlainBackground())

	self.sidebar = self.root:AddChild(Image("images/bg_redux_dark_sidebar.xml", "dark_sidebar.tex"))
	self.sidebar:SetPosition(-RESOLUTION_X/2 + 160, 0)
	self.sidebar:SetScale(0.95, 1.01)
	self.sidebar:SetTint(0, 0, 0, .85)

    self.title = self.root:AddChild(TEMPLATES.ScreenTitle(STRINGS.UI.PURCHASEPACKSCREEN.TITLE, ""))
    self.onlinestatus = self.root:AddChild(OnlineStatus(true))

    self:_MakeMainMenu()

	self.letterbox = self:AddChild(TEMPLATES.old.ForegroundLetterbox())

    self.purchase_root = self:_BuildPurchasePanel() -- Adds filters, search and scroll list

    if self.panel_built then
        local function GetRightFocusTarget()
            if self.showing_survivors_menu and self.posse and #self.posse > 0 then
                return self.posse[1]
            end
            return self.purchase_root
        end
        self.menu:SetFocusChangeDir(MOVE_RIGHT, GetRightFocusTarget)
        if self.store_btn then
            self.menu:SetFocusChangeDir(MOVE_DOWN, self.store_btn)
            self.store_btn:SetFocusChangeDir(MOVE_UP, self.menu)
            self.store_btn:SetFocusChangeDir(MOVE_DOWN, self.side_panel)
            self.store_btn:SetFocusChangeDir(MOVE_RIGHT, GetRightFocusTarget)
            self.side_panel:SetFocusChangeDir(MOVE_UP, self.store_btn)
        else
            self.menu:SetFocusChangeDir(MOVE_DOWN, self.side_panel)
            self.side_panel:SetFocusChangeDir(MOVE_UP, self.menu)
        end
    else
        -- No pack list (overlay disabled, offline, or empty catalog) - nothing to show
        self.menu:UnselectAll()
        for _, item in ipairs(self.menu.items) do
            item:Disable()
        end
    end

    -- If an unlockable character was passed in from the wardrobe, navigate to it
    if self.initial_character_key ~= nil then
        self.survivors_button:Click()
        self.current_survivor = self.initial_character_key
    end

    -- If an item was passed in from the wardrobe, navigate to it
    if self.initial_item_key ~= nil then
        self.all_button:Click()

        if self.initial_item_key ~= nil and self.filters[FILTER_SURVIVOR_INDEX] ~= nil then
            self.filters[FILTER_SURVIVOR_INDEX].spinner:SetSelected(self.initial_item_key)
        end
    end

    -- Map the old type filter keys to the menu buttons.
    if self.initial_menu_key ~= nil then
        -- Stop the sale autoselect in RefreshScreen from replacing this view.
        self.selected_sale_button = true
        self[MENU_ITEM_KEYS[self.initial_menu_key]]:Click()
    end

    -- Map the old Discount filter keys to the menu buttons.
    if IsNotConsole() and self.initial_discount_key ~= nil and self.initial_character_key == nil then
        if self.initial_discount_key == "SALE" then
            if self:IsAnySaleActive() then
                self.sale_button:Click()
            end
        elseif self.initial_discount_key == "BUNDLE" then
            -- Stop the sale auto-select in RefreshScreen from replacing the Bundles view.
            self.selected_sale_button = true
            self.bundles_button:Click()
        end
    end

    self:RefreshScreen()

    if not TheInput:ControllerAttached() then

        -- Back button
        self.back_button = self.root:AddChild(TEMPLATES.BackButton(
                function()
                    self:Close()
                end
            ))

        -- Reset button
        if self.panel_built then
            self.reset_button = self.root:AddChild(ResetButton(
                    function()
                        self:ResetFilters()
                    end
                ))
            self.reset_button:SetPosition(-330, -310)
        end
    end

    self.update_timer = 0
end

function PurchasePackScreen:ResetFilters()
    if not self.panel_built then
        return -- no search bar or filters (empty catalog, offline, or overlay disabled)
    end

    self.searchbox.textbox:SetString("")
    -- clear the last search so typing the same text again starts a new search.
    self.entered_string = nil

    if self.filters[FILTER_OWNED_INDEX] ~= nil then
        self.filters[FILTER_OWNED_INDEX].spinner:SetSelected("ALL")
    end
    if self.filters[FILTER_SURVIVOR_INDEX] ~= nil then
        self.filters[FILTER_SURVIVOR_INDEX].spinner:SetSelected("ALL")
    end
    if self.filters[FILTER_ITEM_INDEX] ~= nil then
        self.filters[FILTER_ITEM_INDEX].spinner:SetSelected("ALL")
    end
    if self.filters[FILTER_COLLECTION_INDEX] ~= nil then
        self.filters[FILTER_COLLECTION_INDEX].spinner:SetSelected("ALL")
    end
    if self.filters[FILTER_SORT_INDEX] ~= nil then
        self.filters[FILTER_SORT_INDEX].spinner:SetSelected("RECENT")
    end

    -- Click() does nothing on a selected button so refresh the list here.
    if self.all_button:IsSelected() then
        self:RefreshScreen()
    else
        self.all_button:Click()
    end
end

function PurchasePackScreen:GetIAPDefs( no_filter_or_sort )
    local unvalidated_iap_defs = TheItems:GetIAPDefs()
    local all_iap_defs = {}
    local latest_release_pack = 0
    for _,iap in ipairs(unvalidated_iap_defs) do

        -- FIXME: ricardo, remove
        --iap.sale_end = os.time() + 1000
        --iap.sale_percent = 25

        -- Don't show items unless we have data/strings to describe them.
        if MISC_ITEMS[iap.item_type] then
            latest_release_pack = math.max(latest_release_pack, GetReleaseGroup(iap.item_type))

            if SUPPORT_VIRTUAL_IAP then -- Retrieve only the right type of iap
                if self.filter_iap_type and iap.iap_type == self.filter_iap_type then
                    table.insert(all_iap_defs, iap)
                end
            else
                table.insert(all_iap_defs, iap)
            end
        else
            print("Missing def for IAP", iap.item_type)
        end
    end

    if no_filter_or_sort then
        return all_iap_defs
    end

    --Filter here!!!
    local iap_defs = {}
    for _,iap in ipairs(all_iap_defs) do
        local is_valid_with_filters = true

        for _,filter in pairs(self.filters) do
            if filter.name == "OWNED" then
                local filter_data = filter.spinner:GetSelectedData()
                if filter_data == "UNOWNED" then
                    if OwnsSkinPack(iap.item_type) then
                        is_valid_with_filters = false
                    end
                end

            elseif filter.name == "SURVIVOR" then
                local filter_data = filter.spinner:GetSelectedData()
                if filter_data == "ALL" then
                    --all good
                elseif not DoesPackHaveSkinsForCharacter( iap.item_type, filter_data ) then
                    is_valid_with_filters = false
                end

            elseif filter.name == "ITEM" then
                local filter_data = filter.spinner:GetSelectedData()
                if filter_data == "ALL" then
                    --all good
                elseif filter_data == self.initial_item_key and not itemKeyIsCharacter(self.initial_item_key) then
                    --specific item passed in
                    if not DoesPackHaveItem( iap.item_type, self.initial_item_key ) then
                        is_valid_with_filters = false
                    end
                end
            elseif filter.name == "COLLECTION" then
                local filter_data = filter.spinner:GetSelectedData()
                if filter_data == "ALL" then
                    --all good
                else
                    local pack_collection = GetPackCollection(iap.item_type)
                    local filter_collection = STRINGS.SKIN_TAG_CATEGORIES.COLLECTION[filter_data]
                    if pack_collection ~= filter_collection then
                        is_valid_with_filters = false
                    end
                end
            end
        end
        -- Also check the category button filtering
        if self.new_button:IsSelected() and GetReleaseGroup(iap.item_type) ~= latest_release_pack then
            is_valid_with_filters = false
        end
        if self.bundles_button:IsSelected() and not IsPackABundle(iap.item_type) then
            is_valid_with_filters = false
        end
        if self.sale_button:IsSelected() and not IsSaleActive(iap) then
            is_valid_with_filters = false
        end
        if self.survivors_button:IsSelected() and self.current_survivor and not DoesPackUnlockSurvivor( iap.item_type, self.current_survivor ) then
            is_valid_with_filters = false
        end
        if self.belongings_button:IsSelected() and not DoesPackHaveBelongings(iap.item_type) then
            is_valid_with_filters = false
        end
        -- Search box filter
        if self.searchbox ~= nil then
            local search_str = TrimString(string.upper(self.searchbox.textbox:GetString()))
            if search_str ~= "" then
                local found = false

                local name = GetSkinName(iap.item_type)
                if name ~= nil and search_match(search_str, string.upper(name)) then
                    found = true
                end

                if not found then
                    local collection_name = GetPackCollection(iap.item_type)
                    if collection_name ~= nil and search_match(search_str, string.upper(collection_name)) then
                        found = true
                    end
                end

                if not found then
                    local desc = GetSkinDescription(iap.item_type)
                    if desc ~= nil and search_match(search_str, string.upper(desc)) then
                        found = true
                    end
                end

                if not found then
                    is_valid_with_filters = false
                end
            end
        end

        if is_valid_with_filters then
            table.insert(iap_defs, iap)
        end
    end

    if self.filters[FILTER_SORT_INDEX] and self.filters[FILTER_SORT_INDEX].spinner:GetSelectedData() == "RECENT" then
        table.sort(iap_defs, _ShopSortRecent)
    elseif self.filters[FILTER_SORT_INDEX] and self.filters[FILTER_SORT_INDEX].spinner:GetSelectedData() == "PRICE_ASC" then
        table.sort(iap_defs, _ShopSortPriceAsc)
    elseif self.filters[FILTER_SORT_INDEX] and self.filters[FILTER_SORT_INDEX].spinner:GetSelectedData() == "DISCOUNT_DESC" then
        table.sort(iap_defs, _ShopSortDiscountDesc)
    end
    return iap_defs
end

function _ShopSortRecent(a, b)
    if MISC_ITEMS[a.item_type].release_group == MISC_ITEMS[b.item_type].release_group then
        return MISC_ITEMS[a.item_type].display_order < MISC_ITEMS[b.item_type].display_order
    else
        return MISC_ITEMS[a.item_type].release_group > MISC_ITEMS[b.item_type].release_group
    end
end

function _ShopSortPriceAsc(a, b)
    local price_a = GetPriceFromIAPDef(a, IsSaleActive(a))
    local price_b = GetPriceFromIAPDef(b, IsSaleActive(b))
    if price_a == price_b then
        if MISC_ITEMS[a.item_type].release_group == MISC_ITEMS[b.item_type].release_group then
            return MISC_ITEMS[a.item_type].display_order < MISC_ITEMS[b.item_type].display_order
        else
            return MISC_ITEMS[a.item_type].release_group > MISC_ITEMS[b.item_type].release_group
        end
    else
        return price_a < price_b
    end
end

local function _GetTotalSavings(iap_def)
    local sale_active = IsSaleActive(iap_def)
    local current_price = GetPriceFromIAPDef(iap_def, sale_active)
    local is_pack_bundle, total_value = IsPackABundle(iap_def.item_type)
    local original_price = is_pack_bundle and total_value or GetPriceFromIAPDef(iap_def, false)
    return original_price - current_price
end

function _ShopSortDiscountDesc(a, b)
    local discount_a = _GetTotalSavings(a)
    local discount_b = _GetTotalSavings(b)
    if discount_a == discount_b then
        if MISC_ITEMS[a.item_type].release_group == MISC_ITEMS[b.item_type].release_group then
            return MISC_ITEMS[a.item_type].display_order < MISC_ITEMS[b.item_type].display_order
        else
            return MISC_ITEMS[a.item_type].release_group > MISC_ITEMS[b.item_type].release_group
        end
    else
        return discount_a > discount_b
    end
end

local label_width = 72
local widget_width = 210
local FILTER_HEIGHT = 30
local FILTER_SPACING = 3
local total_width = label_width + widget_width + FILTER_SPACING
local bg_width = FILTER_SPACING + total_width + FILTER_SPACING + 10
local bg_height = FILTER_HEIGHT + 2


function PurchasePackScreen:_CreateSpinnerFilter( parent, name, text, spinnerOptions, show_options_popup )

    local group = TEMPLATES.LabelSpinner(text, spinnerOptions, label_width, widget_width, FILTER_HEIGHT, FILTER_SPACING, CHATFONT, 20)
    parent:AddChild(group)
    group.bg = group:AddChild(TEMPLATES.ListItemBackground(bg_width, bg_height))
    group.bg:MoveToBack()

    group.label:SetHAlign(ANCHOR_LEFT)
    group.spinner:EnablePendingModificationBackground()
    group.spinner:SetOnChangedFn(
        function(...)
            self:RefreshScreen()
        end)

    group.name = name

    -- Add another button to the right of the spinner that opens a popup with all the options in a grid
    if show_options_popup then

        group.optionsicon = group:AddChild( ImageButton("images/global_redux.xml", "listbtn.tex", "listbtn_over.tex", "listbtn_disabled.tex", "listbtn_down.tex", nil,{1,1}, {0,0}) )
        group.optionsicon:ForceImageSize(FILTER_HEIGHT, FILTER_HEIGHT)
        group.optionsicon:SetPosition(150, 0)

        group.optionsicon:SetOnClick(function()
            local options_popup = SpinnerOptionsPopup(spinnerOptions, function(selected_data)
                group.spinner:SetSelected(selected_data)
                self:RefreshScreen()
            end)
            TheFrontEnd:PushScreen( options_popup )
        end)
    end

    return group
end

local function build_survivor_options()
    local survivor_options = { { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_ALL, data = "ALL" } }
    for _,character in pairs(DST_CHARACTERLIST) do
        if character ~= "wonkey" then --no wonkey skins in packs... yet??? maybe one day???
            table.insert(survivor_options, { text = STRINGS.NAMES[string.upper(character)], data = character })
        end
    end

    return survivor_options
end

local function build_item_options(initial_item_key)
    local item_options = { { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_ALL, data = "ALL" } }
    
    if initial_item_key ~= nil then
        if not itemKeyIsCharacter(initial_item_key) then
            table.insert(item_options, 1, { text = GetSkinName(initial_item_key), data = initial_item_key })
        end
    end

    return item_options
end

local function build_collection_options()
    local collection_options = { { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_ALL, data = "ALL" } }
    for prettyname, name in orderedPairs(table.invert(STRINGS.SKIN_TAG_CATEGORIES.COLLECTION)) do
        table.insert( collection_options, { text = prettyname, data = name } )
    end

    return collection_options
end

function PurchasePackScreen:_MakeMainMenu()

    self.menu_root = self.root:AddChild(Widget("menu_root"))
    self.menu_root:SetPosition(-5, 205)

    local function MakeMenuButton(text, onclick)
        local btn = TEMPLATES.MenuButton(text)
        btn:SetOnClick(function()
            self.menu:UnselectAll()
            self.showing_survivors_menu = false -- Shows the packs list again
            self.current_survivor = nil         -- Moves out of showing specific-survivor sets
            btn:Select()
            onclick()
            self:RefreshScreen()
        end)
        return btn
    end

    self.all_button         = MakeMenuButton(STRINGS.UI.PURCHASEPACKSCREEN.FILTER_ALL,           function() self:OnMenuBtnAll() end)
    self.new_button         = MakeMenuButton(STRINGS.UI.PURCHASEPACKSCREEN.FILTER_NEW,           function() self:OnMenuBtnNew() end)
    self.bundles_button     = MakeMenuButton(STRINGS.UI.PURCHASEPACKSCREEN.FILTER_BUNDLE,        function() self:OnMenuBtnBundle() end)
    self.sale_button        = MakeMenuButton(STRINGS.UI.PURCHASEPACKSCREEN.GO_TO_SALES,          function() self:OnMenuBtnSale() end)
    self.survivors_button   = MakeMenuButton(STRINGS.UI.PURCHASEPACKSCREEN.FILTER_SURVIVORS,     function() self:OnMenuBtnSurvivors() end)
    self.belongings_button  = MakeMenuButton(STRINGS.UI.PURCHASEPACKSCREEN.FILTER_ITEMS,         function() self:OnMenuBtnBelongings() end)

	local menu_items = {
        {widget = self.sale_button},
        {widget = self.belongings_button},
        {widget = self.survivors_button},
        {widget = self.bundles_button},
        {widget = self.all_button},
        {widget = self.new_button},
    }

    self.menu = self.menu_root:AddChild(TEMPLATES.StandardMenu(menu_items, 38, nil, nil, true))

    self.sale_button:Hide()

    self.menu:UnselectAll()
    self.new_button:Select()
end

function PurchasePackScreen:_MakeSurvivorsMenu()

    self.survivors_root = self.root:AddChild(Widget("survivors_root"))
    self.survivors_text = self.survivors_root:AddChild(Widget("survivors_text")) -- Contains text
    self.survivors_puppets = self.survivors_root:AddChild(Widget("survivors_puppets")) -- Contains puppets

    -- Info text
    local contentw = 500
    self.title = self.survivors_text:AddChild(Text(HEADERFONT, 44*0.6, nil, UICOLOURS.GOLD_SELECTED))
    self.title:SetString(STRINGS.UI.PURCHASEPACKSCREEN.SURVIVORS_MENU_TITLE)
    self.title:SetMultilineTruncatedString(STRINGS.UI.PURCHASEPACKSCREEN.SURVIVORS_MENU_TITLE, 200, contentw, nil, false)
    local title_w, title_h = self.title:GetRegionSize()
    local title_x, title_y = self.title:GetPositionXYZ()
    self.title:SetPosition(title_w/2, -title_h/2)
    title_x, title_y = self.title:GetPositionXYZ()
    self.text = self.survivors_text:AddChild(Text(HEADERFONT, 27*0.6, nil, UICOLOURS.GOLD_UNIMPORTANT))
    self.text:SetMultilineTruncatedString(STRINGS.UI.PURCHASEPACKSCREEN.SURVIVORS_MENU_BODY, 200, contentw, nil, false)
    local text_w, text_h = self.text:GetRegionSize()
    local text_x, text_y = self.text:GetPositionXYZ()
    self.text:SetPosition(text_w/2, title_y - title_h/2 - text_h/2 - 5)

    -- Add glow
    self.survivors_glow = self.survivors_root:AddChild(Image("images/lobbyscreen.xml", "glow.tex"))
	self.survivors_glow:SetScale(6, 4)
	self.survivors_glow:SetTint(202/255, 174/255, 117/255, .25)
    self.survivors_glow:SetClickable(false)
    self.survivors_glow:MoveToBack()

    self.survivors_glow2 = self.survivors_root:AddChild(Image("images/lobbyscreen.xml", "glow.tex"))
	self.survivors_glow2:SetScale(3, 3)
	self.survivors_glow2:SetTint(215/255, 210/255, 157/255, .25)
    self.survivors_glow2:SetClickable(false)
    self.survivors_glow2:MoveToBack()

    -- Find survivors unlockable by packs
    local no_filter = true
    local iap_defs = self:GetIAPDefs(no_filter)
    self.survivors_list = GetSurvivorsFromPacks(iap_defs)

    local x_off = 114
    local y_off = -150

    local x = 0
    local y = 0
    local offset = 0

    -- Add puppets for each unlockable survivor
    self.posse = {}
    for k, survivor_id in pairs( self.survivors_list ) do
        local puppet = self.survivors_puppets:AddChild(Puppet( 15, 40 ))
        puppet.add_change_emote_for_idle = true
        puppet:SetScale(1.8)
        puppet:AddShadow()
        puppet:SetPosition(x * x_off + offset * (x_off/2), y * y_off)

        local clothing = self.user_profile:GetSkinsForCharacter(survivor_id)
        local clothing = self.user_profile:GetSkinsForCharacter(survivor_id)
        puppet:SetSkins(survivor_id, nil, {}, true)

        table.insert( self.posse, puppet )

        x = x + 1
        if k == 6 then
            x = 0
            y = y + 1
            offset = 1
        end
        if k == 12 then
            x = 0
            y = y + 1
            offset = 0
        end
    end

    -- Layout
    self.survivors_root:SetPosition(0, 50)
	self.survivors_glow:SetPosition(160, 60)
	self.survivors_glow2:SetPosition(160, 60)
    self.survivors_text:SetPosition(-50, 220)
    self.survivors_puppets:SetPosition(0,0)

    -- Add a puppet selection indicator
    self.puppet_selection = self.survivors_puppets:AddChild(Image("images/global_redux.xml", "puppet_focus.tex"))
    self.puppet_selection:SetScale(.6)
    self.puppet_selection:Hide()
    self.puppet_selection:MoveToBack()
    self.puppet_selection_y_offset = 45
    local puppet_pos = self.posse[1]:GetPosition()
    puppet_pos.y = puppet_pos.y + self.puppet_selection_y_offset
    self.puppet_selection:SetPosition(puppet_pos.x, puppet_pos.y)

    -- Hide selection when the puppets lose focus
    self.survivors_puppets:SetOnLoseFocus(function()
        self.puppet_selection:Hide()
    end)

end

function PurchasePackScreen:_MakeSurvivorDetails()
    self.survivor_details = self.root:AddChild(BuildCharacterDetailsWidget())
    self.survivor_details:SetPosition(380, 0)
    self.survivor_details:Hide()
end

function PurchasePackScreen:_AddSearchBar(parent)

    self.searchbox = parent:AddChild(Widget("search"))

    self.searchbox.box_size = 300
    self.searchbox.box_height = 40

    self.searchbox.textbox_root = self.searchbox:AddChild(TEMPLATES.StandardSingleLineTextEntry(nil, self.searchbox.box_size, self.searchbox.box_height))
    self.searchbox.textbox = self.searchbox.textbox_root.textbox
    self.searchbox.textbox:SetTextLengthLimit(16)
    self.searchbox.textbox:SetForceEdit(true)
    self.searchbox.textbox:EnableWordWrap(false)
    self.searchbox.textbox:EnableScrollEditWindow(true)
    self.searchbox.textbox:SetPassControlToScreen(CONTROL_SCROLLBACK, true) -- Allows the screen to pass scroll inputs to the list even if the text box has focus
    self.searchbox.textbox:SetPassControlToScreen(CONTROL_SCROLLFWD, true)
    self.searchbox.textbox:SetHelpTextEdit("")
    self.searchbox.textbox:SetHelpTextApply(STRINGS.UI.WARDROBESCREEN.SEARCH)
    self.searchbox.textbox:SetTextPrompt(STRINGS.UI.WARDROBESCREEN.SEARCH, UICOLOURS.GREY)
    self.searchbox.textbox.prompt:SetHAlign(ANCHOR_MIDDLE)
    self.searchbox.textbox.OnTextEntered = function()
        if self.search_delay then
            self.search_delay:Cancel()
            self.search_delay = nil
        end

        self:RefreshScreen()
        if IsNotConsole() then
            self.searchbox.textbox:SetEditing(true)
        end
        self.entered_string = self.searchbox.textbox:GetString() --just used for filter on input below, so we can avoid triggering a second refresh
    end
    self.searchbox.textbox.OnTextInputted = function()
        if self.search_delay then
            self.search_delay:Cancel()
            self.search_delay = nil
        end

        if self.entered_string ~= self.searchbox.textbox:GetString() then
            self.search_delay = self.inst:DoTaskInTime(0.25, function()
                self.searchbox.textbox:OnTextEntered()
            end)
        end
    end

    -- If searchbox ends up focused, highlight the textbox so we can tell something is focused.
    self.searchbox:SetOnGainFocus( function() self.searchbox.textbox:OnGainFocus() end )
    self.searchbox:SetOnLoseFocus( function() self.searchbox.textbox:OnLoseFocus() end )

    self.searchbox.focus_forward = self.searchbox.textbox
end

function PurchasePackScreen:_BuildPurchasePanel()
    local purchase_ss = self.root:AddChild(Widget("purchase_ss"))

    self.filters = {}

    -- Overlay is how we display purchasing.
    if PLATFORM == "WIN32_RAIL" or TheNet:IsNetOverlayEnabled() then
        local iap_defs = self:GetIAPDefs(true)

        if #iap_defs == 0 then
            local msg = TheInventory:HasSupportForOfflineSkins() and (TheFrontEnd:GetIsOfflineMode() or not TheNet:IsOnlineMode()) and STRINGS.UI.MAINSCREEN.STORE_DISABLE or STRINGS.UI.PURCHASEPACKSCREEN.FAILED_TO_LOAD
            local dialog = purchase_ss:AddChild(TEMPLATES.CurlyWindow(400, 200, "", nil, nil, msg))
            dialog:SetPosition(200, 0)
            purchase_ss.focus_forward = dialog
        else
            purchase_ss:SetPosition(40,0)

            local function ScrollWidgetsCtor(context, index)
                return PurchaseWidget( self )
            end
            local function ScrollWidgetApply(context, widget, data, index)
                widget:ApplyDataToWidget(data)
            end

            purchase_ss.scroll_window = purchase_ss:AddChild(Widget("scroll_window"))

			purchase_ss.scroll_window.grid = purchase_ss.scroll_window:AddChild(
				TEMPLATES.ScrollingGrid(
                    iap_defs,
                    {
                        context = {},
                        widget_width  = 396,
                        widget_height = 166,
                        num_visible_rows = 4.1,
                        num_columns      = 2,
                        item_ctor_fn = ScrollWidgetsCtor,
                        apply_fn     = ScrollWidgetApply,
                        scrollbar_offset = -45,
						scrollbar_height_offset = -80,
                        scissor_pad = 140,
                        scroll_per_click = 0.5,
                        start_padding = 30,
                        end_padding = 30,
                    }
                )
			)
            purchase_ss.scroll_window:SetPosition(135, 0)
            purchase_ss.focus_forward = purchase_ss.scroll_window.grid

            -- Find the correct grid item to focus
            local function GetGridFocusWidget()
                local grid = purchase_ss.scroll_window.grid
                local itemfocus = grid.itemfocus or 1
                local currentindex = itemfocus - grid.displayed_start_index
                local target = grid.widgets_to_update[currentindex]
                if target and target.enabled then
                    grid.itemfocus = itemfocus
                    return target
                end
                for i = 1, #grid.widgets_to_update do
                    if grid.widgets_to_update[i].enabled then
                        grid.itemfocus = i + grid.displayed_start_index
                        return grid.widgets_to_update[i]
                    end
                end
                return nil
            end

            -- Override focus_forward on list_root so focus lands on the first visible item
            purchase_ss.scroll_window.grid.list_root.focus_forward = GetGridFocusWidget

            --We need to inject this call to DoFocusHookups because the widgets are going to muck with the SetFocusChangedDir
            local oldRefreshView = purchase_ss.scroll_window.grid.RefreshView
            purchase_ss.scroll_window.grid.RefreshView = function(self)
				purchase_ss.scroll_window.grid.list_root.grid:DoFocusHookups()
				oldRefreshView(self)
            end

            self.panel_built = true

            self.side_panel = self.root:AddChild(Widget("side_panel"))
            self.side_panel:SetPosition(-443, -80)

            -------------------------------------------------------------------
            -- Filters
            self.filter_container = self.side_panel:AddChild(Widget("filters"))

            local owned_options = { { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_ALL, data = "ALL" }, { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_UNOWNED, data = "UNOWNED" } }
            self.filters[FILTER_OWNED_INDEX] = self:_CreateSpinnerFilter( self.filter_container, "OWNED", STRINGS.UI.PURCHASEPACKSCREEN.OWNED_FILTER, owned_options )

            local survivor_options = build_survivor_options()
            local show_characters_popup = true
            self.filters[FILTER_SURVIVOR_INDEX] = self:_CreateSpinnerFilter( self.filter_container,  "SURVIVOR", STRINGS.UI.PURCHASEPACKSCREEN.SURVIVOR_FILTER, survivor_options, show_characters_popup )

            if self.initial_item_key then
                local type_options = build_item_options( self.initial_item_key )
                self.filters[FILTER_ITEM_INDEX] = self:_CreateSpinnerFilter( self.filter_container,  "ITEM", STRINGS.UI.PURCHASEPACKSCREEN.ITEM_FILTER, type_options )
            end

            local collection_options = build_collection_options()
            local show_collections_popup = true
            self.filters[FILTER_COLLECTION_INDEX] = self:_CreateSpinnerFilter( self.filter_container,  "COLLECTION", STRINGS.UI.PURCHASEPACKSCREEN.COLLECTION_FILTER, collection_options, show_collections_popup )

            local sort_options = {
                { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_SORT_RECENT, data = "RECENT" }, 
                { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_SORT_PRICE_ASC, data = "PRICE_ASC" },
                { text = STRINGS.UI.PURCHASEPACKSCREEN.FILTER_SORT_DISCOUNT_DESC, data = "DISCOUNT_DESC" }
            }
            self.filters[FILTER_SORT_INDEX] = self:_CreateSpinnerFilter( self.filter_container, "SORT", STRINGS.UI.PURCHASEPACKSCREEN.SORT_FILTER, sort_options )

            -- Stack filters vertically
            local ordered_filters = {}
            for i = 1, FILTER_SORT_INDEX do
                if self.filters[i] then
                    table.insert(ordered_filters, self.filters[i])
                end
            end

            local filters_height = 0
            for idx, spinner in ipairs(ordered_filters) do
                spinner:SetPosition( 0, (idx-1) * -(FILTER_HEIGHT + FILTER_SPACING) )
                filters_height = filters_height + FILTER_HEIGHT + FILTER_SPACING

                if idx > 1 then
                    spinner:SetFocusChangeDir(MOVE_UP, ordered_filters[idx-1])
                end
                if idx < #ordered_filters then
                    spinner:SetFocusChangeDir(MOVE_DOWN, ordered_filters[idx+1])
                end
            end
            -- Position filters above the back/reset buttons
            self.filter_container:SetPosition(0, -210 + filters_height)

            -------------------------------------------------------------------
            -- Add search bar above the filters
            self:_AddSearchBar(self.side_panel)
            self.searchbox:SetPosition(7, -170 + filters_height) -- Above the filters. Moves when there are additional filters
            local filters_and_search_height = filters_height + self.searchbox.box_height + 10

            self.side_panel.focus_forward = self.filters[1]
            self.side_panel:SetFocusChangeDir(MOVE_RIGHT, function()
                if self.showing_survivors_menu and self.posse and #self.posse > 0 then
                    return self.posse[1]
                end
                return GetGridFocusWidget()
            end)
            purchase_ss.scroll_window.grid:SetFocusChangeDir(MOVE_LEFT, self.side_panel)

            -- Empty list label. It gets resized when showing a survivor's details
            self.empty_txt = purchase_ss.scroll_window:AddChild(Text(CHATFONT, 26, STRINGS.UI.PURCHASEPACKSCREEN.EMPTY_AFTER_FILTER))
            self.empty_txt:EnableWordWrap(true)
            self.empty_txt:Hide()

            if SUPPORT_VIRTUAL_IAP then

                -- Display bolts count
                self.bolts_widget = self.side_panel:AddChild(TEMPLATES.BoltCounter(TheInventory:GetVirtualIAPCurrencyAmount()))
                local w, h = self.bolts_widget:GetSize()
                self.bolts_widget:SetPosition(-145, -175 + filters_and_search_height + h/2) -- Above the search bar. Moves when there are additional filters
                self.bolts = TheInventory:GetVirtualIAPCurrencyAmount()

                -- Add a frame behind the bolts widget
                self.bolts_frame = self.bolts_widget:AddChild(Image("images/global_redux.xml", "bolts_frame.tex"))
                self.bolts_frame:MoveToBack()
                self.bolts_frame:SetScale(0.65)
                self.bolts_frame:SetPosition(122, -5)

                -- And a button to show the currency store
                self.store_btn = self.bolts_widget:AddChild(ImageButton("images/global_redux.xml", "button_carny_square_normal.tex", "button_carny_square_hover.tex", "button_carny_square_disabled.tex", "button_carny_square_down.tex"))
                self.store_btn:SetOnClick( function() self:OnBoltsShopBtn() end )
                self.store_btn:SetScale(0.5)
                self.store_btn:SetPosition(270, -4)
                -- With a store icon
                self.store_icon = self.store_btn:AddChild(Image("images/global_redux.xml", "icon_shop.tex"))
                self.store_icon:SetScale(0.5)
                self.store_icon:SetPosition(0, 0)

                self.filter_iap_types = self.side_panel:AddChild( Widget("side_panel"))
                self.filter_iap_types:SetScale(0.75)
                self.filter_iap_types:SetPosition( 0, 60 )

                self.currency_needed_txt = self.side_panel:AddChild(Text(CHATFONT, 26))
                self.currency_needed_txt:EnableWordWrap(true)
                self.currency_needed_txt:SetRegionSize(250, 200)
            end
        end
    else
        local buttons = {
            {
                text = STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_OVERLAY_REQUIRED_HELP,
                cb = function()
                    VisitURL("https://support.steampowered.com/kb_article.php?ref=9394-yofv-0014")
                end
            },
        }
        local title = STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_OVERLAY_REQUIRED_TITLE
        local body = STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_OVERLAY_REQUIRED_BODY
        if IsRail() then
            title = STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_OVERLAY_REQUIRED_TITLE_RAIL
            body = STRINGS.UI.PURCHASEPACKSCREEN.PURCHASE_OVERLAY_REQUIRED_BODY_RAIL
        end
        local dialog = purchase_ss:AddChild(TEMPLATES.CurlyWindow(400, 200, title, buttons, nil, body ))
        purchase_ss.focus_forward = dialog
    end

    return purchase_ss
end

function PurchasePackScreen:OnBoltsShopBtn()
    -- Get currency packs only
    self.filter_iap_type = IAP_TYPE_REAL
    local iap_defs = self:GetIAPDefs()

    -- Restore the filter to show virtual item packs
    self.filter_iap_type = IAP_TYPE_VIRTUAL

    local bolts_popup = PurchaseBoltsPopup(iap_defs, function()
        self:RefreshScreen()
    end)
    TheFrontEnd:PushScreen( bolts_popup )
end

function PurchasePackScreen:OnMenuBtnAll()
    
end

function PurchasePackScreen:OnMenuBtnNew()
    
end

function PurchasePackScreen:OnMenuBtnBundle()

end

function PurchasePackScreen:OnMenuBtnSale()

end

function PurchasePackScreen:OnMenuBtnSurvivors()
    -- Show the survivors menu if purchases are possible
    local iap_defs = self:GetIAPDefs(true)
    if #iap_defs == 0 then
        return
    end

    -- Show unlockable-survivors menu
    self.showing_survivors_menu = true
    self.current_survivor = nil
end

function PurchasePackScreen:OnMenuBtnBelongings()
    
end

function PurchasePackScreen:IsAnySaleActive()
    local no_filter = true
    for _,iap in pairs(self:GetIAPDefs(no_filter)) do
        if IsSaleActive(iap) then
            return true
        end
    end
    return false
end

function PurchasePackScreen:RefreshScreen()
    local iap_defs = self:GetIAPDefs()
    if self.purchase_root.scroll_window ~= nil then
        if #iap_defs == 0 then

            -- Set the empty text to the right width, based on whether we're showing the unlockable character details
            self.empty_txt:SetRegionSize(self.current_survivor and 200 or 400, 200)
            self.empty_txt:SetPosition(self.current_survivor and -200 or 0, 0)

            self.empty_txt:Show()
        else
            self.empty_txt:Hide()
        end

        -- Add empty items when a survivor is selected, so there's room for the details panel
        if self.current_survivor then
            local new_list = {}
            for _, iap in ipairs(iap_defs) do
                table.insert(new_list, iap)
                table.insert(new_list, {is_blank=true})
            end
            iap_defs = new_list
        end

        self.purchase_root.scroll_window.grid:SetItemsData(iap_defs)
    end

    if SUPPORT_VIRTUAL_IAP and self.panel_built then

        if self.refresh_bolt_count then --don't refresh until we're explicitely asked to, to ensure we see the animation
            self.refresh_bolt_count = false

            if self.view_currency_for_def ~= nil then
                self.currency_needed_txt:Show()

				local sale_active, sale_duration = IsSaleActive(self.view_currency_for_def)
                local value = GetPriceFromIAPDef( self.view_currency_for_def, sale_active )
                local currency_needed = value - TheInventory:GetVirtualIAPCurrencyAmount()

                if currency_needed > 0 then
                    self.currency_needed_txt:SetString( subfmt(STRINGS.UI.PURCHASEPACKSCREEN.CURRENCY_NEEDED, { currency_needed = currency_needed, chest_name = GetSkinName(self.view_currency_for_def.item_type) }) )
                else
                    self.currency_needed_txt:SetString( subfmt(STRINGS.UI.PURCHASEPACKSCREEN.CURRENCY_OK, { chest_name = GetSkinName(self.view_currency_for_def.item_type) }) )
                    purchasefn( self, self.view_currency_for_def, sale_active and self.view_currency_for_def.sale_percent or 0)
                end
            end

            local new_bolts = TheInventory:GetVirtualIAPCurrencyAmount()
            if new_bolts ~= self.bolts then
                self.bolts_widget:SetCount(new_bolts, true)
                self.bolts = new_bolts
            end
        end
    end

    -- Show the sale button if there is a sale active
    if self:IsAnySaleActive() then
        self.sale_button:Show()
        if not self.selected_sale_button -- Autoselect the sale button if there's a sale
        and not (self.initial_character_key or self.initial_item_key) -- But not if a specific character or item was passed in
        then
            self.sale_button:Click()
            self.selected_sale_button = true
        end
    else
        self.sale_button:Hide()
    end

    if not self.survivors_menu_built then
        self.showing_survivors_menu = false -- Whether the survivors are currently showing
        self.current_survivor = nil         -- The currently selected survivor
        self:_MakeSurvivorsMenu()
        self:_MakeSurvivorDetails()
        self:_RefreshPuppets()
        self.survivors_menu_built = true
    end

    -- When the survivors are being shown, hide the regular scroll view
    if self.showing_survivors_menu then
        self.purchase_root:Hide()
        self.survivors_root:Show()
    else
        self.purchase_root:Show()
        self.survivors_root:Hide()
    end

    -- If an unlockable survivor is selected, show the details panel
    if self.current_survivor then
        self.survivor_details:Show()
        self.survivor_details:SetPortrait(self.current_survivor)
    else
        self.survivor_details:Hide()
    end

end

function PurchasePackScreen:_RefreshPuppets()

    local keys = shuffledKeys(self.survivors_list)
    for k, rand_key in pairs(keys) do
        local prefab = self.survivors_list[rand_key]
        local clothing = self.user_profile:GetSkinsForCharacter(prefab)
        self.posse[k]:SetSkins(prefab, clothing.base, clothing, true)

        self.posse[k]:SetOnClick(function()
            self.last_clicked_puppet = k
            self.showing_survivors_menu = false
            self.current_survivor = prefab
            self:RefreshScreen()
            if self.purchase_root.scroll_window then
                self.purchase_root.scroll_window.grid:ForceItemFocus(1)
            end
        end )

        self.posse[k]:SetOnGainFocus(function()
            local old_pos = self.puppet_selection:GetPosition()
            local new_pos = self.posse[k]:GetPosition()
            new_pos.y = new_pos.y + self.puppet_selection_y_offset
            self.puppet_selection:MoveTo(old_pos, new_pos, 0.11)
            self.puppet_selection:Show()
        end)
        -- self.posse[k]:SetOnLoseFocus(function()
        --     -- self.puppet_selection:Hide()
        -- end)

        if k == 1 then
            self.posse[k]:SetFocusChangeDir(MOVE_LEFT, self.side_panel)
        end

        if IsRestrictedCharacter( prefab ) and not IsCharacterOwned( prefab ) then
            self.posse[k]:Sit()
        end
    end

    -- Set up left/right navigation between puppets
    for k = 1, #self.posse do
        if k > 1 then
            self.posse[k]:SetFocusChangeDir(MOVE_LEFT, self.posse[k-1]) -- On the first puppet, left should jump to sidebar
        end
        if k < #self.posse then
            self.posse[k]:SetFocusChangeDir(MOVE_RIGHT, self.posse[k+1])
        end
    end
end

function PurchasePackScreen:UpdateFilterToItem(item_key)
    -- 'View <character> Chests' in the unowned character warning passes <character>_none'
    local character = itemKeyIsUnlockableCharacter(item_key) and string.match(item_key, "^(.+)_none$") or nil
    if character ~= nil then
        if not self.panel_built then
            return
        end
        self:ResetFilters() -- the item, survivor, collection and search filters could hide the character's chests
        self.survivors_button:Click() -- selects the Survivors tab; GetIAPDefs only applies current_survivor when it is selected
        self.showing_survivors_menu = false
        self.current_survivor = character
        self:RefreshScreen()
        if self.purchase_root.scroll_window ~= nil then
            self.purchase_root.scroll_window.grid:ForceItemFocus(1)
        end
        return
    end

    if self.filters[FILTER_ITEM_INDEX] == nil then
        return
    end

    self.initial_item_key = item_key

    local item_options = build_item_options( self.initial_item_key )

    self.filters[FILTER_ITEM_INDEX].spinner:SetOptions(item_options)
    self.filters[FILTER_ITEM_INDEX].spinner:SetSelected(self.initial_item_key)
end


function PurchasePackScreen:OnBecomeActive()
    PurchasePackScreen._base.OnBecomeActive(self)

    if not self.shown then
        self:Show()
    end

    self:RefreshScreen()
    self:_RefreshPuppets()

    self.leaving = nil

    --Just in-case we came direct from the main menu, the music might not be playing
    if not TheFrontEnd:GetSound():PlayingSound("FEMusic") and (self.prev_screen == nil or self.prev_screen.musictask == nil) then
        self.started_sound = true
        TheFrontEnd:GetSound():PlaySound("dontstarve/HUD/Together_HUD/collectionscreen/music/jukebox", "FEMusic")
    end

    DisplayInventoryFailedPopup( self )
end

function PurchasePackScreen:Close()

    -- If we're showing survivor-unlock packs, go back to the list of unlockable survivors instead of closing the screen
    if self.current_survivor then
        self.showing_survivors_menu = true
        self.current_survivor = nil
        self:RefreshScreen()
        if self.last_clicked_puppet and self.posse[self.last_clicked_puppet] then
            self.posse[self.last_clicked_puppet]:SetFocus()
        end
        return
    end

    if self.started_sound then
        TheFrontEnd:GetSound():KillSound("FEMusic")
    end
    TheFrontEnd:FadeBack()
end

function PurchasePackScreen:_GetFocusedFilterWithOptions()
    for _, filter in pairs(self.filters) do
        if filter.optionsicon and filter.focus then
            return filter
        end
    end
    return nil
end

function PurchasePackScreen:OnControl(control, down)
    if PurchasePackScreen._base.OnControl(self, control, down) then return true end

    -- Scroll the list when the mouse wheel is used, even if the search box has focus
    if down and (control == CONTROL_SCROLLBACK or control == CONTROL_SCROLLFWD) then
        if self.purchase_root and self.purchase_root.scroll_window and self.purchase_root.scroll_window.grid then
            local scroll_amt = (control == CONTROL_SCROLLBACK) and -self.purchase_root.scroll_window.grid.scroll_per_click or self.purchase_root.scroll_window.grid.scroll_per_click
            self.purchase_root.scroll_window.grid:Scroll(scroll_amt)
            return true
        end
    end

    if not down and control == CONTROL_CANCEL then
        self:Close()
        return true
    end

    if not down and control == CONTROL_ACCEPT then
        local filter = self:_GetFocusedFilterWithOptions()
        if filter then
            filter.optionsicon:Click()
            return true
        end
    end

    if not down and control == CONTROL_MENU_MISC_1 and self.panel_built then
        self:ResetFilters()
        return true
    end
end

function PurchasePackScreen:GetHelpText()
    local controller_id = TheInput:GetControllerID()
    local t = {}
    table.insert(t, TheInput:GetLocalizedControl(controller_id, CONTROL_CANCEL) .. " " .. STRINGS.UI.SERVERLISTINGSCREEN.BACK)
    if self.panel_built then
        table.insert(t, TheInput:GetLocalizedControl(controller_id, CONTROL_MENU_MISC_1) .. " " .. STRINGS.UI.PURCHASEPACKSCREEN.RESET_FILTERS)
    end
    if self:_GetFocusedFilterWithOptions() then
        table.insert(t, TheInput:GetLocalizedControl(controller_id, CONTROL_ACCEPT) .. " " .. STRINGS.UI.PURCHASEPACKSCREEN.FILTER_SHOW_ALL)
    end
    return table.concat(t, "  ")
end


function PurchasePackScreen:OnUpdate(dt)
--TheSim:ProfilerPush("PurchasePackScreen:OnUpdate")

    self.update_timer = self.update_timer + dt
    if self.update_timer > 1.0 then
        self.update_timer = 0
		if self.purchase_root.scroll_window then
			self.purchase_root.scroll_window.grid:RefreshView()
		end
    end

    for _,puppet in pairs( self.posse ) do
        puppet:EmoteUpdate(dt)
    end

--TheSim:ProfilerPop()
end


return PurchasePackScreen

