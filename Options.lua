local addonName, ns = ...

-- A button on the game's Settings page that closes the Settings window and
-- then does `after`. It presses the Settings window's own Close button as a
-- secure click, so the close is the player's own, as if they had pressed it.
-- Closing it from addon code (HideUIPanel) can leave the controller stuck.
local function CloseSettingsThen(button, after)
    button:RegisterForClicks("AnyUp", "AnyDown")
    local function Arm()
        if InCombatLockdown and InCombatLockdown() then return end
        local close = SettingsPanel and SettingsPanel.CloseButton
        button:SetAttribute("type", close and "click" or nil)
        button:SetAttribute("clickbutton", close)
    end
    Arm()
    button:HookScript("OnShow", Arm)
    local last = -1
    button:SetScript("PostClick", function(...)
        local now = GetTime and GetTime() or 0
        if now - last < 0.3 then return end
        last = now
        after(...)
    end)
end

-- A small options window, drawn from plain colours so it needs no texture
-- files. Everything here can also be set with /junkmate.

local ACCENT_R, ACCENT_G, ACCENT_B = 0.85, 0.63, 0.40

local window
local status, bagStatus, hint
local controls = {}
local ammoRow, ammoPlaced, PlaceRows

-- The classes that can shoot a bow, crossbow or gun, and so carry ammo.
-- Not knowing the class (the game hasn't said yet) shows the row.
local AMMO_CLASSES = { HUNTER = true, WARRIOR = true, ROGUE = true }
function ns.UsesAmmo()
    if not UnitClass then return true end
    local _, class = UnitClass("player")
    if not class then return true end
    return AMMO_CLASSES[class] or false
end

local function Fill(frame, r, g, b, a)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function Outline(frame, alpha)
    local function Edge(point1, point2, isVertical)
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, alpha)
        edge:SetPoint(point1)
        edge:SetPoint(point2)
        if isVertical then edge:SetWidth(1) else edge:SetHeight(1) end
    end
    Edge("TOPLEFT", "TOPRIGHT", false)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", false)
    Edge("TOPLEFT", "BOTTOMLEFT", true)
    Edge("TOPRIGHT", "BOTTOMRIGHT", true)
end

-- A row that reads its text and tick from the saved settings each time it
-- is refreshed, and changes them when clicked.
ns.Fill, ns.Outline = Fill, Outline

-- The one-line tip under a row's name, shown when the mouse is over it or
-- the controller's cursor arrives on it. `tip` is text, or a function
-- giving it (for a row whose meaning changes, like the banker row).
local function ShowRowTip(row)
    local tip = row.tip
    if type(tip) == "function" then tip = tip() end
    if not (tip and GameTooltip) then return end
    if not ns.PadHints.Own(row, "ANCHOR_RIGHT") then return end
    GameTooltip:SetText(row.label:GetText() or "", 1, 1, 1)
    GameTooltip:AddLine(tip, nil, nil, nil, true)
    GameTooltip:Show()
end
ns.ShowRowTip = ShowRowTip

local function HideRowTip(row)
    if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() ~= row then return end
    if GameTooltip then GameTooltip:Hide() end
end

local function CreateRow(parent, y, isCheckbox, getText, isTicked, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetScript("OnEnter", ShowRowTip)
    row:SetScript("OnLeave", HideRowTip)
    row:SetSize(300, 24)
    row:SetPoint("TOPLEFT", 14, y)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.07)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label = label
    local tick
    if isCheckbox then
        local box = CreateFrame("Frame", nil, row)
        box:SetSize(14, 14)
        box:SetPoint("LEFT", 2, 0)
        Fill(box, 0, 0, 0, 0.5)
        Outline(box, 0.7)
        tick = box:CreateTexture(nil, "ARTWORK")
        tick:SetPoint("TOPLEFT", 3, -3)
        tick:SetPoint("BOTTOMRIGHT", -3, 3)
        tick:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 1)
        label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    else
        Fill(row, 1, 1, 1, 0.06)
        Outline(row, 0.35)
        label:SetPoint("CENTER")
    end

    function row.Refresh()
        label:SetText(getText())
        if tick then
            tick:SetShown(isTicked() and true or false)
        end
    end
    row:SetScript("OnClick", function()
        onClick()
        ns.UpdateDurability()
        if ns.UpdateBags then ns.Try("UpdateBags", ns.UpdateBags) end
        ns.RefreshOptions()
        -- The name may have changed (a level stepped up): the tip follows.
        if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == row then ShowRowTip(row) end
    end)
    controls[#controls + 1] = row
    return row
end

local function CreateWindow()
    window = CreateFrame("Frame", addonName .. "Options", UIParent)
    window:SetSize(652, 672)
    -- Where you last put it, or the middle.
    local saved = ns.db and ns.db.optionsPoint
    if type(saved) == "table" and saved[1] then
        window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        window:SetPoint("CENTER")
    end
    window:SetFrameStrata("HIGH")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        if ns.db then ns.db.optionsPoint = { point, relativePoint, x, y } end
    end)
    window:Hide()
    Fill(window, 0.05, 0.05, 0.06, 0.97)
    Outline(window, 0.55)
    -- Lets Escape close the window.
    tinsert(UISpecialFrames, addonName .. "Options")
    ns.CloseWithPadB(window)

    local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("JunkMate")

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

    local how = ns.HowToButton(window, "How to use", 110, 26)
    how:SetPoint("TOPRIGHT", close, "TOPLEFT", -8, -2)
    how:SetScript("OnClick", function() ns.ShowHowTo(window) end)
    window.how = how

    -- The gear's condition, so the minimap button's "!" has an answer here.
    status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    status:SetPoint("TOPLEFT", 16, -40)
    status:SetWidth(620)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(true)
    -- And the bags' free slots, just under it.
    bagStatus = window:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bagStatus:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
    bagStatus:SetWidth(620)
    bagStatus:SetJustifyH("LEFT")

    CreateRow(window, -100, true,
        function() return "Sell junk when a vendor opens" end,
        function() return ns.db.sellJunk end,
        function() ns.db.sellJunk = not ns.db.sellJunk end)
    CreateRow(window, -128, true,
        function() return "Repair when a vendor who can opens" end,
        function() return ns.db.repair end,
        function() ns.db.repair = not ns.db.repair end)
    CreateRow(window, -156, true,
        function() return "Say in chat what was sold and repaired" end,
        function() return ns.db.report end,
        function() ns.db.report = not ns.db.report end)
    CreateRow(window, -192, true,
        function() return "Warn on screen when gear is wearing out" end,
        function() return ns.db.durabilityWarn end,
        function() ns.db.durabilityWarn = not ns.db.durabilityWarn end)
    -- Cycles through the levels the warning can be set to.
    CreateRow(window, -222, false,
        function() return ("Warn below %d%% durability"):format(ns.db.durabilityLevel) end,
        nil,
        function()
            local levels = ns.DURABILITY_LEVELS
            local nextLevel = levels[1]
            for index, level in ipairs(levels) do
                if level == ns.db.durabilityLevel then
                    nextLevel = levels[index % #levels + 1]
                end
            end
            ns.db.durabilityLevel = nextLevel
        end)

    CreateRow(window, -254, true,
        function() return "Warn when your bags are nearly full" end,
        function() return ns.db.bagWarn end,
        function() ns.db.bagWarn = not ns.db.bagWarn end)
    -- Cycles through the numbers of free slots the warning can be set to.
    CreateRow(window, -284, false,
        function() return ("Warn at %d free bag slots or fewer"):format(ns.db.bagLevel) end,
        nil,
        function()
            local levels = ns.BAG_LEVELS
            local nextLevel = levels[1]
            for index, level in ipairs(levels) do
                if level == ns.db.bagLevel then
                    nextLevel = levels[index % #levels + 1]
                end
            end
            ns.db.bagLevel = nextLevel
        end)

    CreateRow(window, -316, true,
        function() return "Show vendor prices on item tooltips" end,
        function() return ns.db.priceTooltip end,
        function() ns.db.priceTooltip = not ns.db.priceTooltip end)
    CreateRow(window, -344, true,
        function() return "Show the minimap button" end,
        function() return ns.db.minimapButton end,
        function()
            ns.db.minimapButton = not ns.db.minimapButton
            ns.UpdateMinimapButton()
        end)

    CreateRow(window, -380, true,
        function() return "Offer to make room when loot won't fit" end,
        function() return ns.db.makeRoom end,
        function() ns.db.makeRoom = not ns.db.makeRoom end)
    CreateRow(window, -408, true,
        function() return "Restack when bags get nearly full" end,
        function() return ns.db.restack end,
        function() ns.db.restack = not ns.db.restack end)
    CreateRow(window, -436, true,
        function() return "Restack the bank when it opens" end,
        function() return ns.db.bankTidy end,
        function() ns.db.bankTidy = not ns.db.bankTidy end)
    CreateRow(window, -464, true,
        function() return "Also sell outgrown food, unusable gear" end,
        function() return ns.db.sellExtras end,
        function() ns.db.sellExtras = not ns.db.sellExtras end)
    CreateRow(window, -492, true,
        function() return "Say on tooltips what JunkMate does" end,
        function() return ns.db.whyTooltip end,
        function() ns.db.whyTooltip = not ns.db.whyTooltip end)
    CreateRow(window, -520, true,
        function() return "Open clams and the like as bags fill" end,
        function() return ns.db.openContainers end,
        function() ns.db.openContainers = not ns.db.openContainers end)
    CreateRow(window, -548, true,
        function() return "Track repairers on the minimap when worn" end,
        function() return ns.db.repairTracking end,
        function()
            ns.db.repairTracking = not ns.db.repairTracking
            if ns.UpdateRepairTracking then ns.Try("UpdateRepairTracking", ns.UpdateRepairTracking) end
        end)
    CreateRow(window, -576, true,
        function() return "Point to the nearest repairer when worn" end,
        function() return ns.db.repairGuide end,
        function() ns.db.repairGuide = not ns.db.repairGuide end)
    CreateRow(window, -604, true,
        function() return "Pin the nearest vendor for your junk" end,
        function() return ns.db.vendorGuide end,
        function()
            ns.db.vendorGuide = not ns.db.vendorGuide
            if ns.UpdateVendorHelp then ns.Try("UpdateVendorHelp", ns.UpdateVendorHelp) end
        end)

    CreateRow(window, 0, true,
        function() return "Show the worn-gear line on screen" end,
        function() return ns.db.wornBanner end,
        function()
            ns.db.wornBanner = not ns.db.wornBanner
            ns.Try("UpdateDurability", ns.UpdateDurability)
        end)

    CreateRow(window, 0, true,
        function() return "Show the junk-to-sell line on screen" end,
        function() return ns.db.junkBanner end,
        function()
            ns.db.junkBanner = not ns.db.junkBanner
            if ns.UpdateVendorHelp then ns.Try("UpdateVendorHelp", ns.UpdateVendorHelp) end
        end)

    CreateRow(window, 0, true,
        function() return "Minimap: vendors when you have junk" end,
        function() return ns.db.vendorMinimap end,
        function()
            ns.db.vendorMinimap = not ns.db.vendorMinimap
            if ns.UpdateTracking then ns.Try("UpdateTracking", ns.UpdateTracking) end
            if ns.UpdateVendorHelp then ns.Try("UpdateVendorHelp", ns.UpdateVendorHelp) end
        end)

    CreateRow(window, 0, true,
        function() return "Show auction prices on item tooltips" end,
        function() return ns.db.auctionTooltip end,
        function() ns.db.auctionTooltip = not ns.db.auctionTooltip end)

    CreateRow(window, 0, true,
        function() return "Read prices at the auction house" end,
        function() return ns.db.auctionScan end,
        function() ns.db.auctionScan = not ns.db.auctionScan end)

    CreateRow(window, 0, true,
        function() return "Show disenchant values on item tooltips" end,
        function() return ns.db.disenchantTooltip end,
        function() ns.db.disenchantTooltip = not ns.db.disenchantTooltip end)

    CreateRow(window, 0, true,
        function() return "TomTom's arrow too, when it's installed" end,
        function() return ns.db.tomtom ~= false end,
        function()
            ns.db.tomtom = ns.db.tomtom == false
            if not ns.db.tomtom and ns.TomTomClear then ns.TomTomClear() end
        end)

    CreateRow(window, 0, true,
        function() return ("Warn when ammo runs low (below %d)"):format(ns.db.ammoLevel or 200) end,
        function() return ns.db.ammoWarn end,
        function()
            ns.db.ammoWarn = not ns.db.ammoWarn
            if ns.UpdateAmmo then ns.Try("UpdateAmmo", ns.UpdateAmmo) end
        end)

    CreateRow(window, 0, true,
        function() return "Show the Tidy up window at the bank" end,
        function() return ns.db.bankPlan ~= false end,
        function() ns.db.bankPlan = ns.db.bankPlan == false end)

    CreateRow(window, 0, true,
        function() return "Color the borders of Tidy up's items" end,
        function() return ns.db.tidyBorders ~= false end,
        function()
            ns.db.tidyBorders = ns.db.tidyBorders == false
            if ns.RefreshTidyBorders then ns.Try("RefreshTidyBorders", ns.RefreshTidyBorders) end
        end)

    CreateRow(window, 0, true,
        -- With BagMate loaded it's BagMate's setting: shown greyed, with
        -- where to change it.
        function()
            if ns.BagMateBanker() ~= nil then return "|cff888888Bankers: set in BagMate's options|r" end
            return "Bankers open the bank straight away"
        end,
        function()
            local bagMate = ns.BagMateBanker()
            if bagMate ~= nil then return bagMate end
            return ns.db.skipBanker ~= false
        end,
        function()
            if ns.BagMateBanker() ~= nil then ns.SayBankerInBagMate(); return end
            ns.db.skipBanker = ns.db.skipBanker == false
        end)

    CreateRow(window, 0, true,
        function() return "Show the click-to-open line for clams" end,
        function() return ns.db.openBanner ~= false end,
        function()
            ns.db.openBanner = ns.db.openBanner == false
            if ns.UpdateOpenBanner then ns.Try("UpdateOpenBanner", ns.UpdateOpenBanner) end
        end)

    CreateRow(window, 0, true,
        function() return "Minimap: the Tidy up to-do icon" end,
        function() return ns.db.tidyIcon ~= false end,
        function()
            ns.db.tidyIcon = ns.db.tidyIcon == false
            if ns.UpdateTidyIcon then ns.Try("UpdateTidyIcon", ns.UpdateTidyIcon) end
        end)

    CreateRow(window, 0, true,
        function() return "Price what I put up (without AuctionMate)" end,
        function() return ns.db.autoPrice ~= false end,
        function() ns.db.autoPrice = ns.db.autoPrice == false end)

    CreateRow(window, 0, true,
        function() return "Mark upgrades in bags and bank with a green +" end,
        function() return ns.db.upgradeMarks ~= false end,
        function()
            ns.db.upgradeMarks = ns.db.upgradeMarks == false
            if ns.RefreshTidyBorders then ns.Try("RefreshTidyBorders", ns.RefreshTidyBorders) end
        end)

    -- The always-sell list (AlwaysSell.lua): opens its own window, where
    -- each item can be taken off and more added from your bags.
    CreateRow(window, 0, false,
        function()
            local count = ns.AlwaysSellList and #ns.AlwaysSellList() or 0
            return count == 0 and "Always sell: choose items..." or ("Always sell: %d item%s..."):format(count, count == 1 and "" or "s")
        end,
        nil,
        function() if ns.ShowAlwaysSell then ns.ShowAlwaysSell(window) end end)

    -- The Keep page (Keep.lua).
    CreateRow(window, 0, false, function() return "Keep: items never to sell or destroy..." end, nil,
        function() ns.ShowKeep(window) end)

    -- Two columns under headings. The rows were made in the order above
    -- (which /junkmate and the tests rely on); here is where each one goes.
    local LEFT, RIGHT = 14, 338
    local function Heading(text, x, y)
        local heading = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        heading:SetPoint("TOPLEFT", x + 2, y)
        heading:SetText(text)
        heading:SetTextColor(ACCENT_R, ACCENT_G, ACCENT_B)
    end
    Heading("At a vendor", LEFT, -88)
    Heading("Worn gear", LEFT, -370)
    Heading("Bags", RIGHT, -88)
    Heading("Tooltips and minimap", RIGHT, -476)
    Heading("Auction house", LEFT, -564)
    local PLACES = {
        [1] = { LEFT, -108 },   -- sell junk
        [13] = { LEFT, -136 },  -- also sell outgrown food, unusable gear
        [2] = { LEFT, -164 },   -- repair
        [3] = { LEFT, -192 },   -- say in chat
        [18] = { LEFT, -220 },  -- name the nearest vendor
        [20] = { LEFT, -248 },  -- the junk line on screen
        [21] = { LEFT, -276 },  -- vendors on the minimap
        [34] = { LEFT, -304 },  -- the always-sell list
        [4] = { LEFT, -390 },   -- warn when gear is wearing out
        [19] = { LEFT, -418 },  -- the worn-gear line on screen
        [5] = { LEFT, -448 },   -- warn below N%
        [16] = { LEFT, -478 },  -- track repairers on the minimap
        [17] = { LEFT, -506 },  -- point to the nearest repairer
        [25] = { LEFT, -534 },  -- TomTom's arrow too
        [6] = { RIGHT, -108 },  -- warn when bags are nearly full
        [7] = { RIGHT, -136 },  -- warn at N free slots
        [10] = { RIGHT, -166 }, -- make room when loot won't fit
        [11] = { RIGHT, -194 }, -- restack
        [15] = { RIGHT, -222 }, -- open clams
        [12] = { RIGHT, -250 }, -- tidy the bank
        [27] = { RIGHT, -278 }, -- show the Tidy up window
        [26] = { RIGHT, -306 }, -- warn when ammo runs low
        [28] = { RIGHT, -334 }, -- coloured borders
        [29] = { RIGHT, -362 }, -- bankers open the bank
        [30] = { RIGHT, -390 }, -- the click-to-open line
        [31] = { RIGHT, -418 }, -- the Tidy up icon
        [33] = { RIGHT, -446 }, -- a green + on upgrades
        [8] = { RIGHT, -496 },  -- vendor prices on tooltips
        [22] = { RIGHT, -524 }, -- auction prices on tooltips
        [24] = { RIGHT, -552 }, -- disenchant values on tooltips
        [14] = { RIGHT, -580 }, -- say on tooltips what JunkMate does
        [9] = { RIGHT, -608 },  -- the minimap button
        [23] = { LEFT, -584 },  -- read the auction house when it opens
        [32] = { LEFT, -612 },  -- price what I put up
        [35] = { LEFT, -332 },  -- the Keep page
    }
    -- One line each, for the mouse's hover and the controller's cursor.
    local TIPS = {
        [1] = "Gray items are sold the moment you open a vendor's shop.",
        [2] = "Your gear is repaired at vendors who can, after the junk is sold.",
        [3] = "One chat line after each vendor: what was sold, for how much, and what the repairs cost.",
        [4] = "A line on screen and a hammer on the minimap button when a piece of gear is wearing out.",
        [5] = "Click to step through the levels. The worn-gear warning starts when any piece drops below this.",
        [6] = "A warning when your bags are almost out of free slots.",
        [7] = "Click to step through the numbers. The bag warning starts at this many free slots.",
        [8] = "Item tooltips say what a vendor pays for the item.",
        [9] = "The JunkMate button on the minimap: click it for these options. A coin shows junk to sell, a hammer worn gear.",
        [10] = "When loot won't fit, offers the cheapest thing in your bags to destroy so it does.",
        [11] = "Puts partial stacks together when your bags are nearly full, to free slots.",
        [12] = "At the bank, puts its partial stacks together and tops up its crafting materials from your bags.",
        [13] = "Also sells food too low for your level and gear you can't use. Never the best food you carry.",
        [14] = "Item tooltips say what JunkMate will do with the item, such as sell it or keep it.",
        [15] = "Clams and other things that open are opened as your bags fill, to free slots.",
        [16] = "Turns on the minimap's own repair tracking while your gear is worn.",
        [17] = "While gear is worn, the line on screen names the nearest repairer you've used. Click it for a map pin.",
        [18] = "With junk to sell, a map pin goes on the nearest vendor you've used.",
        [19] = "The worn-gear line at the top of the screen. Off: the hammer on the minimap button still shows it.",
        [20] = "The line on screen saying you have junk to sell. Off: the coin on the minimap button still shows it.",
        [21] = "With junk to sell, vendors you know show as arrows on the minimap.",
        [22] = "Item tooltips show the auction house price JunkMate last read.",
        [23] = "Reads every price when you open the auction house. The game allows that once every 15 minutes.",
        [24] = "Gear tooltips show what it disenchants into, and what that's worth.",
        [25] = "With the TomTom addon installed, its arrow points at JunkMate's map pins too.",
        [26] = "Below this many arrows or bullets: an arrow on the minimap button and a pin on the nearest ammo seller. /junkmate ammo 300 sets the number.",
        [27] = "At the bank, a Tidy up window lists what to put in the bank, what to sell and what to mail your alts.",
        [28] = "Item borders show Tidy up's plan: blue to mail an alt, teal auction house, red vendor, purple disenchant, green bank.",
        [29] = function()
            if ns.BagMateBanker() ~= nil then return "BagMate is installed, so this is BagMate's setting: change it in BagMate's options." end
            return "Talking to a banker opens your bank at once. " .. (ns.PadHints.PadUI()
                and "To talk to them instead, untick this first: a controller can't hold Shift." or "Hold Shift to talk to them instead.")
        end,
        [30] = "The line on screen you click to open clams and the like. Off: /junkmate open still opens them.",
        [31] = function()
            return "A minimap icon while Tidy up has jobs for you. " .. (ns.PadHints.PadUI() and "Press it" or "Hover it") .. " for the to-do list."
        end,
        [32] = "Items you put up for auction are priced 1 copper under the lowest listing. When AuctionMate is on, it does this instead.",
        [33] = "A green + on items in your bags and bank that would be an upgrade. SwiftQuest judges what's an upgrade.",
        [34] = "Items you pick are sold at every vendor with your grays, even when they aren't gray. Click to see the list or add from your bags.",
        [35] = "Your bags and bank as icons: press an item and JunkMate never sells, mails or destroys it, grays included. Press again to stop.",
    }
    for index, row in ipairs(controls) do row.tip = TIPS[index] end

    -- The ammo row only for classes that shoot bows and guns. Below it in
    -- the Bags column, the rows move up to close the gap.
    ammoRow = controls[26]
    function PlaceRows(showAmmo)
        local ammoY = PLACES[26][2]
        for index, row in ipairs(controls) do
            local place = PLACES[index]
            if place then
                local y = place[2]
                if not showAmmo and place[1] == RIGHT and y < ammoY and y > -476 then y = y + 28 end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", place[1], y)
            end
        end
        ammoRow:SetShown(showAmmo and true or false)
        ammoPlaced = showAmmo and true or false
    end
    PlaceRows(ns.UsesAmmo())

    -- The controller's cursor doesn't hover, so a row's tip comes up as the
    -- cursor arrives on it, and goes as it leaves (AltGlance's PadCursor way).
    local follow = window.SmartNavigationOnSelect
    local focused
    window.SmartNavigationOnSelect = function(self, button)
        if follow then follow(self, button) end
        if focused and focused ~= button then HideRowTip(focused) end
        focused = button
        if button and button.tip then
            local function Enter()
                if focused == button and button:IsVisible() then ns.Try("pad tip", ShowRowTip, button) end
            end
            if C_Timer and C_Timer.After then C_Timer.After(0, Enter) else Enter() end
        end
    end
    window:HookScript("OnHide", function()
        if focused then HideRowTip(focused) end
        focused = nil
    end)

    hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 16, 12)
    hint:SetWidth(620)
    hint:SetJustifyH("LEFT")
end

-- The line at the bottom. Holding Shift can't be done on a controller, so
-- controller players are pointed at the key binding instead.
function ns.SkipHint()
    if ns.PadUsed and ns.PadUsed() then
        return "To skip JunkMate once at a vendor or the bank, use the key binding \"Skip JunkMate at the next vendor or bank\"."
    end
    return "Hold Shift at a vendor or the bank to skip it. Drag the lines on screen to move them."
end

function ns.RefreshOptions()
    -- Called on every bag and gear change: nothing to do while it is closed.
    if not (window and window:IsShown()) then return end
    if PlaceRows and ammoPlaced ~= ns.UsesAmmo() then PlaceRows(ns.UsesAmmo()) end
    for _, control in ipairs(controls) do
        control.Refresh()
    end
    if hint then hint:SetText(ns.SkipHint()) end
    if status then
        local text, r, g, b = ns.GearStatus()
        status:SetText(text)
        status:SetTextColor(r, g, b)
    end
    if bagStatus and ns.BagStatus then
        local text, r, g, b = ns.BagStatus()
        bagStatus:SetText(text)
        bagStatus:SetTextColor(r, g, b)
    end
end

function ns.OptionsShown()
    return window ~= nil and window:IsShown() and true or false
end

function ns.ToggleOptions()
    if not window then CreateWindow() end
    if window:IsShown() then
        window:Hide()
    elseif not ns.HowToFirst(window) then
        window:Show()
        ns.RefreshOptions()
    end
end

-- Picking up the controller (or putting it down) swaps the hint at the bottom.
function ns.OnPadChanged()
    ns.RefreshOptions()
end

-- The steps "How to use" shows (HowTo.lua). They name what is on screen, and
-- say when one is switched off. The pictures are Tidy up's own.
local function Art(name) return "Interface\\AddOns\\JunkMate\\art\\" .. name .. ".tga" end
ns.HOWTO = {
    title = "How to use JunkMate",
    back = "To see this again: How to use, at the top of JunkMate's options.",
    extra = { text = "Open the Keep page", press = function(options) ns.ShowKeep(options) end },
    steps = function()
        local db, steps = ns.db, {}
        local function Step(icon, head, text) steps[#steps + 1] = { icon = icon, head = head, text = text } end
        local sells, repairs = db.sellJunk, db.repair
        Step(Art("vendor"), "Open a vendor's shop",
            sells and repairs and "Your gray junk is sold by itself. If they repair, your gear is repaired too."
            or sells and "Your gray junk is sold by itself. Repairing is switched off in the options."
            or repairs and "If they repair, your gear is repaired by itself. Selling junk is switched off in the options."
            or "Selling junk and repairing are both switched off in the options.")
        Step(Art("bank"), "Open your bank", db.bankPlan ~= false
            and "Tidy up shows what goes in the bank and what to sell. Press Tidy now and it's moved for you."
            or "Press JunkMate: tidy under the bank to see what goes in the bank and what to sell.")
        local ok, characters = pcall(ns.AllCharacters)
        if ok and type(characters) == "table" and #characters > 1 then
            Step(Art("alt"), "Open a mailbox",
                "JunkMate lists which of your other characters need something you carry. Go to the Send Mail tab and press Send next to a name.")
        end
        if db.makeRoom then
            local destroy = "Destroy"
            if ns.PadUsed() then destroy = ns.PadHints.Fill("{Y} Destroy", 18) end
            Step("Interface\\Icons\\INV_Misc_Bag_08", "Bags full, and loot won't fit?",
                "JunkMate offers the cheapest thing you don't need. Nothing is destroyed until you press " .. destroy .. ".")
        end
        Step("Interface\\PetBattles\\PetBattle-LockIcon", "Something you want to keep?",
            "Press it on the Keep page. JunkMate then never sells, mails or destroys it.")
        return steps
    end,
}

-- Listed in the game's own Options > AddOns, with a button that opens this
-- window: that's where many players look first.
local function RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("JunkMate")
    local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    text:SetWidth(520)
    text:SetJustifyH("LEFT")
    text:SetText("Sells your junk and repairs your gear whenever you open a vendor, warns when gear is wearing out or your bags are nearly full, makes room for loot and tidies the bank.")
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate,SecureActionButtonTemplate")
    open:SetSize(220, 26)
    -- A secure button can't be anchored to a line of text (the game refuses
    -- and the page is never listed): to the page, just below the text.
    open:SetPoint("TOPLEFT", text:GetParent(), "TOPLEFT", 16, -58 - math.max(15, text.GetStringHeight and tonumber((text:GetStringHeight())) or 30))
    open:SetText("Open JunkMate's options")
    CloseSettingsThen(open, function()
        ns.ToggleOptions()
    end)
    ns.settingsButton = open
    local category = Settings.RegisterCanvasLayoutCategory(panel, "JunkMate")
    Settings.RegisterAddOnCategory(category)
end
ns.Try("RegisterSettings", RegisterSettings)
