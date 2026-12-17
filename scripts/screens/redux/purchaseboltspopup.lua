local Screen = require "widgets/screen"
local Widget = require "widgets/widget"
local Grid = require "widgets/grid"
local PurchaseWidget = require "widgets/redux/purchasewidget"
local TrueScrollArea = require "widgets/truescrollarea"
local Text = require "widgets/text"
local UIAnim = require "widgets/uianim"

local TEMPLATES = require("widgets/redux/templates")
require("misc_items")

-------------------------------------------------------------------
-- Displays a listing of bolt-packs for console

local SCROLL_WIDTH = 780
local SCROLL_HEIGHT = 470
local COLUMN_WIDTH = 396
local COLUMN_HEIGHT = 166

local TRANSITION_DURATION = 0.3

local PP_ON_TINT = {r=.6,g=.6,b=.6,a=1}
local PP_OFF_TINT = {r=1,g=1,b=1,a=0}

local PurchaseBoltsPopup = Class(Screen, function(self, iaps, on_done_fn)
    Screen._ctor(self, "PurchaseBoltsPopup")

    self.on_done_fn = on_done_fn

    self.center_root = self:AddChild(TEMPLATES.ScreenRoot())
    self.fg = self:AddChild(TEMPLATES.ReduxForeground())

    self.bg = self.center_root:AddChild(TEMPLATES.PlainBackground()) -- match MysteryBoxScreen so it looks like a fade
    self.bg.bgplate.image:SetTint(1,1,1,0)--maybe we should move this into TintTo
    self.bg.bgplate.image:TintTo(PP_OFF_TINT, PP_ON_TINT, TRANSITION_DURATION, function() self:_ShowList() end )

    self.proot = self.center_root:AddChild(Widget("ROOT_P"))
    self.proot:SetPosition( 130, -100, 0 )

    self.bundle_root = self.proot:AddChild(Widget("bundle_root"))

    -- Add fancy nineslice
    self.frame = self.bundle_root:AddChild(TEMPLATES.CurlyWindow(780, 440))
    self.frame:SetPosition(10, 70)
    self.frame:Hide()
    
    -- Options grid
    self.options_grid = Grid()

    -- Scroll area
	local context_data = {widget = self.options_grid, offset = {x = 0, y = 0}, size = {w = SCROLL_WIDTH, height = 0} }
    local scissor_data = {x = 0, y = -SCROLL_HEIGHT/2, width = SCROLL_WIDTH, height = SCROLL_HEIGHT}
	local scrollbar_data = { scroll_per_click = 20*3 }
    self.scroll = self.bundle_root:AddChild(TrueScrollArea(context_data, scissor_data, scrollbar_data))
    self.scroll:SetPosition(-SCROLL_WIDTH/2, 90)
    self.scroll:Hide()

    self:AddChild(TEMPLATES.ReduxForeground())

    -- Display bolts count
    self.bolts_widget = self.center_root:AddChild(TEMPLATES.BoltCounter(TheInventory:GetVirtualIAPCurrencyAmount()))
    local w, h = self.bolts_widget:GetSize()
    self.bolts_widget:SetPosition(-600, -210)
    self.bolts = TheInventory:GetVirtualIAPCurrencyAmount()

    -- Add a frame behind the bolts widget
    self.bolts_frame = self.bolts_widget:AddChild(Image("images/global_redux.xml", "bolts_frame.tex"))
    self.bolts_frame:MoveToBack()
    self.bolts_frame:SetScale(0.65)
    self.bolts_frame:SetPosition(80, -5)

    if not TheInput:ControllerAttached() then
        self.back_button = self.center_root:AddChild(TEMPLATES.BackButton(
                function()
                    self:Close()
                end
            ))
    end

    self:SetOptions(iaps)
    self.default_focus = self.scroll
end)

function PurchaseBoltsPopup:SetOptions(iaps)

    self.iaps = iaps

    local columns = 2

    local option_btns = {}
    local scaleX, scaleY, scaleZ
    for i, iap in ipairs(self.iaps) do
        
        local btn = PurchaseWidget(self)
        btn:ApplyDataToWidget(iap)

        table.insert(option_btns, btn)
    end

    self.options_grid:FillGrid(columns, COLUMN_WIDTH, COLUMN_HEIGHT, option_btns)

    -- Update scroll area offset and size to match the filled grid
    local num_rows = math.ceil(#option_btns / columns)
    local content_height = num_rows * COLUMN_HEIGHT
    self.scroll.context.offset.x = SCROLL_WIDTH/2 - (columns - 1) * COLUMN_WIDTH / 2
    self.scroll.context.offset.y = SCROLL_HEIGHT/2 - COLUMN_HEIGHT/2
    self.scroll.scroll_pos_end = math.max(0, content_height - SCROLL_HEIGHT)
    self.scroll:RefreshView()
end

function PurchaseBoltsPopup:_ShowList()
    self.frame:Show()
    self.scroll:Show()
    self.scroll:MoveTo({x = -SCROLL_WIDTH/2, y = 70, z=0}, {x = -SCROLL_WIDTH/2, y = 90, z=0}, 0.125)
end

function PurchaseBoltsPopup:OnBecomeActive()
	Screen.OnBecomeActive(self)
	
    -- Update bolts count
    local new_bolts = TheInventory:GetVirtualIAPCurrencyAmount()
    if new_bolts ~= self.bolts then
        self.bolts_widget:SetCount(new_bolts, true)
        self.bolts = new_bolts
    end
end

function PurchaseBoltsPopup:Close()
    if self.back_button then
        self.back_button:Hide()
    end
    TheFrontEnd:PopScreen(self)
end

function PurchaseBoltsPopup:OnControl(control, down)
    if PurchaseBoltsPopup._base.OnControl(self, control, down) then return true end

    if not down and control == CONTROL_CANCEL then
        self:Close()
        return true
    end
end

function PurchaseBoltsPopup:GetHelpText()
    local controller_id = TheInput:GetControllerID()
    local t = {}
    table.insert(t, TheInput:GetLocalizedControl(controller_id, CONTROL_CANCEL) .. " " .. STRINGS.UI.HELP.BACK)
    return table.concat(t, "  ")
end

return PurchaseBoltsPopup
