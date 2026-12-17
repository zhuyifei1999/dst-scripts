local Grid = require "widgets/grid"
local Screen = require "widgets/screen"
local TEMPLATES = require "widgets/redux/templates"
local ImageButton = require "widgets/imagebutton"
local TrueScrollArea = require "widgets/truescrollarea"
local UIAnim = require "widgets/uianim"
local Widget = require "widgets/widget"

require "skinsutils"

local SCROLL_WIDTH = 860
local SCROLL_HEIGHT = 470
local COLUMN_WIDTH = 270
local COLUMN_HEIGHT = 50

local TRANSITION_DURATION = 0.3

local PP_ON_TINT = {r=.6,g=.6,b=.6,a=1}
local PP_OFF_TINT = {r=1,g=1,b=1,a=0}

local SpinnerOptionsPopup = Class(Screen, function(self, options_to_display, on_done_fn)
    Screen._ctor(self, "SpinnerOptionsPopup")

    self.on_done_fn = on_done_fn

    self.center_root = self:AddChild(TEMPLATES.ScreenRoot())
    self.fg = self:AddChild(TEMPLATES.ReduxForeground())

    self.bg = self.center_root:AddChild(TEMPLATES.PlainBackground()) -- match MysteryBoxScreen so it looks like a fade
    self.bg.bgplate.image:SetTint(1,1,1,0)--maybe we should move this into TintTo
    self.bg.bgplate.image:TintTo(PP_OFF_TINT, PP_ON_TINT, TRANSITION_DURATION, function() self:_OpenOptions() end )

    self.proot = self.center_root:AddChild(Widget("ROOT_P"))
    self.proot:SetPosition( 0, -100, 0 )

    self.bundle_root = self.proot:AddChild(Widget("bundle_root"))

    -- Add fancy nineslice
    self.frame = self.bundle_root:AddChild(TEMPLATES.CurlyWindow(900, 440))
    self.frame:SetPosition(0, 70)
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

    if not TheInput:ControllerAttached() then
        self.back_button = self.center_root:AddChild(TEMPLATES.BackButton(
            function()
                self:_Close()
            end
        ))
    end

    self:SetOptions(options_to_display)
    self:EvaluateButtons()

    self.default_focus = self.scroll
end)

-- Enables or disables arrows according to our current item
function SpinnerOptionsPopup:EvaluateButtons()
    if self.back_button then
        self.back_button:Show()
    end
end

function SpinnerOptionsPopup:SetOptions(options_to_display)

    self.options_to_display = options_to_display

    local columns = 3

    local option_btns = {}
    local scaleX, scaleY, scaleZ
    for i, option in ipairs(self.options_to_display) do
        local btn = ImageButton(
            "images/global_redux.xml", "blank.tex", -- never used, hidden
            -- "images/global.xml", "square.tex",
            nil, nil, nil, nil, {1,1}, {0,0})

        if not scaleX then
            btn:ForceImageSize(COLUMN_WIDTH, COLUMN_HEIGHT)
            local scale = btn.image:GetScale()
            scaleX, scaleY, scaleZ = scale.x, scale.y, scale.z
        end
        
        btn:SetNormalScale(scaleX, scaleY, scaleZ)
        btn:SetFocusScale(scaleX, scaleY, scaleZ)

        btn.text:EnableWordWrap(true)
        btn:SetText(option.text)
        btn:SetFont(HEADERFONT)
        btn:SetTextSize(22)
        btn:SetTextColour(UICOLOURS.GOLD_CLICKABLE)
        btn:SetTextFocusColour(UICOLOURS.WHITE)
        btn.text:SetRegionSize(COLUMN_WIDTH - 10, COLUMN_HEIGHT)

        btn:SetOnClick(function()
            if self.on_done_fn ~= nil then
                self.on_done_fn(option.data)
            end
            self:_Close()
        end)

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

function SpinnerOptionsPopup:_OpenOptions()
    self.frame:Show()
    self.scroll:Show()
    self.scroll:MoveTo({x = -SCROLL_WIDTH/2, y = 70, z=0}, {x = -SCROLL_WIDTH/2, y = 90, z=0}, 0.125)
end


function SpinnerOptionsPopup:OnControl(control, down)
    if SpinnerOptionsPopup._base.OnControl(self, control, down) then return true end

    if not down and control == CONTROL_CANCEL then
        self:_Close()
        return true
    end
end

function SpinnerOptionsPopup:GetHelpText()
    local controller_id = TheInput:GetControllerID()
    local t = {}
    table.insert(t, TheInput:GetLocalizedControl(controller_id, CONTROL_CANCEL) .. " " .. STRINGS.UI.HELP.BACK)
    return table.concat(t, "  ")
end

function SpinnerOptionsPopup:_Close()
    if not self.closing then
        self.closing = true

        if self.back_button then
            self.back_button:Hide()
        end
        self.bundle_root:Hide()
        
        self.bg.bgplate.image:TintTo(PP_ON_TINT, PP_OFF_TINT, TRANSITION_DURATION, function()
            TheFrontEnd:PopScreen(self)
            if self.completed_cb ~= nil then
                self.completed_cb()
            end
        end)
    end
end

return SpinnerOptionsPopup
