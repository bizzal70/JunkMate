local addonName, ns = ...

-- Tidy up's to-do list away from the bank. Each time the bank is open,
-- JunkMate keeps a copy of what's in it (this character's bank; saved, so
-- it's there after logging out). With that and your bags, the to-do list is
-- worked out again whenever something changes: your bags (mailing, selling,
-- looting), logging in (another character's professions now known), a
-- profession window read. A small Tidy up icon on the minimap shows how many
-- things there are to do; hover it for the list, click it to keep the list
-- on screen.

local function Number(value)
    return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end

----------------------------------------------------------------------------
-- The bank, remembered
----------------------------------------------------------------------------

function ns.SnapshotBank()
    if not (ns.db and ns.bankOpen) then return false end
    local key = ns.MyCharacter and ns.MyCharacter()
    if not key then return false end
    local containers = ns.BankContainers()
    local slots = 0
    for _, bag in ipairs(containers) do
        local ok, count = pcall(C_Container.GetContainerNumSlots, bag)
        slots = slots + (ok and Number(count) or 0)
    end
    -- Nothing readable: the bank window isn't really there; keep the last copy.
    if slots == 0 then return false end
    local list = {}
    for _, item in ipairs(ns.ContainerItems(containers)) do
        list[#list + 1] = { bag = item.bag, slot = item.slot, itemID = item.itemID, count = item.count, quality = item.quality,
            bound = item.bound, noValue = item.noValue, link = item.link, icon = item.icon }
    end
    ns.db.bankSnapshots = type(ns.db.bankSnapshots) == "table" and ns.db.bankSnapshots or {}
    ns.db.bankSnapshots[key] = { items = list, slots = slots, when = time() }
    return true
end

-- This character's bank as last seen: { items (fresh copies, marked as in
-- the bank), slots, when }, or nil when it's never been opened.
function ns.BankSnapshot()
    local key = ns.db and ns.MyCharacter and ns.MyCharacter()
    local saved = key and type(ns.db.bankSnapshots) == "table" and ns.db.bankSnapshots[key]
    if type(saved) ~= "table" or type(saved.items) ~= "table" then return nil end
    local items = {}
    for _, item in ipairs(saved.items) do
        local copy = {}
        for field, value in pairs(item) do copy[field] = value end
        copy.inBank, copy.locked = true, false
        items[#items + 1] = copy
    end
    return { items = items, slots = Number(saved.slots) or #items, when = Number(saved.when) }
end

----------------------------------------------------------------------------
-- The list
----------------------------------------------------------------------------

local todo, todoWhen, dirty = nil, nil, true

-- The to-do list now: { lines = { { text, r, g, b, group } }, count (things
-- to do), bankWhen (when the bank was last seen), atBank }, or nil before
-- the bank has ever been opened on this character.
function ns.TidyTodo()
    if not ns.db then return nil end
    if not dirty and todo then return todo end
    local snapshot
    if not ns.bankOpen then
        snapshot = ns.BankSnapshot()
        if not snapshot then return nil end
    end
    local ok, plan, stats = ns.Try("TidyPlan", ns.TidyPlan, snapshot)
    if snapshot and ns.InvalidateSurvey then ns.InvalidateSurvey() end
    if not ok or type(stats) ~= "table" then return todo end
    local moves, marks = 0, 0
    for _, row in ipairs(plan or {}) do
        if row.move then moves = moves + 1 elseif row.mark then marks = marks + 1 end
    end
    local okSummary, summary = ns.Try("TidySummary", ns.TidySummary, stats, moves, marks, snapshot ~= nil)
    if not okSummary then return todo end
    local count = 0
    for _, line in ipairs(summary.todo) do
        if not line.done then count = count + 1 end
    end
    todo = { lines = summary.todo, count = count, bankWhen = snapshot and snapshot.when or time(), atBank = snapshot == nil }
    todoWhen, dirty = time(), false
    return todo
end

----------------------------------------------------------------------------
-- The icon on the minimap
----------------------------------------------------------------------------

local icon = CreateFrame("Button", addonName .. "TidyButton", Minimap)
icon:SetSize(31, 31)
icon:SetFrameStrata("MEDIUM")
icon:SetFrameLevel(8)
icon:RegisterForDrag("LeftButton")
icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
icon:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
icon:Hide()
local iconBack = icon:CreateTexture(nil, "BACKGROUND")
iconBack:SetSize(24, 24)
iconBack:SetPoint("CENTER")
iconBack:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
local iconArt = icon:CreateTexture(nil, "ARTWORK")
iconArt:SetSize(18, 18)
iconArt:SetPoint("CENTER")
iconArt:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
iconArt:SetTexCoord(0.08, 0.92, 0.08, 0.92)
local iconBorder = icon:CreateTexture(nil, "OVERLAY")
iconBorder:SetSize(50, 50)
iconBorder:SetPoint("TOPLEFT")
iconBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
-- How many things to do, in the corner.
local countFrame = CreateFrame("Frame", nil, icon)
countFrame:SetAllPoints()
countFrame:SetFrameLevel(icon:GetFrameLevel() + 2)
local countText = countFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
countText:SetPoint("CENTER", icon, "CENTER", 9, -8)
pcall(countText.SetFont, countText, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "THICKOUTLINE")
countText:SetTextColor(1, 0.82, 0.2)
ns.tidyIcon = icon
ns.tidyIconCount = countText

local function PlaceIcon()
    local angle = Number(ns.db and ns.db.tidyIconAngle) or 3.75
    local radius = (Minimap:GetWidth() or 140) / 2 + 5
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowCursor(self)
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
        self:SetScript("OnUpdate", nil)
        return
    end
    local centerX, centerY = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.db.tidyIconAngle = math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)
    PlaceIcon()
end
icon:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
icon:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

-- "3 hours ago" for the bank's age.
local function Age(when)
    if not when then return nil end
    local seconds = math.max(0, time() - when)
    if seconds < 120 then return "just now" end
    if seconds < 7200 then return ("%d minutes ago"):format(math.floor(seconds / 60)) end
    if seconds < 172800 then return ("%d hours ago"):format(math.floor(seconds / 3600)) end
    return ("%d days ago"):format(math.floor(seconds / 86400))
end
ns.TidyAge = Age

-- The plain text of a line (no colour codes or the colour square).
local function Plain(text)
    return (text:gsub("|T.-|t%s*", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

icon:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("JunkMate: Tidy up")
    local list = ns.TidyTodo()
    if not list then
        GameTooltip:AddLine("Open your bank once on this character: Tidy up then keeps its to-do list here, and updates it as you go.", 1, 1, 1, true)
    else
        for index, line in ipairs(list.lines) do
            GameTooltip:AddLine(#list.lines > 1 and ("%d. %s"):format(index, line[1]) or line[1], line[2], line[3], line[4], true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(list.atBank and "The bank is open: this is up to date."
            or ("Your bank as of " .. (Age(list.bankWhen) or "your last visit") .. "; your bags as they are now."), 0.7, 0.7, 0.7, true)
    end
    GameTooltip:AddLine("Click: keep this list on screen", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this icon", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

----------------------------------------------------------------------------
-- The list on screen
----------------------------------------------------------------------------

local panel, panelLines = nil, {}
local PANEL_WIDTH = 380

local function RefreshPanel()
    if not (panel and panel:IsShown()) then return end
    local list = ns.TidyTodo()
    local lines = list and list.lines or { { "Open your bank once on this character: Tidy up then keeps its to-do list here.", 1, 1, 1 } }
    local y = -32
    for index, line in ipairs(lines) do
        local row = panelLines[index]
        if not row then
            row = {}
            row.number = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetWidth(PANEL_WIDTH - 44)
            row.text:SetJustifyH("LEFT")
            row.text:SetJustifyV("TOP")
            row.text:SetSpacing(2)
            panelLines[index] = row
        end
        -- Numbers only for a list of things to do: a lone line ("Nothing
        -- to do: everything is where it should be.") isn't step 1 of 1.
        local numbered = list and #lines > 1
        row.number:SetText(numbered and (index .. ".") or "")
        row.text:SetText(line[1])
        row.number:SetTextColor(line[2], line[3], line[4])
        row.text:SetTextColor(line[2], line[3], line[4])
        row.number:ClearAllPoints()
        row.number:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, y)
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", panel, "TOPLEFT", numbered and 30 or 12, y)
        row.number:Show(); row.text:Show()
        row.text:SetHeight(1000)
        local height = math.max(12, math.ceil(tonumber((row.text:GetStringHeight())) or 12))
        row.text:SetHeight(height + 1)
        y = y - height - 6
    end
    for index = #lines + 1, #panelLines do panelLines[index].number:Hide(); panelLines[index].text:Hide() end
    panel.footer:SetText(list and (list.atBank and "The bank is open: up to date."
        or ("Bank as of " .. (Age(list.bankWhen) or "your last visit") .. ". Updates as your bags change.")) or "")
    panel.footer:ClearAllPoints()
    panel.footer:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, y - 4)
    -- The footer can wrap (a handheld's bigger text): the panel is as tall as it is.
    panel.footer:SetHeight(1000)
    local footerHeight = math.max(12, math.ceil(tonumber((panel.footer:GetStringHeight())) or 12))
    panel.footer:SetHeight(footerHeight + 1)
    panel:SetHeight(-y + 4 + footerHeight + 12)
end
ns.RefreshTidyTodoPanel = RefreshPanel

function ns.ToggleTidyTodo()
    if not panel then
        panel = CreateFrame("Frame", "JunkMateTidyTodo", UIParent)
        panel:SetSize(PANEL_WIDTH, 120)
        -- Above the game's windows (the auction house's tabs hid its title).
        panel:SetFrameStrata("HIGH")
        panel:SetClampedToScreen(true)
        panel:EnableMouse(true)
        panel:SetMovable(true)
        panel:RegisterForDrag("LeftButton")
        panel:SetScript("OnDragStart", panel.StartMoving)
        panel:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local point, _, relative, x, y = self:GetPoint()
            if point then ns.db.tidyTodoPoint = { point, relative, x, y } end
        end)
        ns.Fill(panel, 0.05, 0.05, 0.06, 0.92)
        ns.Outline(panel, 0.55)
        local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 12, -10)
        title:SetText("JunkMate: Tidy up to-do")
        local close = CreateFrame("Button", nil, panel)
        close:SetSize(24, 24)
        close:SetPoint("TOPRIGHT", -2, -2)
        local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        closeLabel:SetPoint("CENTER")
        closeLabel:SetText("x")
        local closeHover = close:CreateTexture(nil, "HIGHLIGHT")
        closeHover:SetAllPoints()
        closeHover:SetColorTexture(0.9, 0.2, 0.2, 0.45)
        close:SetScript("OnClick", function() panel:Hide(); ns.db.tidyTodoShown = false end)
        panel.footer = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        panel.footer:SetWidth(PANEL_WIDTH - 24)
        panel.footer:SetJustifyH("LEFT")
        if ns.CloseWithPadB then ns.CloseWithPadB(panel) end
        local saved = ns.db.tidyTodoPoint
        if type(saved) == "table" and saved[1] then
            panel:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
        else
            -- Left of the middle, clear of the quest tracker and the minimap.
            panel:SetPoint("LEFT", UIParent, "LEFT", 20, 40)
        end
        panel:Hide()
    end
    if panel:IsShown() then
        panel:Hide()
        ns.db.tidyTodoShown = false
    else
        panel:Show()
        ns.db.tidyTodoShown = true
        RefreshPanel()
    end
end
function ns.TidyTodoPanel() return panel end

icon:SetScript("OnClick", function() ns.ToggleTidyTodo() end)

----------------------------------------------------------------------------
-- Keeping it up to date
----------------------------------------------------------------------------

function ns.UpdateTidyIcon()
    if not ns.db then return end
    if ns.db.tidyIcon == false then
        icon:Hide()
        return
    end
    PlaceIcon()
    icon:Show()
    local list = ns.TidyTodo()
    countText:SetText(list and list.count > 0 and tostring(list.count) or "")
    iconArt:SetDesaturated(not (list and list.count > 0))
    RefreshPanel()
end

-- Something changed: work it out again shortly (once, however many changes).
local waiting = false
function ns.TidyTodoChanged(delay)
    dirty = true
    if waiting then return end
    waiting = true
    C_Timer.After(delay or 1, function()
        waiting = false
        ns.Try("UpdateTidyIcon", ns.UpdateTidyIcon)
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED",
        "SKILL_LINES_CHANGED", "TRADE_SKILL_CLOSE", "MAIL_SEND_SUCCESS", "AUCTION_HOUSE_CLOSED", "MERCHANT_CLOSED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if not ns.db then return end
    if event == "PLAYER_LOGIN" then
        ns.TidyTodoChanged(3)
        if ns.db.tidyTodoShown then C_Timer.After(3.5, function() if not (panel and panel:IsShown()) then ns.Try("ToggleTidyTodo", ns.ToggleTidyTodo) end end) end
        return
    end
    -- While the bank is open, its copy follows every change (after the
    -- bank's own restacking has settled).
    if event == "BANKFRAME_OPENED" or (ns.bankOpen and (event == "PLAYERBANKSLOTS_CHANGED" or event == "BAG_UPDATE_DELAYED")) then
        C_Timer.After(event == "BANKFRAME_OPENED" and 1.5 or 0.5, function() ns.Try("SnapshotBank", ns.SnapshotBank); ns.TidyTodoChanged(0.2) end)
    end
    ns.TidyTodoChanged(event == "BAG_UPDATE_DELAYED" and 1 or 0.5)
end)
