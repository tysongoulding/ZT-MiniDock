local _, NS = ...

local optionsFrame = CreateFrame("Frame", "ZT_ConsolidateOptionsFrame", UIParent, "BackdropTemplate")
optionsFrame:SetSize(380, 440)
optionsFrame:SetPoint("CENTER")
optionsFrame:SetFrameStrata("DIALOG")
optionsFrame:SetMovable(true)
optionsFrame:EnableMouse(true)
optionsFrame:RegisterForDrag("LeftButton")
optionsFrame:SetScript("OnDragStart", optionsFrame.StartMoving)
optionsFrame:SetScript("OnDragStop", optionsFrame.StopMovingOrSizing)
optionsFrame:SetClampedToScreen(true)
optionsFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
})
optionsFrame:Hide()

local title = optionsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 0, -18)
title:SetText("ZT-MiniDock Settings")

local closeBtn = CreateFrame("Button", nil, optionsFrame, "UIPanelCloseButton")
closeBtn:SetPoint("TOPRIGHT", -6, -6)

-- Layout Toggle (Horizontal / Vertical)
local layoutLabel = optionsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
layoutLabel:SetPoint("TOPLEFT", 22, -52)
layoutLabel:SetText("Panel Layout:")

local layoutBtn = CreateFrame("Button", nil, optionsFrame, "UIPanelButtonTemplate")
layoutBtn:SetSize(130, 24)
layoutBtn:SetPoint("LEFT", layoutLabel, "RIGHT", 12, 0)

local function UpdateLayoutButtonText()
    local isVert = ZT_ConsolidateDB and ZT_ConsolidateDB.layout == "VERTICAL"
    layoutBtn:SetText(isVert and "Vertical" or "Horizontal")
end

layoutBtn:SetScript("OnClick", function()
    if ZT_ConsolidateDB.layout == "VERTICAL" then
        ZT_ConsolidateDB.layout = "HORIZONTAL"
    else
        ZT_ConsolidateDB.layout = "VERTICAL"
    end
    UpdateLayoutButtonText()
    NS.RefreshLayout()
end)

-- Auto-consolidate new addons checkbox
local autoCheck = CreateFrame("CheckButton", nil, optionsFrame, "UICheckButtonTemplate")
autoCheck:SetPoint("TOPLEFT", 18, -84)
autoCheck.text = autoCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
autoCheck.text:SetPoint("LEFT", autoCheck, "RIGHT", 4, 0)
autoCheck.text:SetText("Auto-consolidate newly detected addons")
autoCheck:SetScript("OnClick", function(self)
    ZT_ConsolidateDB.autoConsolidate = self:GetChecked() and true or false
end)

-- Free Move, Lock, and Snap to Minimap
local freeMoveCheck = CreateFrame("CheckButton", nil, optionsFrame, "UICheckButtonTemplate")
freeMoveCheck:SetPoint("TOPLEFT", 18, -110)
freeMoveCheck.text = freeMoveCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
freeMoveCheck.text:SetPoint("LEFT", freeMoveCheck, "RIGHT", 4, 0)
freeMoveCheck.text:SetText("Free Move")

local lockCheck = CreateFrame("CheckButton", nil, optionsFrame, "UICheckButtonTemplate")
lockCheck:SetPoint("LEFT", freeMoveCheck.text, "RIGHT", 16, 0)
lockCheck.text = lockCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
lockCheck.text:SetPoint("LEFT", lockCheck, "RIGHT", 4, 0)
lockCheck.text:SetText("Lock")

local snapBtn = CreateFrame("Button", nil, optionsFrame, "UIPanelButtonTemplate")
snapBtn:SetSize(115, 22)
snapBtn:SetPoint("LEFT", lockCheck.text, "RIGHT", 14, 0)
snapBtn:SetText("Snap to Minimap")

freeMoveCheck:SetScript("OnClick", function(self)
    ZT_ConsolidateDB.freeMove = self:GetChecked() and true or false
    NS.UpdateMinimapButtonPosition()
end)

lockCheck:SetScript("OnClick", function(self)
    ZT_ConsolidateDB.locked = self:GetChecked() and true or false
end)

snapBtn:SetScript("OnClick", function()
    NS.SnapToMinimap()
    freeMoveCheck:SetChecked(false)
end)

-- Select All / Select None / Rescan buttons
local selectAllBtn = CreateFrame("Button", nil, optionsFrame, "UIPanelButtonTemplate")
selectAllBtn:SetSize(90, 22)
selectAllBtn:SetPoint("TOPLEFT", 22, -146)
selectAllBtn:SetText("Select All")
selectAllBtn:SetScript("OnClick", function()
    for _, key in ipairs(NS.orderedKeys) do
        ZT_ConsolidateDB.addons[key] = true
    end
    NS.RefreshLayout()
    NS.RefreshOptionsList()
end)

local selectNoneBtn = CreateFrame("Button", nil, optionsFrame, "UIPanelButtonTemplate")
selectNoneBtn:SetSize(90, 22)
selectNoneBtn:SetPoint("LEFT", selectAllBtn, "RIGHT", 8, 0)
selectNoneBtn:SetText("Select None")
selectNoneBtn:SetScript("OnClick", function()
    for _, key in ipairs(NS.orderedKeys) do
        ZT_ConsolidateDB.addons[key] = false
    end
    NS.RefreshLayout()
    NS.RefreshOptionsList()
end)

local rescanBtn = CreateFrame("Button", nil, optionsFrame, "UIPanelButtonTemplate")
rescanBtn:SetSize(90, 22)
rescanBtn:SetPoint("LEFT", selectNoneBtn, "RIGHT", 8, 0)
rescanBtn:SetText("Rescan")
rescanBtn:SetScript("OnClick", function()
    NS.ScanMinimapButtons()
    NS.RefreshOptionsList()
end)

-- Scrollable list of detected minimap addons
local listBg = CreateFrame("Frame", nil, optionsFrame, "BackdropTemplate")
listBg:SetPoint("TOPLEFT", 20, -176)
listBg:SetPoint("BOTTOMRIGHT", -20, 22)
listBg:SetBackdrop({
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
listBg:SetBackdropColor(0.05, 0.05, 0.05, 0.7)
listBg:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)

local scrollFrame = CreateFrame("ScrollFrame", "ZT_ConsolidateOptionsScroll", listBg, "UIPanelScrollFrameTemplate")
scrollFrame:SetPoint("TOPLEFT", 8, -8)
scrollFrame:SetPoint("BOTTOMRIGHT", -28, 8)

local scrollChild = CreateFrame("Frame", nil, scrollFrame)
scrollChild:SetSize(300, 1)
scrollFrame:SetScrollChild(scrollChild)

local checkboxes = {}

function NS.RefreshOptionsList()
    if not ZT_ConsolidateDB then return end
    UpdateLayoutButtonText()
    autoCheck:SetChecked(ZT_ConsolidateDB.autoConsolidate)
    freeMoveCheck:SetChecked(ZT_ConsolidateDB.freeMove)
    lockCheck:SetChecked(ZT_ConsolidateDB.locked)

    for _, cb in ipairs(checkboxes) do
        cb:Hide()
    end

    local yOffset = -4
    for i, key in ipairs(NS.orderedKeys) do
        local entry = NS.discoveredButtons[key]
        local cb = checkboxes[i]
        if not cb then
            cb = CreateFrame("CheckButton", nil, scrollChild, "UICheckButtonTemplate")
            cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            checkboxes[i] = cb
        end

        cb:SetPoint("TOPLEFT", 4, yOffset)
        cb.label:SetText(entry.label)
        cb:SetChecked(ZT_ConsolidateDB.addons[key] and true or false)
        cb:SetScript("OnClick", function(self)
            ZT_ConsolidateDB.addons[key] = self:GetChecked() and true or false
            NS.RefreshLayout()
        end)
        cb:Show()

        yOffset = yOffset - 24
    end

    scrollChild:SetHeight(math.max(1, -yOffset + 8))
end

function NS.ToggleOptions()
    if optionsFrame:IsShown() then
        optionsFrame:Hide()
    else
        NS.ScanMinimapButtons()
        NS.RefreshOptionsList()
        optionsFrame:Show()
    end
end
