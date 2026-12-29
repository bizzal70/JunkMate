local addonName, ns = ...

-- The Keep page: your bags and your bank as icons, a padlock on what JunkMate keeps. Press
-- one to keep it, again to stop. It shows and changes the keep list the
-- make-room window's "Keep always" and the vendor panel's Keep add to
-- (ns.db.keep: item ID = true), for all your characters.

local COLUMNS, STEP, ICON, MOST_ROWS, PAD, HEADING = 14, 44, 40, 12, 14, 24

local page
local cells = {}
local current                -- the thing the line at the bottom is about
local backTo                 -- opened from the options: they come back after

local function Usable(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end
local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end

-- The game's padlock with a thin black outline: the same picture in black,
-- a pixel out each way behind it. Stands out on any icon and hides little.
function ns.DrawPadlock(frame)
    local function Picture(layer, x, y)
        local texture = frame:CreateTexture(nil, layer)
        texture:SetPoint("TOPLEFT", x, y)
        texture:SetPoint("BOTTOMRIGHT", x, y)
        texture:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
        return texture
    end
    for x = -1, 1 do
        for y = -1, 1 do
            if x ~= 0 or y ~= 0 then Picture("ARTWORK", x, y):SetVertexColor(0, 0, 0, 1) end
        end
    end
    return Picture("OVERLAY", 0, 0)
end

function ns.IsKept(itemID)
    local keep = ns.db and ns.db.keep
    return Usable(itemID) and type(keep) == "table" and keep[itemID] ~= nil and keep[itemID] ~= false
end

-- For BagMate's bank window (1.6.2+), which draws its own rows.
function JunkMate_IsKept(itemID) return ns.IsKept(itemID) and true or false end

function ns.SetKept(itemID, on)
    if not (ns.db and Usable(itemID)) then return end
    if type(ns.db.keep) ~= "table" then ns.db.keep = {} end
    ns.db.keep[itemID] = on and true or nil
    if on then
        -- Off the lists that would sell it: on one or the other, never both.
        if type(ns.db.toVendor) == "table" then ns.db.toVendor[itemID] = nil end
        if type(ns.db.sellMarked) == "table" then ns.db.sellMarked[itemID] = nil end
        if ns.LeaveAlwaysSell then ns.LeaveAlwaysSell(itemID) end
    end
    if ns.InvalidateSurvey then ns.InvalidateSurvey() end
    if ns.UpdateVendorHelp then ns.Try("UpdateVendorHelp", ns.UpdateVendorHelp) end
    if ns.UpdateVendorPanel then ns.Try("UpdateVendorPanel", ns.UpdateVendorPanel) end
    if ns.RefreshTidyBorders then ns.Try("RefreshTidyBorders", ns.RefreshTidyBorders) end
    ns.RefreshKeep()
end

-- What's in the reagent bag, which the rest of JunkMate leaves alone.
function ns.ReagentBagItems()
    local index = Enum and Enum.BagIndex
    local bag = type(index) == "table" and index.ReagentBag
    return type(bag) == "number" and ns.ContainerItems({ bag }) or {}
end

-- Its name, or nil while the game is still loading it (just after logging
-- in or a /reload).
local function Name(id, link)
    local facts = ns.ItemFacts and ns.ItemFacts(id)
    if facts and facts.name then return facts.name end
    local name = Usable(link) and type(link) == "string" and link:match("%[(.-)%]")
    if name and name ~= "" then return name end
end

-- One of each thing in your bags, then in your bank (as it is, or as JunkMate
-- last saw it), then what's kept but in neither: { title, things, note }.
function ns.KeepThings()
    local held, sections = {}, {}
    local function Section(title, items, note)
        local things, seen = {}, {}
        for _, item in ipairs(items) do
            local id = item.itemID
            if Usable(id) and not seen[id] then
                seen[id], held[id] = true, true
                things[#things + 1] = { id = id, name = Name(id, item.link), link = item.link, here = true }
            end
        end
        sections[#sections + 1] = { title = title, things = things, note = #things == 0 and note or nil }
    end
    local bags = {}
    for _, items in ipairs({ ns.BagItems(), ns.ReagentBagItems() }) do
        for _, item in ipairs(items) do bags[#bags + 1] = item end
    end
    Section("Your bags", bags, "Nothing in your bags.")
    local bank
    if ns.bankOpen then bank = ns.ContainerItems(ns.BankContainers())
    else
        local saved = ns.BankSnapshot and ns.BankSnapshot()
        bank = saved and saved.items
    end
    Section("Your bank", bank or {}, bank and "Nothing in your bank." or "Open your bank once, and what's in it shows here from then on.")
    local more = {}
    for id in pairs(ns.db and type(ns.db.keep) == "table" and ns.db.keep or {}) do
        if not held[id] and ns.IsKept(id) then more[#more + 1] = { id = id, name = Name(id), here = false } end
    end
    table.sort(more, function(a, b) return (a.name or "") < (b.name or "") end)
    if #more > 0 then sections[#sections + 1] = { title = "Also kept", things = more } end
    return sections
end

local function Icon(id)
    local ok, _, _, _, _, icon = pcall(function() return C_Item.GetItemInfoInstant(id) end)
    return ok and Usable(icon) and icon or 134400
end

local function Colour(frame, layer, r, g, b, a)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end
local function Words(frame, font)
    local text = frame:CreateFontString(nil, "OVERLAY", font)
    text:SetJustifyH("LEFT")
    return text
end

local waiting = false
local function Say()
    -- The cursor is on the close button, or there's nothing at all.
    if not current then
        page.name:SetText("")
        page.state:SetText("")
        return
    end
    current.name = current.name or Name(current.id, current.link)
    if not current.name and not waiting then
        -- Asked for: look again shortly.
        waiting = true
        C_Timer.After(0.3, function() waiting = false; ns.RefreshKeep() end)
    end
    page.name:SetText((current.name or "Loading its name...") .. (current.here and "" or "  |cff999999(not in your bags or bank)|r"))
    page.state:SetText(ns.IsKept(current.id) and "|cffffd100Kept.|r JunkMate won't sell, mail or destroy it." or "Not kept.")
end

function ns.RefreshKeep()
    if not (page and page:IsShown()) then return end
    for _, cell in ipairs(cells) do
        if cell.thing then cell.kept:SetShown(ns.IsKept(cell.thing.id)) end
    end
    Say()
end

local function Point(cell)
    if cell and cell.thing then current = cell.thing; Say() end
end

local function Cell(index)
    if cells[index] then return cells[index] end
    local cell = CreateFrame("Button", nil, page)
    cell:SetSize(ICON, ICON)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetAllPoints()
    local glow = Colour(cell, "HIGHLIGHT", 1, 1, 1, 0.25)
    cell.glow = glow
    -- A gold frame and a padlock: seen at a glance on a small screen.
    cell.kept = CreateFrame("Frame", nil, cell)
    cell.kept:SetAllPoints()
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = cell.kept:CreateTexture(nil, "OVERLAY")
        edge:SetColorTexture(1, 0.82, 0, 1)
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        if side[3] then edge:SetHeight(2) else edge:SetWidth(2) end
    end
    -- The same mark, in the same corner, as in the bags (Tidy.lua).
    local mark = CreateFrame("Frame", nil, cell.kept)
    mark:SetSize(18, 18)
    mark:SetPoint("TOPRIGHT")
    ns.DrawPadlock(mark)
    cell.padDoes = function() return cell.thing and ns.IsKept(cell.thing.id) and "Don't keep" or "Keep" end
    cell:SetScript("OnEnter", function() Point(cell) end)
    cell:SetScript("OnClick", function()
        local thing = cell.thing
        if not thing then return end
        current = thing
        ns.SetKept(thing.id, not ns.IsKept(thing.id))
    end)
    cells[index] = cell
    return cell
end

local function Create()
    page = CreateFrame("Frame", "JunkMateKeep", UIParent)
    page:SetFrameStrata("HIGH")
    page:SetToplevel(true)
    page:SetClampedToScreen(true)
    page:EnableMouse(true)
    page:SetPoint("CENTER")
    page:SetWidth(PAD * 2 + COLUMNS * STEP - (STEP - ICON))
    page:Hide()
    ns.Fill(page, 0.05, 0.05, 0.06, 0.97)
    ns.Outline(page, 0.55)
    tinsert(UISpecialFrames, "JunkMateKeep")
    page.title = Words(page, "GameFontNormalLarge")
    page.title:SetPoint("TOPLEFT", PAD, -PAD)
    page.title:SetText("Keep")
    page.heads, page.notes = {}, {}
    page.lead = Words(page, "GameFontHighlight")
    page.lead:SetPoint("TOPLEFT", PAD, -44)
    page.name = Words(page, "GameFontNormal")
    page.name:SetPoint("BOTTOMLEFT", PAD, 36)
    page.state = Words(page, "GameFontHighlight")
    page.state:SetPoint("BOTTOMLEFT", PAD, 14)
    Cell(1)                   -- made first: the controller's cursor starts on it
    local close = CreateFrame("Button", nil, page)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", -2, -2)
    Colour(close, "HIGHLIGHT", 0.9, 0.2, 0.2, 0.45)
    local x = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    x:SetPoint("CENTER")
    x:SetText("x")
    close.padDoes = "Close"
    close:SetScript("OnClick", function() page:Hide() end)
    page.close = close
    ns.CloseWithPadB(page)
    local follow = page.SmartNavigationOnSelect
    page.SmartNavigationOnSelect = function(self, button)
        if follow then follow(self, button) end
        if button and button.thing then Point(button)
        elseif button == close then current = nil; Say() end
    end
    page:HookScript("OnHide", function()
        local options = backTo
        backTo = nil
        if options and ns.ToggleOptions and not (ns.OptionsShown and ns.OptionsShown()) then ns.ToggleOptions() end
    end)
    ns.keepWindow, ns.keepCells = page, cells
end

-- `options`: the options window it was opened from, which steps aside until
-- this one closes.
function ns.ShowKeep(options)
    if Fighting() then ns.Print("Not in a fight: open the Keep page when it's over.") return end
    if not page then Create() end
    if options and options.IsShown then
        if options:IsShown() then options:Hide() end
        backTo = options
    end
    -- Each part under its heading.
    local used, rows, y, left = 0, 0, -72, 0
    current = nil
    local sections = ns.KeepThings()
    for index = 1, math.max(#sections, #page.heads) do
        local section, head, note = sections[index], page.heads[index], page.notes[index]
        if section and not head then
            head, note = Words(page, "GameFontNormal"), Words(page, "GameFontDisable")
            page.heads[index], page.notes[index] = head, note
        end
        head:SetText(section and section.title or "")
        note:SetText(section and section.note or "")
        if section then
            head:SetPoint("TOPLEFT", PAD, y)
            note:SetPoint("TOPLEFT", PAD, y - HEADING)
            y = y - HEADING
            local room = math.max(0, MOST_ROWS - rows) * COLUMNS
            local shown = math.min(#section.things, room)
            left = left + #section.things - shown
            for number = 1, shown do
                local thing = section.things[number]
                used = used + 1
                local cell = Cell(used)
                cell.thing = thing
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", PAD + ((number - 1) % COLUMNS) * STEP, y - math.floor((number - 1) / COLUMNS) * STEP)
                cell.icon:SetTexture(Icon(thing.id))
                cell.icon:SetAlpha(thing.here and 1 or 0.5)
                cell:Show()
                current = current or thing
            end
            local high = math.ceil(shown / COLUMNS)
            rows = rows + high
            y = y - (high > 0 and high * STEP or 20) - 6
        end
    end
    for index = used + 1, #cells do cells[index].thing = nil; cells[index]:Hide() end
    page.lead:SetText("Press an item and JunkMate never sells, mails or destroys it. Press again to stop keeping it."
        .. (left > 0 and ("  %d more don't fit."):format(left) or ""))
    page:SetHeight(-y + 60)
    -- Fits any screen, a handheld's too.
    pcall(function()
        page:SetScale(math.min(1.25, UIParent:GetWidth() * 0.94 / page:GetWidth(), UIParent:GetHeight() * 0.8 / page:GetHeight()))
    end)
    page:Show()
    ns.RefreshKeep()
end
