local addonName, ns = ...

-- The always-sell list: items you name are sold at every vendor along with
-- the greys, even when they aren't grey (a white trade good you never use,
-- a food you keep looting). It is the keep list's mirror: an item is on one
-- or the other, never both.
--
-- Ways onto it: /junkmate sell <item> (shift-click the item into chat for
-- its link, or type its name), and the "Always sell" window from the
-- options, whose "Add from your bags" page the controller's D-pad reaches.
--
-- The selling itself is Room.lua's: the bag survey gives a listed item
-- tier 2 (sold with the extras a second after the greys, and among the
-- first offered when loot won't fit), and ns.SellExtras names them in chat.
-- Never sold: what a vendor won't buy (said once), what a quest still
-- wants, and Scarce items.

local function Usable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- itemID -> the item's name when added (shown when the game hasn't the
-- item to hand), or true.
local function List()
    local db = ns.db
    if not db then return {} end
    if type(db.alwaysSell) ~= "table" then db.alwaysSell = {} end
    return db.alwaysSell
end

function ns.IsAlwaysSell(itemID)
    local db = ns.db
    return itemID ~= nil and db ~= nil and type(db.alwaysSell) == "table" and db.alwaysSell[itemID] ~= nil
end

-- The item's link if the game has it, else its name.
local function NameOf(itemID)
    local facts = ns.ItemFacts and ns.ItemFacts(itemID)
    if facts then return facts.link or facts.name end
    local saved = List()[itemID]
    return type(saved) == "string" and saved or ("item " .. itemID)
end
ns.AlwaysSellName = NameOf

-- Plain name, for sorting and the window.
local function PlainName(itemID)
    local facts = ns.ItemFacts and ns.ItemFacts(itemID)
    if facts and facts.name then return facts.name end
    local saved = List()[itemID]
    return type(saved) == "string" and saved or ("item " .. itemID)
end

local function Changed()
    if ns.InvalidateSurvey then ns.InvalidateSurvey() end
    if ns.UpdateVendorHelp then ns.Try("UpdateVendorHelp", ns.UpdateVendorHelp) end
    if ns.RefreshAlwaysSell then ns.Try("RefreshAlwaysSell", ns.RefreshAlwaysSell) end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

-- Puts an item on the list, taking it off the keep list. True if added.
function ns.AddAlwaysSell(itemID)
    if not (ns.db and itemID) or ns.IsAlwaysSell(itemID) then return false end
    local facts = ns.ItemFacts and ns.ItemFacts(itemID)
    List()[itemID] = facts and facts.name or true
    local name = NameOf(itemID)
    if facts and (facts.price or 0) <= 0 then
        ns.Print(("%s is on your always-sell list, but vendors won't buy it, so it won't be sold."):format(name))
    else
        ns.Print(("JunkMate will sell %s at every vendor, with your greys. /junkmate sell it again to take it off."):format(name))
    end
    local keep = ns.db.keep
    if type(keep) == "table" and keep[itemID] then
        keep[itemID] = nil
        ns.Print(("%s was on your keep list: taken off it."):format(name))
    end
    Changed()
    return true
end

-- Takes an item off the list. True if it was on it.
function ns.RemoveAlwaysSell(itemID)
    if not ns.IsAlwaysSell(itemID) then return false end
    local name = NameOf(itemID)
    List()[itemID] = nil
    ns.Print(("Took %s off your always-sell list: JunkMate sells it only if it's junk."):format(name))
    Changed()
    return true
end

function ns.ToggleAlwaysSell(itemID)
    if ns.IsAlwaysSell(itemID) then return ns.RemoveAlwaysSell(itemID) and "removed" end
    return ns.AddAlwaysSell(itemID) and "added"
end

-- Called when an item goes onto the keep list: off this one, saying so.
function ns.LeaveAlwaysSell(itemID)
    if not ns.IsAlwaysSell(itemID) then return false end
    local name = NameOf(itemID)
    List()[itemID] = nil
    ns.Print(("%s was on your always-sell list: taken off it."):format(name))
    Changed()
    return true
end

-- The list, sorted by name: { itemID, name }.
function ns.AlwaysSellList()
    local list = {}
    for itemID in pairs(List()) do
        list[#list + 1] = { itemID = itemID, name = PlainName(itemID) }
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

-- Which item a typed text means: a link (shift-clicked into chat), an item
-- number, or a name: one in your bags, one on the list, or one the game
-- knows by name.
function ns.ItemFromText(text)
    if not Usable(text) or type(text) ~= "string" then return end
    text = text:match("^%s*(.-)%s*$")
    if text == "" then return end
    local id = tonumber(text:match("item:(%d+)") or text:match("^#?(%d+)$"))
    if id then return id end
    local name = text:match("%[(.-)%]") or text
    local lower = name:lower()
    for _, item in ipairs(ns.BagItems and ns.BagItems() or {}) do
        local facts = ns.ItemFacts(item.itemID)
        if facts and facts.name and facts.name:lower() == lower then return item.itemID end
    end
    for itemID in pairs(List()) do
        if PlainName(itemID):lower() == lower then return itemID end
    end
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, found = pcall(C_Item.GetItemInfoInstant, name)
        if ok and Usable(found) and tonumber(found) then return tonumber(found) end
    end
end

-- /junkmate sell [item | list | clear]
function ns.AlwaysSellCommand(rest)
    rest = rest or ""
    local word = rest:lower():match("^%s*(.-)%s*$")
    if word == "" then
        ns.ShowAlwaysSell()
        return
    elseif word == "list" then
        local list = ns.AlwaysSellList()
        if #list == 0 then
            ns.Print("Nothing on your always-sell list. /junkmate sell <item> adds one: shift-click the item into chat after it.")
            return
        end
        local names = {}
        for _, entry in ipairs(list) do names[#names + 1] = NameOf(entry.itemID) end
        ns.Print(("Always sold at vendors (%d): %s."):format(#list, table.concat(names, ", ")))
        return
    elseif word == "clear" then
        if ns.db then ns.db.alwaysSell = {} end
        ns.Print("Your always-sell list is empty again.")
        Changed()
        return
    end
    local itemID = ns.ItemFromText(rest)
    if not itemID then
        ns.Print(("JunkMate can't find \"%s\" in your bags. Type /junkmate sell and shift-click the item into chat to give its link."):format(rest:match("^%s*(.-)%s*$")))
        return
    end
    ns.ToggleAlwaysSell(itemID)
end

----------------------------------------------------------------------------
-- The window: the list (each item with Take off), and a page to add from
-- your bags. Reached from the options; with a controller the D-pad moves
-- between its buttons (DPad.lua), B closes it.
----------------------------------------------------------------------------

local ROWS, ROW_HEIGHT, WIDTH = 10, 26, 380
local window, rows, page, adding = nil, {}, 1, false
local fromOptions = false

local function Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 22)
    ns.Fill(button, 1, 1, 1, 0.07)
    ns.Outline(button, 0.45)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.10)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("CENTER")
    button.label:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- What the add page offers: each item in your bags once, by name, that a
-- vendor buys and that isn't grey (greys are sold anyway), a quest item,
-- or on the list already.
function ns.AlwaysSellCandidates()
    local seen, list = {}, {}
    for _, item in ipairs(ns.BagItems and ns.BagItems() or {}) do
        local id = item.itemID
        if not seen[id] then
            seen[id] = true
            local facts = ns.ItemFacts(id)
            local quality = item.quality or (facts and facts.quality)
            if facts and facts.name and (facts.price or 0) > 0 and not item.noValue and quality ~= 0
                    and facts.classID ~= 12 and not ns.IsAlwaysSell(id) then
                list[#list + 1] = { itemID = id, name = facts.name }
            end
        end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

local function Entries()
    return adding and ns.AlwaysSellCandidates() or ns.AlwaysSellList()
end

local function ShowItemTip(button)
    if not (button.itemID and GameTooltip) then return end
    if not ns.PadHints.Own(button, "ANCHOR_RIGHT") then return end
    if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, button.itemID) end
    GameTooltip:AddLine(adding and "Add: sold at every vendor from now on." or "Take off: no longer sold unless it's junk.", 1, 0.82, 0, true)
    GameTooltip:Show()
end

function ns.RefreshAlwaysSell()
    if not (window and window:IsShown()) then return end
    local entries = Entries()
    local pages = math.max(1, math.ceil(#entries / ROWS))
    if page > pages then page = pages end
    if page < 1 then page = 1 end
    window.title:SetText(adding and "Always sell: add from your bags" or "Always sell")
    if adding then
        window.info:SetText(#entries == 0 and "Nothing in your bags to add: greys are sold anyway, and items vendors won't buy aren't listed."
            or "Pick an item: it's sold at every vendor from now on, with your greys.")
    else
        window.info:SetText(#entries == 0 and "Nothing on the list yet. Add items you never want to carry, like a trade good you don't use."
            or "Sold at every vendor with your greys, even when they aren't grey.")
    end
    for index, row in ipairs(rows) do
        local entry = entries[(page - 1) * ROWS + index]
        row:SetShown(entry ~= nil)
        if entry then
            row.name:SetText(entry.name)
            row.action.itemID = entry.itemID
            row.action.label:SetText(adding and "Add" or "Take off")
        end
    end
    window.switch.label:SetText(adding and "Back to the list" or "Add from your bags")
    window.prev:SetShown(page > 1)
    window.next:SetShown(page < pages)
    window.pageText:SetText(pages > 1 and ("Page %d of %d"):format(page, pages) or "")
end

local function CreateWindow()
    window = CreateFrame("Frame", "JunkMateAlwaysSell", UIParent)
    window:SetSize(WIDTH, 112 + ROWS * ROW_HEIGHT + 44)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    ns.Fill(window, 0.05, 0.05, 0.06, 0.97)
    ns.Outline(window, 0.55)
    tinsert(UISpecialFrames, "JunkMateAlwaysSell")
    ns.CloseWithPadB(window)

    window.title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    window.title:SetPoint("TOPLEFT", 14, -12)

    local close = CreateFrame("Button", nil, window)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", -2, -2)
    local closeHover = close:CreateTexture(nil, "HIGHLIGHT")
    closeHover:SetAllPoints()
    closeHover:SetColorTexture(0.9, 0.2, 0.2, 0.45)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close:SetScript("OnClick", function() window:Hide() end)
    window.close = close

    window.info = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.info:SetPoint("TOPLEFT", 16, -40)
    window.info:SetWidth(WIDTH - 32)
    window.info:SetJustifyH("LEFT")
    window.info:SetWordWrap(true)

    window.switch = Button(window, "Add from your bags", 170, function()
        adding, page = not adding, 1
        ns.RefreshAlwaysSell()
    end)
    window.switch:SetPoint("TOPLEFT", 14, -74)

    for index = 1, ROWS do
        local row = CreateFrame("Frame", nil, window)
        row:SetSize(WIDTH - 28, ROW_HEIGHT - 2)
        row:SetPoint("TOPLEFT", 14, -104 - (index - 1) * ROW_HEIGHT)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("LEFT", 4, 0)
        row.name:SetPoint("RIGHT", -96, 0)
        row.name:SetJustifyH("LEFT")
        row.action = Button(row, "Take off", 86, function(self)
            if not self.itemID then return end
            if adding then ns.AddAlwaysSell(self.itemID) else ns.RemoveAlwaysSell(self.itemID) end
            ns.RefreshAlwaysSell()
        end)
        row.action:SetPoint("RIGHT")
        row.action:SetScript("OnEnter", ShowItemTip)
        row.action:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        row:Hide()
        rows[index] = row
    end

    window.prev = Button(window, "Previous", 90, function() page = page - 1; ns.RefreshAlwaysSell() end)
    window.prev:SetPoint("BOTTOMLEFT", 14, 14)
    window.next = Button(window, "Next", 90, function() page = page + 1; ns.RefreshAlwaysSell() end)
    window.next:SetPoint("BOTTOMRIGHT", -14, 14)
    window.pageText = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    window.pageText:SetPoint("BOTTOM", 0, 20)

    -- The add page follows your bags while it's open.
    window:SetScript("OnEvent", function()
        if window:IsShown() and adding then ns.Try("RefreshAlwaysSell", ns.RefreshAlwaysSell) end
    end)
    pcall(window.RegisterEvent, window, "BAG_UPDATE_DELAYED")

    -- Opened from the options: closing it goes back there, so there's
    -- one JunkMate window at a time for the controller's cursor.
    window:HookScript("OnHide", function()
        if GameTooltip then GameTooltip:Hide() end
        if fromOptions then
            fromOptions = false
            if ns.ToggleOptions and not (ns.OptionsShown and ns.OptionsShown()) then ns.ToggleOptions() end
        end
    end)
    ns.alwaysSellWindow = window
end

-- Shows the window, on the list page. `options`: the options window it was
-- opened from, which steps aside until this one closes.
function ns.ShowAlwaysSell(options)
    if not window then CreateWindow() end
    adding, page = false, 1
    if options and options.IsShown and options:IsShown() then
        fromOptions = true
        window:ClearAllPoints()
        window:SetPoint("TOP", options, "TOP", 0, 0)
        options:Hide()
    end
    window:Show()
    ns.RefreshAlwaysSell()
end
