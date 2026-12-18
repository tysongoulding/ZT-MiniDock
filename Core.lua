local ADDON_NAME, NS = ...

-- SavedVariables defaults
local DEFAULTS = {
    layout = "HORIZONTAL", -- "HORIZONTAL" or "VERTICAL"
    autoConsolidate = true, -- Automatically consolidate newly discovered minimap buttons
    minimapAngle = 180, -- Default left side of minimap
    freeMove = false,
    locked = false,
    freePos = nil,
    iconSize = 32,
    spacing = 6,
    padding = 10,
    addons = {}, -- [buttonKey] = true (consolidate) | false (keep on minimap)
}

-- Blizzard / internal frames to never consolidate
local IGNORED_FRAMES = {
    ["ZT_ConsolidateMinimapButton"] = true,
    ["ZT_ConsolidatePanel"] = true,
    ["MinimapBackdrop"] = true,
    ["MinimapZoomIn"] = true,
    ["MinimapZoomOut"] = true,
    ["MiniMapTracking"] = true,
    ["MiniMapTrackingFrame"] = true,
    ["MiniMapMailFrame"] = true,
    ["MiniMapBattlefieldFrame"] = true,
    ["GameTimeFrame"] = true,
    ["TimeManagerClockButton"] = true,
    ["MiniMapWorldMapButton"] = true,
    ["MinimapZoneTextButton"] = true,
    ["MinimapToggleButton"] = true,
    ["MinimapNorthTag"] = true,
    ["MinimapCompassTexture"] = true,
    ["MiniMapPing"] = true,
    ["QueueStatusMinimapButton"] = true,
    ["GarrisonLandingPageMinimapButton"] = true,
    ["ExpansionLandingPageMinimapButton"] = true,
}

NS.discoveredButtons = {} -- [key] = { frame = frame, key = key, label = label, origParent = ..., origPoints = ..., origScale = ... }
NS.orderedKeys = {}

local function CopyDefaults(src, dst)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

local function GetButtonKey(frame)
    local name = frame:GetName()
    if name and name ~= "" then
        return name
    end
    return tostring(frame)
end

local function GetFriendlyLabel(key)
    local label = key
    label = label:gsub("^LibDBIcon10_", "")
    label = label:gsub("MinimapButton$", "")
    label = label:gsub("MinimapIcon$", "")
    label = label:gsub("_Minimap$", "")
    return label
end

local function IsConsolidatableButton(frame)
    if not frame or type(frame) ~= "table" then return false end
    if not frame:IsShown() then return false end
    if not frame:IsObjectType("Button") then return false end

    local name = frame:GetName()
    if not name or name == "" then return false end
    if IGNORED_FRAMES[name] then return false end
    if frame.isZTConsolidateIgnored then return false end

    -- Ignore map pin frames (Questie, HandyNotes, GatherMate, HereBeDragons, etc.)
    if name:match("^QuestieFrame") or name:match("^HBDPin") or name:match("^GatherMatePin") or name:match("^HandyNotesPin") then
        return false
    end

    -- Ignore tiny/invisible helper frames or oversized frames
    local w, h = frame:GetSize()
    if w < 16 or h < 16 or w > 48 or h > 48 then
        return false
    end

    return true
end

local function SaveOriginalState(entry)
    local f = entry.frame
    if entry.saved then return end
    entry.origParent = f:GetParent()
    entry.origScale = f:GetScale()
    entry.origPoints = {}
    for i = 1, f:GetNumPoints() do
        local p, rel, rp, x, y = f:GetPoint(i)
        table.insert(entry.origPoints, { p, rel, rp, x, y })
    end
    entry.saved = true
end

local function RestoreOriginalState(entry)
    local f = entry.frame
    if not entry.saved then return end
    f:SetParent(entry.origParent or Minimap)
    f:SetScale(entry.origScale or 1)
    f:ClearAllPoints()
    if #entry.origPoints > 0 then
        for _, pt in ipairs(entry.origPoints) do
            f:SetPoint(pt[1], pt[2], pt[3], pt[4], pt[5])
        end
    else
        f:SetPoint("CENTER", Minimap, "CENTER", 0, 0)
    end
    f:Show()
end

-- Create the main popup panel
local panel = CreateFrame("Frame", "ZT_ConsolidatePanel", UIParent, "BackdropTemplate")
panel:SetFrameStrata("DIALOG")
panel:SetClampedToScreen(true)
panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
panel:SetBackdropColor(0.08, 0.08, 0.1, 0.92)
panel:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)
panel:Hide()
NS.panel = panel

-- Empty state text
local emptyText = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
emptyText:SetPoint("CENTER", panel, "CENTER", 0, 0)
emptyText:SetText("No icons consolidated.\nRight-click button for settings.")
emptyText:Hide()

-- Create the single minimap toggle button
local miniBtn = CreateFrame("Button", "ZT_ConsolidateMinimapButton", Minimap)
miniBtn:SetSize(32, 32)
miniBtn:SetFrameStrata("MEDIUM")
miniBtn:SetFrameLevel(8)
miniBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
miniBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
miniBtn:RegisterForDrag("LeftButton")

local bg = miniBtn:CreateTexture(nil, "BACKGROUND")
bg:SetSize(24, 24)
bg:SetPoint("CENTER", 0, 0)
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

local icon = miniBtn:CreateTexture(nil, "ARTWORK")
icon:SetSize(22, 22)
icon:SetPoint("CENTER", 0, 0)
icon:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
icon:SetVertexColor(0.08, 0.25, 0.55, 1)

local ztText = miniBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
ztText:SetPoint("CENTER", 0, 0)
ztText:SetText("|cff00ccffZ|r|cffffd100T|r")

local border = miniBtn:CreateTexture(nil, "OVERLAY")
border:SetSize(52, 52)
border:SetPoint("TOPLEFT", 0, 0)
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function UpdateMinimapButtonPosition()
    miniBtn:ClearAllPoints()
    if ZT_ConsolidateDB.freeMove and ZT_ConsolidateDB.freePos then
        local p = ZT_ConsolidateDB.freePos
        miniBtn:SetPoint(p.point or "CENTER", UIParent, p.relativePoint or "CENTER", p.x or 0, p.y or 0)
    else
        local angle = math.rad(ZT_ConsolidateDB.minimapAngle or 180)
        local radius = (Minimap:GetWidth() / 2) + 10
        local x = math.cos(angle) * radius
        local y = math.sin(angle) * radius
        miniBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end
end
NS.UpdateMinimapButtonPosition = UpdateMinimapButtonPosition

function NS.SnapToMinimap()
    ZT_ConsolidateDB.freeMove = false
    ZT_ConsolidateDB.freePos = nil
    ZT_ConsolidateDB.minimapAngle = 180
    UpdateMinimapButtonPosition()
end

miniBtn:SetMovable(true)
miniBtn:SetClampedToScreen(true)

miniBtn:SetScript("OnDragStart", function(self)
    if ZT_ConsolidateDB.locked then return end
    if ZT_ConsolidateDB.freeMove then
        self:StartMoving()
    else
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            ZT_ConsolidateDB.minimapAngle = angle
            UpdateMinimapButtonPosition()
        end)
    end
end)

miniBtn:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    if ZT_ConsolidateDB.freeMove then
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        ZT_ConsolidateDB.freePos = { point = point, relativePoint = relPoint, x = x, y = y }
    end
end)

miniBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("ZT-MiniDock", 1, 0.82, 0)
    GameTooltip:AddLine("Left-Click: Toggle consolidated icons", 1, 1, 1)
    GameTooltip:AddLine("Right-Click: Open settings", 1, 1, 1)
    GameTooltip:AddLine("Drag: Move around minimap", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

miniBtn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Dynamic grid calculation based on addon count & layout
function NS.CalculateGrid(count, layout)
    if count <= 0 then
        return 1, 1
    end
    if layout == "VERTICAL" then
        local cols = (count <= 3) and 1 or 2
        if count > 12 then cols = 3 end
        local rows = math.ceil(count / cols)
        return cols, rows
    else
        -- HORIZONTAL (default)
        local cols = math.min(count, 4)
        if count > 12 then cols = 5 end
        local rows = math.ceil(count / cols)
        return cols, rows
    end
end

function NS.RefreshLayout()
    local db = ZT_ConsolidateDB
    local active = {}

    for _, key in ipairs(NS.orderedKeys) do
        local entry = NS.discoveredButtons[key]
        if entry and entry.frame then
            if db.addons[key] then
                SaveOriginalState(entry)
                table.insert(active, entry)
            else
                RestoreOriginalState(entry)
            end
        end
    end

    local count = #active
    local iconSize = db.iconSize or 32
    local baseSpacing = db.spacing or 6
    local padding = db.padding or 10

    -- Dynamic spacing adjustment based on number of consolidated addons
    local dynamicSpacing = baseSpacing
    if count > 12 then
        dynamicSpacing = math.max(3, baseSpacing - 2)
    elseif count <= 4 and count > 0 then
        dynamicSpacing = baseSpacing + 2
    end

    if count == 0 then
        panel:SetSize(180, 60)
        emptyText:Show()
    else
        emptyText:Hide()
        local cols, rows = NS.CalculateGrid(count, db.layout)
        local width = (padding * 2) + (cols * iconSize) + ((cols - 1) * dynamicSpacing)
        local height = (padding * 2) + (rows * iconSize) + ((rows - 1) * dynamicSpacing)
        panel:SetSize(width, height)

        for i, entry in ipairs(active) do
            local idx = i - 1
            local col, row
            if db.layout == "VERTICAL" then
                col = math.floor(idx / rows)
                row = idx % rows
            else
                col = idx % cols
                row = math.floor(idx / cols)
            end

            local x = padding + (col * (iconSize + dynamicSpacing))
            local y = -padding - (row * (iconSize + dynamicSpacing))

            local f = entry.frame
            f:SetParent(panel)
            f:SetScale(1)
            f:SetAlpha(1)
            if not entry.hookedAlpha then
                entry.hookedAlpha = true
                local guard = false
                hooksecurefunc(f, "SetAlpha", function(self, a)
                    if guard then return end
                    if ZT_ConsolidateDB and ZT_ConsolidateDB.addons[key] and a < 0.99 then
                        guard = true
                        self:SetAlpha(1)
                        guard = false
                    end
                end)
            end
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
            f:SetFrameStrata("DIALOG")
            f:SetFrameLevel(panel:GetFrameLevel() + 2)
            f:Show()
        end
    end

    -- Anchor panel neatly next to the minimap button
    panel:ClearAllPoints()
    panel:SetPoint("RIGHT", miniBtn, "LEFT", -8, 0)
end

function NS.ScanMinimapButtons()
    local db = ZT_ConsolidateDB
    local children = { Minimap:GetChildren() }
    local foundNew = false

    for _, child in ipairs(children) do
        if IsConsolidatableButton(child) then
            local key = GetButtonKey(child)
            if not NS.discoveredButtons[key] then
                NS.discoveredButtons[key] = {
                    frame = child,
                    key = key,
                    label = GetFriendlyLabel(key),
                    saved = false,
                }
                table.insert(NS.orderedKeys, key)
                if db.addons[key] == nil then
                    db.addons[key] = db.autoConsolidate
                end
                foundNew = true
            end
        end
    end

    table.sort(NS.orderedKeys, function(a, b)
        return NS.discoveredButtons[a].label:lower() < NS.discoveredButtons[b].label:lower()
    end)

    NS.RefreshLayout()
    if foundNew and NS.RefreshOptionsList then
        NS.RefreshOptionsList()
    end
end

miniBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
        if NS.ToggleOptions then
            NS.ToggleOptions()
        end
    else
        if panel:IsShown() then
            panel:Hide()
        else
            NS.ScanMinimapButtons()
            panel:Show()
        end
    end
end)

-- Event handling
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        ZT_ConsolidateDB = CopyDefaults(DEFAULTS, ZT_ConsolidateDB)
        UpdateMinimapButtonPosition()
        -- Delay initial scan slightly so other addons finish creating their minimap buttons
        C_Timer.After(1.5, function()
            NS.ScanMinimapButtons()
        end)
    end
end)

-- Slash commands
SLASH_ZTCONSOLIDATE1 = "/ztc"
SLASH_ZTCONSOLIDATE2 = "/ztconsolidate"
SlashCmdList["ZTCONSOLIDATE"] = function(msg)
    msg = (msg or ""):lower():trim()
    if msg == "toggle" then
        if panel:IsShown() then panel:Hide() else NS.ScanMinimapButtons(); panel:Show() end
    elseif msg == "rescan" then
        NS.ScanMinimapButtons()
        print("|cff00ccffZT-MiniDock:|r Rescanned minimap icons.")
    else
        if NS.ToggleOptions then
            NS.ToggleOptions()
        end
    end
end
