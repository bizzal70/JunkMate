-- The game's side: a purse, a vendor, and bags.
MONEY = 50000
SHIFT = false
CAN_REPAIR, REPAIR_COST = true, 0
REPAIRS = 0
JUNK = 0            -- how many junk items the game says are in the bags
JUNK_VALUE = 0      -- what they are worth altogether
SELL_ENABLED = true
SELL_CALLS = 0
GetMoney = function() return MONEY end
IsShiftKeyDown = function() return SHIFT end
CanMerchantRepair = function() return CAN_REPAIR end
GetRepairAllCost = function() return REPAIR_COST, REPAIR_COST > 0 end
RepairAllItems = function() REPAIRS = REPAIRS + 1; MONEY = MONEY - REPAIR_COST; REPAIR_COST = 0 end
C_MerchantFrame = {
    IsSellAllJunkEnabled = function() return SELL_ENABLED end,
    GetNumJunkItems = function() return JUNK end,
    -- Like the real game, the money arrives after the call returns.
    SellAllJunkItems = function() SELL_CALLS = SELL_CALLS + 1; PENDING = JUNK_VALUE; JUNK, JUNK_VALUE = 0, 0 end,
}
PENDING = 0
-- bag -> list of { quality =, hasNoValue =, isLocked = }
BAGS = { [0] = {}, {}, {}, {}, {} }
USED = {}
C_Container = {
    GetContainerNumSlots = function(bag) return #BAGS[bag] end,
    GetContainerItemInfo = function(bag, slot) return BAGS[bag][slot] end,
    UseContainerItem = function(bag, slot) USED[#USED + 1] = bag .. ":" .. slot end,
}

-- slot -> { current, maximum } durability; a slot left out has none
GEAR = {}
GetInventoryItemDurability = function(slot) local g = GEAR[slot]; if g then return g[1], g[2] end end
GetInventoryItemLink = function(_, slot) if slot == 5 then return "[Chestguard]" end end

-- The game's Options > AddOns list, and the attributes set on secure buttons.
SETTINGS_PAGES, SECURE_ATTRIBUTES = {}, {}
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) return { panel = panel, name = name } end,
    RegisterAddOnCategory = function(category) SETTINGS_PAGES[#SETTINGS_PAGES + 1] = category end,
}
SettingsPanel = { CloseButton = {} }
local realCreateFrame = CreateFrame
CreateFrame = function(kind, name, parent, template)
    local f = realCreateFrame(kind, name, parent, template)
    if type(template) == "string" and template:find("SecureActionButtonTemplate", 1, true) then
        f.SetAttribute = function(_, key, value) SECURE_ATTRIBUTES[key] = value end
    end
    return f
end
local ns = LoadAddon(ADDON_DIR, "JunkMate")
FIRST_ROOM = JunkMateRoom      -- a later test loads the addon again
CreateFrame = realCreateFrame
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
-- Opens a vendor, lets the money from selling arrive, then runs the delayed report.
local function visit()
    local printedBefore = #PRINTED
    Fire("MERCHANT_SHOW")
    MONEY = MONEY + PENDING; PENDING = 0
    local timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    Fire("MERCHANT_CLOSED")
    local said = {}
    for i = printedBefore + 1, #PRINTED do said[#said + 1] = PRINTED[i] end
    return table.concat(said, " | ")
end

check(ns.Money(12345) == "1g 23s 45c" and ns.Money(500) == "5s" and ns.Money(0) == "0c" and ns.Money(10007) == "1g 7c", "money is written as gold, silver and copper")

Fire("MERCHANT_SHOW")
check(SELL_CALLS == 0 and REPAIRS == 0, "before its settings load, the addon does nothing at a vendor")
Fire("ADDON_LOADED", "JunkMate")
check(ns.db.sellJunk and ns.db.repair and ns.db.report, "settings start with selling, repairing and reporting on")
check(ns.db.sellExtras == false and ns.db.welcomed == false, "a new install sells gray junk only, and is due a welcome")
check(ns.Welcome() and PRINTED[#PRINTED]:find("Selling outgrown food and gear you can't use too is off", 1, true), "the welcome says what it does and what's off")
check(not ns.Welcome(), "once")
-- "How to use": once by itself for a new player, before the options.
do
    local characters, fighting = ns.AllCharacters, InCombatLockdown
    ns.AllCharacters = function() return { { name = "One", me = true } } end
    check(ns.db.howToDue == true, "how to use: due for a new install")
    local function Close() ns.howToPage:Hide(); if ns.howToPage.__scripts.OnHide then ns.howToPage.__scripts.OnHide(ns.howToPage) end end
    local function Heads() local all = {} for _, s in ipairs(ns.howToPage.steps) do local t = s.head:GetText() if t and t ~= "" then all[#all + 1] = t end end return table.concat(all, " / ") end
    InCombatLockdown = function() return true end
    ns.ToggleOptions()
    check(ns.OptionsShown() and ns.db.howToDue, "how to use: in a fight the options open as always, and it stays due")
    ns.ToggleOptions()
    InCombatLockdown = fighting
    ns.ToggleOptions()
    check(ns.howToPage and ns.howToPage:IsShown() and not ns.OptionsShown() and not ns.db.howToDue, "how to use: first, by itself, one window at a time")
    check(Heads() == "Open a vendor's shop / Open your bank / Bags full, and loot won't fit? / Something you want to keep?", "how to use: one character isn't told about mail: " .. Heads())
    Close()
    check(ns.OptionsShown(), "how to use: Got it goes on to the options")
    ns.ToggleOptions(); ns.ToggleOptions()
    check(ns.OptionsShown() and not ns.howToPage:IsShown(), "how to use: never by itself again")
    ns.AllCharacters = function() return { { name = "One", me = true }, { name = "Two" } } end
    ns.db.repair = false
    JunkMateOptions.how.__scripts.OnClick(JunkMateOptions.how)
    check(ns.howToPage:IsShown() and Heads():find("Open a mailbox", 1, true) and ns.howToPage.steps[1].text:GetText():find("Repairing is switched off", 1, true),
        "how to use: from its button; mail with a second character; says what's switched off")
    ns.db.repair = true
    ns.howToPage.extra.__scripts.OnClick(ns.howToPage.extra)
    check(ns.keepWindow and ns.keepWindow:IsShown() and not ns.howToPage:IsShown() and not ns.OptionsShown(), "how to use: on to the Keep page")
    ns.keepWindow:Hide(); ns.keepWindow.__scripts.OnHide(ns.keepWindow)
    check(ns.OptionsShown(), "how to use: and from there back to the options")
    ns.ToggleOptions()
    ns.AllCharacters = characters
end
-- The rest of these checks were written with outgrown food sold too.
ns.db.sellExtras = true

local said = visit()
check(SELL_CALLS == 0 and REPAIRS == 0 and said == "", "with nothing to sell or repair, it does and says nothing")

JUNK, JUNK_VALUE = 3, 1250
said = visit()
check(SELL_CALLS == 1 and MONEY == 51250, "junk is sold when a vendor opens")
check(said:find("Sold 3 junk items for 12s 50c.", 1, true) ~= nil, "and it says what the junk earned: " .. said)

-- The game counts slots; the message counts items, as "junk to sell" does.
BAGS[0] = { { quality = 0, stackCount = 2 }, { quality = 0, stackCount = 1 }, { quality = 1, stackCount = 5 } }
JUNK, JUNK_VALUE = 2, 152
MONEY = MONEY - 152
said = visit()
check(said:find("Sold 3 junk items for 1s 52c.", 1, true) ~= nil, "two in one stack are two sold: " .. said)
BAGS[0] = {}
SELL_CALLS = SELL_CALLS - 1

REPAIR_COST = 3400
said = visit()
check(REPAIRS == 1 and MONEY == 47850 and said:find("Repaired for 34s.", 1, true) ~= nil, "gear is repaired and the cost reported: " .. said)

JUNK, JUNK_VALUE, REPAIR_COST = 1, 80, 500
said = visit()
check(said:find("Sold 1 junk item for 80c, then repaired for 5s.", 1, true) ~= nil, "selling and repairing together are reported correctly: " .. said)

-- Short on gold: the junk money pays for the repairs, so sell first.
JUNK, JUNK_VALUE, REPAIR_COST, MONEY = 2, 2000, 1500, 1000
local repairsBefore, sellsBefore = REPAIRS, SELL_CALLS
Fire("MERCHANT_SHOW")
check(REPAIRS == repairsBefore, "with junk to sell, repairing waits for the money to arrive")
MONEY = MONEY + PENDING; PENDING = 0
do local timers = AFTERS; AFTERS = {}; for _, fn in ipairs(timers) do fn() end end
Fire("MERCHANT_CLOSED")
check(REPAIRS == repairsBefore + 1 and MONEY == 1500, "the junk money pays for repairs the purse alone could not")
check(PRINTED[#PRINTED]:find("Sold 2 junk items for 20s, then repaired for 15s.", 1, true) ~= nil, "and it says so: " .. PRINTED[#PRINTED])
check(not PRINTED[#PRINTED - 1] or not PRINTED[#PRINTED - 1]:find("more than you are carrying", 1, true), "with no 'can't afford' line")
-- Still short even after selling: say so, and don't repair.
JUNK, JUNK_VALUE, REPAIR_COST, MONEY = 1, 100, 5000, 1000
said = visit()
check(REPAIRS == repairsBefore + 1 and said:find("more than you are carrying, even after selling the junk", 1, true) ~= nil
    and said:find("Sold 1 junk item for 1s.", 1, true) ~= nil, "still short after selling: no repair, and it says why: " .. said)
-- The vendor closed before the money arrived: no repair from a closed shop.
JUNK, JUNK_VALUE, REPAIR_COST, MONEY = 1, 100, 500, 50000
Fire("MERCHANT_SHOW"); Fire("MERCHANT_CLOSED")
do local timers = AFTERS; AFTERS = {}; for _, fn in ipairs(timers) do fn() end end
check(REPAIRS == repairsBefore + 1, "closing the vendor before the money arrives skips the repair")
REPAIR_COST, MONEY, PENDING = 0, 50000, 0
-- The counts the checks below were written with.
REPAIRS, SELL_CALLS = repairsBefore, sellsBefore

JUNK, JUNK_VALUE, REPAIR_COST = 2, 100, 700
SHIFT = true
said = visit()
check(SELL_CALLS == 2 and REPAIRS == 2 and said == "", "holding Shift skips both")
SHIFT = false

-- 0.48.0: Shift can't be held on a controller, so a key binding (or
-- /junkmate skip) leaves the next vendor or bank alone, once.
JunkMate_SkipNext()
check(ns.skipNext and PRINTED[#PRINTED]:find("next vendor or bank you open is left alone", 1, true), "the skip key arms a skip, and says so")
JunkMate_SkipNext()
check(not ns.skipNext and PRINTED[#PRINTED]:find("Canceled", 1, true), "pressed again, it cancels")
SlashCmdList.JUNKMATE("skip")
check(ns.skipNext, "/junkmate skip arms it too")
said = visit()
check(SELL_CALLS == 2 and REPAIRS == 2 and said:find("Skipped this vendor, as you asked", 1, true) and not said:find("Sold", 1, true),
    "the next vendor is left alone, and it says it was skipped: " .. said)
check(not ns.skipNext, "it's used up by that vendor")
said = visit()
check(SELL_CALLS == 3 and REPAIRS == 3 and said:find("Sold 2 junk items", 1, true), "and the vendor after that works as usual: " .. said)
-- Back to where the checks below were written.
JUNK, JUNK_VALUE, REPAIR_COST, SELL_CALLS, REPAIRS = 2, 100, 700, 2, 2
check(BINDING_NAME_JUNKMATE_SKIPNEXT == "Skip JunkMate at the next vendor or bank", "the binding has a plain name in Key Bindings")
do
    local h = assert(io.open(ADDON_DIR .. "/Bindings.xml", "r")); local xml = h:read("*a"); h:close()
    check(xml:find('name="JUNKMATE_SKIPNEXT"', 1, true) and xml:find("JunkMate_SkipNext()", 1, true), "Bindings.xml lists it")
end

REPAIR_COST, MONEY = 999999, 1000
said = visit()
check(REPAIRS == 2 and said:find("more than you are carrying", 1, true) ~= nil, "repairs that cannot be afforded are not attempted, and it says so")
check(SELL_CALLS == 3, "but the junk is still sold")
REPAIR_COST, MONEY = 0, 50000

CAN_REPAIR, REPAIR_COST = false, 700
visit()
check(REPAIRS == 2, "a vendor who cannot repair is not asked to")
CAN_REPAIR, REPAIR_COST = true, 0

SlashCmdList.JUNKMATE("junkk")
check(PRINTED[#PRINTED]:find("There's no /junkmate junkk", 1, true), "a mistyped command gets a one-line hint, not the whole list")
SlashCmdList.JUNKMATE("junk")
JUNK, JUNK_VALUE = 4, 400
visit()
check(SELL_CALLS == 3 and not ns.db.sellJunk, "/junkmate junk turns selling off")
SlashCmdList.JUNKMATE("junk")
SlashCmdList.JUNKMATE("repair")
REPAIR_COST = 300
visit()
check(REPAIRS == 2 and SELL_CALLS == 4, "/junkmate repair turns repairing off, and selling carries on")
SlashCmdList.JUNKMATE("repair"); REPAIR_COST = 0
SlashCmdList.JUNKMATE("report")
JUNK, JUNK_VALUE = 2, 200
said = visit()
check(SELL_CALLS == 5 and said == "", "/junkmate report turns the chat line off")
SlashCmdList.JUNKMATE("report")

SELL_ENABLED = false; JUNK = 2
visit()
check(SELL_CALLS == 5, "where the game has junk selling disabled, nothing is sold")
SELL_ENABLED = true; JUNK = 0

-- a client without the built-in: grey items with a value are sold one by one
local sellAll = C_MerchantFrame.SellAllJunkItems
C_MerchantFrame.SellAllJunkItems = nil
BAGS[0] = { { quality = 0 }, { quality = 1 }, { quality = 0, hasNoValue = true }, { quality = 0, isLocked = true } }
BAGS[2] = { { quality = 2 }, { quality = 0 } }
TICKERS = {}
Fire("MERCHANT_SHOW")
local ticker = TICKERS[1]
local fake = { Cancel = function(self) self.cancelled = true end }
for _ = 1, 5 do if not fake.cancelled then ticker(fake) end end
check(table.concat(USED, " ") == "0:1 2:2" and fake.cancelled, "without it, only gray items a vendor will pay for are sold, then it stops")
USED = {}; TICKERS = {}
Fire("MERCHANT_SHOW"); Fire("MERCHANT_CLOSED")
fake = { Cancel = function(self) self.cancelled = true end }
TICKERS[1](fake)
check(#USED == 0 and fake.cancelled, "closing the vendor stops the selling at once")
C_MerchantFrame.SellAllJunkItems = sellAll
-- The Keep page: a grey you keep stays, every other grey is still sold,
-- one by one and never with the game's "sell all".
do
    local calls, fighting = SELL_CALLS, InCombatLockdown
    BAGS[0] = { { quality = 0, itemID = 9001 }, { quality = 0, itemID = 9002 }, { quality = 0, itemID = 9001 } }
    BAGS[2] = {}
    ns.db.keep = { [9500] = true }      -- kept before this version, and not in the bags
    ns.ShowKeep()
    local cells = ns.keepCells
    check(ns.keepWindow:IsShown() and cells[1].thing.id == 9001 and cells[2].thing.id == 9002 and cells[3].thing.id == 9500 and not cells[4],
        "the Keep page: one of each in your bags, then what was kept already")
    check(cells[3].kept:IsShown() and not cells[1].kept:IsShown() and cells[1].padDoes() == "Keep" and cells[3].padDoes() == "Don't keep", "a padlock on what's kept")
    ns.AddAlwaysSell(9001)
    cells[1].__scripts.OnClick(cells[1])
    check(ns.IsKept(9001) and not ns.IsAlwaysSell(9001) and cells[1].kept:IsShown(), "a press keeps it, and takes it off the always-sell list")
    cells[3].__scripts.OnClick(cells[3])
    check(not ns.IsKept(9500) and ns.db.keep[9001] == true, "a press on a kept one stops keeping only that one")
    -- The bank, too: as last seen, away from the banker.
    local snapshot, isOpen, containers, contents = ns.BankSnapshot, ns.bankOpen, ns.BankContainers, ns.ContainerItems
    ns.bankOpen = false
    ns.BankSnapshot = function() return nil end
    local parts = ns.KeepThings()
    check(parts[2].title == "Your bank" and #parts[2].things == 0 and parts[2].note:find("Open your bank once", 1, true), "bank never opened: it says how to fill it")
    ns.BankSnapshot = function() return { items = { { itemID = 9001 }, { itemID = 9700, link = "|h[Old Sword]|h" }, { itemID = 9700 } } } end
    ns.ShowKeep()
    check(cells[3].thing.id == 9001 and cells[4].thing.id == 9700 and cells[4].thing.name == "Old Sword" and not (cells[5] and cells[5].thing),
        "what's in the bank has its own part, one of each")
    check(cells[1].kept:IsShown() and cells[3].kept:IsShown() and not cells[4].kept:IsShown(), "in the bags and the bank: a padlock on both")
    cells[4].__scripts.OnClick(cells[4])
    check(ns.IsKept(9700) and cells[4].kept:IsShown() and ns.keepWindow.name:GetText() == "Old Sword", "a press keeps a banked thing")
    ns.keepWindow:SmartNavigationOnSelect(ns.keepWindow.close)
    check(ns.keepWindow.name:GetText() == "" and ns.keepWindow.state:GetText() == "", "on the close button, no item is named")
    ns.SetKept(9700, false)
    ns.bankOpen, ns.BankContainers, ns.ContainerItems = true, function() return { -1 } end, function(bags)
        return bags[1] == -1 and { { itemID = 9800 } } or contents(bags) end
    check(ns.KeepThings()[2].things[1].id == 9800, "at the banker: what's in it now")
    -- Just after a /reload the game doesn't know the names yet.
    local facts = ns.ItemFacts
    ns.ItemFacts = function() return { name = "Something" } end
    for _, run in ipairs(AFTERS) do run() end      -- the looks still waiting from above
    ns.ItemFacts = function() return nil end
    AFTERS = {}
    ns.ShowKeep()
    check(ns.keepWindow.name:GetText() == "Loading its name..." and #AFTERS >= 1, "a name still loading says so, never a number")
    ns.ItemFacts = function() return { name = "Hearthstone" } end
    AFTERS[#AFTERS]()
    check(ns.keepWindow.name:GetText() == "Hearthstone", "and shows as soon as the game has it")
    ns.ItemFacts, AFTERS = facts, {}
    ns.BankSnapshot, ns.bankOpen, ns.BankContainers, ns.ContainerItems = snapshot, isOpen, containers, contents
    ns.keepWindow:Hide()
    local function Sell(break_)
        JUNK, JUNK_VALUE, USED, TICKERS = 3, 30, {}, {}
        local survey = ns.Survey
        if break_ then ns.Survey = function() error("the bags couldn't be read") end end
        Fire("MERCHANT_SHOW")
        local run = { Cancel = function(self) self.cancelled = true end }
        for _ = 1, 4 do if TICKERS[1] and not run.cancelled then TICKERS[1](run) end end
        ns.Survey = survey
        Fire("MERCHANT_CLOSED")
        return table.concat(USED, " ")
    end
    local went = Sell()
    check(SELL_CALLS == calls and went == "0:2", "the kept gray stays, the other is sold: " .. went)
    went = Sell(true)
    check(SELL_CALLS == calls and went == "0:2", "also when the bags couldn't be judged: " .. went)
    ns.SetKept(9001, false)
    Sell()
    check(SELL_CALLS == calls + 1, "nothing kept: the game sells all grays, as before")
    -- The reagent bag: on the page, and a grey in it is never sold.
    local index = Enum.BagIndex
    Enum.BagIndex = { ReagentBag = 5 }
    BAGS[5] = { { quality = 0, itemID = 9900 }, { quality = 1, itemID = 9901 } }
    parts = ns.KeepThings()
    check(#parts[1].things == 4 and parts[1].things[3].id == 9900 and parts[1].things[4].id == 9901, "what's in the reagent bag is on the page too")
    local all = SELL_CALLS
    went = Sell()
    check(SELL_CALLS == all and went == "0:1 0:2 0:3", "a gray material in the reagent bag stays, the other grays are sold: " .. went)
    BAGS[5] = { { quality = 1, itemID = 9901 } }
    Sell()
    check(SELL_CALLS == all + 1, "no gray in it: sold all at once, as before")
    BAGS[5], Enum.BagIndex = nil, index
    -- Opened from the options, which come back after.
    if not ns.OptionsShown() then ns.ToggleOptions() end
    ns.ShowKeep(JunkMateOptions)
    check(ns.keepWindow:IsShown() and not JunkMateOptions:IsShown(), "from the options: one window at a time")
    ns.keepWindow:Hide()
    ns.keepWindow.__scripts.OnHide(ns.keepWindow)     -- the game says so when a window closes
    check(JunkMateOptions:IsShown(), "and the options come back")
    ns.ToggleOptions()
    InCombatLockdown = function() return true end
    ns.ShowKeep()
    check(not ns.keepWindow:IsShown(), "not in a fight")
    InCombatLockdown = fighting
    ns.db.keep, JUNK, JUNK_VALUE, USED, TICKERS = {}, 0, 0, {}, {}
end
BAGS[0], BAGS[2] = {}, {}
AFTERS = {}

-- the game misbehaving must not leave an error on screen
GetRepairAllCost = function() error("something this client does differently") end
local ok = pcall(Fire, "MERCHANT_SHOW")
check(ok and PRINTED[#PRINTED]:find("Something went wrong at this vendor", 1, true) ~= nil, "a surprise from the game is reported in chat, not as an error")
GetRepairAllCost = function() return REPAIR_COST, REPAIR_COST > 0 end
Fire("MERCHANT_CLOSED"); AFTERS = {}

-- worn gear
local notice = JunkMateDurabilityNotice
local label
for _, f in ipairs(Frames()) do
    if rawget(f, "__text") and f.__text:find("Gear worn", 1, true) then label = f end
end
Fire("PLAYER_LOGIN")
check(not notice.__shown and ns.db.durabilityWarn and ns.db.durabilityLevel == 25, "with no worn gear there is no warning")
GEAR = { [1] = { 60, 100 }, [5] = { 40, 100 }, [16] = { 90, 100 }, [4] = { 0, 0 } }
Fire("UPDATE_INVENTORY_DURABILITY")
check(not notice.__shown and ns.LowestDurability() == 40, "gear above the level raises no warning")
local printedBefore = #PRINTED
GEAR[5] = { 18, 100 }
Fire("UPDATE_INVENTORY_DURABILITY")
for _, f in ipairs(Frames()) do
    if rawget(f, "__text") and f.__text:find("Gear worn", 1, true) then label = f end
end
check(notice.__shown and label.__text == "Gear worn: 18% left", "the most worn piece dropping below the level shows a line on screen ")
check(#PRINTED == printedBefore + 1 and PRINTED[#PRINTED]:find("down to 18%", 1, true) ~= nil, "and says so once in chat")
check(ns.worn == 18 and ns.wornBadge.__shown and not ns.bagBadge.__shown and JunkMateMinimapButton.__shown, "and puts the hammer on the minimap button, not the bag sign")
check(ns.GearStatus():find("Gear worn: 18% left on [Chestguard]", 1, true) ~= nil, "the options say which piece is worn: " .. ns.GearStatus())
GEAR[5] = { 12, 100 }
Fire("UPDATE_INVENTORY_DURABILITY")
check(label.__text == "Gear worn: 12% left" and #PRINTED == printedBefore + 1, "as it wears further the line updates, without repeating in chat")
GEAR[5] = { 100, 100 }
Fire("MERCHANT_CLOSED")
check(not notice.__shown, "repairing clears the warning")
check(not ns.worn and not ns.wornBadge.__shown, "and the ! on the minimap button")
check(ns.GearStatus():find("Gear is fine: the most worn piece has 60%", 1, true) ~= nil, "the options then say the gear is fine: " .. ns.GearStatus())
GEAR[5] = { 20, 100 }
Fire("UPDATE_INVENTORY_DURABILITY")
check(notice.__shown and #PRINTED == printedBefore + 2, "and it warns afresh the next time")
SlashCmdList.JUNKMATE("worn")
check(not notice.__shown and not ns.db.durabilityWarn, "/junkmate worn turns the warning off")
SlashCmdList.JUNKMATE("worn")
check(notice.__shown, "and back on")
notice.__scripts.OnDragStart(notice); notice.__scripts.OnDragStop(notice)
check(ns.db.noticePosition ~= nil, "the on-screen line can be dragged, and remembers where")
GetInventoryItemDurability = function() error("something this client does differently") end
check(pcall(Fire, "UPDATE_INVENTORY_DURABILITY"), "a surprise from the game while checking gear does not raise an error")
GetInventoryItemDurability = function(slot) local g = GEAR[slot]; if g then return g[1], g[2] end end
GEAR = {}; Fire("UPDATE_INVENTORY_DURABILITY")

-- Bags nearly full. A bag's list holds { quality = } for an item, false for an empty slot.
local function Fill(bag, used, free)
    BAGS[bag] = {}
    for i = 1, used do BAGS[bag][i] = { quality = 1 } end
    for i = used + 1, used + free do BAGS[bag][i] = false end
end
check(ns.db.bagWarn and ns.db.bagLevel == 4, "the bags warning starts on, at 4 free slots")
Fill(0, 13, 3)
local before = #PRINTED
Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
check(ns.bagsLow == 3 and PRINTED[#PRINTED]:find("Only 3 bag slots left.", 1, true) ~= nil, "3 free slots warns in chat: " .. tostring(PRINTED[#PRINTED]))
check(ns.bagBadge.__shown and ns.badgeMark.__text == "3", "and the minimap button shows how many slots are left: " .. tostring(ns.badgeMark.__text))
Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
check(#PRINTED == before + 1, "it says so once, not on every change")
Fill(0, 16, 0)
Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
check(ns.bagsLow == 0 and PRINTED[#PRINTED]:find("bags are full", 1, true) ~= nil and #PRINTED == before + 2, "and once more when the bags are full")
check(ns.bagBadge.__shown and ns.badgeMark.__text == "!", "full bags turn the number into a flashing !")
check(select(1, ns.BagStatus()):find("Bags full: 0 of 16 slots free", 1, true) ~= nil, "the options say the bags are full: " .. ns.BagStatus())
Fill(0, 6, 10)
Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
check(ns.bagsLow == nil and not ns.bagBadge.__shown, "with room again the ! goes away")
check(select(1, ns.BagStatus()) == "Bags: 10 of 16 slots free.", "and the options show the free slots: " .. ns.BagStatus())
Fill(0, 14, 2)
Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
check(#PRINTED == before + 3, "and it warns afresh the next time")
-- The game's own count, where it has one; a herb bag's free slots do not count.
Fill(1, 0, 20)
C_Container.GetContainerNumFreeSlots = function(bag)
    local free = 0
    for _, item in ipairs(BAGS[bag]) do if not item then free = free + 1 end end
    return free, bag == 1 and 32 or 0
end
Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
check(ns.bagsLow == 2, "a herb bag's empty slots do not count as room")
SlashCmdList.JUNKMATE("bags")
check(not ns.db.bagWarn and ns.bagsLow == nil and not ns.bagBadge.__shown, "/junkmate bags turns the warning off")
SlashCmdList.JUNKMATE("bags")
check(ns.db.bagWarn and ns.bagsLow == 2, "and back on")
local numFree = C_Container.GetContainerNumFreeSlots
C_Container.GetContainerNumFreeSlots = function() error("something this client does differently") end
check(pcall(Fire, "BAG_UPDATE_DELAYED"), "a surprise from the game while checking bags does not raise an error")
C_Container.GetContainerNumFreeSlots = numFree
Fill(0, 2, 14); Fill(1, 0, 0)
Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()

-- options window
SlashCmdList.JUNKMATE("")
check(JunkMateOptions:IsShown(), "/junkmate opens the options")
local rows = {}
for _, f in ipairs(Frames()) do
    if rawget(f, "Refresh") and f.__scripts.OnClick then rows[#rows + 1] = f end
end
check(#rows == 35, "the options have thirty-five controls")
local statusLine
for _, f in ipairs(Frames()) do
    if rawget(f, "__text") and f.__text:find("^Gear") then statusLine = f end
end
check(statusLine ~= nil, "the options show the gear's condition: " .. (statusLine and statusLine.__text or "none"))
local bagLine
for _, f in ipairs(Frames()) do
    if rawget(f, "__text") and f.__text:find("^Bags[: ]") and not f.__text:find("^Bags full, and loot") then bagLine = f end
end
check(bagLine ~= nil and bagLine.__text == "Bags: 14 of 16 slots free.", "and the bags' free slots: " .. (bagLine and bagLine.__text or "none"))
rows[7].__scripts.OnClick(rows[7])
check(ns.db.bagLevel == 8, "the bags row steps the slots up")
rows[7].__scripts.OnClick(rows[7]); rows[7].__scripts.OnClick(rows[7])
check(ns.db.bagLevel == 4, "and comes back round")
rows[6].__scripts.OnClick(rows[6])
check(not ns.db.bagWarn, "the bags switch turns it off")
rows[6].__scripts.OnClick(rows[6])
rows[9].__scripts.OnClick(rows[9])
check(not ns.db.minimapButton and not JunkMateMinimapButton.__shown, "the last row hides the minimap button")
SlashCmdList.JUNKMATE("button")
check(ns.db.minimapButton and JunkMateMinimapButton.__shown, "and /junkmate button shows it again")
JunkMateMinimapButton.__scripts.OnClick(JunkMateMinimapButton)
check(not JunkMateOptions:IsShown(), "clicking the minimap button toggles the options")
JunkMateMinimapButton.__scripts.OnClick(JunkMateMinimapButton)
check(JunkMateOptions:IsShown(), "and opens them again")
for index, key in ipairs({ "sellJunk", "repair", "report", "durabilityWarn" }) do
    rows[index].__scripts.OnClick(rows[index])
    local off = not ns.db[key]
    rows[index].__scripts.OnClick(rows[index])
    assert(off and ns.db[key], key)
end
check(true, "each switch turns its setting off and on")
rows[5].__scripts.OnClick(rows[5])
check(ns.db.durabilityLevel == 50, "the last steps the warning level up")
rows[5].__scripts.OnClick(rows[5]); rows[5].__scripts.OnClick(rows[5])
check(ns.db.durabilityLevel == 25, "and comes back round")
JunkMate_OnAddonCompartmentClick()
check(not JunkMateOptions:IsShown(), "the minimap addon list entry toggles the options")
SlashCmdList.JUNKMATE("help")

-- Vendor price on item tooltips.
local priceHook
ITEM_HOOKS = {}
TooltipDataProcessor = { AddTooltipPostCall = function(kind, hook) if kind == "item" then ITEM_HOOKS[#ITEM_HOOKS + 1] = hook end end }
priceHook = function(...) for _, hook in ipairs(ITEM_HOOKS) do hook(...) end end
Enum.TooltipDataType = { Item = "item" }
Enum.TooltipDataLineType = { SellPrice = 11 }
local PRICES = { [2589] = 13, [6948] = 0 }
C_Item = C_Item or {}
C_Item.GetItemInfo = function(id)
    if PRICES[id] == nil then return nil end
    return "item", "link", 1, 5, 1, "Trade Goods", "Cloth", 20, "", 0, PRICES[id]
end
Fire("PLAYER_LOGIN")
local lines = {}
rawset(GameTooltip, "AddLine", function(_, text) lines[#lines + 1] = text end)
rawset(GameTooltip, "AddDoubleLine", function(_, left, right) lines[#lines + 1] = left .. " = " .. right end)
local owner = {}
rawset(GameTooltip, "GetOwner", function() return owner end)
local function Hover(id, count, data)
    lines = {}
    owner = { count = count }
    priceHook(GameTooltip, data or { id = id, lines = {} })
    return table.concat(lines, "|")
end
check(Hover(2589, 1) == "Vendor: 13c each", "a single item shows what it sells for")
check(Hover(2589, 20) == "Vendor: 13c each, 20 for 2s 60c", "a stack shows its whole worth too: " .. Hover(2589, 20))
check(Hover(6948, 1) == "Vendor: can't be sold", "an item vendors will not buy says so")
check(Hover(12345, 1) == "", "an item the game has not loaded yet adds nothing")
check(Hover(2589, 1, { id = 2589, lines = { { type = 11 } } }) == "", "if the game shows its own sell price, a single item gets nothing more")
check(Hover(2589, 8, { id = 2589, lines = { { type = 11 } } }) == "Sell price each: 13c", "and a stack gets the price of one under the game's stack price")
SlashCmdList.JUNKMATE("price")
check(Hover(2589, 1) == "" and not ns.db.priceTooltip, "/junkmate price turns it off")
SlashCmdList.JUNKMATE("price")
check(Hover(2589, 1) ~= "", "and on again")

-- Auction prices: read from the auction house when it opens.
do
    local realTime, clock = time, 1800000000
    ITEM_SOULBOUND = "Soulbound"
    time = function() return clock end
    local afters = {}
    local realAfter = C_Timer.After
    C_Timer.After = function(_, fn) afters[#afters + 1] = fn end
    local function Run() while #afters > 0 do local list = afters; afters = {}; for _, fn in ipairs(list) do fn() end end end
    -- Listings as the game gives them: count 3rd, buyout 10th, item ID 17th.
    local LISTINGS = {
        { 5, 500, 2589 },      -- 100c each
        { 20, 1600, 2589 },    -- 80c each: the lowest
        { 1, 0, 2589 },        -- bid only: no buyout
        { 1, 10, 6948 },
    }
    for i = 1, 1200 do LISTINGS[#LISTINGS + 1] = { 1, 5000 + i, 9000 + i } end
    local asked = 0
    C_AuctionHouse = {
        ReplicateItems = function() asked = asked + 1 end,
        GetNumReplicateItems = function() return #LISTINGS end,
        GetReplicateItemInfo = function(index)
            local l = LISTINGS[index + 1]   -- the game counts from 0
            return "name", 1, l[1], 1, true, 1, "", 0, 0, l[2], 0, false, nil, nil, nil, 0, l[3], true
        end,
        GetBrowseResults = function() return { { itemKey = { itemID = 4306 }, minPrice = 250 } } end,
    }
    check(Hover(2589, 20) == "Vendor: 13c each, 20 for 2s 60c", "no auction line before any auction price is known")
    AuctionHouseFrame = CreateFrame("Frame"); AuctionHouseFrame:Show()
    Fire("AUCTION_HOUSE_SHOW")
    Run()
    check(asked == 1 and PRINTED[#PRINTED]:find("Reading auction prices", 1, true), "opening the auction house reads its prices")
    Fire("REPLICATE_ITEM_LIST_UPDATE")
    Run()
    check(PRINTED[#PRINTED]:find("Auction prices read: 1202 items", 1, true), "every listing is read, a chunk at a time: " .. PRINTED[#PRINTED])
    check(Hover(2589, 20):find("Auction  |cff999999today|r = 80c each, 20 for 16s", 1, true),
        "a tooltip shows the lowest buyout each, the stack's worth and how old the price is: " .. Hover(2589, 20))
    check(Hover(6948, 1):find("= 10c each", 1, true), "even for an item vendors won't buy")
    PRICES[9001] = 6000
    check(Hover(9001, 1):find("Best: sell to a vendor", 1, true), "it says when a vendor pays more, after the auction house's cut")
    check(Hover(2589, 1):find("Best: sell at the auction house  |cff999999(after its 5% cut)|r", 1, true), "and when the auction house does")
    AuctionMate_Buying = function() return true end
    check(not Hover(2589, 1):find("Best:", 1, true) and Hover(2589, 1):find("Auction", 1, true), "buying it in AuctionMate's window: its price, no selling advice")
    AuctionMate_Buying = function() return false end
    check(Hover(2589, 1):find("Best: sell at", 1, true), "on its Sell tab and in the bags the advice is there")
    AuctionMate_Buying = nil
    check(not Hover(2589, 1, { id = 2589, lines = { { leftText = "Soulbound" } } }):find("Best:", 1, true),
        "a soulbound item isn't offered the auction house")
    Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    PRICES[4306] = 150
    check(Hover(4306, 1):find("= 2s 50c each", 1, true), "searches at the auction house are noted too: " .. Hover(4306, 1))
    clock = clock + 600
    SlashCmdList.JUNKMATE("scan")
    check(asked == 1 and PRINTED[#PRINTED]:find("one full read every 15 minutes; the next in 5 min", 1, true),
        "/junkmate scan keeps to the game's 15 minutes: " .. PRINTED[#PRINTED])
    -- Left open, it reads again by itself when the 15 minutes are up, quietly.
    local said = #PRINTED
    ns.rereadFrame.__scripts.OnUpdate(ns.rereadFrame, 6)
    check(asked == 1, "not before the 15 minutes are up")
    clock = clock + 360
    ns.rereadFrame.__scripts.OnUpdate(ns.rereadFrame, 6)
    check(asked == 2 and JunkMateScan.reading, "but with the auction house still open, it reads again when they are")
    Fire("REPLICATE_ITEM_LIST_UPDATE")
    Run()
    check(#PRINTED == said and not JunkMateScan.reading and JunkMateScan.finished == clock,
        "saying nothing in chat (the AuctionMate window shows it)")
    -- The list comes in parts: waited for, then read whole.
    do
        local store, whole = ns.AuctionStore(), LISTINGS
        local function Read(...)
            clock = clock + 1000
            check(ns.ScanAuctions(true, true), "whole list: a read starts")
            LISTINGS = (...)
            Fire("REPLICATE_ITEM_LIST_UPDATE")
        end
        local function Looks(n) for _ = 1, n do local list = afters; afters = {}; for _, fn in ipairs(list) do fn() end end end
        check(store.usualItems == 1202, "whole list: how many items a read has is kept")
        Read({ { 1, 250000, 2589 } })
        Looks(2)
        check(store.prices[2589] == 80 and JunkMateScan.reading, "whole list: the first part alone isn't read")
        LISTINGS = whole
        Fire("REPLICATE_ITEM_LIST_UPDATE")
        Run()
        check(store.prices[2589] == 80 and store.seen[2589] == clock and JunkMateScan.items == 1202, "whole list: read when it's all there")
        -- More arrives while reading.
        local more = {}
        for i, l in ipairs(whole) do more[i] = l end
        Read(more)
        local realInfo, added = C_AuctionHouse.GetReplicateItemInfo, false
        C_AuctionHouse.GetReplicateItemInfo = function(i)
            if not added then added = true; more[#more + 1] = { 1, 70, 2589 } end
            return realInfo(i)
        end
        Run()
        C_AuctionHouse.GetReplicateItemInfo = realInfo
        check(added and store.prices[2589] == 70, "whole list: what comes while reading is read too")
        -- A short read: lower prices count, higher ones don't, new ones do.
        local few = { { 1, 250000, 2589 }, { 1, 4000, 9001 }, { 1, 33, 777 } }
        local before = store.seen[2589]
        Read(few); Run()
        check(store.prices[2589] == 70 and store.seen[2589] == before, "short read: a silly price doesn't replace a recent one")
        check(store.prices[9001] == 4000 and store.prices[777] == 33 and store.usualItems == 1203 - 1, "short read: a lower price and a new one do count")
        Read(few); Run()
        check(store.prices[2589] == 70, "short read: nor the second time")
        Read(few); Run()
        check(store.prices[2589] == 250000 and store.usualItems == 3, "short read: three in a row, and the auction house is that empty")
        -- Closed half way: what was read is only a part.
        Read(whole); Run()
        store.prices[2589], store.seen[2589] = 60, clock
        local there = C_AuctionHouse.GetNumReplicateItems
        Read(whole)
        Looks(1)
        C_AuctionHouse.GetNumReplicateItems = function() return 0 end
        Run()
        check(store.prices[2589] == 60 and not JunkMateScan.reading, "closed before it was read: nothing taken, and not stuck")
        C_AuctionHouse.GetNumReplicateItems = there
        -- The prices a short read left before this version go, once.
        local old = { prices = {}, seen = {}, lastScan = 5000 }
        for i = 1, 400 do old.prices[i], old.seen[i] = 10, 1000 end
        for i = 501, 600 do old.prices[i], old.seen[i] = 250000, 5001 end
        old.prices["501:7"], old.seen["501:7"] = 250000, 5001
        old.prices[900], old.seen[900] = 5, 5500
        check(ns.DropShortRead(old) == 101 and old.prices[501] == nil and old.prices["501:7"] == nil and old.prices[1] == 10 and old.prices[900] == 5,
            "old short read: its prices go, the others stay")
        check(old.usualItems == 400 and ns.DropShortRead(old) == 0, "old short read: once")
        local fine = { prices = {}, seen = {}, lastScan = 5000 }
        for i = 1, 400 do fine.prices[i], fine.seen[i] = 10, 1000 end
        for i = 401, 790 do fine.prices[i], fine.seen[i] = 10, 5001 end
        check(ns.DropShortRead(fine) == 0 and fine.prices[401] == 10, "old short read: a whole read loses nothing")
        store.prices[2589], store.seen[2589], LISTINGS = 80, clock, whole
    end
    clock = clock + 3 * 86400
    check(Hover(2589, 1):find("3 days ago|r", 1, true), "an old price says how old")
    Fire("AUCTION_HOUSE_CLOSED")
    AuctionHouseFrame:Hide()
    -- Auctionator: its prices fill in what JunkMate hasn't seen, and the
    -- full read is left to it.
    Auctionator = { API = { v1 = {
        GetAuctionPriceByItemID = function(_, id) if id == 2770 then return 900 end end,
        GetAuctionAgeByItemID = function() return 1 end,
    } } }
    PRICES[2770] = 5
    check(not Hover(2770, 1):find("Auction:", 1, true), "with Auctionator installed, its tooltip lines are left to it: " .. Hover(2770, 1))
    check(Hover(2770, 1):find("Best: sell at the auction house", 1, true) and ns.AuctionPrice(2770) == 900,
        "but Worth most uses Auctionator's prices")
    local priceBefore = ns.AuctionStore().prices[4306]
    C_AuctionHouse.GetBrowseResults = function() return { { itemKey = { itemID = 4306 }, minPrice = 1 } } end
    Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check(ns.AuctionStore().prices[4306] == priceBefore, "and JunkMate keeps no second copy of what's searched")
    SlashCmdList.JUNKMATE("scan")
    check(PRINTED[#PRINTED]:find("use Auctionator's Full Scan", 1, true), "/junkmate scan points to Auctionator's Full Scan")
    clock = clock + 3600
    local askedBefore = asked
    AuctionHouseFrame:Show()
    Fire("AUCTION_HOUSE_SHOW")
    Run()
    check(asked == askedBefore, "with Auctionator installed, JunkMate leaves the full read to it")
    Auctionator = nil
    AuctionHouseFrame:Hide()
    Fire("AUCTION_HOUSE_CLOSED")
    SlashCmdList.JUNKMATE("auction")
    check(not ns.db.auctionTooltip and not Hover(2589, 1):find("Auction", 1, true), "/junkmate auction turns the line off")
    SlashCmdList.JUNKMATE("auction")

    -- Disenchanting: what gear turns into, and its worth from auction prices.
    local GEAR = {
        [7000] = { 2, 23, 4, "INVTYPE_CHEST" },   -- green chest, level 23
        [7001] = { 2, 23, 2, "INVTYPE_WEAPON" },  -- green sword, level 23
        [7005] = { 2, 18, 4, "INVTYPE_WRIST" },   -- green bracers, level 18
        [7006] = { 3, 18, 4, "INVTYPE_FINGER" },  -- blue ring, level 18
        [7002] = { 3, 33, 4, "INVTYPE_HEAD" },    -- blue helm, level 33
        [7003] = { 2, 23, 4, "INVTYPE_BODY" },    -- a shirt
        [7004] = { 4, 62, 2, "INVTYPE_2HWEAPON" }, -- an epic
    }
    local realInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(id)
        local g = GEAR[id]
        if g then return "gear", "link", g[1], g[2], 1, "", "", 1, g[4], 0, 50 end
        return realInfo(id)
    end
    C_Item.GetItemInfoInstant = function(id)
        local g = GEAR[id]
        if g then return id, "", "", g[4], 0, g[3], 0 end
        return id, "", "", "", 0, 7, 0
    end
    PRICES[7000], PRICES[7001], PRICES[7002], PRICES[7003], PRICES[7004] = 50, 50, 50, 50, 50
    local r = ns.DisenchantResults(7000)
    check(r and r[1][1] == 10940 and r[1][4] == 0.75 and r[2][1] == 10998 and r[3][1] == 10978, "green armor gives mostly dust, sometimes essence or a shard")
    r = ns.DisenchantResults(7001)
    check(r[1][1] == 10939 and r[1][4] == 0.75, "a green weapon mostly essence (Forever: Greater Magic at 21-30)")
    r = ns.DisenchantResults(7005)
    check(r[1][1] == 10940 and r[1][2] == 2 and r[1][3] == 3, "Forever: green armor of 16-20 gives 2-3 Strange Dust, not 4-6")
    check(ns.DisenchantResults(7006)[1][1] == 10940, "Forever: blue gear below 21 gives what green gear does")
    check(ns.DisenchantResults(7002)[1][1] == 11138 and ns.DisenchantResults(7004)[1][1] == 20725, "blue gear a shard, purple Nexus Crystals")
    check(ns.DisenchantResults(7003) == nil and ns.DisenchantResults(2589) == nil, "shirts and things that aren't gear can't be disenchanted")
    check(Hover(7000, 1):find("Disenchant  |cff999999mostly Strange Dust|r = |cff999999no price yet|r", 1, true),
        "without auction prices for the materials it names them only: " .. Hover(7000, 1))
    local store = ns.AuctionStore()
    store.prices[10940], store.prices[10998] = 100, 1000
    check(Hover(7000, 1):find("mostly Strange Dust|r = about 6s", 1, true), "with prices for the likely ones it gives the worth: " .. Hover(7000, 1))
    store.prices[10978] = 800
    -- 0.75*5*100 + 0.15*1.5*1000 + 0.10*800 = 375 + 225 + 80 = 680
    check(Hover(7000, 1):find("= about 6s 80c", 1, true) and Hover(7000, 1):find("Best: disenchant it  |cff999999(needs an enchanter)|r", 1, true),
        "and says when disenchanting pays most: " .. Hover(7000, 1))
    local realKnown = IsPlayerSpell
    IsPlayerSpell = function(id) return id == 13262 end
    check(Hover(7000, 1):find("Best: disenchant it", 1, true) and not Hover(7000, 1):find("needs an enchanter", 1, true),
        "an enchanter isn't told it needs one")
    IsPlayerSpell = realKnown
    local realShift = IsShiftKeyDown
    IsShiftKeyDown = function() return true end
    check(Hover(7000, 1):find("Strange Dust 4-6, sometimes Lesser Astral Essence or Small Glimmering Shard", 1, true),
        "holding Shift lists every material")
    IsShiftKeyDown = realShift
    SlashCmdList.JUNKMATE("disenchant")
    check(not Hover(7000, 1):find("Disenchant", 1, true), "/junkmate disenchant turns it off")
    SlashCmdList.JUNKMATE("disenchant")
    C_Item.GetItemInfo, C_Item.GetItemInfoInstant = realInfo, nil
    time, C_Timer.After, C_AuctionHouse = realTime, realAfter, nil
end

-- Every button let go of for `seconds` (DPad.lua's wait).
function HandsOff(seconds, who) for _ = 1, math.ceil((seconds or 3) / 0.1) + 1 do (who or ns).DPad.WaitTick(nil, 0.1) end end

-- The controller's B button closes the window while it is shown.
do
    local bound = {}
    SetOverrideBinding = function(owner, _, key, command) bound[owner] = { key = key, command = command } end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    local w = JunkMateOptions
    w:Show(); w.__scripts.OnShow(w)
    check(bound[w] and bound[w].key == "PAD2" and bound[w].command == "CLICK " .. w.padClose:GetName() .. ":LeftButton",
        "while the window is shown, the controller's B button is set to close it")
    w.padClose.__scripts.OnClick(w.padClose)
    check(not w:IsShown(), "pressing B closes it")
    w.__scripts.OnHide(w)
    check(bound[w] == nil, "and B gets its usual job back once it is closed")
    IN_COMBAT_SAVED = InCombatLockdown; InCombatLockdown = function() return true end
    w:Show(); w.__scripts.OnShow(w)
    check(bound[w] == nil, "bindings are not changed in combat")
    InCombatLockdown = IN_COMBAT_SAVED
    Fire("PLAYER_REGEN_ENABLED")
    check(bound[w] == nil, "not in the middle of the last presses of the fight")
    HandsOff(1)
    check(bound[w] ~= nil, "but are once it ends and your thumbs have stopped")
    w:Hide(); w.__scripts.OnHide(w)
end

-- When a fight starts, B is handed back at once, even with the window open.
do
    local bound = {}
    SetOverrideBinding = function(owner, _, key) bound[owner] = key end
    ClearOverrideBindings = function(owner) bound[owner] = nil end
    local w = CreateFrame("Frame", "PadFightTestWindow", UIParent)
    w.HookScript = function(self, event, fn)
        local previous = self.__scripts[event]
        self.__scripts[event] = previous and function(...) previous(...); fn(...) end or fn
    end
    w.GetName = function() return "PadFightTestWindow" end
    w:Hide()
    ns.CloseWithPadB(w, "PadFightTestWindow")
    w:Show(); w.__scripts.OnShow(w)
    check(bound[w] == "PAD2", "with the window open, B closes it")
    Fire("PLAYER_REGEN_DISABLED")
    check(bound[w] == nil, "when a fight starts, B is handed back at once")
    Fire("PLAYER_REGEN_ENABLED")
    HandsOff(1)
    check(bound[w] == "PAD2", "and borrowed again once the fight is over")
    Fire("LOOT_OPENED")
    check(bound[w] == nil, "while the loot window is open, B is the loot window's")
    Fire("LOOT_CLOSED")
    check(bound[w] == "PAD2", "and borrowed again once looting ends")
    w:Hide(); w.__scripts.OnHide(w)
end

-- The shared ErrorLog.lua passes the window's name where the extra keys go:
-- it's ignored, and showing the window logs no error.
do
    local w = CreateFrame("Frame", "PadNameTestWindow", UIParent)
    w.HookScript = function(self, event, fn)
        local previous = self.__scripts[event]
        self.__scripts[event] = previous and function(...) previous(...); fn(...) end or fn
    end
    w.GetName = function() return "PadNameTestWindow" end
    w:Hide()
    local logged = 0
    local logError = ns.LogError
    ns.LogError = function(...) logged = logged + 1; return logError(...) end
    ns.CloseWithPadB(w, "PadNameTestWindowErrorCopy")
    w:Show(); w.__scripts.OnShow(w)
    ns.LogError = logError
    check(w.padKeys == nil and logged == 0, "a name instead of a key table is ignored, with no error logged")
    w:Hide(); w.__scripts.OnHide(w)
end

-- Restacking and making room for loot (Room.lua).
do
    -- Items: id -> { name, q(uality), ilvl, min(level), stack, loc, price, class, sub }
    ITEMS = {
        [2589] = { name = "Linen Cloth", q = 1, stack = 20, price = 13, class = 7, sub = 0 },
        [9001] = { name = "Broken Fang", q = 0, price = 5, class = 15, sub = 0 },
        [9002] = { name = "Torn Pelt", q = 0, price = 50, class = 15, sub = 0 },
        [7005] = { name = "Skinning Knife", q = 1, ilvl = 4, loc = "INVTYPE_WEAPONMAINHAND", price = 4, class = 2, sub = 15 },
        [9003] = { name = "Bandit Bandana", q = 1, price = 0, class = 12, sub = 0 },
        [9004] = { name = "Gnoll Paw", q = 1, price = 0, class = 15, sub = 0 },
        [6948] = { name = "Hearthstone", q = 1, price = 0, class = 15, sub = 0 },
        [9010] = { name = "Tough Jerky", q = 1, min = 5, stack = 20, price = 2, class = 0, sub = 5 },
        [9011] = { name = "Roasted Quail", q = 1, min = 15, stack = 20, price = 10, class = 0, sub = 5 },
        [9012] = { name = "Smoked Bear Meat", q = 1, min = 25, stack = 20, price = 12, class = 0, sub = 5 },
        [9013] = { name = "Spring Water", q = 1, min = 1, stack = 20, price = 1, class = 0, sub = 5 },
        [9014] = { name = "Crispy Bat Wing", q = 1, min = 1, stack = 20, price = 3, class = 0, sub = 5 },
        [858] = { name = "Lesser Healing Potion", q = 1, min = 3, stack = 5, price = 5, class = 0, sub = 1 },
        [9020] = { name = "Cloth Bracers", q = 2, ilvl = 20, loc = "INVTYPE_WRIST", price = 80, class = 4, sub = 1 },
        [9021] = { name = "Mail Chest", q = 2, ilvl = 25, loc = "INVTYPE_CHEST", price = 120, class = 4, sub = 3 },
        [9022] = { name = "Cloth Gloves", q = 1, ilvl = 5, loc = "INVTYPE_HAND", price = 10, class = 4, sub = 1 },
        [9023] = { name = "Epic Ring", q = 4, ilvl = 40, loc = "INVTYPE_FINGER", price = 900, class = 4, sub = 0 },
        [9030] = { name = "Worn Gloves", q = 1, ilvl = 12, loc = "INVTYPE_HAND", price = 8, class = 4, sub = 1 },
        [9040] = { name = "Green Bracers", q = 2, ilvl = 18, loc = "INVTYPE_WRIST", price = 60, class = 4, sub = 1 },
        [9041] = { name = "Shiny Pebble", q = 1, price = 1, class = 15, sub = 0 },
    }
    SPELLS = { [9010] = "Food", [9011] = "Food", [9012] = "Food", [9013] = "Drink", [9014] = "Food", [858] = "Healing Potion" }
    C_Item.GetItemInfo = function(item)
        local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)") or "")
        local it = id and ITEMS[id]
        if not it then return nil end
        return it.name, "item:" .. id, it.q, it.ilvl or 1, it.min or 0, "type", "sub", it.stack or 1, it.loc or "", "icon",
            it.price or 0, it.class, it.sub
    end
    C_Item.GetItemSpell = function(id) return SPELLS[id] end
    C_TooltipInfo = { GetBagItem = function(bag, slot)
        local item = BAGS[bag][slot]
        if item and item.itemID == 9014 then
            return { lines = { { leftText = "Use: Restores 61 health over 18 sec. If you spend at least 10 seconds eating you will become well fed." } } }
        end
        return { lines = {} }
    end }
    C_Container.GetContainerItemQuestInfo = function(bag, slot)
        local item = BAGS[bag][slot]
        return { isQuestItem = item and item.itemID == 9004 or false }
    end
    UnitClass = function() return "Mage", "MAGE" end
    GetInventoryItemLink = function(_, slot) if slot == 10 then return "item:9030" end end

    -- The cursor, as the game has it.
    CURSOR, DELETED, LOOTED = nil, {}, {}
    C_Container.PickupContainerItem = function(bag, slot)
        local item = BAGS[bag][slot]
        if CURSOR then
            if not item then
                CURSOR.item.stackCount = CURSOR.count
                BAGS[bag][slot] = CURSOR.item
                CURSOR = nil
            elseif item.itemID == CURSOR.itemID then
                local add = math.min((ITEMS[item.itemID].stack or 1) - item.stackCount, CURSOR.count)
                item.stackCount, CURSOR.count = item.stackCount + add, CURSOR.count - add
                if CURSOR.count == 0 then CURSOR = nil end
            end
        elseif item then
            CURSOR = { itemID = item.itemID, count = item.stackCount, item = item, bag = bag, slot = slot }
            BAGS[bag][slot] = false
        end
    end
    C_Container.SplitContainerItem = function(bag, slot, count)
        local item = BAGS[bag][slot]
        local copy = {}
        for k, v in pairs(item) do copy[k] = v end
        CURSOR = { itemID = item.itemID, count = count, item = copy, bag = bag, slot = slot }
        item.stackCount = item.stackCount - count
        if item.stackCount == 0 then BAGS[bag][slot] = false end
    end
    CursorHasItem = function() return CURSOR ~= nil end
    GetCursorInfo = function() if CURSOR then return "item", CURSOR.itemID end end
    ClearCursor = function()
        if not CURSOR then return end
        local c = CURSOR
        CURSOR = nil
        local item = BAGS[c.bag][c.slot]
        if item then item.stackCount = item.stackCount + c.count
        else c.item.stackCount = c.count; BAGS[c.bag][c.slot] = c.item end
    end
    DeleteCursorItem = function() DELETED[#DELETED + 1] = CURSOR.itemID; CURSOR = nil end
    LootSlot = function(slot) LOOTED[#LOOTED + 1] = slot end
    LOOTS = {}
    GetNumLootItems = function() return #LOOTS end
    GetLootSlotInfo = function(slot) local l = LOOTS[slot]; return "icon", l.name, l.count or 1, nil, l.q, false, false, nil end
    GetLootSlotLink = function(slot) return LOOTS[slot].link end
    local tickers = {}
    C_Timer.NewTicker = function(_, fn)
        local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
        tickers[#tickers + 1] = t
        return t
    end
    local function RunTickers()
        for _, t in ipairs(tickers) do
            for _ = 1, 100 do if t.cancelled then break end; t.fn(t) end
        end
        tickers = {}
    end
    local function RunAfters()
        local timers = AFTERS; AFTERS = {}
        for _, fn in ipairs(timers) do fn() end
    end
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function Bag(list, size)
        local bag = {}
        for i = 1, size do bag[i] = list[i] or false end
        return bag
    end
    local function Said() return PRINTED[#PRINTED] or "" end
    for bag = 1, 4 do BAGS[bag] = {} end

    -- Restacking by hand.
    BAGS[0] = Bag({ Item(2589, 7), Item(2589, 7), Item(2589, 15) }, 16)
    local moves, freed = ns.RestackPlan()
    check(#moves == 2 and freed == 1, "partial stacks of 7, 7 and 15 make a plan that frees a slot")
    SlashCmdList.JUNKMATE("restack")
    RunTickers()
    check(BAGS[0][3].stackCount == 20 and BAGS[0][1].stackCount == 9 and BAGS[0][2] == false and CURSOR == nil,
        "restacking tops up the fullest stack and empties the smallest")
    check(Said():find("Restacked your bags: 1 slot freed.", 1, true) ~= nil, "and says so: " .. Said())
    SlashCmdList.JUNKMATE("restack")
    check(Said():find("Nothing to restack", 1, true) ~= nil and #tickers == 0, "with nothing left to merge, it says so")

    -- Restacking on its own when the bags get nearly full.
    local list = {}
    for i = 1, 13 do list[i] = Item(9022) end
    list[14], list[15] = Item(2589, 3), Item(2589, 4)
    BAGS[0] = Bag(list, 16)
    local before = #PRINTED
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(#PRINTED == before and #tickers == 1, "down to 1 free slot with stacks to merge, it restacks before warning")
    RunTickers()
    check(BAGS[0][15].stackCount == 7 and BAGS[0][14] == false, "the two linen stacks become one")
    check(PRINTED[before + 1]:find("1 slot freed", 1, true) ~= nil and Said():find("Only 2 bag slots left.", 1, true) ~= nil,
        "then says what it freed, and warns about what is left: " .. Said())
    ns.db.restack = false
    BAGS[0][14] = Item(2589, 3)
    NOW = NOW + 60
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(#tickers == 0, "with restacking switched off, it does not")
    ns.db.restack = true

    -- What would be offered, and in what order.
    BAGS[0] = Bag({ Item(9021), Item(7005), Item(9003), Item(9004), Item(6948), Item(9010, 3), Item(9011, 4), Item(9012, 2),
        Item(9013, 5), Item(9014, 2), Item(858, 2), Item(9020), Item(9002), Item(9022), Item(9023), Item(9001) }, 16)
    local names = {}
    for _, item in ipairs(ns.RoomCandidates()) do names[#names + 1] = item.name end
    check(table.concat(names, ",") == "Broken Fang,Torn Pelt,Tough Jerky,Cloth Gloves,Mail Chest",
        "grays first, then outgrown food, then gear that is no upgrade, cheapest first: " .. table.concat(names, ","))
    check(true, "never offered: profession tools, quest items, the hearthstone, the best food and drink, buff food, potions, upgrades, epics")

    -- Loot that will not fit.
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    local room = JunkMateRoom
    check(room:IsShown() and room.what:GetText():find("item:9001", 1, true) and room.why:GetText():find("item:9040", 1, true),
        "a green that will not fit brings up the window, offering the cheapest gray: " .. tostring(room.what:GetText()))
    room.destroy.__scripts.OnClick(room.destroy)
    check(#DELETED == 0, "a press straight away is ignored, so nothing unseen is destroyed")
    NOW = NOW + 1
    room.destroy.__scripts.OnClick(room.destroy)
    check(DELETED[1] == 9001 and BAGS[0][16] == false, "pressing Destroy destroys it")
    check(Said():find("Destroyed item:9001 (worth 5c) to make room.", 1, true) ~= nil, "and says what went: " .. Said())
    check(room:IsShown() and room.what:GetText():find("Room made", 1, true) and room.destroy.dimmed,
        "the offer stays up (dimmed) while the loot is taken, so the controller's buttons stay on it")
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(LOOTED[1] == 1, "once the bags have room, the green is looted")
    BAGS[0][16] = Item(9040)   -- the green arrives
    LOOTS[1].link = nil        -- and leaves the loot window
    RunAfters()
    check(not room:IsShown() and Said():find("Done: nothing left in the loot window needs room.", 1, true),
        "with nothing else left to loot, the offer closes with a word: " .. Said())
    room.__scripts.OnHide(room)
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }

    -- Not this one, and keep always.
    BAGS[0][16] = Item(9001)
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    NOW = NOW + 1
    room.next.__scripts.OnClick(room.next)
    check(room.what:GetText():find("item:9002", 1, true) ~= nil, "Not this one offers the next cheapest")
    NOW = NOW + 1
    room.keep.__scripts.OnClick(room.keep)
    check(ns.db.keep[9002] and room.what:GetText():find("item:9010", 1, true) ~= nil, "Keep always remembers the item and moves on")
    SlashCmdList.JUNKMATE("keep list")
    check(Said():find("Kept: item:9002", 1, true) ~= nil, "/junkmate keep lists it")
    SlashCmdList.JUNKMATE("keep clear")
    check(next(ns.db.keep) == nil, "/junkmate keep clear forgets them")
    Fire("LOOT_CLOSED")
    room.__scripts.OnHide(room)
    check(not room:IsShown(), "closing the loot window closes the offer")

    -- Loot not worth it.
    LOOTS = { { link = "item:9041", name = "Shiny Pebble", q = 1 } }
    before = #PRINTED
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(not room:IsShown() and Said():find("is worth less than item:9001", 1, true) ~= nil,
        "a white worth less than the cheapest candidate is left, and it says why: " .. Said())
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(#PRINTED == before + 1, "only once per loot window")
    Fire("LOOT_CLOSED")

    -- Loot a quest still asks for, though the game doesn't call it a quest item.
    check(ns.ObjectiveItemName("Goretusk Snout: 1/3") == "goretusk snout"
        and ns.ObjectiveItemName("1/3 Goretusk Snout") == "goretusk snout"
        and ns.ObjectiveItemName("Goretusk Snout: 3/3 (Complete)") == "goretusk snout"
        and ns.ObjectiveItemName("") == nil, "quest objective lines give the item's name")
    local savedLog = C_QuestLog
    local OBJECTIVES = { { text = "Shiny Pebble: 1/3", type = "item", finished = false },
                         { text = "Kobolds slain: 2/8", type = "monster", finished = false } }
    C_QuestLog = {
        GetNumQuestLogEntries = function() return 2 end,
        GetInfo = function(i) if i == 1 then return { isHeader = true } end return { questID = 38 } end,
        GetQuestObjectives = function() return OBJECTIVES end,
    }
    check(ns.RefreshQuestNeeds() and ns.QuestNeeds("Shiny Pebble") and ns.QuestNeeds("[Shiny Pebble]")
        and not ns.QuestNeeds("Kobolds slain"), "the quest log's item objectives are read, kill counts are not")
    check(ns.LootWanted().score == 4, "loot a quest still needs counts as a quest item")
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(room:IsShown(), "so the bags make room for it even though it's worth nothing")
    Fire("LOOT_CLOSED")
    room.__scripts.OnHide(room)
    OBJECTIVES[1].finished = true
    OBJECTIVES[1].text = "Shiny Pebble: 3/3"
    ns.RefreshQuestNeeds()
    check(ns.QuestNeeds("Shiny Pebble"), "a goal that's done still needs the items until the quest is handed in")
    OBJECTIVES = {}
    check(ns.RefreshQuestNeeds() and not ns.QuestNeeds("Shiny Pebble"), "once the quest is handed in, it isn't needed any more")
    C_QuestLog = savedLog
    ns.RefreshQuestNeeds()

    -- Safety.
    LOOTS = {}
    SlashCmdList.JUNKMATE("room")
    check(room:IsShown() and room.why:GetText() == "To free a bag slot.", "/junkmate room offers something just to free a slot")
    NOW = NOW + 1
    CURSOR = { itemID = 1, count = 1, item = {}, bag = 1, slot = 1 }
    room.destroy.__scripts.OnClick(room.destroy)
    check(#DELETED == 1 and Said():find("holding an item", 1, true) ~= nil, "nothing is destroyed while an item is in hand")
    CURSOR = nil
    DeleteCursorItem = function() end
    room.destroy.__scripts.OnClick(room.destroy)
    check(#DELETED == 1 and BAGS[0][16] and BAGS[0][16].itemID == 9001 and CURSOR == nil and Said():find("would not let", 1, true) ~= nil,
        "if the game refuses, the item goes back where it was")
    DeleteCursorItem = function() DELETED[#DELETED + 1] = CURSOR.itemID; CURSOR = nil end
    BAGS[0][16] = Item(9002)
    room.destroy.__scripts.OnClick(room.destroy)
    check(#DELETED == 1, "if the item moved, it is not destroyed; the offer is looked at again")

    -- Out of the way: not in the middle of the screen, and hidden in a fight.
    check(room.__point[1] == "LEFT" and room.__point[3] == "LEFT", "the window sits on the left, not over the middle of the screen")
    room.__scripts.OnDragStop(room)
    check(ns.db.roomPoint ~= nil, "it can be dragged, and remembers where")
    SlashCmdList.JUNKMATE("room reset")
    check(ns.db.roomPoint == nil and room.__point[1] == "LEFT", "/junkmate room reset puts it back")
    SlashCmdList.JUNKMATE("room")
    check(room:IsShown(), "(shown again)")
    Fire("PLAYER_REGEN_DISABLED")
    check(not room:IsShown(), "a fight starting tucks it away")
    room.__scripts.OnHide(room)
    Fire("PLAYER_REGEN_ENABLED")
    check(room:IsShown() and room.what:GetText() ~= nil, "and it comes back, still offering the same item, once the fight is over")
    room.destroy.__scripts.OnClick(room.destroy)
    check(#DELETED == 1, "with a fresh pause before a press counts")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("PLAYER_REGEN_DISABLED")
    local said = #PRINTED
    SlashCmdList.JUNKMATE("room")
    check(not room:IsShown() and PRINTED[#PRINTED]:find("once the fight is over", 1, true) ~= nil, "bags full in a fight: it waits, and says so")
    Fire("PLAYER_REGEN_ENABLED")
    check(room:IsShown(), "then offers after the fight")
    room:Hide(); room.__scripts.OnHide(room)

    -- A quest item in a fight: offered at once, no restacking first.
    BAGS[0][15] = Item(2589, 3); BAGS[0][14] = Item(2589, 4)
    ITEMS[9050] = { name = "Gnoll Collar", q = 1, price = 0, class = 12, sub = 0 }
    LOOTS = { { link = "item:9050", name = "Gnoll Collar", q = 1 } }
    Fire("PLAYER_REGEN_DISABLED")
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(room:IsShown() and not ns.Restacking() and room.title:GetText():find("quest item", 1, true),
        "a quest item that will not fit, mid-fight: the window shows at once, without restacking first")
    check(room.why:GetText():find("item:9050", 1, true) ~= nil, "offering room for the quest item")
    local deleted = #DELETED
    NOW = NOW + 1
    JunkMate_DestroyOffered()
    check(#DELETED == deleted + 1 and ns.RoomWaiting(), "the key binding destroys the offered item, even in a fight")
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(LOOTED[#LOOTED] == 1, "and the quest item is looted")
    Fire("LOOT_CLOSED")
    BAGS[0][16] = Item(9001)
    BAGS[0][14] = Item(9002); BAGS[0][15] = Item(9022)
    Fire("PLAYER_REGEN_ENABLED")
    LOOTS = { { link = "item:9050", name = "Gnoll Collar", q = 1 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    local looted = #LOOTED
    check(not room:IsShown() and ns.Restacking(), "(a restack was already under way)")
    RunTickers()
    RunAfters()
    check(not room:IsShown() and LOOTED[#LOOTED] == 1 and #LOOTED == looted + 1,
        "loot that will not fit while the bags are being restacked is looted once that has made room")
    for i = 1, 16 do if not BAGS[0][i] then BAGS[0][i] = Item(9022) end end
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(room:IsShown(), "(a quest-item offer, out of a fight)")
    Fire("PLAYER_REGEN_DISABLED")
    check(room:IsShown(), "a quest-item offer already open stays open when a fight starts")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("PLAYER_REGEN_ENABLED")
    Fire("LOOT_CLOSED")
    LOOTS = {}

    -- Controller buttons while it is open.
    local bound = {}
    SetOverrideBinding = function(_, _, key, command) bound[key] = command end
    ClearOverrideBindings = function(owner) if owner == room then bound = {} end end
    HandsOff(0.1)   -- the closed window's wait is dropped
    room:Show(); room.__scripts.OnShow(room)
    check(next(bound) == nil, "opening by itself, the offer takes no button at once")
    local savedPad, held = C_GamePad, { false, true }
    C_GamePad = { GetDeviceMappedState = function() return { buttons = held } end, ButtonIndexToBinding = function(i) return ({ [0] = "PAD1", "PAD4", "PADLSTICKUP" })[i] end }
    HandsOff(2)
    check(next(bound) == nil and ns.DPad.HeldButtons() == "PAD4", "nor while you hold one, so a press meant for something else can't destroy")
    held = { false, false, true }
    HandsOff(0.3)
    check(next(bound) == nil, "nor just after")
    HandsOff(0.4)
    C_GamePad = savedPad
    check(bound.PADDUP == "CLICK JunkMateRoomGreys:LeftButton", "D-pad up destroys all the grays")
    check(bound.PAD4 == "CLICK JunkMateRoomDestroy:LeftButton" and bound.PADRSHOULDER == "CLICK JunkMateRoomNext:LeftButton"
        and bound.PADLSHOULDER == "CLICK JunkMateRoomKeep:LeftButton" and bound.PAD2 ~= nil and bound.PAD1 == nil and bound.PAD3 == nil,
        "Y destroys, RB skips, LB keeps and B closes; A and X are left to the loot window")
    -- Bindings kept per window here: every window clears only its own.
    local byOwner = {}
    SetOverrideBinding = function(owner, _, key, command) byOwner[owner] = byOwner[owner] or {}; byOwner[owner][key] = command end
    ClearOverrideBindings = function(owner) byOwner[owner] = nil end
    Fire("LOOT_OPENED")
    check(byOwner[room] and byOwner[room].PAD2 ~= nil and byOwner[room].PAD4 ~= nil, "the room offer keeps its buttons while the loot window is open")
    Fire("LOOT_CLOSED")
    SetOverrideBinding = function(_, _, key, command) bound[key] = command end
    ClearOverrideBindings = function(owner) if owner == room then bound = {} end end
    -- The whole screen hidden (a film, Alt+Z): "open", but nothing to see.
    room.IsVisible = function() return false end
    room.__scripts.OnHide(room)
    check(room:IsShown() and next(bound) == nil, "hidden with the whole screen, it holds no button")
    Fire("LOOT_CLOSED")
    check(next(bound) == nil, "and takes none back while it can't be seen")
    room.IsVisible = nil
    room.__scripts.OnShow(room); HandsOff(1)
    check(bound.PAD4 ~= nil, "back on screen, it has them again")
    room:Hide(); room.__scripts.OnHide(room)
    check(next(bound) == nil, "and they go back once it closes")
    ns.db.makeRoom = false
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(not room:IsShown(), "with the option off, nothing is offered")
    ns.db.makeRoom = true
end

-- At the bank (Bank.lua).
do
    ITEMS[2592] = { name = "Wool Cloth", q = 1, stack = 20, price = 33, class = 7, sub = 0 }
    local tickers = {}
    C_Timer.NewTicker = function(_, fn)
        local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
        tickers[#tickers + 1] = t
        return t
    end
    local function RunTickers(limit)
        local index = 1
        while tickers[index] do
            local t = tickers[index]
            for _ = 1, limit or 100 do if t.cancelled then break end; t.fn(t) end
            index = index + 1
        end
        tickers = {}
    end
    local function RunAfters()
        local timers = AFTERS; AFTERS = {}
        for _, fn in ipairs(timers) do fn() end
    end
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function Bag(list, size)
        local bag = {}
        for i = 1, size do bag[i] = list[i] or false end
        return bag
    end
    local function Said() return PRINTED[#PRINTED] or "" end
    local function Setup()
        BAGS[-1] = Bag({ Item(2589, 15), Item(2589, 6), Item(2592, 20), Item(9010, 5) }, 24)
        for bag = 5, 11 do BAGS[bag] = {} end
        BAGS[0] = Bag({ Item(2589, 7), Item(2592, 4), Item(9010, 10), Item(2589, 3) }, 16)
        for bag = 1, 4 do BAGS[bag] = {} end
    end

    Setup()
    local ids = ns.BankContainers()
    check(ids[1] == -1 and ids[2] == 5 and #ids == 8, "the bank and its bags are found, never the player's own bags")
    check(ns.db.bankTidy, "tidying the bank starts on")
    Fire("BANKFRAME_OPENED")
    RunAfters()
    RunTickers()
    check(BAGS[-1][1].stackCount == 20 and BAGS[-1][2].stackCount == 11, "the bank's partial stacks are put together, then topped up from the bags")
    check(BAGS[0][1] == false and BAGS[0][4] == false, "the linen in the bags went into the bank's stack, freeing two bag slots")
    check(BAGS[0][2].stackCount == 4 and BAGS[-1][3].stackCount == 20, "wool stays in the bags: the bank's wool stack is already full")
    check(BAGS[0][3].stackCount == 10 and BAGS[-1][4].stackCount == 5, "food is never taken from the bags, only crafting materials")
    check(Said():find("At the bank: put partial bank stacks together; moved 10 items from your bags onto bank stacks (2 bag slots freed).", 1, true) ~= nil,
        "and it says what it did: " .. Said())
    SlashCmdList.JUNKMATE("bank")
    RunTickers()
    check(Said():find("already neat", 1, true) ~= nil, "/junkmate bank with nothing to do says so")
    Fire("BANKFRAME_CLOSED")
    SlashCmdList.JUNKMATE("bank")
    check(Said() == "|cffd9a066JunkMate|r: Open your bank first.", "and with the bank closed, asks for it to be opened")

    Setup()
    SHIFT = true
    Fire("BANKFRAME_OPENED")
    RunAfters()
    check(#tickers == 0 and BAGS[-1][1].stackCount == 15, "holding Shift at the bank leaves it alone")
    SHIFT = false
    Fire("BANKFRAME_CLOSED")

    -- The skip key, for a controller: the next bank visit is left alone too.
    Setup()
    JunkMate_SkipNext()
    Fire("BANKFRAME_OPENED")
    check(Said():find("Skipped this bank visit, as you asked", 1, true), "the skip key leaves the bank alone, and says so: " .. Said())
    RunAfters()
    RunTickers()
    check(#tickers == 0 and BAGS[-1][1].stackCount == 15 and not ns.skipNext, "nothing is moved, and the skip is used up")
    Fire("BANKFRAME_CLOSED")

    ns.db.bankTidy = false
    Fire("BANKFRAME_OPENED")
    RunAfters()
    check(#tickers == 0, "with the option off, the bank is left alone")
    ns.db.bankTidy = true
    Fire("BANKFRAME_CLOSED")

    Fire("BANKFRAME_OPENED")
    RunAfters()
    tickers[1].fn(tickers[1]); tickers[1].fn(tickers[1])
    Fire("BANKFRAME_CLOSED")
    RunTickers()
    check(Said():find("closed before JunkMate was done", 1, true) ~= nil and BAGS[0][1] ~= false, "closing the bank stops it part way, and it says so")
    BAGS[-1] = {}
    for bag = 5, 11 do BAGS[bag] = nil end
end

-- Audit fixes.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function RunAfters()
        local timers = AFTERS; AFTERS = {}
        for _, fn in ipairs(timers) do fn() end
    end
    local room = JunkMateRoom
    for bag = 1, 4 do BAGS[bag] = {} end
    -- A stack that grew after it was offered is not destroyed.
    local list = {}
    for i = 1, 14 do list[i] = Item(9020) end
    list[15] = Item(9011, 4)   -- better food, so the jerky is outgrown
    list[16] = Item(9010, 3)
    BAGS[0] = list
    LOOTS = {}
    Fire("PLAYER_REGEN_ENABLED")
    SlashCmdList.JUNKMATE("room")
    check(room:IsShown() and room.what:GetText():find("x3", 1, true), "(jerky x3 on offer)")
    BAGS[0][16].stackCount = 8
    NOW = NOW + 2
    local deleted = #DELETED
    room.destroy.__scripts.OnClick(room.destroy)
    check(#DELETED == deleted and room.what:GetText():find("x8", 1, true), "a stack that grew after it was offered is offered again at its new size, not destroyed")
    room:Hide(); room.__scripts.OnHide(room)

    -- Loot that fails with room in the bags is tried once, not forever.
    BAGS[0][16] = false
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
    local looted = #LOOTED
    for _ = 1, 3 do
        Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
        RunAfters()
    end
    check(#LOOTED == looted + 1, "with room in the bags, a failed loot is tried again once, not over and over")
    Fire("LOOT_CLOSED")
    room:Hide(); room.__scripts.OnHide(room)
    LOOTS = {}

    -- Selling one by one checks each slot again before selling.
    local sellAll = C_MerchantFrame.SellAllJunkItems
    C_MerchantFrame.SellAllJunkItems = nil
    BAGS[0] = { { quality = 0 }, { quality = 0 } }
    USED = {}
    local made
    C_Timer.NewTicker = function(_, fn) made = fn end
    Fire("MERCHANT_SHOW")
    BAGS[0][2] = { quality = 3 }
    local fake = { Cancel = function(self) self.cancelled = true end }
    for _ = 1, 4 do if not fake.cancelled then made(fake) end end
    check(table.concat(USED, " ") == "0:1", "an item swapped in while selling is not sold")
    Fire("MERCHANT_CLOSED")
    C_MerchantFrame.SellAllJunkItems = sellAll

    -- The bank's bags on a client whose names for them are different.
    Enum.BagIndex = { Backpack = 0, Bank = -1, ReagentBag = 5 }
    local ids = ns.BankContainers()
    local seen = {}
    for _, id in ipairs(ids) do seen[id] = true end
    check(seen[-1] and seen[6] and not seen[5] and not seen[0], "bank bags found by number when not by name, never the reagent bag")
    Enum.BagIndex = nil
end

-- Protecting kept gear, selling extras at a vendor, and the tooltip line.
do
    ITEMS[9070] = { name = "Green Gloves", q = 2, ilvl = 8, loc = "INVTYPE_HAND", price = 40, class = 4, sub = 1 }
    ITEMS[9071] = { name = "Riding Gloves", q = 2, ilvl = 5, loc = "INVTYPE_HAND", price = 30, class = 4, sub = 1 }
    ITEMS[9072] = { name = "Fire Mitts", q = 1, ilvl = 5, loc = "INVTYPE_HAND", price = 9, class = 4, sub = 1 }
    ITEMS[9073] = { name = "Fishing Mitts", q = 1, ilvl = 6, loc = "INVTYPE_HAND", price = 7, class = 4, sub = 1 }
    local TIPS = { [9071] = "Equip: Increases mount speed by 4%.", [9014] = "Use: If you spend at least 10 seconds eating you will become well fed." }
    C_TooltipInfo.GetBagItem = function(bag, slot)
        local item = BAGS[bag][slot]
        local tip = item and TIPS[item.itemID]
        return { lines = tip and { { leftText = tip } } or {} }
    end
    C_Item.GetItemStats = function(link)
        if tostring(link):find("item:9072", 1, true) then return { ITEM_MOD_FIRE_RESISTANCE_SHORT = 10, RESISTANCE0_NAME = 20 } end
        -- Plain armor comes as "resistance 0": not a resistance.
        return { RESISTANCE0_NAME = 20 }
    end
    C_EquipmentSet = { GetEquipmentSetIDs = function() return { 1 } end, GetItemIDs = function() return { [10] = 9073 } end }
    local function Item(id, count, bound)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1,
            isBound = bound ~= false }
    end
    for bag = 1, 4 do BAGS[bag] = {} end
    BAGS[0] = { Item(9010, 3), Item(9011, 4), Item(9021), Item(9022), Item(9070, 1, false), Item(9071), Item(9072), Item(9073) }
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()

    local names = {}
    for _, item in ipairs(ns.RoomCandidates()) do names[#names + 1] = item.name end
    check(table.concat(names, ",") == "Tough Jerky,Cloth Gloves,Mail Chest", "never offered: equipment-set gear, special effects, resistances, bind-on-equip greens (plain armor, which the game calls resistance 0, still is): " .. table.concat(names, ","))
    local reasons = ns.Survey(true).bySlot
    check(reasons["0:5"].reason:find("bind on equip", 1, true) and reasons["0:6"].reason == "it has a special effect"
        and reasons["0:7"].reason:find("resistance", 1, true) and reasons["0:8"].reason == "in an equipment set",
        "each kept for its own reason")

    -- 0.51.3: crafting materials, greys included, are never sold as junk;
    -- other greys still are.
    do
        ITEMS[9074] = { name = "Ruined Leather Scraps", q = 0, ilvl = 5, price = 7, class = 7, sub = 6 }
        ITEMS[9075] = { name = "Cracked Bill", q = 0, ilvl = 5, price = 28, class = 15, sub = 0 }
        local gathers, who = ns.GathersIt, ns.WhoNeeds
        local skinner, users, before = true, {}, BAGS[0]
        ns.GathersIt = function(facts) return skinner and facts.subclassID == 6 end
        ns.WhoNeeds = function() return users end
        BAGS[0] = { Item(9074, 2), Item(9075) }
        local function Seen() return ns.Survey(true).bySlot end
        check(Seen()["0:1"].tier == nil and Seen()["0:1"].reason == "a crafting material", "a skinner keeps the Ruined Leather Scraps they skin")
        check(Seen()["0:2"].tier == 1, "other grays are still sold")
        skinner = false
        check(Seen()["0:1"].tier == nil, "gray crafting materials are never sold as junk, even when nobody gathers or uses them")
        ns.GathersIt, ns.WhoNeeds = gathers, who
        BAGS[0] = before
    end

    -- 0.54.0: each random ending has its own price.
    do
        local MAGIC = "|cnIQ2:|Hitem:3193::::::::20:1491:::1:12918::::::|h[Oak Mallet of Magic]|h|r"
        local MAGIC2 = "|cnIQ2:|Hitem:3193::::::::10:1490::1:1:12918:1:28:5250:::::|h[Oak Mallet of Magic]|h|r"
        local BEAR = "|cnIQ2:|Hitem:3193::::::::10:1490:::1:12722::::::|h[Oak Mallet of the Bear]|h|r"
    check(ns.VersionKey(3193, MAGIC) == "3193:12918" and ns.VersionKey(3193, MAGIC2) == "3193:12918" and ns.VersionKey(3193, BEAR) == "3193:12722",
        "endings: told apart by the link's bonus number, whoever looks and wherever it dropped")
    check(ns.VersionKey(3193, "|Hitem:3193::::::::20:1491:::::::::|h[Oak Mallet]|h") == nil and ns.VersionKey(1, MAGIC) == nil
        and ns.VersionKey(3193, nil) == nil and ns.VersionKey(5, "|Hitem:5::::::::20:1491:::1:3524::::::|h[Sageblade]|h") == nil,
        "endings: none on plain things or named gear")
        local store, now, api, auctionator = ns.AuctionStore(), time(), C_AuctionHouse, ns.AuctionatorLoaded
        local auctionTip = ns.db.auctionTooltip
        ns.db.auctionTooltip = true
        ns.AuctionatorLoaded = function() return false end
        store.prices[3193], store.seen[3193] = 2080, now
        check(ns.AuctionPrice(3193, MAGIC) == nil and select(4, ns.AuctionPrice(3193, MAGIC)) == 2080, "endings: another's price isn't this one's")
        local label, value = ns.AuctionLines(3193, 1, MAGIC)
        check(label:find("other versions, today", 1, true) and value:find("^from "), "endings: the tooltip says whose price it is: " .. label .. " " .. value)
        check(ns.BestUse(3193, false, nil, MAGIC) == nil and ns.WorthMoreElsewhere(3193, false, 1, MAGIC) == nil, "endings: and nothing is decided by it")
        local sell = ns.SellPrice
        ns.SellPrice = function() return 612 end
        check(ns.BestUse(3193, false, 226, MAGIC) == nil, "endings: a vendor isn't called best then")
        check(ns.BestUse(3193, true, 226, MAGIC) == "Best: sell to a vendor", "endings: but is for a soulbound one, which can't be auctioned")
        ns.SellPrice = sell
        -- The full read: a green's link says which it is; whites aren't asked.
        local listings, askedLinks = { { 1, 2080, 2, BEAR }, { 1, 4078, 2, MAGIC }, { 1, 4500, 2, MAGIC2 }, { 1, 3000, 2, nil }, { 1, 9, 1, BEAR } }, 0
        C_AuctionHouse = { ReplicateItems = function() end, GetNumReplicateItems = function() return #listings end,
            GetReplicateItemInfo = function(i) local l = listings[i + 1]
                return "n", 1, l[1], l[3], true, 1, "", 0, 0, l[2], 0, false, nil, nil, nil, 0, l[3] == 1 and 42 or 3193, true end,
            GetReplicateItemLink = function(i) askedLinks = askedLinks + 1; return listings[i + 1][4] end,
            GetNumItemSearchResults = function() return 2 end,
            GetItemSearchResultInfo = function(_, i) return i == 1 and { itemLink = BEAR, buyoutAmount = 1900 } or { itemLink = MAGIC, buyoutAmount = 3900 } end }
        store.lastScan = nil
        local open = ns.AuctionOpen
        ns.AuctionOpen = function() return true end
        check(ns.ScanAuctions(true, true), "endings: a full read starts")
        local waiting, realAfter = {}, C_Timer.After
        C_Timer.After = function(_, fn) waiting[#waiting + 1] = fn end
        Fire("REPLICATE_ITEM_LIST_UPDATE")
        while #waiting > 0 do table.remove(waiting, 1)() end
        C_Timer.After = realAfter
        check(ns.AuctionPrice(3193, MAGIC) == 4078 and ns.AuctionPrice(3193, BEAR) == 2080 and ns.AuctionPrice(3193) == 2080,
            "endings: the full read keeps each one's lowest, and the lowest of all")
        check(askedLinks == 4 and store.gearLinks.read == 3 and store.gearLinks.missing == 1, "endings: only greens and better are asked, and what the game didn't say is counted")
        local each = ns.MarketWorth(3193, false, MAGIC)
        check(math.floor(each) == 3874, "endings: its worth is its own price")
        local looked = ns.Survey(true)
        check(ns.Survey() == looked, "endings: its verdicts on the bags are kept")
        Fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 3193 })
        local again = ns.Survey()
        check(again ~= looked, "endings: until a price changes, so the reason never contradicts the price above it")
        Fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 3193 })
        check(ns.Survey() == again, "endings: the same prices again change nothing")
        check(ns.AuctionPrice(3193, MAGIC) == 3900 and ns.AuctionPrice(3193, BEAR) == 1900, "endings: looking at the listings updates each")
        store.seen["3193:12918"] = now - 91 * 86400
        ns.PruneAuctionStore(now)
        check(store.prices["3193:12918"] == nil and store.prices["3193:12722"] == 1900, "endings: old ones are let go like the rest")
        for _, key in ipairs({ 3193, 42, "3193:12722" }) do store.prices[key], store.seen[key] = nil, nil end
        C_AuctionHouse, ns.AuctionOpen, ns.AuctionatorLoaded, ns.db.auctionTooltip = api, open, auctionator, auctionTip
    end

    -- 0.26.0: every reason carries its numbers, one rule for "clearly more",
    -- and nothing clearly worth more elsewhere is sold or offered.
    do
        local store, now = ns.AuctionStore(), time()
        check(ns.ClearlyMore(125, 100) == false and ns.ClearlyMore(200, 100) and not ns.ClearlyMore(130, 100)
            and ns.ClearlyMore(150, 100), "clearly more: a quarter as much again and at least 50c more")
        store.prices[9070], store.seen[9070] = 2000, now
        check(ns.Survey(true).bySlot["0:5"].reason == "bind on equip: about 19s at the auction house; a vendor pays 40c",
            "a bind-on-equip green with a price says both: " .. ns.Survey(true).bySlot["0:5"].reason)
        store.prices[9070] = 30
        check(ns.Survey(true).bySlot["0:5"].reason == "bind on equip: JunkMate never sells these, though a vendor pays more right now",
            "and says so when a vendor pays more")
        store.prices[9070], store.seen[9070] = nil, nil
        check(ns.Survey(true).bySlot["0:5"].reason == "bind on equip: it may fetch more at the auction house", "and only 'may' without a price")
        -- Plain gear that's no upgrade, not yet bound: kept when the auction house clearly pays more.
        BAGS[0][4] = Item(9022, 1, false)
        store.prices[9022], store.seen[9022] = 500, now
        local item = ns.Survey(true).bySlot["0:4"]
        check(not item.tier and item.reason == "worth more at the auction house (about 4s 75c; a vendor pays 10c)",
            "gear clearly worth more at the auction house is neither sold nor offered: " .. tostring(item.reason))
        local best, worth = ns.BestUse(9022, false, nil)
        check(best == "Best: sell at the auction house  |cff999999(after its 5% cut)|r" and worth == 475, "and the Best line agrees, with the worth")
        store.prices[9022] = 12
        item = ns.Survey(true).bySlot["0:4"]
        check(item.tier and ns.BestUse(9022, false, nil) == nil, "a few copper more isn't 'clearly more': offered as before, and no Best line")
        store.prices[9022], store.seen[9022] = 500, now - 40 * 86400
        item = ns.Survey(true).bySlot["0:4"]
        check(item.tier and ns.BestUse(9022, false, nil) == nil, "a price over 30 days old is shown but never acted on")
        store.prices[9022], store.seen[9022] = nil, nil
        BAGS[0][4] = Item(9022)

        -- 0.51.3: a grey is sold even when the auction house pays more, so
        -- the game's sell-all sells every grey.
        local saved0, saved1 = BAGS[0], BAGS[1]
        BAGS[0], BAGS[1] = {}, { Item(9001, 1, false), Item(9002, 1, false) }
        store.prices[9002], store.seen[9002] = 1000, now store.prices[9001], store.seen[9001] = nil, nil   -- (an earlier test priced it)
        local survey = ns.Survey(true)
        check(survey.bySlot["1:2"].tier == 1 and survey.bySlot["1:1"].tier == 1,
            "a gray worth more at the auction house is junk too")
        local calls, made = SELL_CALLS, {}
        local realTicker = C_Timer.NewTicker
        C_Timer.NewTicker = function(_, fn) made[#made + 1] = fn; return { Cancel = function() end } end
        USED, JUNK = {}, 2
        Fire("MERCHANT_SHOW")
        for _, fn in ipairs(made) do for _ = 1, 4 do fn({ Cancel = function() end }) end end
        Fire("MERCHANT_CLOSED")
        C_Timer.NewTicker = realTicker
        check(SELL_CALLS == calls + 1, "every gray goes with the game's sell-all")
        -- The keep list protects greys too.
        store.prices[9002], store.seen[9002] = nil, nil
        ns.db.keep[9002] = true
        made, USED, calls = {}, {}, SELL_CALLS
        C_Timer.NewTicker = function(_, fn) made[#made + 1] = fn; return { Cancel = function() end } end
        Fire("MERCHANT_SHOW")
        for _, fn in ipairs(made) do for _ = 1, 4 do fn({ Cancel = function() end }) end end
        Fire("MERCHANT_CLOSED")
        C_Timer.NewTicker = realTicker
        check(SELL_CALLS == calls and table.concat(USED, " ") == "1:1", "a gray on the keep list isn't sold either")
        ns.db.keep[9002] = nil
        BAGS[0], BAGS[1] = saved0, saved1
        JUNK = 0
        Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    end

    -- The tooltip line.
    local owner = { GetBagID = function() return 0 end, GetID = function() return 1 end }
    local said = {}
    rawset(GameTooltip, "GetOwner", function() return owner end)
    rawset(GameTooltip, "AddLine", function(_, text) said[#said + 1] = text end)
    local function Why(slot, id)
        said = {}
        owner.GetID = function() return slot end
        ns.AddWhyLine(GameTooltip, { id = id })
        return said[1] or ""
    end
    check(Why(1, 9010) == "JunkMate: sold at vendors; 1st to go if your bags fill (outgrown food or drink)", "outgrown food says it is sold and goes first: " .. Why(1, 9010))
    check(Why(4, 9022) == "JunkMate: 2nd to go if your bags fill (gear that's no upgrade)", "wearable gear that's no upgrade is not sold, only offered: " .. Why(4, 9022))
    check(Why(3, 9021) == "JunkMate: sold at vendors; 3rd to go if your bags fill (gear you can't use)", "gear this class can't use is sold: " .. Why(3, 9021))
    check(Why(2, 9011) == "JunkMate won't sell this: your best food or drink for your level", "kept items say why: " .. Why(2, 9011))
    check(Why(6, 9071) == "JunkMate won't sell this: it has a special effect", "Riding Gloves are kept for their effect")
    check(Why(6, 9999) == "", "nothing is said if the item there is not the one on the tooltip")
    owner.GetBagID = function() return 7 end
    check(Why(1, 9010) == "", "nor for anything that is not in the bags")
    -- In the bank: said only when a quest still needs it.
    local savedLog, savedName = C_QuestLog, C_Item.GetItemNameByID
    C_QuestLog = {
        GetNumQuestLogEntries = function() return 1 end,
        GetInfo = function() return { questID = 40 } end,
        GetQuestObjectives = function() return { { text = "3/3 Goretusk Snout", type = "item", finished = true } } end,
    }
    ns.RefreshQuestNeeds()
    C_Item.GetItemNameByID = function(id) return id == 9010 and "Goretusk Snout" or "Something Else" end
    owner.GetBagID = function() return -1 end
    check(Why(1, 9010) == "JunkMate: a quest still needs this. Take it out of the bank.", "a quest item in the bank says to take it out: " .. Why(1, 9010))
    check(Why(1, 9011) == "", "anything else in the bank says nothing")
    check(ns.IsBankBag(-1) and ns.IsBankBag(6) and not ns.IsBankBag(0) and not ns.IsBankBag(4), "bank containers are told from bags")
    C_QuestLog, C_Item.GetItemNameByID = savedLog, savedName
    ns.RefreshQuestNeeds()
    owner.GetBagID = function() return 7 end
    -- A bag addon's button: no bag number on it, but the tooltip's item GUID says where it is.
    local bagAddonButton = {}
    rawset(GameTooltip, "GetOwner", function() return bagAddonButton end)
    C_Item.GetItemLocation = function(guid)
        if guid == "Item-0-3" then
            return { IsBagAndSlot = function() return true end, GetBagAndSlot = function() return 0, 3 end }
        end
    end
    said = {}
    ns.AddWhyLine(GameTooltip, { id = 9021, guid = "Item-0-3" })
    check(said[1] == "JunkMate: sold at vendors; 3rd to go if your bags fill (gear you can't use)",
        "in a bag addon's window the line still shows, found through the item itself: " .. tostring(said[1]))
    rawset(GameTooltip, "GetOwner", function() return owner end)
    owner.GetBagID = function() return 0 end
    ns.db.whyTooltip = false
    check(Why(1, 9010) == "", "and nothing with the option off")
    ns.db.whyTooltip = true

    -- Selling extras at a vendor.
    local ticks = {}
    C_Timer.NewTicker = function(_, fn)
        local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
        ticks[#ticks + 1] = t
        return t
    end
    USED = {}
    Fire("MERCHANT_SHOW")
    local timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    check(#ticks == 1, "a vendor visit sells the extras after the junk")
    for _ = 1, 10 do if not ticks[1].cancelled then ticks[1].fn(ticks[1]) end end
    check(table.concat(USED, " ") == "0:1 0:3", "outgrown food and gear this class can't use are sold, nothing else: " .. table.concat(USED, " "))
    check(PRINTED[#PRINTED]:find("Sold outgrown or unusable: Tough Jerky x3, Mail Chest (1s 26c).", 1, true) ~= nil, "and it says so: " .. PRINTED[#PRINTED])
    Fire("MERCHANT_CLOSED")

    ns.db.sellExtras = false
    ticks, USED = {}, {}
    Fire("MERCHANT_SHOW")
    timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    check(#ticks == 0, "with the option off, only junk is sold")
    Fire("MERCHANT_CLOSED")
    ns.db.sellExtras = true

    local many = {}
    for i = 1, 16 do many[i] = Item(9021) end
    BAGS[0] = many
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    ticks, USED = {}, {}
    Fire("MERCHANT_SHOW")
    timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    for _ = 1, 30 do if not ticks[1].cancelled then ticks[1].fn(ticks[1]) end end
    check(#USED == 16, "everything goes in one visit, not just 12: " .. #USED)
    check(PRINTED[#PRINTED]:find("The last 12 are on the vendor's Buyback tab.", 1, true) ~= nil, "and it says only the last 12 can be bought back")
    Fire("MERCHANT_CLOSED")

    -- 0.51.0 sold unused crafting materials at vendors; since 0.51.3
    -- crafting materials are never sold as junk.
    local needText, fresh, more = ns.NeedText, ns.FreshAuctionPrice, ns.WorthMoreElsewhere
    ns.NeedText = function() return "nobody uses it", nil, false, false end
    ns.FreshAuctionPrice = function() return 1 end
    ns.WorthMoreElsewhere = function() return nil end
    local cloth = { tier = nil, reason = "a crafting material", count = 5, value = 50, quality = 1,
        facts = { price = 10, quality = 1, name = "Wool Cloth" }, itemID = 2592 }
    check(ns.IsUnusedMaterialSale(cloth) == false, "0.51.3: an unused crafting material is never sold to a vendor")
    ns.NeedText = function() return "Berta uses it", { me = false, mailable = true }, false, false end
    check(ns.IsUnusedMaterialSale(cloth) == false, "but not one an alt uses")
    ns.NeedText = function() return "nobody uses it", nil, false, false end
    check(ns.IsUnusedMaterialSale({ tier = 1, reason = "a gray item", facts = cloth.facts, value = 5 }) == false, "grays go the game's way, not this one")
    -- 0.51.1: a skinner's own leather is never sold as unused.
    local gathers = ns.GathersIt
    local leather = { reason = "a crafting material", count = 19, value = 190, quality = 1,
        facts = { price = 10, quality = 1, name = "Light Leather", classID = 7, subclassID = 6 }, itemID = 2318 }
    ns.GathersIt = function(facts) return facts.subclassID == 6 end
    check(ns.IsUnusedMaterialSale(leather) == false, "a skinner's leather isn't sold, even when no crafter uses it")
    check(ns.IsUnusedMaterialSale(cloth) == false, "and nor are other unused materials")
    ns.GathersIt = gathers
    local myChar, allChars = ns.MyCharacter, ns.AllCharacters
    ns.MyCharacter = function() return "Forever-Berta" end
    ns.AllCharacters = function() return { { key = "Forever-Berta", professions = { { name = "Skinning", level = 56 }, { name = "First Aid", level = 30 } } },
        { key = "Forever-Other", professions = { { name = "Herbalism", level = 10 } } } } end
    check(ns.GathersIt(leather.facts) == true, "a character with Skinning gathers leather")
    check(ns.GathersIt({ classID = 7, subclassID = 9 }) == false, "but not herbs an alt gathers")
    check(ns.GathersIt(cloth.facts) == false, "and cloth isn't gathered by a profession")
    ns.MyCharacter, ns.AllCharacters = myChar, allChars
    ns.FreshAuctionPrice = function() return nil end
    check(ns.IsUnusedMaterialSale(cloth) == false, "and not without an auction price to compare")
    ns.NeedText, ns.FreshAuctionPrice, ns.WorthMoreElsewhere = needText, fresh, more
    C_EquipmentSet = nil
end

-- Two items on a corpse, bags full: after room is made for the first, the
-- second gets its own offer.
do
    ITEMS[9042] = { name = "Broken Boar Tusk", q = 0, price = 6, class = 15, sub = 0 }
    ITEMS[9043] = { name = "Chunk of Boar Meat", q = 1, stack = 20, price = 4, class = 7, sub = 8 }
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function RunAfters()
        for _ = 1, 5 do
            local timers = AFTERS; AFTERS = {}
            for _, fn in ipairs(timers) do fn() end
        end
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")
    local list = {}
    for i = 1, 13 do list[i] = Item(9020) end
    list[14], list[15], list[16] = Item(9001), Item(9001), Item(9022)
    BAGS[0] = list
    for bag = 1, 4 do BAGS[bag] = {} end
    LOOTS = { { link = "item:9043", name = "Chunk of Boar Meat", q = 1 }, { link = "item:9042", name = "Broken Boar Tusk", q = 0 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(room:IsShown() and room.why:GetText():find("item:9043", 1, true), "(an offer for the boar meat first)")
    NOW = NOW + 2
    room.destroy.__scripts.OnClick(room.destroy)
    check(room:IsShown() and ns.RoomWaiting(), "(the offer waits while the meat is looted)")
    BAGS[0][14] = Item(9043)   -- the meat arrives in the freed slot
    local looted = #LOOTED
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    RunAfters()
    check(room.why:GetText() == "To make room for item:9042 (worth 6c).", "the offer says what the loot is worth: " .. tostring(room.why:GetText()))
    check(LOOTED[looted + 1] == 1 and room:IsShown() and room.why:GetText():find("item:9042", 1, true),
        "after the meat is looted, the tusk left on the corpse gets its own offer: " .. tostring(room.why:GetText()))
    room:Hide(); room.__scripts.OnHide(room)
    -- With nothing cheaper than the tusk left, it says so instead.
    BAGS[0][15] = Item(9022)
    LOOTS[1].link, LOOTS[1].name = nil, nil
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(not room:IsShown() and PRINTED[#PRINTED]:find("item:9042 is worth less than", 1, true), "a tusk worth less than anything on offer is left, and chat says so")
    Fire("LOOT_CLOSED")
    LOOTS = {}
end

-- A quest reward that will not fit.
do
    ITEMS[9080] = { name = "Goretusk Liver Pie", q = 1, min = 5, stack = 20, price = 25, class = 0, sub = 5 }
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function RunAfters()
        for _ = 1, 5 do
            local timers = AFTERS; AFTERS = {}
            for _, fn in ipairs(timers) do fn() end
        end
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    local function FullBags()
        local list = {}
        for i = 1, 13 do list[i] = Item(9020) end
        list[14], list[15], list[16] = Item(9001), Item(9001), Item(9022)
        BAGS[0] = list
        for bag = 1, 4 do BAGS[bag] = {} end
    end
    REWARDS, CHOICES, HANDED = { "item:9080" }, 0, {}
    GetNumQuestRewards = function() return #REWARDS end
    GetNumQuestChoices = function() return CHOICES end
    GetQuestItemInfo = function() return "Goretusk Liver Pie", "icon", 5 end
    GetQuestItemLink = function(_, index) return REWARDS[index] end
    GetTitleText = function() return "Goretusk Liver Pie" end
    GetQuestReward = function(choice) HANDED[#HANDED + 1] = choice end

    -- The reward window opens with full bags: offered at once.
    FullBags()
    Fire("QUEST_COMPLETE")
    check(room:IsShown() and room.title:GetText():find("quest reward", 1, true)
        and room.why:GetText():find("To make room for the reward from Goretusk Liver Pie.", 1, true)
        and room.why:GetText():find("Or clear your bags at a vendor first and come back.", 1, true), "full bags at a quest's reward window: room is offered at once: " .. tostring(room.why:GetText()))
    NOW = NOW + 2
    room.destroy.__scripts.OnClick(room.destroy)
    room.__scripts.OnHide(room)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    RunAfters()
    check(#HANDED == 1 and HANDED[1] == 0, "once there's room, the quest is handed in")
    Fire("QUEST_FINISHED")

    -- The hand-in failed and the window closed (as the game does).
    FullBags()
    Fire("QUEST_COMPLETE")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("QUEST_FINISHED")
    Fire("CHAT_MSG_SYSTEM", "Goretusk Liver Pie failed: Inventory is full.")
    Fire("CHAT_MSG_SYSTEM", "Goretusk Liver Pie failed: Inventory is full.")
    RunAfters()
    check(room:IsShown() and room.why:GetText():find("Goretusk Liver Pie", 1, true), "'<quest> failed: Inventory is full.' brings up the offer")
    NOW = NOW + 2
    room.destroy.__scripts.OnClick(room.destroy)
    room.__scripts.OnHide(room)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    RunAfters()
    check(#HANDED == 1 and PRINTED[#PRINTED]:find("talk to the quest giver again", 1, true), "with the quest window gone, it says to talk to the quest giver again: " .. PRINTED[#PRINTED])

    -- A reward that stacks onto one carried needs no room.
    FullBags()
    BAGS[0][16] = Item(9080, 3)
    Fire("QUEST_COMPLETE")
    check(not room:IsShown(), "a reward that stacks onto one you carry needs no room")
    Fire("QUEST_FINISHED")

    -- A choice of rewards: room is made, but the choice is yours.
    FullBags()
    REWARDS, CHOICES = {}, 3
    Fire("QUEST_COMPLETE")
    NOW = NOW + 2
    room.destroy.__scripts.OnClick(room.destroy)
    room.__scripts.OnHide(room)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    RunAfters()
    check(#HANDED == 1 and PRINTED[#PRINTED]:find("pick it and complete the quest", 1, true), "with a reward to choose, it never chooses: it says to pick it")
    Fire("QUEST_FINISHED")
    GetNumQuestRewards, GetNumQuestChoices = nil, nil
end

-- Bags full of things normally kept, at a quest turn-in.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function RunAfters()
        for _ = 1, 5 do
            local timers = AFTERS; AFTERS = {}
            for _, fn in ipairs(timers) do fn() end
        end
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    Fire("QUEST_FINISHED")
    -- Linen (crafting material), potions, a quest item, the hearthstone.
    local list = {}
    for i = 1, 12 do list[i] = Item(9003) end
    list[13], list[14], list[15], list[16] = Item(2589, 20), Item(2589, 20), Item(858, 5), Item(6948)
    BAGS[0] = list
    for bag = 1, 4 do BAGS[bag] = {} end
    REWARDS, CHOICES = { "item:9080" }, 0
    GetNumQuestRewards = function() return #REWARDS end
    GetNumQuestChoices = function() return CHOICES end
    Fire("QUEST_COMPLETE")
    check(room:IsShown() and room.what:GetText():find("item:858", 1, true)
        and room.why:GetText():find("Normally kept: a potion or other consumable.", 1, true),
        "nothing junk left: for a quest reward, the cheapest everyday thing normally kept is offered, marked so: "
        .. tostring(room.what:GetText()) .. " / " .. tostring(room.why:GetText()))
    NOW = NOW + 2
    room.next.__scripts.OnClick(room.next)
    check(room.what:GetText():find("item:2589", 1, true) and room.why:GetText():find("Normally kept: a crafting material.", 1, true),
        "Not this one moves on to the next (a crafting material)")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("QUEST_FINISHED")

    -- Only quest items and the hearthstone: nothing is offered, and chat says what to do.
    for i = 13, 15 do list[i] = Item(9003) end
    Fire("QUEST_COMPLETE")
    check(not room:IsShown() and PRINTED[#PRINTED]:find("There's no room for the reward from Goretusk Liver Pie", 1, true)
        and PRINTED[#PRINTED]:find("vendor or the bank first and come back", 1, true),
        "with only untouchable things in the bags, chat says to clear them at a vendor or the bank: " .. PRINTED[#PRINTED])
    Fire("QUEST_FINISHED")

    -- Ordinary loot never reaches into the things normally kept.
    list[13], list[14] = Item(2589, 20), Item(2589, 20)
    LOOTS = { { link = "item:9043", name = "Chunk of Boar Meat", q = 1 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(not room:IsShown(), "ordinary loot never offers anything normally kept")
    Fire("LOOT_CLOSED")
    LOOTS = {}
    GetNumQuestRewards, GetNumQuestChoices = nil, nil
end

-- Opening clams and other things that open (Open.lua).
do
    ITEMS[9090] = { name = "Small Barnacled Clam", q = 1, price = 0, class = 15, sub = 0 }
    ITEMS[9091] = { name = "Battered Junkbox", q = 1, price = 0, class = 15, sub = 0 }
    ITEMS[9092] = { name = "Clam Meat", q = 1, stack = 20, price = 2, class = 7, sub = 8 }
    local function Item(id, count, opens)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1,
            isBound = true, hasLoot = opens or nil }
    end
    local ticks = {}
    C_Timer.NewTicker = function(_, fn)
        local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
        ticks[#ticks + 1] = t
        return t
    end
    local locked = {}
    C_TooltipInfo.GetBagItem = function(bag, slot)
        local item = BAGS[bag][slot]
        return { lines = (item and locked[item.itemID]) and { { leftText = "Locked" } } or {} }
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    ns.merchantOpen, ns.bankOpen = false, false
    LOOTS = {}
    USED, LOOTED = {}, {}
    local function Bags()
        local list = {}
        for i = 1, 12 do list[i] = Item(9022) end
        list[13], list[14], list[15] = Item(9090, 1, true), Item(9090, 1, true), Item(9090, 1, true)
        list[16] = false
        BAGS[0] = list
        for bag = 1, 4 do BAGS[bag] = {} end
    end
    -- One tick of the opener; if it just opened a clam, its meat is looted
    -- and the clam is gone.
    local function Tick()
        local t = ticks[#ticks]
        if not t or t.cancelled then return end
        local used = #USED
        t.fn(t)
        if #USED > used then
            local bag, slot = USED[#USED]:match("(%d+):(%d+)")
            LOOTS = { { link = "item:9092", name = "Clam Meat", q = 1 } }
            Fire("LOOT_READY")
            local meat
            for i = 1, 16 do if BAGS[0][i] and BAGS[0][i].itemID == 9092 then meat = BAGS[0][i] end end
            if meat then meat.stackCount = meat.stackCount + 1; BAGS[0][tonumber(slot)] = false
            else BAGS[0][tonumber(slot)] = Item(9092, 1) end
            LOOTS = {}
        end
    end

    Bags()
    NOW = NOW + 100
    local said = #PRINTED
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(#ticks == 1 and #PRINTED == said, "down to the warning with clams in the bags: they are opened, before any warning")
    for _ = 1, 6 do Tick() end
    check(table.concat(USED, " ") == "0:13 0:14 0:15" and #LOOTED >= 3, "each clam is opened in turn, and what's inside taken")
    check(PRINTED[#PRINTED]:find("Opened 3 items (2 bag slots freed).", 1, true) ~= nil, "then it says what that freed: " .. PRINTED[#PRINTED])

    -- Never at a vendor, where opening would sell it.
    Bags(); USED = {}; ticks = {}
    ns.merchantOpen = true
    SlashCmdList.JUNKMATE("open")
    check(#ticks == 0 and PRINTED[#PRINTED]:find("won't open things at a vendor or the bank", 1, true), "never at a vendor, where 'opening' would sell it")
    ns.merchantOpen = false
    MailFrame = CreateFrame("Frame", "MailFrame"); MailFrame:Show()
    SlashCmdList.JUNKMATE("open")
    check(#ticks == 0 and PRINTED[#PRINTED]:find("with that window open", 1, true), "nor with the mailbox open")
    MailFrame:Hide()

    -- A vendor opened part way: it stops.
    SlashCmdList.JUNKMATE("open")
    Tick()
    ns.merchantOpen = true
    Tick()
    check(#USED == 1 and PRINTED[#PRINTED]:find("Stopped: at a vendor or the bank.", 1, true), "opening a vendor part way stops it: " .. PRINTED[#PRINTED])
    ns.merchantOpen = false

    -- Where the game ignores an addon opening things by itself (Forever):
    -- JunkMate notices, says so, and the on-screen line opens one per click.
    Bags(); USED = {}; ticks = {}
    NOW = NOW + 100
    ns.OpenContainers(false)
    local opener = ticks[#ticks]
    for _ = 1, 5 do if not opener.cancelled then opener.fn(opener) end end
    check(ns.openNeedsClick and #USED == 1 and PRINTED[#PRINTED]:find("only opens things like clams on a click", 1, true),
        "when the game ignores the opening, JunkMate says it needs a click: " .. PRINTED[#PRINTED])
    ns.UpdateOpenBanner()
    check(JunkMateOpenNotice:IsShown() and JunkMateOpenNotice.text:GetText():find("Click to open Small Barnacled Clam and 2 more", 1, true),
        "and the open line shows: " .. tostring(JunkMateOpenNotice.text:GetText()))
    USED = {}
    check(ns.OpenFromClick() and #USED == 1, "a click on it opens one")
    ns.openNeedsClick = false

    -- Locked boxes are left alone; full bags can't take what's inside.
    Bags(); USED = {}; ticks = {}
    BAGS[0][13], BAGS[0][14], BAGS[0][15] = Item(9091, 1, true), Item(9022), Item(9022)
    locked[9091] = true
    SlashCmdList.JUNKMATE("open")
    check(#ticks == 0 and PRINTED[#PRINTED] == "|cffd9a066JunkMate|r: Nothing in your bags to open.", "a locked box is left alone")
    locked[9091] = nil
    BAGS[0][16] = Item(9022)
    SlashCmdList.JUNKMATE("open")
    check(#ticks == 0 and PRINTED[#PRINTED]:find("Free one slot first", 1, true), "with no free slot, it says one is needed first")
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    local item = ns.Survey(true).bySlot["0:13"]
    check(item and item.reason == "it opens; JunkMate opens it when your bags get full", "the tooltip says it will be opened")
    ns.db.openContainers = false
    BAGS[0][16] = false
    NOW = NOW + 100
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(#ticks == 0, "with the option off, nothing is opened")
    ns.db.openContainers = true
end

-- The window says why it offers this item, and what would go next.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED"); Fire("QUEST_FINISHED")
    LOOTS = {}
    local list = {}
    for i = 1, 10 do list[i] = Item(9020) end
    list[11], list[12] = Item(9002), Item(9001)          -- greys worth 50c and 5c
    list[13], list[14] = Item(9010, 3), Item(9011, 4)    -- jerky (level 5) and quail (level 15)
    list[15], list[16] = Item(9022), Item(9021)          -- cloth gloves (ilvl 5 vs 12 worn), mail chest
    BAGS[0] = list
    for bag = 1, 4 do BAGS[bag] = {} end
    local function Reason() return room.reason:GetText() or "" end
    SlashCmdList.JUNKMATE("room")
    check(Reason():find("Why this one: it's gray junk; the cheapest of 2 gray items.", 1, true)
        and Reason():find("Next in line: item:9002 (worth 50c).", 1, true), "a gray: why, and what's next: " .. Reason())
    NOW = NOW + 2
    NOW = NOW + 2; room.next.__scripts.OnClick(room.next)
    NOW = NOW + 2; room.next.__scripts.OnClick(room.next)
    check(Reason():find("Why this one: with no gray items to offer, it's food you've outgrown (level 5; you also carry level 15).", 1, true),
        "outgrown food says what better food you carry: " .. Reason())
    NOW = NOW + 2; room.next.__scripts.OnClick(room.next)
    check(Reason():find("it's no upgrade (item level 5; what you wear there is 12); the cheapest of 2 pieces of gear", 1, true),
        "gear that's no upgrade compares with what you wear: " .. Reason())
    NOW = NOW + 2; room.next.__scripts.OnClick(room.next)
    check(Reason():find("your class can't use mail", 1, true) and not Reason():find("Next in line", 1, true),
        "gear the class can't use says why, and the last one has nothing next: " .. Reason())
    room:Hide(); room.__scripts.OnHide(room)
end

-- Finding a repairer while gear is worn (Repair.lua).
do
    local notice = JunkMateDurabilityNotice
    ns.db.vendorGuide = false   -- this block is about repairers only
    ns.db.vendorMinimap = false
    GEAR = {}
    Fire("UPDATE_INVENTORY_DURABILITY")
    -- The minimap's tracking menu.
    local TRACK = { false, false }
    C_Minimap.GetNumTrackingTypes = function() return 2 end
    C_Minimap.GetTrackingInfo = function(i) return { name = i == 2 and "Repair" or "Find Herbs", active = TRACK[i] } end
    C_Minimap.SetTracking = function(i, on) TRACK[i] = on end

    -- Opening a repairer's shop remembers them.
    UNITS.npc = { name = "William MacGregor" }
    local player = PLAYER
    player.map, player.x, player.y = 1, 0.5, 0.5
    CAN_REPAIR, REPAIR_COST = true, 0
    Fire("MERCHANT_SHOW"); AFTERS = {}; Fire("MERCHANT_CLOSED")
    check(ns.db.repairers and ns.db.repairers["William MacGregor@1"], "opening a repairer's shop remembers them")
    UNITS.npc = { name = "Mike Miller" }
    CAN_REPAIR = false
    Fire("MERCHANT_SHOW"); AFTERS = {}; Fire("MERCHANT_CLOSED")
    check(not ns.db.repairers["Mike Miller@1"], "a vendor who doesn't repair is not")
    CAN_REPAIR = true

    -- Gear wears out, 180 yards away.
    player.x = 0.68
    GEAR[5] = { 18, 100 }
    Fire("UPDATE_INVENTORY_DURABILITY")
    local label
    for _, f in ipairs(Frames()) do
        if rawget(f, "__text") and f.__text:find("^Gear worn") then label = f end
    end
    check(label and label.__text:find("Nearest repair: William MacGregor, 180 yd", 1, true), "the worn-gear line names the nearest repairer: " .. tostring(label and label.__text))
    check(PRINTED[#PRINTED]:find("Nearest repair: William MacGregor, 180 yd.", 1, true), "and so does the chat line")
    check(TRACK[2] == true and TRACK[1] == false, "the minimap's repair tracking is switched on")
    notice.__scripts.OnMouseUp(notice, "LeftButton")   -- ends an earlier test's drag
    WAYPOINT, SUPERTRACKED = nil, false
    notice.__scripts.OnMouseUp(notice, "LeftButton")
    check(WAYPOINT and WAYPOINT[1] == 1 and math.abs(WAYPOINT[2] - 0.5) < 0.001 and SUPERTRACKED, "clicking the line puts a map pin on them")
    notice.__scripts.OnDragStart(notice); notice.__scripts.OnDragStop(notice)
    WAYPOINT = nil
    notice.__scripts.OnMouseUp(notice, "LeftButton")
    check(WAYPOINT == nil, "dragging the line moves it, without a pin")

    -- On their tooltip, and when targeted.
    local lines = {}
    rawset(GameTooltip, "AddLine", function(_, text) lines[#lines + 1] = text end)
    rawset(GameTooltip, "GetUnit", function() return "William MacGregor", "mouseover" end)
    UNITS.mouseover = { name = "William MacGregor" }
    ns.AddRepairLine(GameTooltip)
    check(lines[1] == "JunkMate: repairs here. Your gear is at 18%.", "a known repairer's tooltip says so: " .. tostring(lines[1]))
    UNITS.target = { name = "William MacGregor" }
    local said = #PRINTED
    Fire("PLAYER_TARGET_CHANGED")
    check(PRINTED[#PRINTED] == "|cffd9a066JunkMate|r: William MacGregor repairs, and your gear is at 18%.", "targeting them while worn says so")
    Fire("PLAYER_TARGET_CHANGED")
    check(#PRINTED == said + 1, "once, not every time")

    -- Repaired: tracking back off, since JunkMate turned it on.
    GEAR[5] = { 100, 100 }
    Fire("UPDATE_INVENTORY_DURABILITY")
    check(TRACK[2] == false, "once repaired, the tracking JunkMate turned on goes off again")
    lines = {}
    ns.AddRepairLine(GameTooltip)
    check(lines[1] == "JunkMate: repairs here", "the tooltip still says they repair")
    -- Tracking the player turned on themselves stays on.
    TRACK[2] = true
    GEAR[5] = { 10, 100 }
    Fire("UPDATE_INVENTORY_DURABILITY")
    GEAR[5] = { 100, 100 }
    Fire("UPDATE_INVENTORY_DURABILITY")
    check(TRACK[2] == true, "repair tracking you turned on yourself is left on")
    SlashCmdList.JUNKMATE("repairer")
    check(PRINTED[#PRINTED - 1]:find("JunkMate knows 1 repairer.", 1, true), "/junkmate repairer says how many it knows: " .. PRINTED[#PRINTED - 1])
    GEAR = {}
    Fire("UPDATE_INVENTORY_DURABILITY")
    UNITS.npc, UNITS.mouseover, UNITS.target = nil, nil, nil
    ns.db.vendorGuide = true
    ns.db.vendorMinimap = true
end

-- Finding a vendor whenever there is junk to sell (Vendor.lua).
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local player = PLAYER
    player.map, player.x, player.y = 1, 0.5, 0.5
    check(ns.db.vendors and ns.db.vendors["Mike Miller@1"] and ns.db.vendors["William MacGregor@1"],
        "every vendor is remembered when their shop opens, repairer or not")
    ns.db.vendors = {
        ["Mike Miller@1"] = { name = "Mike Miller", map = 1, x = 0.62, y = 0.5, faction = "Alliance" },
        ["Far Away@2"] = { name = "Far Away", map = 2, x = 0.5, y = 0.5, faction = "Alliance" },
        ["Horde Guy@1"] = { name = "Horde Guy", map = 1, x = 0.51, y = 0.5, faction = "Horde" },
    }
    check(not ns.db.junkBanner and not JunkMateJunkNotice:IsShown(), "the junk line on screen starts off")
    local button = JunkMateMinimapButton
    local lines = {}
    rawset(GameTooltip, "AddLine", function(_, t) lines[#lines + 1] = t end)
    local function Hover()
        lines = {}
        button.__scripts.OnEnter(button)
        return table.concat(lines, " | ")
    end
    -- Junk in the bags: the coin, and the nearest vendor of your faction on this continent.
    local list = {}
    for i = 1, 6 do list[i] = Item(9020) end
    list[7] = Item(9001)
    BAGS[0] = list
    for i = 8, 16 do BAGS[0][i] = false end
    for bag = 1, 4 do BAGS[bag] = {} end
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(ns.junkBadge:IsShown(), "junk to sell shows a coin on the minimap button")
    check(Hover():find("Junk to sell: 1 item (5c) | Nearest vendor: Mike Miller, 120 yd", 1, true)
        and Hover():find("Right-click: map pin on the nearest vendor", 1, true), "hovering the button says what it's worth and the nearest vendor: " .. Hover())
    WAYPOINT = nil
    button.__scripts.OnClick(button, "RightButton")
    check(WAYPOINT and math.abs(WAYPOINT[2] - 0.62) < 0.001, "right-clicking the button pins the vendor")
    -- No junk: no coin, nothing said.
    BAGS[0][7] = Item(9020)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(not ns.junkBadge:IsShown() and not Hover():find("Junk to sell", 1, true), "nothing to sell: no coin")
    BAGS[0][7] = Item(9001)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    -- Known vendors: tooltip and target.
    rawset(GameTooltip, "GetUnit", function() return "Mike Miller", "mouseover" end)
    UNITS.mouseover = { name = "Mike Miller" }
    lines = {}
    ns.AddVendorLine(GameTooltip)
    check(lines[1] == "JunkMate: buys your junk (1 item, 5c)", "a known vendor's tooltip says they'll buy it: " .. tostring(lines[1]))
    UNITS.target = { name = "Mike Miller" }
    Fire("PLAYER_TARGET_CHANGED")
    check(PRINTED[#PRINTED] == "|cffd9a066JunkMate|r: Mike Miller buys junk: you have 1 item to sell (5c).", "targeting one says so: " .. PRINTED[#PRINTED])
    -- Option off: the coin stays, the vendor naming goes.
    ns.db.vendorGuide = false
    check(ns.junkBadge:IsShown() and not Hover():find("Nearest vendor", 1, true), "with the option off the coin stays, but no vendor is named")
    ns.db.vendorGuide = true
    UNITS.npc, UNITS.mouseover, UNITS.target = nil, nil, nil
end

-- The worn-gear line: its own switch, and moving it back.
do
    local notice = JunkMateDurabilityNotice
    check(ns.db.wornBanner, "the worn-gear line starts on")
    GEAR[5] = { 18, 100 }
    Fire("UPDATE_INVENTORY_DURABILITY")
    check(notice:IsShown() and ns.wornBadge:IsShown(), "worn gear: the line and the hammer")
    SlashCmdList.JUNKMATE("banner")
    check(not notice:IsShown() and ns.wornBadge:IsShown() and not ns.db.wornBanner, "/junkmate banner hides the line, the hammer stays")
    SlashCmdList.JUNKMATE("banner")
    check(notice:IsShown(), "and shows it again")
    notice.__scripts.OnDragStart(notice); notice.__scripts.OnDragStop(notice); notice.__scripts.OnMouseUp(notice, "LeftButton")
    check(ns.db.noticePosition ~= nil, "dragged, it remembers where")
    SlashCmdList.JUNKMATE("banner reset")
    check(ns.db.noticePosition == nil and notice.__point[1] == "TOP" and notice.__point[5] == -150, "/junkmate banner reset puts it back at the top")
    GEAR = {}
    Fire("UPDATE_INVENTORY_DURABILITY")
end

-- The junk line on screen, switched on.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local notice = JunkMateJunkNotice
    local list = {}
    for i = 1, 6 do list[i] = Item(9020) end
    list[7] = Item(9001)
    BAGS[0] = list
    for i = 8, 16 do BAGS[0][i] = false end
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(not notice:IsShown(), "off by default")
    SlashCmdList.JUNKMATE("junkbanner")
    local label
    for _, f in ipairs(Frames()) do
        if rawget(f, "__text") and f.__text:find("^Junk to sell: ") then label = f end
    end
    check(notice:IsShown() and label and label.__text:find("Junk to sell: 1 item (5c)", 1, true)
        and not label.__text:find("Nearest vendor", 1, true), "/junkmate junkbanner shows it, just the junk: " .. tostring(label and label.__text))
    WAYPOINT = nil
    notice.__scripts.OnMouseUp(notice, "LeftButton")
    check(WAYPOINT ~= nil, "click it for a map pin on the vendor")
    notice.__scripts.OnDragStart(notice); notice.__scripts.OnDragStop(notice); notice.__scripts.OnMouseUp(notice, "LeftButton")
    check(ns.db.junkNoticePosition ~= nil, "drag it and it remembers where")
    SlashCmdList.JUNKMATE("junkbanner reset")
    check(ns.db.junkNoticePosition == nil and notice.__point[5] == -180, "/junkmate junkbanner reset puts it back")
    BAGS[0][7] = Item(9020)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(not notice:IsShown(), "nothing to sell: it goes away")
    SlashCmdList.JUNKMATE("junkbanner")
    check(not ns.db.junkBanner, "and /junkmate junkbanner switches it off again")
end

-- Vendors on the minimap while carrying junk.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local player = PLAYER
    player.map, player.x, player.y, player.facing = 1, 0.5, 0.5, 0
    ns.db.vendors = {
        ["Christopher Hewen@1"] = { name = "Christopher Hewen", map = 1, x = 0.55, y = 0.5, faction = "Alliance" },
        ["Far Off@1"] = { name = "Far Off", map = 1, x = 0.9, y = 0.5, faction = "Alliance" },
        ["Other Zone@2"] = { name = "Other Zone", map = 2, x = 0.5, y = 0.5, faction = "Alliance" },
    }
    local TRACK = { false, false, false, false }
    local NAMES = { "Find Herbs", "Food & Drink", "Reagents", "Repair" }
    C_Minimap.GetNumTrackingTypes = function() return 4 end
    C_Minimap.GetTrackingInfo = function(i) return { name = NAMES[i], active = TRACK[i] } end
    C_Minimap.SetTracking = function(i, on) TRACK[i] = on end
    ns.db.trackedByUs = {}
    local list = {}
    for i = 1, 6 do list[i] = Item(9020) end
    list[7] = Item(9001)
    BAGS[0] = list
    for i = 8, 16 do BAGS[0][i] = false end
    for bag = 1, 4 do BAGS[bag] = {} end
    ns.junkCount = nil
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(TRACK[2] and TRACK[3] and TRACK[4] and not TRACK[1], "with junk to sell, the minimap tracks food and drink, reagent and repair vendors")
    local shown = {}
    for _, pin in ipairs(ns.vendorPins) do if pin:IsShown() then shown[#shown + 1] = pin end end
    check(#shown == 1 and shown[1].vendorName == "Christopher Hewen" and math.abs(shown[1].__point[4] - 35) < 0.01 and math.abs(shown[1].__point[5]) < 0.01,
        "a known vendor in view gets a coin on the minimap, 50 yd east: " .. tostring(shown[1] and shown[1].__point[4]))
    -- Nothing left to sell: the tracking JunkMate switched on goes off, the coins go.
    BAGS[0][7] = Item(9020)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    shown = 0
    for _, pin in ipairs(ns.vendorPins) do if pin:IsShown() then shown = shown + 1 end end
    check(not TRACK[2] and not TRACK[3] and not TRACK[4] and shown == 0, "nothing left to sell: the tracking goes off, and the coins go")
    -- Tracking you switched on yourself is left alone.
    TRACK[2] = true
    BAGS[0][7] = Item(9001); Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    BAGS[0][7] = Item(9020); Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(TRACK[2] == true, "food and drink tracking you switched on yourself stays on")
    -- The option off: no tracking, no coins.
    TRACK[2] = false
    ns.db.vendorMinimap = false
    BAGS[0][7] = Item(9001); Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    shown = 0
    for _, pin in ipairs(ns.vendorPins) do if pin:IsShown() then shown = shown + 1 end end
    check(not TRACK[3] and shown == 0, "with the option off, nothing on the minimap")
    ns.db.vendorMinimap = true
end

-- Learning vendors by hovering or targeting them close by.
do
    local player = PLAYER
    player.map, player.x, player.y = 1, 0.4, 0.4
    local TITLES = { ["Christopher Hewen"] = "General Trade Goods Vendor", ["Thor"] = "Gryphon Master",
        ["Smith Argus"] = "Weaponsmith Trainer", ["Harold"] = nil }
    local CLOSE = true
    CheckInteractDistance = function() return CLOSE end
    C_TooltipInfo.GetUnit = function(unit)
        local name = UNITS[unit] and UNITS[unit].name
        local title = TITLES[name]
        local lines = { { leftText = name } }
        if title then lines[#lines + 1] = { leftText = title } end
        lines[#lines + 1] = { leftText = "Level 30 Humanoid" }
        return { lines = lines }
    end
    UNITS.mouseover = { name = "Christopher Hewen", friendly = true }
    UnitCanAttack = function(_, unit) return UNITS[unit] and not UNITS[unit].friendly or false end
    ns.db.vendors = {}
    Fire("UPDATE_MOUSEOVER_UNIT")
    local record = ns.db.vendors["Christopher Hewen@1"]
    check(record and record.learned and math.abs(record.x - 0.4) < 0.001, "hovering a vendor close by remembers them, where you stand")
    UNITS.mouseover = { name = "Thor", friendly = true }
    Fire("UPDATE_MOUSEOVER_UNIT")
    UNITS.mouseover = { name = "Smith Argus", friendly = true }
    Fire("UPDATE_MOUSEOVER_UNIT")
    UNITS.mouseover = { name = "Harold", friendly = true }
    Fire("UPDATE_MOUSEOVER_UNIT")
    check(ns.IsSellerTitle("Argent Dawn Quartermaster") and not ns.IsSellerTitle("Stable Master"), "quartermasters are vendors; stable masters aren't")
    check(not ns.db.vendors["Thor@1"] and not ns.db.vendors["Smith Argus@1"] and not ns.db.vendors["Harold@1"],
        "flight masters, trainers and NPCs without a title are not vendors")
    CLOSE = false
    TITLES["Far Merchant"] = "Wine & Spirits Merchant"
    UNITS.target = { name = "Far Merchant", friendly = true }
    Fire("PLAYER_TARGET_CHANGED")
    check(not ns.db.vendors["Far Merchant@1"], "a vendor too far away to place is not learned")
    CLOSE = true
    Fire("PLAYER_TARGET_CHANGED")
    check(ns.db.vendors["Far Merchant@1"], "targeting one close by is")
    -- A shop you've opened keeps its exact spot.
    ns.db.vendors["Christopher Hewen@1"] = { name = "Christopher Hewen", map = 1, x = 0.45, y = 0.45, faction = "Alliance" }
    UNITS.mouseover = { name = "Christopher Hewen", friendly = true }
    Fire("UPDATE_MOUSEOVER_UNIT")
    check(ns.db.vendors["Christopher Hewen@1"].x == 0.45 and not ns.db.vendors["Christopher Hewen@1"].learned, "a vendor whose shop you've opened keeps its exact spot")
    UNITS.mouseover = { name = "Christopher Hewen", friendly = false }
    ns.db.vendors = {}
    Fire("UPDATE_MOUSEOVER_UNIT")
    check(not ns.db.vendors["Christopher Hewen@1"], "an NPC you could attack is never learned")
    UNITS.mouseover, UNITS.target = nil, nil
end

-- When the game won't say how far away an NPC is.
do
    UNITS.mouseover = { name = "Christopher Hewen", friendly = true }
    UNITS.target = { name = "Christopher Hewen", friendly = true }
    CheckInteractDistance = function() error("blocked on this client") end
    ns.db.vendors = {}
    Fire("UPDATE_MOUSEOVER_UNIT")
    check(not ns.db.vendors["Christopher Hewen@1"], "distance unknown: hovering alone doesn't learn")
    SlashCmdList.JUNKMATE("learn")
    check(ns.db.vendors["Christopher Hewen@1"] and PRINTED[#PRINTED]:find("Christopher Hewen: learned (distance unknown", 1, true),
        "but targeting does, and /junkmate learn says so: " .. PRINTED[#PRINTED])
    UNITS.target = { name = "Thor", friendly = true }
    SlashCmdList.JUNKMATE("learn")
    check(PRINTED[#PRINTED]:find("isn't a seller's", 1, true), "and says why when it can't: " .. PRINTED[#PRINTED])
    -- Map size worked out from the corners when the game won't give it.
    local size = C_Map.GetMapWorldSize
    C_Map.GetMapWorldSize = nil
    ns.db.vendors = { ["Christopher Hewen@1"] = { name = "Christopher Hewen", map = 1, x = 0.45, y = 0.4, faction = "Alliance" } }
    PLAYER.map, PLAYER.x, PLAYER.y = 1, 0.4, 0.4
    ns.junkCount = 1
    ns.UpdateVendorPins()
    local pin = ns.vendorPins[1]
    check(pin and pin:IsShown() and math.abs(pin.__point[4] - 35) < 0.01, "the coins still find their place without the map-size function")
    C_Map.GetMapWorldSize = size
    UNITS.mouseover, UNITS.target = nil, nil
end

-- It says when it learns a vendor, once.
do
    ns.db.vendors = {}
    UNITS.npc = { name = "Christopher Hewen" }
    CAN_REPAIR, REPAIR_COST = false, 0
    local said = #PRINTED
    Fire("MERCHANT_SHOW"); AFTERS = {}; Fire("MERCHANT_CLOSED")
    local learned = 0
    for i = said + 1, #PRINTED do
        if PRINTED[i]:find("Learned a vendor: Christopher Hewen. All your characters will know them now.", 1, true) then learned = learned + 1 end
    end
    check(learned == 1, "opening a new vendor's shop says it learned them")
    said = #PRINTED
    Fire("MERCHANT_SHOW"); AFTERS = {}; Fire("MERCHANT_CLOSED")
    learned = 0
    for i = said + 1, #PRINTED do
        if PRINTED[i]:find("Learned a vendor", 1, true) then learned = learned + 1 end
    end
    check(learned == 0, "but only the first time")
    CAN_REPAIR = true
    UNITS.npc = nil
end

-- The map pin on the nearest vendor, all by itself.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    PLAYER.map, PLAYER.x, PLAYER.y = 1, 0.5, 0.5
    ns.db.vendors = {
        ["Near One@1"] = { name = "Near One", map = 1, x = 0.55, y = 0.5, faction = "Alliance" },
        ["Far One@1"] = { name = "Far One", map = 1, x = 0.8, y = 0.5, faction = "Alliance" },
    }
    ns.db.vendorWaypoint, ns.db.vendorPinDismissed = nil, nil
    WAYPOINT, SUPERTRACKED = nil, false
    local list = {}
    for i = 1, 6 do list[i] = Item(9020) end
    list[7] = Item(9001)
    BAGS[0] = list
    for i = 8, 16 do BAGS[0][i] = false end
    ns.junkCount = nil
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT and math.abs(WAYPOINT[2] - 0.55) < 0.001 and SUPERTRACKED, "with junk, the nearest vendor gets the map pin and arrow")
    -- Walk towards the other one: the pin moves.
    PLAYER.x = 0.78
    ns.UpdateVendorHelp()
    check(WAYPOINT and math.abs(WAYPOINT[2] - 0.8) < 0.001, "a closer vendor takes the pin")
    -- Sold out: the pin goes.
    BAGS[0][7] = Item(9020)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT == nil and ns.db.vendorWaypoint == nil, "nothing left to sell: the pin is cleared")
    -- Your own pin is left alone.
    WAYPOINT = { 1, 0.1, 0.1 }
    BAGS[0][7] = Item(9001)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT[2] == 0.1, "a map pin you placed yourself is never moved")
    BAGS[0][7] = Item(9020)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT and WAYPOINT[2] == 0.1, "or removed")
    -- Removing JunkMate's pin: not put back on that vendor this time.
    WAYPOINT = nil
    BAGS[0][7] = Item(9001)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT ~= nil, "(pinned again with new junk)")
    WAYPOINT = nil
    ns.UpdateVendorHelp()
    check(WAYPOINT == nil, "if you remove JunkMate's pin, it stays removed")
    BAGS[0][7] = Item(9020); Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    BAGS[0][7] = Item(9001); Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT ~= nil, "until the next time you have junk")
    -- Option off: no pin.
    ns.db.vendorGuide = false
    ns.UpdateVendorHelp()
    check(WAYPOINT == nil, "with the option off, the pin JunkMate placed is cleared")
    ns.db.vendorGuide = true
    BAGS[0][7] = Item(9020); Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    WAYPOINT = nil
end

-- Removing the map pin.
do
    WAYPOINT = { 1, 0.3, 0.3 }
    SlashCmdList.JUNKMATE("unpin")
    check(WAYPOINT == nil and PRINTED[#PRINTED]:find("Map pin removed.", 1, true), "/junkmate unpin removes the map pin")
    SlashCmdList.JUNKMATE("unpin")
    check(PRINTED[#PRINTED]:find("no map pin", 1, true), "and says so when there isn't one")
    WAYPOINT = { 1, 0.3, 0.3 }
    JunkMate_ClearMapPin()
    check(WAYPOINT == nil, "the key binding does the same")
end

-- Dimmed until presses count; beside the loot window.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED"); Fire("QUEST_FINISHED")
    ns.db.roomPoint = nil
    local list = {}
    for i = 1, 15 do list[i] = Item(9020) end
    list[16] = Item(9001)
    BAGS[0] = list
    LootFrame = CreateFrame("Frame", "LootFrame")
    LootFrame:Show()
    rawset(LootFrame, "GetCenter", function() return 900, 400 end)
    rawset(UIParent, "GetWidth", function() return 1000 end)
    AFTERS = {}
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    local timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    check(room:IsShown() and room.__point[2] == LootFrame and room.__point[1] == "TOPRIGHT", "it opens beside the loot window (on the side with room)")
    check(room.destroy.dimmed and room.next.dimmed, "the buttons start dimmed")
    NOW = NOW + 1
    timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    check(not room.destroy.dimmed and not room.next.dimmed, "and light up once presses count")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")
    -- Dragged somewhere: it opens there instead.
    ns.db.roomPoint = { "CENTER", "CENTER", 100, 50 }
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    check(room.__point[1] == "CENTER" and room.__point[4] == 100, "if you've dragged it, it opens where you put it")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")
    ns.db.roomPoint = nil
    LootFrame:Hide()
    LOOTS = {}
    AFTERS = {}
end

-- 4-6: all greys at once, help before full, make room anyway.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function RunAfters()
        for _ = 1, 4 do
            local timers = AFTERS; AFTERS = {}
            for _, fn in ipairs(timers) do fn() end
        end
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED"); Fire("QUEST_FINISHED")
    ns.db.roomPoint = nil
    -- Three greys in full bags, a green that won't fit.
    local list = {}
    for i = 1, 13 do list[i] = Item(9020) end
    list[14], list[15], list[16] = Item(9001), Item(9002), Item(9042)
    BAGS[0] = list
    for bag = 1, 4 do BAGS[bag] = {} end
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    local timers = AFTERS; AFTERS = {}
    for _, fn in ipairs(timers) do fn() end
    check(room:IsShown() and room.greys:IsShown() and room.greys.label:GetText() == "Destroy all 3 gray items (worth 61c)",
        "with several grays, the window offers them all at once: " .. tostring(room.greys.label:GetText()))
    local deleted = #DELETED
    room.greys.__scripts.OnClick(room.greys)
    check(#DELETED == deleted, "not before presses count")
    NOW = NOW + 2
    room.greys.__scripts.OnClick(room.greys)
    check(#DELETED == deleted + 3 and BAGS[0][14] == false and BAGS[0][15] == false and BAGS[0][16] == false,
        "one press destroys all three")
    check(PRINTED[#PRINTED]:find("Destroyed 3 gray items (worth 61c) to make room.", 1, true), "and says so: " .. PRINTED[#PRINTED])
    room.__scripts.OnHide(room)
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    Fire("LOOT_CLOSED")
    -- One grey: no all-greys button.
    BAGS[0][14], BAGS[0][15], BAGS[0][16] = Item(9001), Item(9020), Item(9020)
    SlashCmdList.JUNKMATE("room")
    check(room:IsShown() and not room.greys:IsShown(), "with one gray, no all-grays button")
    room:Hide(); room.__scripts.OnHide(room)
    -- Help before full: the warning says what's next, and offers the greys.
    local saved = BAGS[0]
    BAGS[0] = { false, false, false, false, false, false, false, false }
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()   -- room again, so the warning can be given afresh
    BAGS[0] = saved
    BAGS[0][15], BAGS[0][16] = false, Item(9002)
    NOW = NOW + 100
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    local warning
    for i = #PRINTED, math.max(1, #PRINTED - 5), -1 do
        if PRINTED[i]:find("Only 1 bag slot left.", 1, true) then warning = PRINTED[i] break end
    end
    check(warning and warning:find("Next to go: item:9001 (5c).", 1, true) and warning:find("/junkmate grays", 1, true),
        "the bags warning says what's next and how to destroy the grays: " .. tostring(warning))
    for _, name in ipairs({ "Bags.lua", "Room.lua", "Core.lua" }) do
        local file = io.open(ADDON_DIR .. "/" .. name, "rb"); local code = file:read("*a"); file:close()
        for action in code:gmatch('ns%.ActionLink%("(%a+)"') do check(ns.linkActions[action], "clicking the chat link does something: " .. action) end
    end
    SlashCmdList.JUNKMATE("greys")
    check(room:IsShown() and room.greys:IsShown(), "/junkmate grays offers them all")
    room:Hide(); room.__scripts.OnHide(room)
    -- Make room anyway.
    BAGS[0][15] = Item(9020)
    LOOTS = { { link = "item:9041", name = "Shiny Pebble", q = 1 } }
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(not room:IsShown() and PRINTED[#PRINTED]:find("Make room anyway: /junkmate room", 1, true), "loot not worth it: chat offers to make room anyway")
    SlashCmdList.JUNKMATE("room")
    check(room:IsShown() and room.why:GetText():find("item:9041", 1, true), "and /junkmate room does, for that loot")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")
    LOOTS = {}
end

-- The game rounds a pin's position: JunkMate's pin is still recognised and cleared.
do
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local set = C_Map.SetUserWaypoint
    C_Map.SetUserWaypoint = function(point)
        WAYPOINT = { point[1], math.floor(point[2] * 1000 + 0.5) / 1000, math.floor(point[3] * 1000 + 0.5) / 1000 }
    end
    PLAYER.map, PLAYER.x, PLAYER.y = 1, 0.5, 0.5
    ns.db.vendors = { ["Odd Spot@1"] = { name = "Odd Spot", map = 1, x = 0.551234, y = 0.498765, faction = "Alliance" } }
    ns.db.vendorWaypoint, ns.db.vendorPinDismissed, ns.db.vendorGuide = nil, nil, true
    WAYPOINT = nil
    local list = {}
    for i = 1, 6 do list[i] = Item(9020) end
    list[7] = Item(9001)
    BAGS[0] = list
    for i = 8, 16 do BAGS[0][i] = false end
    for bag = 1, 4 do BAGS[bag] = {} end
    ns.junkCount = nil
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT ~= nil, "(the vendor is pinned)")
    ns.UpdateVendorHelp()
    check(WAYPOINT ~= nil, "(and stays pinned while there's junk)")
    BAGS[0][7] = Item(9020)   -- sold
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    check(WAYPOINT == nil, "after selling, the pin is cleared even though the game rounded its position")
    C_Map.SetUserWaypoint = set
end

-- 0.23.0: TomTom's arrow on JunkMate's map pins.
do
    local added, removed = {}, {}
    TomTom = {
        AddWaypoint = function(_, map, x, y, opts) added[#added + 1] = { map, x, y, opts.title }; return "uid" .. #added end,
        RemoveWaypoint = function(_, uid) removed[#removed + 1] = uid end,
    }
    check(ns.TomTomPoint(1, 0.5, 0.5, "Mike Miller") and added[1][4] == "Mike Miller", "with TomTom installed, a pin gets its arrow too")
    ns.TomTomPoint(1, 0.6, 0.6, "Smith")
    check(removed[1] == "uid1" and #added == 2, "a new pin replaces JunkMate's earlier TomTom waypoint")
    ns.TomTomClear()
    check(removed[2] == "uid2", "and clearing the pin clears it")
    ns.db.tomtom = false
    check(not ns.TomTomPoint(1, 0.5, 0.5, "x") and #added == 2, "the option turns TomTom's arrow off")
    ns.db.tomtom = nil
    TomTom = nil
    check(not ns.TomTomPoint(1, 0.5, 0.5, "x"), "without TomTom, nothing happens")
end

-- Controller hints only once a controller is used (or was last used here).
do
    ns.padUsed, ns.db.lastPad = false, nil
    check(not ns.PadUsed(), "with the mouse, no controller hints")
    Fire("GAME_PAD_ACTIVE_CHANGED", true)
    check(ns.PadUsed() and ns.db.lastPad == true, "a controller used: hints show, and it's remembered for next time")
    Fire("GAME_PAD_ACTIVE_CHANGED", false)
    check(ns.PadUsed() and ns.db.lastPad == false, "a mouse click afterwards keeps them this session; next session starts on the mouse")
    ns.padUsed = false
    check(not ns.PadUsed(), "which a new session does")
    
end

-- 0.25.0: running low on ammo, and the nearest seller.
do
    local Item = function(id, count) return { itemID = id, stackCount = count, quality = 1, hyperlink = "item:" .. id, iconFileID = 1 } end
    local realInstant, realInvID = C_Item.GetItemInfoInstant, GetInventoryItemID
    -- 5001 a bow, 5002 a gun; 2512 arrows, 2516 bullets.
    local KINDS = { [5001] = { 2, 2 }, [5002] = { 2, 3 }, [2512] = { 6, 2 }, [2516] = { 6, 3 } }
    C_Item.GetItemInfoInstant = function(id)
        local k = KINDS[id]
        if k then return id, "", "", "", 0, k[1], k[2] end
        if realInstant then return realInstant(id) end
    end
    local ranged = 5001
    GetInventoryItemID = function(_, slot) if slot == 18 then return ranged end end
    for bag = 0, 4 do BAGS[bag] = {} end
    BAGS[0][1], BAGS[0][2] = Item(2512, 200), Item(2516, 200)
    ns.db.ammoUsers, ns.db.ammoVendors, ns.db.ammoWaypoint, ns.db.ammoPinDismissed = nil, nil, nil, nil
    ns.db.vendorWaypoint, ns.db.vendors = nil, {}
    WAYPOINT = nil
    ns.UpdateAmmo()
    check(ns.ammo == nil and ns.db.ammoUsers, "a full stack of arrows: nothing to say")
    BAGS[0][1] = Item(2512, 120)
    local said = #PRINTED
    ns.UpdateAmmo()
    check(ns.ammo and ns.ammo.count == 120 and ns.ammo.word == "arrows" and not ns.ammo.critical,
        "below 200 arrows it warns (the bullets don't count for a bow)")
    check(PRINTED[#PRINTED]:find("Running low on arrows: 120 left. No ammo vendor known yet: open the shop of one that sells arrows", 1, true) and #PRINTED == said + 1,
        "once in chat, saying no seller is known yet: " .. PRINTED[#PRINTED])
    check(ns.ammoBadge:IsShown() and ns.ammoNotice:IsShown() and ns.ammoNoticeText:GetText():find("Low on arrows: 120 left", 1, true),
        "the minimap button shows an arrow, and the line on screen says it")
    ns.UpdateAmmo()
    check(#PRINTED == said + 1, "chat says it only once")
    -- A shop that sells arrows is learned.
    PLAYER.map, PLAYER.x, PLAYER.y = 1, 0.5, 0.5
    UNITS.npc = { name = "Bowyer Bob" }
    GetMerchantNumItems = function() return 2 end
    GetMerchantItemID = function(i) return ({ 2512, 159 })[i] end
    ns.db.vendors["Bowyer Bob@1"] = { name = "Bowyer Bob", map = 1, x = 0.6, y = 0.5, faction = "Alliance", seen = 1 }
    ns.LearnAmmoSeller()
    check(ns.db.ammoVendors["Bowyer Bob@1"] and ns.db.ammoVendors["Bowyer Bob@1"].kinds[2], "a shop selling arrows is remembered as an arrow seller")
    UNITS.npc = { name = "Baker Sue" }
    GetMerchantItemID = function() return 159 end
    ns.db.vendors["Baker Sue@1"] = { name = "Baker Sue", map = 1, x = 0.51, y = 0.5, faction = "Alliance", seen = 1 }
    ns.LearnAmmoSeller()
    check(not ns.db.ammoVendors["Baker Sue@1"], "one selling no ammo isn't")
    ns.UpdateAmmo()
    check(WAYPOINT and WAYPOINT[1] == 1 and WAYPOINT[2] == 0.6 and ns.db.ammoWaypoint, "a map pin goes on the nearest arrow seller")
    check(ns.ammoNoticeText:GetText():find("Bowyer Bob", 1, true), "and the line on screen names them")
    BAGS[0][1] = Item(2512, 30)
    ns.UpdateAmmo()
    check(ns.ammo.critical and PRINTED[#PRINTED]:find("Running low on arrows: 30 left. Nearest ammo: Bowyer Bob", 1, true),
        "nearly out: red, and chat says so again: " .. PRINTED[#PRINTED])
    BAGS[0][1] = Item(2512, 400)
    ns.UpdateAmmo()
    check(ns.ammo == nil and WAYPOINT == nil and not ns.ammoBadge:IsShown() and not ns.ammoNotice:IsShown(),
        "restocked: the arrow, the line and the pin all go")
    -- Your own pin is never moved.
    WAYPOINT = { 1, 0.1, 0.1 }
    BAGS[0][1] = Item(2512, 100)
    ns.UpdateAmmo()
    check(WAYPOINT[2] == 0.1, "a pin you placed yourself stays")
    WAYPOINT = nil
    BAGS[0][1] = Item(2512, 400)
    ns.UpdateAmmo()
    -- A character who never carried that ammo isn't warned (a gun, never bullets... here: none in bags).
    ranged = 5002
    BAGS[0][2] = nil
    ns.db.ammoUsers = {}
    ns.UpdateAmmo()
    check(ns.ammo == nil, "never carried bullets: no warning (ranged weapons that need no ammo stay quiet)")
    ranged = nil
    ns.UpdateAmmo()
    check(ns.ammo == nil, "no bow or gun: nothing")
    SlashCmdList.JUNKMATE("ammo 300")
    check(ns.db.ammoLevel == 300, "/junkmate ammo 300 sets the level")
    SlashCmdList.JUNKMATE("ammo")
    check(ns.db.ammoWarn == false, "/junkmate ammo turns it off")
    SlashCmdList.JUNKMATE("ammo")
    ns.db.ammoLevel = 200
    C_Item.GetItemInfoInstant, GetInventoryItemID = realInstant, realInvID
    GetMerchantNumItems, GetMerchantItemID, UNITS.npc = nil, nil, nil
    for bag = 0, 4 do BAGS[bag] = {} end
end

-- Every pin JunkMate places comes off once its reason is gone.
do
    PLAYER.map, PLAYER.x, PLAYER.y = 1, 0.5, 0.5
    -- Worn gear: the pin on the repairer, from clicking the line.
    ns.db.repairers = { ["Smith@1"] = { name = "Smith", map = 1, x = 0.52, y = 0.5, faction = "Alliance" } }
    ns.db.durabilityWarn, ns.db.durabilityLevel = true, 25
    GEAR = { [5] = { 10, 100 } }
    ns.UpdateDurability()
    WAYPOINT = nil
    ns.PinNearestRepairer()
    check(WAYPOINT and WAYPOINT[2] == 0.52 and ns.db.repairWaypoint, "(clicking the worn-gear line pins the repairer)")
    GEAR = { [5] = { 100, 100 } }
    ns.UpdateDurability()
    check(WAYPOINT == nil and ns.db.repairWaypoint == nil, "once repaired, the repairer's pin is cleared")
    -- But a pin you placed yourself stays, repaired or not.
    GEAR = { [5] = { 10, 100 } }
    ns.UpdateDurability()
    ns.PinNearestRepairer()
    WAYPOINT = { 1, 0.2, 0.2 }
    GEAR = { [5] = { 100, 100 } }
    ns.UpdateDurability()
    check(WAYPOINT and WAYPOINT[2] == 0.2, "a pin you placed yourself is never cleared")
    WAYPOINT = nil
    -- Junk: the pin from clicking the junk line or right-clicking the button.
    ns.db.vendors = { ["Seller@1"] = { name = "Seller", map = 1, x = 0.53, y = 0.5, faction = "Alliance" } }
    ns.db.vendorGuide, ns.db.vendorWaypoint, ns.db.vendorPinDismissed = false, nil, nil
    ns.PinNearestVendor()
    check(WAYPOINT and ns.db.vendorWaypoint, "(clicking pins the vendor)")
    for bag = 0, 4 do BAGS[bag] = {} end
    ns.junkCount = nil
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    pcall(ns.UpdateVendorWaypoint, 0)
    check(WAYPOINT == nil and ns.db.vendorWaypoint == nil, "once there's no junk left, the vendor's pin is cleared")
    ns.db.vendorGuide = true
end

-- Ammo: a pin you took off stays off; one you ask for again (right-click)
-- still comes off once you've restocked.
do
    local realInstant, realInvID = C_Item.GetItemInfoInstant, GetInventoryItemID
    C_Item.GetItemInfoInstant = function(id)
        if id == 5001 then return id, "", "", "", 0, 2, 2 end
        if id == 2512 then return id, "", "", "", 0, 6, 2 end
        if realInstant then return realInstant(id) end
    end
    GetInventoryItemID = function(_, slot) if slot == 18 then return 5001 end end
    for bag = 0, 4 do BAGS[bag] = {} end
    BAGS[0][1] = { itemID = 2512, stackCount = 100, quality = 1, hyperlink = "item:2512", iconFileID = 1 }
    ns.db.ammoUsers = nil
    ns.db.ammoVendors = { ["Bowyer@1"] = { name = "Bowyer", map = 1, x = 0.6, y = 0.5, faction = "Alliance", kinds = { [2] = true } } }
    ns.db.ammoWaypoint, ns.db.ammoPinDismissed, ns.db.vendorWaypoint = nil, nil, nil
    ns.db.ammoUsers = { [(UnitName("player") and UnitName("player") or "?") .. "-" .. tostring(GetRealmName and GetRealmName() or "?")] = true }
    WAYPOINT = nil
    ns.UpdateAmmo()
    check(WAYPOINT ~= nil, "(low on arrows: the seller is pinned)")
    WAYPOINT = nil          -- you took it off
    ns.UpdateAmmo()
    check(WAYPOINT == nil and ns.db.ammoPinDismissed == "Bowyer", "a pin you removed isn't put back")
    ns.PinNearestAmmoSeller()
    check(WAYPOINT ~= nil and ns.db.ammoWaypoint, "right-clicking the button pins the seller again")
    BAGS[0][1].stackCount = 400
    ns.UpdateAmmo()
    check(WAYPOINT == nil and ns.db.ammoWaypoint == nil and ns.db.ammoPinDismissed == nil, "and restocking clears it")
    C_Item.GetItemInfoInstant, GetInventoryItemID = realInstant, realInvID
    for bag = 0, 4 do BAGS[bag] = {} end
end

-- 0.27.0: the bank tidy, and who uses what across your characters.
do
    local realRealm, realPlayer, realUse, realPickup, realCursor = GetRealmName, UNITS.player, C_Container.UseContainerItem, C_Container.PickupContainerItem, CursorHasItem
    GetRealmName = function() return "Forever" end
    UNITS.player = { name = "Berta", player = true }
    CursorHasItem = function() return false end
    ITEMS[2592] = { name = "Wool Cloth", q = 1, stack = 20, price = 33, class = 7, sub = 5 }
    ITEMS[4306] = { name = "Silk Cloth", q = 1, stack = 20, price = 150, class = 7, sub = 5 }
    ITEMS[2770] = { name = "Copper Ore", q = 1, stack = 20, price = 5, class = 7, sub = 7 }
    ITEMS[3355] = { name = "Wild Steelbloom", q = 1, stack = 20, price = 20, class = 7, sub = 9 }
    ITEMS[9090] = { name = "Pattern: Linen Bag", q = 1, price = 100, class = 9, sub = 2 }
    local function Item(id, count, bound)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = bound == true }
    end
    local function Bag(list, size)
        local bag = {}
        for i = 1, size do bag[i] = list[i] or false end
        return bag
    end
    ns.db.chars = {
        [(ns.MyCharacter())] = { name = "Berta", realm = "Forever", faction = "Alliance", professions = { { name = "Tailoring", level = 130 } } },
        ["Forever-Sylvie"] = { name = "Sylvie", realm = "Forever", faction = "Alliance", professions = { { name = "Alchemy", level = 50 } } },
        ["Forever-Hordey"] = { name = "Hordey", realm = "Forever", faction = "Horde", professions = { { name = "Blacksmithing", level = 50 } } },
        ["Other-Faraway"] = { name = "Faraway", realm = "Other", faction = "Alliance", professions = { { name = "Blacksmithing", level = 50 } } },
    }
    ns.db.reagentUse = { [2592] = { Tailoring = true }, [3355] = { Alchemy = true }, [2770] = { Blacksmithing = true } }
    for _, record in pairs(ns.db.chars) do record.profVersion = 2 end
    ns.db.sellMarked, ns.db.keep = nil, {}
    check(ns.NeedText(2592) == "your Tailoring uses it", "materials your own profession uses: " .. tostring(ns.NeedText(2592)))
    check(ns.NeedText(3355) == "Sylvie's Alchemy can use it from skill 65 (now 50); kept until then", "an alt's, too early: " .. tostring(ns.NeedText(3355)))
    check(ns.WhoNeeds(3355)[1].later, "so it isn't mailed yet")
    ns.db.chars["Forever-Sylvie"].professions[1].level = 65
    check(ns.NeedText(3355) == "Sylvie needs it (Alchemy)" and not ns.WhoNeeds(3355)[1].later, "an alt's: " .. tostring(ns.NeedText(3355)))
    check(JunkMate_OwnUse(2592) == "Tailoring" and JunkMate_OwnUse(3355) == nil,
        "AltGlance can ask which of your own professions uses an item (an alt's need isn't yours)")
    check(ns.NeedText(4306) == "your Tailoring needs it to level up (skill 130, useful until 225)",
        "cloth you'll need while leveling, before any recipe for it is known: " .. tostring(ns.NeedText(4306)))
    check(ns.NeedText(2589) == "none of your characters uses it", "and not once your skill is past where it helps (linen at 130)")
    check(ns.NeedText(2771) == nil or ns.NeedText(2771) == "none of your characters uses it", "ore with no miner")
    ns.db.chars["Forever-Sylvie"].professions[2] = { name = "Mining", level = 80 }
    check(ns.NeedText(2771) == "Sylvie needs it to level Mining (skill 80, useful until 115)", "an alt's mining levels on ore (smelting): " .. tostring(ns.NeedText(2771)))
    ns.db.chars["Forever-Sylvie"].professions[2] = nil
    check(ns.NeedText(14256) == nil or ns.NeedText(14256):find("Tailoring"), "felcloth for a tailor")
    -- What the game showed (recipes that aren't grey) beats the guide.
    ns.db.chars[(ns.MyCharacter())].levelling = { Tailoring = { [2589] = true } }
    check(ns.NeedText(2589) == "your Tailoring still levels with it (a recipe that isn't gray yet)",
        "linen a recipe of yours still levels with, past the guide's skill: " .. tostring(ns.NeedText(2589)))
    ns.db.chars[(ns.MyCharacter())].levelling = nil
    -- Not sure: knows nothing about it, and a crafter's window is unread.
    ITEMS[90001] = { name = "Pyrite", q = 1, stack = 20, price = 5, class = 7, sub = 11 }
    ns.db.chars["Forever-Sylvie"].professions[2] = { name = "Engineering", level = 10 }
    local text, first, unsure = ns.NeedText(90001)
    check(unsure and not first and text:find("doesn't know yet", 1, true), "an item it knows nothing about, with a window unread: not sure, so kept")
    local gaps = ns.KnowledgeGaps()
    check(#gaps.unread == 1 and gaps.unread[1].profession == "Engineering" and gaps.unread[1].names[1] == "Sylvie",
        "and it knows whose window to open")
    ns.db.chars["Forever-Sylvie"].professions[2] = nil
    -- A guess from the kind of material is said as a guess and kept, never mailed.
    ITEMS[90002] = { name = "Odd Herb", q = 1, stack = 20, price = 5, class = 7, sub = 9 }
    local guessText, guessFirst, guessUnsure = ns.NeedText(90002)
    check(guessUnsure and not guessFirst and guessText:find("guesses Sylvie's Alchemy may use it", 1, true),
        "a guess from what kind of material it is stays a guess, so it's kept: " .. tostring(guessText))
    -- A material nothing JunkMate has read uses (a Forever-only one): kept, never sold on a guess.
    ITEMS[90003] = { name = "Pyrite", q = 2, stack = 20, price = 5, class = 7, sub = 11 }
    local pyText, pyFirst, pyUnsure, pyKept = ns.NeedText(90003)
    check(pyKept and not pyFirst and not pyUnsure and pyText:find("kept in case a profession you take up later", 1, true),
        "a material no recipe it has seen uses is kept, quietly: " .. tostring(pyText))
    check(not ns.MarkStillHolds(90003), "and never stays marked to sell")
    -- Scarce (a Forever category): spotted from the tooltip, remembered, always kept.
    do
        local realTooltip = C_TooltipInfo
        C_TooltipInfo = { GetBagItem = function(bag, slot)
            if bag == 0 and slot == 7 then return { lines = { { leftText = "Pyrite" }, { leftText = "Scarce" }, { leftText = "Crafting Reagent" } } } end
            if bag == 0 and slot == 8 then return { lines = { { leftText = "Desert Water" }, { leftText = "Water is scarce out here, so drink it slowly and carefully." } } } end
            return { lines = { { leftText = "Something" } } }
        end }
        ns.db.scarce = nil
        check(ns.IsScarce({ itemID = 249391, bag = 0, slot = 7, quality = 2, facts = { name = "Pyrite" } })
            and ns.db.scarce[249391].line == "Scarce" and ns.db.scarce[249391].name == "Pyrite",
            "an item whose tooltip says Scarce is spotted and remembered, with the exact wording")
        check(not ns.IsScarce({ itemID = 90010, bag = 0, slot = 8, facts = { name = "Desert Water" } }),
            "but not one that only mentions the word in a long description")
        check(not ns.MarkStillHolds(249391), "a Scarce item never stays marked to sell")
        check(not ns.IsScarce({ itemID = 90011, bag = 0, slot = 9, quality = 2, facts = { name = "Odd Gem", classID = 7 } })
            and ns.db.tooltipSamples and ns.db.tooltipSamples[90011] and ns.db.tooltipSamples[90011].lines[1] == "Something",
            "an uncommon material that doesn't say Scarce has its tooltip kept, to learn how Forever marks it")
        ns.db.tooltipSamples = nil
        SlashCmdList.JUNKMATE("scarce")
        check(PRINTED[#PRINTED]:find("Scarce items met so far (1), always kept: Pyrite.", 1, true), "/junkmate scarce lists them: " .. PRINTED[#PRINTED])
        C_TooltipInfo = realTooltip
        ns.db.scarce = nil
    end
    ITEMS[90005] = { name = "Green Dust", q = 2, stack = 20, price = 5, class = 7, sub = 11 }
    ns.db.reagentUse[90005] = { Herbalism = true }
    check(not ns.MarkStillHolds(90005), "an uncommon or better material never keeps an old mark to sell at a vendor")
    ns.db.reagentUse[90005] = nil
    -- A recipe an alt hasn't learned yet uses it: kept for later, not sold.
    ns.db.reagentUse[90004] = { Alchemy = true }
    ITEMS[90004] = { name = "Odd Powder", q = 1, stack = 20, price = 5, class = 7, sub = 11 }
    ns.db.chars["Forever-Sylvie"].levelling = { Alchemy = {} }
    -- Read before 0.43 (no list of recipes still to learn): kept for those recipes.
    local oldText, oldFirst = ns.NeedText(90004)
    check(oldFirst and oldText == "Sylvie's Alchemy has recipes that use it; kept for those",
        "a window read before JunkMate listed recipes still to learn keeps what its recipes use: " .. tostring(oldText))
    ns.db.chars["Forever-Sylvie"].laterUse = { Alchemy = {} }
    check(ns.NeedText(90004) == "none of your characters uses it", "a material only for recipes already gray isn't needed")
    ns.db.chars["Forever-Sylvie"].laterUse = { Alchemy = { [90004] = true } }
    local laterText, laterFirst = ns.NeedText(90004)
    check(laterFirst and laterFirst.later and laterText:find("Sylvie's Alchemy has recipes still to learn that use it", 1, true),
        "but one a recipe they haven't learned yet uses is kept for it: " .. tostring(laterText))
    ns.db.chars["Forever-Sylvie"].levelling, ns.db.chars["Forever-Sylvie"].laterUse = nil, nil
    ns.db.reagentUse[90004] = nil
    -- Tidy up's "sell it" mark is checked again: it goes once someone needs it.
    check(ns.MarkStillHolds(2589) and not ns.MarkStillHolds(3355) and not ns.MarkStillHolds(90002),
        "a sell mark stands only while nobody uses the item and JunkMate is sure")
    -- Mail only to a character known to be on your side.
    ns.db.chars["Forever-Nofac"] = { name = "Nofac", realm = "Forever", professions = { { name = "Leatherworking", level = 50 } }, profVersion = 2 }
    local nofac   -- your Tailoring may use it too: theirs is looked for by name
    for _, need in ipairs(ns.WhoNeeds(2318)) do if need.name == "Nofac" then nofac = need end end
    check(nofac and nofac.name == "Nofac" and nofac.mailable == false, "a character whose faction isn't known isn't offered mail")
    ns.db.chars["Forever-Nofac"] = nil
    -- Forgotten in AltGlance: forgotten here too, unless played since.
    ns.db.chars["Forever-Gone"] = { name = "Gone", realm = "Forever", faction = "Alliance", professions = {}, seen = 100, profVersion = 2 }
    AltGlanceDB = { chars = {}, forgotten = { ["Forever-Gone"] = 200 } }
    local goneSeen = false
    for _, record in ipairs(ns.AllCharacters()) do if record.name == "Gone" then goneSeen = true end end
    check(not goneSeen and ns.db.chars["Forever-Gone"] == nil, "a character forgotten in AltGlance is forgotten by JunkMate too")
    AltGlanceDB = nil
    -- Older records (before Mining counted): stale until logged in.
    ns.db.chars["Forever-Sylvie"].profVersion = nil
    ns.db.chars[(ns.MyCharacter())].profVersion = 2
    check(#ns.KnowledgeGaps().stale == 1 and select(3, ns.NeedText(2771)) == true, "a character not seen since Mining counted: ore is kept, not sold")
    ns.db.chars["Forever-Sylvie"].profVersion = 2
    check(#ns.WhoNeeds(2770) == 0, "alts of the other faction, or on another realm, don't count at all (nothing crosses them in Forever)")
    check(ns.NeedText(2589) == "none of your characters uses it", "linen nobody uses")
    local savedMe = ns.db.chars[(ns.MyCharacter())]
    ns.db.chars[(ns.MyCharacter())] = nil
    check(ns.NeedText(2589) == nil, "but not before this character's own professions are known: no guessing it's unused")
    ns.db.chars[(ns.MyCharacter())] = savedMe

    -- The plan.
    local store, now = ns.AuctionStore(), time()
    store.prices[2589], store.seen[2589] = 10, now      -- the auction house pays less than a vendor's 13c
    store.prices[2770], store.seen[2770] = nil, nil
    BAGS[-1] = Bag({ Item(3355, 5), Item(9002, 1, false), Item(2589, 20), Item(2770, 10) }, 10)
    for bag = 5, 11 do BAGS[bag] = {} end
    BAGS[0] = Bag({ Item(2592, 10), Item(9090), Item(4306, 5) }, 16)
    for bag = 1, 4 do BAGS[bag] = {} end
    ns.bankOpen = true
    local plan = ns.TidyPlan()
    local by = {}
    for _, row in ipairs(plan) do by[row.item.itemID] = row end
    check(by[2592] and by[2592].group == "bank" and by[2592].move == "toBank", "materials your profession uses go to the bank")
    check(by[4306] and by[4306].move == "toBank" and by[9090] and by[9090].group == "bank", "and recipes")
    check(by[3355] and by[3355].group == "alt" and by[3355].move == "toBags" and by[3355].alt.name == "Sylvie",
        "an alt's materials come out of the bank, to mail to them")
    check(by[9002] and by[9002].group == "vendor" and by[9002].move == "toBags", "gray junk in the bank comes out to be sold")
    check(not by[2589], "0.51.3: materials nobody uses stay where they are, never marked to sell")
    check(not by[2770], "materials only an alt you can't mail uses stay where they are")
    check(plan[1].group == "bank" and plan[#plan].group == "vendor", "grouped: to the bank first, selling last")

    -- The reagent bag (0.56.1): tidied, mailed and sold at the auction house
    -- like the bags, but never sold at a vendor.
    do
        local bag0, bank, index, always = BAGS[0], BAGS[-1], Enum.BagIndex, ns.IsAlwaysSell
        Enum.BagIndex = { Backpack = 0, Bank = -1, ReagentBag = 5 }
        BAGS[0], BAGS[-1] = Bag({}, 16), Bag({}, 10)
        BAGS[5] = Bag({ Item(2592, 10), Item(3355, 5), Item(2589, 20) }, 20)
        local rows, saw = ns.TidyPlan()
        check(#rows == 1 and rows[1].item.itemID == 2592 and rows[1].item.bag == 5 and rows[1].move == "toBank", "your profession's materials in the reagent bag go to the bank")
        local altCount = 0
        for _, n in pairs(saw.alts) do altCount = altCount + n end
        check(altCount == 1, "an alt's materials there are on the to-do list")
        local marks = ns.SlotGroups()
        check(marks["5:1"] == "bank" and marks["5:2"] == "alt" and marks["5:3"] == nil, "and their borders show in the reagent bag")
        local mail = ns.MailForAlts()
        check(#mail == 1 and #mail[1].items == 1 and mail[1].items[1].bag == 5 and mail[1].items[1].itemID == 3355, "and at the mailbox they're offered from there")
        ns.IsAlwaysSell = function(id) return id == 2589 end
        ns.InvalidateSurvey()
        rows, saw = ns.TidyPlan()
        check(saw.vendor.n == 0 and #(ns.VendorToSell()) == 0 and ns.JunkToSell() == 0, "nothing in it is ever for a vendor, not even from the always-sell list")
        ns.IsAlwaysSell = always
        ns.SetKept(3355, true)
        check(#(ns.MailForAlts()) == 0, "what you keep there isn't mailed")
        ns.SetKept(3355, false)
        local who = ns.WhoNeeds
        ns.WhoNeeds = function(id) return id == 3355 and { { name = "Anna", profession = "Alchemy", me = false, mailable = true, later = true } } or {} end
        check(#(ns.MailForAlts()) == 0 and ns.SlotGroups()["5:2"] == nil, "only for a recipe still to learn: not mailed, and no border either")
        ns.WhoNeeds = who
        -- Two who use it: the one who can now comes first, whatever the names.
        local chars, uses = ns.db.chars, ns.db.reagentUse
        local mine = (ns.MyCharacter())
        local function Person(name, now) return { name = name, fullName = name .. " Test", realm = chars[mine].realm, server = chars[mine].server, faction = "Alliance", profVersion = 2,
            professions = { { name = "Alchemy", level = 10 } }, levelling = { Alchemy = now and { [90020] = true } or {} }, laterUse = { Alchemy = now and {} or { [90020] = true } } } end
        ns.db.chars = { [mine] = chars[mine], ["Forever-Anna"] = Person("Anna", false), ["Forever-Zoe"] = Person("Zoe", true) }
        ns.db.reagentUse = { [90020] = { Alchemy = true } }
        local list = ns.WhoNeeds(90020)
        check(#list == 2 and list[1].name == "Zoe" and not list[1].later and list[2].later, "who can use it now comes before who can't yet")
        ns.db.chars, ns.db.reagentUse = chars, uses
        ns.SetKept(3355, true)
        ns.SetKept(3355, false)
        local judge = ns.BagPlan
        ns.BagPlan = function() return { [3355] = { group = "auction", why = "test" } } end
        local sell = ns.AuctionToSell()
        check(#sell == 1 and sell[1].bag == 5 and sell[1].count == 5, "for the auction house, it's listed from there")
        ns.BagPlan = judge
        -- Tidy now really moves it from there.
        local used, real, tick = {}, C_Container.UseContainerItem, C_Timer.NewTicker
        local step
        C_Container.UseContainerItem = function(bag, slot) used[#used + 1] = bag .. ":" .. slot end
        C_Timer.NewTicker = function(_, fn) step = fn; return { Cancel = function() end } end
        check(ns.RunTidy(ns.TidyPlan()) ~= false and step, "Tidy now starts")
        step({ Cancel = function() end }); step({ Cancel = function() end })
        check(#used == 1 and used[1] == "5:1", "and moves it out of the reagent bag: " .. table.concat(used, " "))
        C_Container.UseContainerItem, C_Timer.NewTicker = real, tick
        BAGS[0], BAGS[-1], BAGS[5], Enum.BagIndex = bag0, bank, {}, index
        ns.InvalidateSurvey()
    end

    -- Forever sometimes gives an empty realm name: characters are still
    -- recorded and matched, by the server number in their GUID.
    do
        local savedChars, savedGUID = ns.db.chars, UnitGUID
        ns.db.chars = {}
        UnitGUID = function(unit) if unit == "player" then return "Player-6928-0000AAAA" end end
        GetRealmName = function() return "CAMWOW US1 Realm 10 RP" end
        local named = ns.AuctionStore()
        GetRealmName = function() return "" end
        check(ns.AuctionStore() == named and ns.RealmName() == "CAMWOW US1 Realm 10 RP",
            "an empty realm name keeps using the name last seen for this server, so prices stay in one place")
        SKILLS = { [197] = 75 }
        ns.RecordCharacter()
        local me = ns.db.chars["Player-6928-0000AAAA"]
        check(me and me.name == "Berta" and me.server == "6928", "with an empty realm name, the character is still recorded (by its GUID)")
        AltGlanceDB = { chars = {
            ["Player-6928-0000BBBB"] = { name = "Sameserver", realm = "CAMWOW US1 Realm 10 RP", faction = "Alliance", professions = { { name = "Alchemy" } } },
            ["Player-6927-0000CCCC"] = { name = "Otherserver", realm = "CAMWOW US1 Realm 9 RP PvP", faction = "Horde", professions = {} },
        } }
        local here, away = 0, 0
        for _, record in ipairs(ns.AllCharacters()) do
            if ns.OnMyRealm(record) then here = here + 1 else away = away + 1 end
        end
        check(here == 2 and away == 1, "and characters on the same server count as this realm, whatever its name: " .. here .. "/" .. away)
        check(ns.NeedText(3355) == "Sameserver needs it (Alchemy)", "so an alt on the same server is found: " .. tostring(ns.NeedText(3355)))
        AltGlanceDB, ns.db.chars, UnitGUID = nil, savedChars, savedGUID
        GetRealmName = function() return "Forever" end
        SKILLS = {}
    end
    -- AltGlance's records count too: its characters and its recipes.
    AltGlanceDB = {
        chars = { ["Player-1"] = { name = "Leatherina", realm = "Forever", faction = "Alliance",
            professions = { { name = "Leatherworking", level = 40 }, { name = "Skinning", level = 50 } } } },
        recipes = { ["Player-1"] = { Leatherworking = { list = { { name = "Handstitched Boots", reagents = { { id = 2318, n = 2 } } } } } } },
    }
    ITEMS[2318] = ITEMS[2318] or { name = "Light Leather", q = 1, stack = 20, price = 15, class = 7, sub = 0 }
    local leatherina
    for _, need in ipairs(ns.WhoNeeds(2318)) do if need.name == "Leatherina" then leatherina = need end end
    check(leatherina and leatherina.profession == "Leatherworking" and not leatherina.later, "AltGlance's characters and recipes count too")
    AltGlanceDB = nil
    -- Nothing marked to sell without a known auction price.
    store.prices[2589], store.seen[2589] = nil, nil
    local _, unpricedStats = ns.TidyPlan()
    local advice = {}
    for _, item in ipairs(ns.TidySummary(unpricedStats, 0).todo) do advice[#advice + 1] = item[1] end
    advice = table.concat(advice, " | ")
    check(advice:find("Open the auction house once: 2 stacks of unused materials need a price.", 1, true)
        and not advice:find("Press Tidy now", 1, true), "with nothing to move it still says what to do: " .. advice)
    store.prices[2589], store.seen[2589] = 10, now

    -- The window, and leaving a line out.
    ns.ShowTidy(true)
    local window = ns.TidyWindow()
    check(window and window:IsShown(), "the plan opens beside the bank")
    window:Hide()
    AFTERS = {}
    Fire("BANKFRAME_OPENED")
    local pending = AFTERS
    AFTERS = {}
    for _, fn in ipairs(pending) do fn() end
    check(window:IsShown(), "it opens with the bank (the next frame), not after the bank's restacking")
    AFTERS = {}
    local _, seenStats = ns.TidyPlan()
    local insight = {}
    for _, line in ipairs(ns.TidyInsights(seenStats, 5)) do insight[#insight + 1] = line[1] end
    insight = table.concat(insight, " | ")
    local card = ns.TidySummary(seenStats, 5)
    check(card.space == "Bank 4 / 10     Bags 13 free" and card.crafters:find("^2 characters, 2 crafters"),
        "the card: space, and crafters as one short line (realm and faction only): " .. card.crafters)
    do
        local was = ns.PadHints.PadUI
        ns.PadHints.PadUI = function() return true end
        local named = ns.TidySummary(seenStats, 5).crafters
        ns.PadHints.PadUI = was
        check(named:find("(you)|r: ", 1, true) and named:find("  /  ", 1, true) and not named:find("hover", 1, true),
            "with a controller, who crafts what stands on the page: " .. named)
    end
    local todo = {}
    for _, item in ipairs(card.todo) do todo[#todo + 1] = item[1] end
    todo = table.concat(todo, " | ")
    check(todo:find("^Press Tidy now: 5 moves") and todo:find("Mail Sylvie 1 material: Wild Steelbloom x5 (1 still in the bank", 1, true)
        and todo:find("Sell 1 to a vendor", 1, true), "and a numbered to-do list: " .. todo)
    check(card.holds == "1 for your alts, 1 to sell, 2 other items.", "and what's in the bank, in plain words: " .. card.holds)
    local everyone = ns.TidyCharacters()
    check(#everyone == 2 and everyone[1].name == "Berta" and everyone[1].you and everyone[1].professions == "Tailoring 130" and everyone[1].crafts == "Tailoring 130",
        "hovering it lists everyone here, you first, with profession levels")
    BankFrame = CreateFrame("Frame"); BankFrame:Show()
    ns.UpdateTidyButton(#ns.CurrentTidyPlan())
    check(ns.TidyButton():IsShown() and ns.TidyButton().label:GetText() == "JunkMate: tidy (" .. #ns.CurrentTidyPlan() .. ")",
        "a button under the bank shows how many moves the plan has")
    plan = ns.CurrentTidyPlan()
    for _, row in ipairs(plan) do if row.item.itemID == 4306 then row.on = false end end

    -- Doing it.
    local made = {}
    local realTicker = C_Timer.NewTicker
    C_Timer.NewTicker = function(_, fn) made[#made + 1] = fn; return { Cancel = function() end } end
    USED = {}
    C_Container.UseContainerItem = function(bag, slot) USED[#USED + 1] = bag .. ":" .. slot end
    ns.RunTidy(plan)
    for _ = 1, 20 do for _, fn in ipairs(made) do fn({ Cancel = function() end }) end end
    C_Timer.NewTicker = realTicker
    local used = table.concat(USED, " ")
    check(used:find("0:1", 1, true) and used:find("0:2", 1, true) and not used:find("0:3", 1, true)
        and used:find("-1:1", 1, true) and used:find("-1:2", 1, true) and not used:find("-1:3", 1, true) and not used:find("-1:4", 1, true),
        "Tidy now moves each ticked line, and not the one left out: " .. used)
    check(not (ns.db.sellMarked and ns.db.sellMarked[2589]), "the linen is never marked to sell (0.51.3)")
    check(PRINTED[#PRINTED]:find("Mail Sylvie their materials from a mailbox", 1, true), "and it says to mail the alt: " .. PRINTED[#PRINTED])
    check(ns.ItemNames({ { "Silk Cloth", 5 }, { "Copper Ore", 1 }, { "Silk Cloth", 3 } }) == "Silk Cloth x8, Copper Ore",
        "chat names what was sold, same items added together")
    check(ns.ItemNames({ { "A" }, { "B" }, { "C" } }, 2) == "A, B and 1 more", "and a long list ends with how many more")

    -- To-do lines name the items, with their colour; borders mark them in the bags.
    do
        local summary = ns.TidySummary({ bankUsed = 0, bankSlots = 28, auction = { n = 2, value = 500 }, vendor = { n = 0, value = 0 },
            disenchant = 0, alts = {}, unpriced = 0, mine = {}, recipes = 0, bankOther = 0, bankAlt = 0, bankSell = 0,
            names = { auction = { { "Silk Cloth", 8 }, { "Iron Ore", 5 } }, vendor = {}, disenchant = {}, alt = {} },
            inBank = { auction = 1, vendor = 0, disenchant = 0, alt = {} } }, 0)
        local line
        for _, item in ipairs(summary.todo) do if item.group == "auction" then line = item[1] end end
        local marksOnly = ns.TidySummary({ bankUsed = 0, bankSlots = 28, auction = { n = 0, value = 0 }, vendor = { n = 0, value = 0 },
            disenchant = 0, alts = {}, unpriced = 0, mine = {}, recipes = 0, bankOther = 0, bankAlt = 0, bankSell = 0 }, 0, 2)
        local nothing = ns.TidySummary({ bankUsed = 0, bankSlots = 28, auction = { n = 0, value = 0 }, vendor = { n = 0, value = 0 },
            disenchant = 0, alts = {}, unpriced = 0, mine = {}, recipes = 0, bankOther = 0, bankAlt = 0, bankSell = 0 }, 0, 0)
        check(#nothing.todo == 1 and nothing.todo[1][1]:find("Nothing to do", 1, true) and nothing.todo[1].done,
            "with nothing to do, that line isn't a thing to do (the minimap icon showed 1)")
        check(marksOnly.todo[1][1]:find("Press Tidy now: 2 to mark for selling", 1, true),
            "with only things to mark, the to-do still says to press Tidy now: " .. marksOnly.todo[1][1])
        check(line and line:find("Silk Cloth x8, Iron Ore x5 (1 still in the bank", 1, true) and line:find("JunkMate\\art\\auction.tga", 1, true),
            "the auction to-do names its items, says what's in the bank, and has its color: " .. tostring(line))
        ContainerFrame1 = CreateFrame("Frame", "ContainerFrame1"); ContainerFrame1:Show()
        rawset(ContainerFrame1, "GetID", function() return 0 end)
        local button = CreateFrame("Button", "ContainerFrame1Item1", ContainerFrame1); button:Show()
        rawset(button, "GetID", function() return 1 end)
        rawset(button, "GetParent", function() return ContainerFrame1 end)
        local realGroups = ns.SlotGroups
        ns.SlotGroups = function() return { ["0:1"] = "auction" } end
        check(ns.RefreshTidyBorders() == 1 and button.jmBorder and button.jmBorder:IsShown(), "and a colored border marks that item in the bags")
        check(button.jmBorder.picture.__texture == nil or tostring(button.jmBorder.picture.__texture):find("auction.tga", 1, true), "with its picture")
        check(select(7, JunkMate_TidyBorder(0, 1)) == "Interface\\AddOns\\JunkMate\\art\\auction.tga", "and says which picture, for BagMate's key")
        for _, group in ipairs({ "bank", "alt", "auction", "vendor", "disenchant" }) do
            local file = io.open(ADDON_DIR .. "/art/" .. group .. ".tga", "rb")
            local head = file and file:read(18)
            check(head and #head == 18 and head:byte(3) == 2 and head:byte(13) == 32 and head:byte(15) == 32 and head:byte(17) == 32, "the picture for " .. group .. " is there, 32 by 32 with see-through parts")
            file:close()
        end
        ns.SlotGroups = function() return {} end
        ns.RefreshTidyBorders()
        check(not button.jmBorder:IsShown(), "and goes once there's nothing to do with it")
        -- The bank window too: its own slots, and a tabbed panel's slots found inside it.
        BankFrame = CreateFrame("Frame", "BankFrame"); BankFrame:Show()
        local own = CreateFrame("Button", "BankFrameItem2"); own:Show()
        rawset(own, "GetID", function() return 2 end)
        rawset(own, "GetBagID", function() return 0 end)
        local holder = CreateFrame("Frame"); holder:Show()
        rawset(holder, "GetBagID", false); rawset(holder, "GetBankTabID", false); rawset(holder, "GetObjectType", function() return "Frame" end)
        local tabbed = CreateFrame("Button"); tabbed:Show()
        rawset(tabbed, "GetBankTabID", function() return 6 end)
        rawset(tabbed, "GetContainerSlotID", function() return 3 end)
        rawset(holder, "GetChildren", function() return tabbed end)
        rawset(BankFrame, "GetChildren", function() return holder end)
        ns.SlotGroups = function() return { ["-1:2"] = "vendor", ["6:3"] = "alt", ["0:2"] = "auction" } end
        check(ns.RefreshTidyBorders() == 2 and own.jmBorder:IsShown() and tabbed.jmBorder:IsShown(),
            "borders mark the bank's own slots and a tabbed bank panel's slots")
        local c = ns.TidyBorderCheck()
        check(c.buttons == 3 and c.mapped == 3 and c.marked == 2 and c.bankMarked == 2, "and the border check counts them")
        BankFrame:Hide(); BankFrame = nil; _G.BankFrameItem2 = nil
        ns.SlotGroups = realGroups
        -- A green arrow on upgrades, judged by SwiftQuest.
        local realContainer = C_Container
        C_Container = setmetatable({ GetContainerItemLink = function(bag, slot) return bag == 0 and slot == 1 and "item:701" or nil end },
            { __index = realContainer })
        check(ns.ApplyUpgradeMarks() == 0, "without SwiftQuest, nothing is marked as an upgrade")
        SwiftQuest_IsUpgrade = function(link) return link == "item:701", "over your Flimsy Chain Bracers: +14 armor" end
        check(ns.ApplyUpgradeMarks() == 1 and button.jmUpgrade and button.jmUpgrade:IsShown(), "with SwiftQuest, an upgrade in the bags gets a green arrow")
        check(button.jmUpgrade.arrow and JunkMate_MarksUpgrades() == true, "drawn with the game's own arrow, and BagMate can ask whether the marks are on")
        ns.db.upgradeMarks = false
        check(ns.ApplyUpgradeMarks() == 0 and not button.jmUpgrade:IsShown(), "and the option turns the marks off")
        check(JunkMate_MarksUpgrades() == false, "for BagMate too")
        ns.db.upgradeMarks = true
        SwiftQuest_IsUpgrade, C_Container = nil, realContainer
        -- A padlock on what you keep.
        C_Container = setmetatable({ GetContainerItemInfo = function(bag, slot) return bag == 0 and slot == 1 and { itemID = 9001, quality = 1 } or nil end },
            { __index = realContainer })
        check(ns.ApplyKeepMarks() == 0 and not button.jmKept, "nothing kept: no padlock")
        ns.SetKept(9001, true)
        check(button.jmKept and button.jmKept:IsShown() and JunkMate_IsKept(9001) and not JunkMate_IsKept(9002) and not JunkMate_IsKept(nil), "a kept item shows a padlock in the bags at once")
        ns.SetKept(9001, false)
        check(not button.jmKept:IsShown(), "and loses it when you stop keeping it")
        C_Container = realContainer
        ContainerFrame1:Hide()
    end

    -- Straight to the bank: a banker with only the bank to offer opens it.
    do
        local picked
        local realGossip = C_GossipInfo
        local options = { { name = "I would like to check my deposit box.", icon = 132050, gossipOptionID = 77, orderIndex = 1 } }
        C_GossipInfo = {
            GetOptions = function() return options end,
            GetAvailableQuests = function() return {} end,
            GetActiveQuests = function() return {} end,
            SelectOption = function(id) picked = id end,
        }
        check(ns.SkipBankerChat() and picked == 77, "a banker with only the bank to offer opens it straight away")
        picked = nil
        options[2] = { name = "Tell me about guilds.", icon = 132053, gossipOptionID = 78 }
        check(not ns.SkipBankerChat() and not picked, "a banker with something else to say shows the chat")
        options[2] = nil
        C_GossipInfo.GetAvailableQuests = function() return { {} } end
        check(not ns.SkipBankerChat() and not picked, "and so does one with a quest")
        C_GossipInfo.GetAvailableQuests = function() return {} end
        ns.db.skipBanker = false
        check(not ns.SkipBankerChat() and not picked, "and every banker, once it's switched off")
        ns.db.skipBanker = true

        -- With BagMate loaded, it's BagMate's setting: JunkMate's own tick
        -- no longer counts, and BagMate's is followed.
        local bagMateSkip, bagMateDealt = true, false
        BagMate_SkipBanker = function() return bagMateSkip end
        BagMate_BankerChat = function() return bagMateDealt end
        ns.db.skipBanker = false
        check(ns.SkipBankerChat() and picked == 77, "with BagMate loaded, BagMate's tick decides, not JunkMate's")
        picked = nil
        bagMateDealt = true
        check(ns.SkipBankerChat() and not picked, "BagMate deals with the banker itself when its window is in use")
        bagMateDealt, bagMateSkip = false, false
        ns.db.skipBanker = true
        check(not ns.SkipBankerChat() and not picked, "and with BagMate's tick off, JunkMate skips nothing, whatever its own says")
        -- The options row says where it's set, and clicking it says so too.
        local label
        for _, f in ipairs(Frames()) do
            if rawget(f, "Refresh") and f.__scripts.OnClick then f.Refresh() end
        end
        for _, f in ipairs(Frames()) do
            if rawget(f, "__text") and f.__text:find("Bankers: set in BagMate", 1, true) then label = f end
        end
        check(label ~= nil, "JunkMate's banker row says it's set in BagMate")
        SlashCmdList.JUNKMATE("banker")
        check(ns.db.skipBanker == true and PRINTED[#PRINTED]:find("BagMate decides this (now bankers show their chat first)", 1, true),
            "/junkmate banker points to BagMate instead of changing a tick that wouldn't count: " .. PRINTED[#PRINTED])
        BagMate_SkipBanker, BagMate_BankerChat = nil, nil
        check(ns.BagMateBanker() == nil, "without BagMate, JunkMate's own tick is back")
        C_GossipInfo = realGossip
    end

    -- The vendor half: what the tidy said to sell at a vendor is listed there.
    do
        local realMarked = ns.db.sellMarked
        ns.db.sellMarked = nil
        ns.db.toVendor = { [4306] = true }
        -- What Tidy up says about it now decides (the keep list wins).
        local realBagPlan, judged = ns.BagPlan, "vendor"
        ns.BagPlan = function() if ns.db.keep[4306] then return {} end return { [4306] = { group = judged, why = "test" } } end
        BAGS[0] = Bag({ Item(4306, 5), Item(4306, 3) }, 16)
        local realCount = C_Item.GetItemCount
        C_Item.GetItemCount = function(_, bank) return bank and 10 or 8 end
        local list, inBank = ns.VendorToSell()
        check(#list == 1 and list[1].count == 8 and #list[1].stacks == 2 and list[1].value > 0,
            "at a vendor, what the tidy said to sell there is listed, with its worth")
        check(inBank == 1, "and it says when some of it is still in the bank")
        local used = {}
        local realUse = C_Container.UseContainerItem
        C_Container.UseContainerItem = function(bag, slot) used[#used + 1] = bag .. ":" .. slot end
        ns.merchantOpen = true
        check(ns.SellVendorEntry(list[1]) == 2 and #used == 2, "Sell sells every stack of it")
        ns.merchantOpen = false
        check(ns.SellVendorEntry(list[1]) == 0, "and nothing once the vendor is closed")
        ns.KeepVendorEntry(list[1])
        check(ns.db.toVendor[4306] == nil and #(ns.VendorToSell()) == 0 and ns.db.keep[4306], "Keep takes it off the list, onto the keep list")
        ns.db.keep[4306] = nil
        ns.db.toVendor = { [4306] = true }
        C_Item.GetItemCount = function() return 0 end
        ns.VendorToSell()
        check(ns.db.toVendor[4306] == nil, "once it's sold (in neither the bags nor the bank), it's forgotten")
        ns.db.toVendor = { [4306] = true }
        C_Item.GetItemCount = function(_, bank) return bank and 10 or 8 end
        judged = "alt"
        check(#(ns.VendorToSell()) == 0 and ns.db.toVendor[4306] == nil,
            "once an alt needs it, it isn't offered at the vendor any more, and the old note is dropped")
        ns.BagPlan = realBagPlan
        C_Item.GetItemCount, C_Container.UseContainerItem = realCount, realUse
        BAGS[0] = Bag({}, 16)
        ns.db.sellMarked = realMarked
    end

    -- The auction house half: what was taken out to sell there is remembered.
    ns.db.toAuction = ns.db.toAuction or {}
    ns.db.toAuction[4306] = true
    BAGS[0] = Bag({ Item(4306, 5), Item(4306, 3) }, 16)
    local realBagPlan, judgedAH = ns.BagPlan, "auction"
    ns.BagPlan = function() return { [4306] = { group = judgedAH, why = "test" } } end
    local forSale = ns.AuctionToSell()
    check(#forSale == 1 and forSale[1].count == 8 and forSale[1].name == "Silk Cloth", "at the auction house, what the tidy set aside to sell is listed")
    judgedAH = "unsure"
    check(#(ns.AuctionToSell()) == 0 and ns.db.toAuction[4306] == nil, "but not once JunkMate isn't sure nobody needs it")
    judgedAH = "auction"
    ns.db.toAuction[4306] = true
    forSale = ns.AuctionToSell()
    local posted, picked
    AuctionHouseFrame = CreateFrame("Frame"); AuctionHouseFrame:Show()
    rawset(AuctionHouseFrame, "SetPostItem", function(_, location) posted = location end)
    ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
    local realPickup = C_Container.PickupContainerItem
    C_Container.PickupContainerItem = function(bag, slot) picked = { bag = bag, slot = slot } end
    check(ns.PutInSellSlot(forSale[1]) == "cursor" and picked and picked.bag == 0 and picked.slot == 1
        and PRINTED[#PRINTED]:find("click the auction house's sell slot", 1, true), "Sell picks it up for the sell slot: " .. PRINTED[#PRINTED])
    check(posted == nil, "and never calls the auction window's own SetPostItem (that taints it: blocked when closing)")
    C_Container.PickupContainerItem = realPickup
    -- Side panels: under the panel they dock to when there's room, else beside it.
    do
        local function Fake(bottom, right, w, h)
            local f = CreateFrame("Frame")
            f.GetBottom = function() return bottom end
            f.GetRight = function() return right end
            f.GetEffectiveScale = function() return 1 end
            f.GetWidth = function() return w end
            f.GetHeight = function() return h end
            return f
        end
        local realRight, realScale = UIParent.GetRight, UIParent.GetEffectiveScale
        UIParent.GetRight = function() return 1280 end
        UIParent.GetEffectiveScale = function() return 1 end
        check(ns.DockPanel(Fake(nil, nil, 280, 200), Fake(500, 700, 280, 300)) == "below", "a side panel goes under its dock when there's room")
        check(ns.DockPanel(Fake(nil, nil, 280, 200), Fake(150, 700, 280, 300)) == "beside", "and beside it when there isn't (handheld)")
        UIParent.GetRight, UIParent.GetEffectiveScale = realRight, realScale
    end
    -- Without AuctionMate, JunkMate prices it: 1c under the game's live lowest.
    local typed
    AuctionHouseFrame.CommoditiesSellFrame = CreateFrame("Frame"); AuctionHouseFrame.CommoditiesSellFrame:Show()
    AuctionHouseFrame.CommoditiesSellFrame.PriceInput = { SetAmount = function(_, copper) typed = copper end }
    local realAH = C_AuctionHouse
    C_AuctionHouse = {
        GetNumCommoditySearchResults = function() return 2 end,
        GetCommoditySearchResultInfo = function(_, i) return ({ { unitPrice = 2000 }, { unitPrice = 1995, containsOwnerItem = false } })[i] end,
    }
    AFTERS = {}
    check(ns.PricesItself(), "(no AuctionMate here: JunkMate prices)")
    ns.PutInSellSlot(forSale[1])
    Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 4306)
    local pending = AFTERS; AFTERS = {}
    for _, fn in ipairs(pending) do fn() end
    check(typed == 1994 and PRINTED[#PRINTED]:find("Priced Silk Cloth at 19s 94c each (1c under the lowest listing, 19s 95c)", 1, true),
        "without AuctionMate, JunkMate prices it 1c under the live lowest and says so: " .. PRINTED[#PRINTED])
    C_AuctionHouse = realAH
    AuctionMateDB = {}
    check(not ns.PricesItself(), "with AuctionMate installed, it leaves the pricing to AuctionMate")
    AuctionMateDB = { enabled = false }
    check(ns.PricesItself(), "but prices again when AuctionMate is switched off")
    AuctionMateDB = nil
    Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function() return 3000 end } } }
    check(JunkMate_AuctionPrice(4306) == 3000, "other addons can ask it for a recent auction price")
    check(ns.PricesItself(), "with Auctionator but not AuctionMate, JunkMate still prices it")
    typed = nil
    check(select(2, ns.ApplyPrice(4306, "Silk Cloth", ns.FreshAuctionPrice(4306), false, "Auctionator's price")) == 2999
        and PRINTED[#PRINTED]:find("1c under Auctionator's price, 30s", 1, true), "falling back to Auctionator's price: " .. PRINTED[#PRINTED])
    Auctionator = nil
    ns.UpdateAuctionPanel()
    check(ns.AuctionPanel():IsShown(), "and the panel shows beside the auction house")
    AuctionHouseFrame:Hide(); ns.UpdateAuctionPanel()
    check(not ns.AuctionPanel():IsShown(), "and goes with it")
    ns.BagPlan = realBagPlan
    BAGS[0] = Bag({}, 16)
    local realCount = C_Item.GetItemCount
    C_Item.GetItemCount = function() return 0 end
    ns.AuctionToSell()
    check(ns.db.toAuction[4306] == nil, "once it's posted (in neither the bags nor the bank), it's forgotten")
    C_Item.GetItemCount, AuctionHouseFrame, ItemLocation = realCount, nil, nil

    -- A crafting material marked to sell by an older JunkMate isn't sold
    -- (0.51.3: crafting materials are never junk).
    BAGS[-1] = {}
    BAGS[0] = Bag({ Item(2589, 20) }, 16)
    ns.db.sellMarked = ns.db.sellMarked or {}
    ns.db.sellMarked[2589] = true
    ns.InvalidateSurvey()
    local item = ns.Survey(true).bySlot["0:1"]
    check(not item.marked and item.tier == nil, "a crafting material marked to sell before 0.51.3 is kept")
    check(ns.JunkToSell() == 0, "and nothing is counted to sell")
    ns.db.sellMarked[2589] = nil

    -- At a mailbox: fill the mail to the alt.
    BAGS[0] = Bag({ Item(3355, 5), Item(2592, 3) }, 16)
    local list = ns.MailForAlts()
    check(#list == 1 and list[1].name == "Sylvie" and #list[1].items == 1, "at a mailbox, the alt's materials are listed for them")
    MailFrame = CreateFrame("Frame"); MailFrame:Show()
    ns.mailOpen = true
    AltGlanceMailPanel = CreateFrame("Frame"); AltGlanceMailPanel:Show()
    ns.UpdateMailPanel()
    check(ns.MailPanel():IsShown() and ns.MailPanel().__point[2] == AltGlanceMailPanel, "with AltGlance's Send materials panel there, JunkMate's goes under it")
    AltGlanceMailPanel:Hide()
    ns.UpdateMailPanel()
    check(ns.MailPanel().__point[2] == MailFrame, "and beside the mailbox otherwise")
    -- Walking away without the game saying the mailbox closed: it goes anyway.
    ns.mailOpen = false
    ns.MailPanel().__scripts.OnUpdate(ns.MailPanel(), 1)
    check(not ns.MailPanel():IsShown(), "the mailbox panel goes once the mailbox isn't open, said or not")
    ns.mailOpen = true
    ns.UpdateMailPanel()
    -- Dragged somewhere: it stays there.
    ns.db.panelPoints = { JunkMateMailHelp = { "CENTER", "CENTER", 10, 20 } }
    check(ns.DockPanel(ns.MailPanel(), nil, MailFrame) == "moved" and ns.MailPanel().__point[1] == "CENTER", "a panel you've dragged stays where you put it")
    SlashCmdList.JUNKMATE("panels reset")
    check(ns.db.panelPoints == nil and ns.DockPanel(ns.MailPanel(), nil, MailFrame) == "fallback", "until /junkmate panels reset")
    -- Away from the bank: the to-do list from the bank as last seen, and your bags now.
    do
        ns.bankOpen = true
        BAGS[-1] = Bag({ Item(3355, 5) }, 28)
        check(ns.SnapshotBank(), "the bank is remembered while it's open")
        ns.bankOpen = false
        BAGS[-1] = Bag({}, 28)
        local snapshot = ns.BankSnapshot()
        check(snapshot and #snapshot.items == 1 and snapshot.items[1].inBank and snapshot.slots == 28, "and kept once it's closed")
        ns.TidyTodoChanged(0)
        local list = ns.TidyTodo()
        local text = ""
        for _, line in ipairs(list and list.lines or {}) do text = text .. line[1] .. " | " end
        check(list and not list.atBank and text:find("At the bank, press Tidy now: 2 moves", 1, true) and text:find("Wild Steelbloom", 1, true),
            "away from the bank the to-do list still says what to do there: " .. text)
        ns.UpdateTidyIcon()
        check(ns.tidyIcon:IsShown() and ns.tidyIconCount:GetText() == tostring(list.count), "and the minimap icon shows how many things there are to do")
        ns.ToggleTidyTodo()
        check(ns.TidyTodoPanel():IsShown(), "clicking it keeps the list on screen")
        do
            local todoPanel, height = ns.TidyTodoPanel(), nil
            rawset(todoPanel, "SetHeight", function(_, h) height = h end)
            rawset(todoPanel.footer, "GetStringHeight", function() return 40 end)
            ns.RefreshTidyTodoPanel()
            check(height and height >= 32 + 4 + 40 + 12, "the panel grows to fit a footer that wraps: " .. tostring(height))
        end
        ns.ToggleTidyTodo()
        ns.db.bankSnapshots = nil
        ns.TidyTodoChanged(0)
        check(ns.TidyTodo() == nil, "before the bank has ever been opened there's no list (the icon says to open it)")
    end
    -- Characters you no longer have.
    ns.db.chars["Forever-Oldie"] = { name = "Oldie", realm = "Forever", faction = "Alliance", professions = { { name = "Alchemy", level = 10 } }, profVersion = 2 }
    SlashCmdList.JUNKMATE("forget old")
    check(ns.db.chars["Forever-Oldie"] == nil and PRINTED[#PRINTED]:find("Forgot Oldie", 1, true), "/junkmate forget removes a character you no longer have")
    SlashCmdList.JUNKMATE("forget zzz")
    check(PRINTED[#PRINTED]:find("Nobody forgotten", 1, true), "and says so when nobody matches")
    -- Removed in AltGlance before it told JunkMate: not seen since JunkMate 0.39, and AltGlance no longer has them.
    AltGlanceDB = { chars = { ["Player-6928-0002"] = { name = "Kept", realm = "Forever", faction = "Alliance", professions = {} } } }
    ns.db.chars["Player-6928-0009"] = { name = "Deleted", realm = "Forever", faction = "Alliance", professions = {} }
    local deletedSeen = false
    for _, record in ipairs(ns.AllCharacters()) do if record.name == "Deleted" then deletedSeen = true end end
    check(not deletedSeen, "a character AltGlance removed earlier isn't asked about any more")
    ns.db.chars["Player-6928-0009"], AltGlanceDB = nil, nil
    -- Deleted characters go by themselves, with none of the other addons there:
    -- the game's own names for the account.
    do
        local savedChars, savedGlance, realTime = ns.db.chars, AltGlanceDB, GetTime
        local realGuid = UnitGUID
        UnitGUID = function() return "Player-6928-0001" end
        local me = ns.MyCharacter()
        local server = me:match("^Player%-(%d+)%-")
        local now, account, faction = 5000, {}, UnitFactionGroup("player")
        GetTime = function() return now end
        AltGlanceDB = nil
        local gone, kept = "Player-" .. server .. "-0EE1", "Player-" .. server .. "-0EE2"
        local function New(first) return { name = first, fullName = first .. " Wolf", faction = faction, server = server, professions = {}, profVersion = 2, seen = 100 } end
        ns.db.chars = { [me] = savedChars[me], [gone] = New("Gone") }
        local mine = "Mine Wolf"
        ns.db.chars[me] = ns.db.chars[me] or New("Mine")
        ns.db.chars[me].fullName = mine
        local function Has(key) for _, e in ipairs(ns.AllCharacters()) do if e.key == key then return true end end return false end
        local function After(seconds) now = now + seconds; return ns.CheckAccount() end
        After(0); After(100)
        check(Has(gone), "alone: a client that can't say: nobody goes")
        Enum.AutoCompleteEntryFlag = { AccountCharacter = 128 }
        C_AutoComplete = { IsRecognizedName = function(name) return account[name] == true end, GetAutoCompleteResults = function() return {} end }
        After(0); After(100)
        check(Has(gone), "alone: the game knows nobody yet: nobody goes")
        -- One other character, and it was deleted: slower, but it goes.
        account["Gone Wolf"] = true
        After(0)
        account["Gone Wolf"] = nil
        After(1); After(61); After(61)
        check(Has(gone), "alone: your only other one isn't dropped on one day's word")
        ns.db.known[gone] = time() - 90000; After(1)
        check(After(61) == true and not Has(gone), "alone: the next day it is")
        account["Gone Wolf"] = true
        check(After(1) == true and Has(gone), "alone: known to the game again: back")
        -- More characters: two answers do.
        ns.db.chars[kept] = New("Kept")
        account = { ["Kept Wolf"] = true }
        After(0); After(6)
        check(not Has(gone) and Has(kept), "alone: a deleted one goes, the other stays")
        check(ns.db.accountCheck.known == 1 and ns.db.accountCheck.unknown == 1, "alone: what the game said is noted")
        After(61)
        check(ns.db.chars[gone] == nil and ns.db.chars[kept], "alone: and a minute later nothing is kept of them")
        -- Another realm or faction: the game's names don't reach there, so never judged.
        local far, foe = "Player-" .. (tonumber(server) + 1) .. "-0EE3", "Player-" .. server .. "-0EE4"
        ns.db.chars[far], ns.db.chars[foe] = New("Far"), New("Foe")
        ns.db.chars[far].server, ns.db.chars[foe].faction = tostring(tonumber(server) + 1), faction == "Horde" and "Alliance" or "Horde"
        After(1); After(100)
        check(not ns.db.absent[far] and not ns.db.absent[foe], "alone: other realms and factions are left alone")
        -- Nobody else at all.
        ns.db.chars = { [me] = ns.db.chars[me] }
        check(ns.CheckAccount() == false, "alone: one character only: nothing to do")
        C_AutoComplete, Enum.AutoCompleteEntryFlag, GetTime = nil, nil, realTime
        ns.db.chars, AltGlanceDB, ns.db.absent, UnitGUID = savedChars, savedGlance, nil, realGuid
    end
    ns.MailPanel():Hide()
    MailFrame, AltGlanceMailPanel = nil, nil
    local attached, sent = {}, nil
    ClickSendMailItemButton = function(index) attached[#attached + 1] = index end
    C_Container.PickupContainerItem = function() end
    SendMail = function(to, subject) sent = { to = to, subject = subject } end
    SendMailFrame = CreateFrame("Frame"); SendMailFrame:Hide()
    check(not ns.SendMailTo(list[1]) and not sent, "Send needs the Send Mail tab open (JunkMate doesn't click the game's tabs)")
    check(not ns.MailSendReady(), "and the panel's Send buttons are grayed out until then")
    SendMailFrame:Show()
    list[1].fullName = "Sylvie Oakhill"
    check(ns.SendMailTo(list[1]) and #attached == 1 and sent.to == "Sylvie Oakhill" and sent.subject == "Alchemy materials",
        "Send attaches the alt's materials and sends the mail itself, to their full name")
    SendMail, SendMailFrame = nil, nil

    GetRealmName, UNITS.player, C_Container.UseContainerItem, C_Container.PickupContainerItem, CursorHasItem = realRealm, realPlayer, realUse, realPickup, realCursor
    SendMailNameEditBox, SendMailSubjectEditBox, ClickSendMailItemButton = nil, nil, nil
    ns.db.sellMarked, ns.db.chars, ns.db.reagentUse = nil, nil, nil
    ns.bankOpen = false
    if window then window:Hide() end
    Fire("BANKFRAME_CLOSED")
    check(not ns.TidyButton():IsShown(), "and goes with the bank")
    BankFrame = nil
    BAGS[-1] = nil
    for bag = 5, 11 do BAGS[bag] = nil end
    for bag = 0, 4 do BAGS[bag] = {} end
    ns.InvalidateSurvey()
end

-- 0.47.3: bag changes are counted once things settle, and not mid-fight.
do
    local runs = 0
    local function Count() runs = runs + 1 end
    AFTERS = {}
    for _ = 1, 5 do ns.Soon("test", 0.5, Count) end
    check(#AFTERS == 1, "five changes in a row wait on one timer")
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
    check(runs == 1, "and the work is done once")
    IN_COMBAT = true
    ns.Soon("test", 0.5, Count, true)
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
    check(runs == 1, "mid-fight, work that can wait does")
    IN_COMBAT = false
    Fire("PLAYER_REGEN_ENABLED")
    check(runs == 2, "and is done when the fight ends")
    ns.Soon("test", 0.5, Count)
    ns.FlushSoon()
    for _, fn in ipairs(AFTERS) do fn() end
    AFTERS = {}
    check(runs == 3, "flushing runs it once, and the timer finds nothing left")
end

-- 0.55.0: a panel that comes up by itself has no Y button until your
-- thumbs have stopped, and says so by not showing the Y yet.
do
    local panel, button = CreateFrame("Frame"), CreateFrame("Button")
    button.GetParent = function() return panel end
    ns.DPad.Go(button, -5)
    panel:Show(); button:Show(); button.IsEnabled = function() return true end
    check(ns.DPad.GoTarget() == button, "(Y presses a panel's green button)")
    ns.DPad.Wait(panel, 1)
    check(ns.DPad.GoTarget() ~= button, "not while the panel still waits")
    HandsOff(1)
    check(ns.DPad.GoTarget() == button, "and then it does")
    button:Hide()
    local waits, realWait = {}, ns.DPad.Wait
    ns.DPad.Wait = function(frame, seconds) waits[frame] = seconds end
    local realList, realOpen, realFrame = ns.VendorToSell, ns.merchantOpen, MerchantFrame
    ns.VendorToSell = function() return {}, 1 end
    ns.merchantOpen, MerchantFrame = true, CreateFrame("Frame"); MerchantFrame:Show()
    if ns.VendorPanel() then ns.VendorPanel():Hide() end
    ns.UpdateVendorPanel()
    check(ns.VendorPanel() and waits[ns.VendorPanel()] == 1, "the vendor panel waits before Y is Sell all")
    waits = {}
    ns.UpdateVendorPanel()
    check(next(waits) == nil, "but not each time its list changes")
    ns.VendorPanel():Hide()
    ns.VendorToSell, ns.merchantOpen, MerchantFrame, ns.DPad.Wait = realList, realOpen, realFrame, realWait
end

-- 0.47.3: the saved auction prices don't grow forever.
do
    local now = 100 * 86400 * 10
    ns.db.auction = {
        ["-Alliance"] = { prices = { [1] = 5, [2] = 6 }, seen = { [1] = now, [2] = now } },
        ["Realm-Alliance"] = { prices = { [1] = 5, [2] = 6, [3] = 7 }, seen = { [1] = now - 91 * 86400, [2] = now - 10 * 86400 } },
    }
    local gone = ns.PruneAuctionStore(now)
    local kept = ns.db.auction["Realm-Alliance"]
    check(ns.db.auction["-Alliance"] == nil, "a store under an empty realm name is let go")
    check(kept and kept.prices[1] == nil and kept.seen[1] == nil and kept.prices[2] == 6, "prices unseen for 90 days go, recent ones stay")
    check(kept.prices[3] == 7, "a price with no time noted is left alone")
    check(gone == 3, "and it counts what went: " .. tostring(gone))
end


-- 0.49.0: a short /junkmate help, tips on every option row (mouse and
-- controller), and the ammo row only for classes that use ammo.
do
    local realPadUsed = ns.PadUsed
    ns.PadUsed = function() return false end
    -- ErrorLog.lua adds its own "errors" line to any help: left out here.
    local function Said(from)
        local lines = {}
        for i = from + 1, #PRINTED do
            if not PRINTED[i]:find("/junkmate errors", 1, true) then lines[#lines + 1] = PRINTED[i] end
        end
        return lines
    end
    local before = #PRINTED
    SlashCmdList.JUNKMATE("help")
    local said = Said(before)
    check(#said >= 6 and #said <= 10, "/junkmate help shows the everyday few: " .. #said .. " lines")
    check(said[#said]:find("/junkmate help all %- every command$"), "and ends by saying how to see them all: " .. said[#said])
    check(said[#said - 1]:find("Hold Shift", 1, true), "a mouse player is told about Shift")
    ns.PadUsed = function() return true end
    before = #PRINTED
    SlashCmdList.JUNKMATE("help")
    local padLines = table.concat(PRINTED, "\n", before + 1, #PRINTED)
    check(padLines:find("/junkmate skip", 1, true) and not padLines:find("Shift", 1, true), "a controller player is told about skip instead")
    ns.PadUsed = realPadUsed
    before = #PRINTED
    SlashCmdList.JUNKMATE("help all")
    check(#PRINTED - before >= 30, "/junkmate help all still lists every command: " .. (#PRINTED - before))
    check(table.concat(PRINTED, "\n", before + 1, #PRINTED):find("/junkmate autoprice", 1, true), "including the rare ones")

    if not JunkMateOptions:IsShown() then ns.ToggleOptions() end
    local rows = {}
    for _, f in ipairs(Frames()) do
        if rawget(f, "Refresh") and f.__scripts.OnClick then rows[#rows + 1] = f end
    end
    local missing = {}
    for index, row in ipairs(rows) do
        local tip = row.tip
        if type(tip) == "function" then tip = tip() end
        if type(tip) ~= "string" or tip == "" or not row.__scripts.OnEnter or not row.__scripts.OnLeave then missing[#missing + 1] = index end
    end
    check(#rows == 35 and #missing == 0, "every option row has a one-line tip on hover (missing: " .. table.concat(missing, ",") .. ")")

    local added
    GameTooltip.AddLine = function(_, text) added = text end
    GameTooltip.GetOwner = function(self) return self.__owner and self.__owner[1] end
    GameTooltip.__shown = false
    rows[1].__scripts.OnEnter(rows[1])
    check(GameTooltip.__shown and GameTooltip.__text == "Sell junk when a vendor opens" and added == rows[1].tip,
        "hovering a row shows its name and tip: " .. tostring(added))
    rows[1].__scripts.OnLeave(rows[1])
    check(not GameTooltip.__shown, "and moving off hides it")

    -- The controller's cursor: arriving on a row shows its tip, moving on hides it.
    GameTooltip.__shown, added = false, nil
    AFTERS = {}
    JunkMateOptions.SmartNavigationOnSelect(JunkMateOptions, rows[2])
    for _, fn in ipairs(AFTERS) do fn() end
    check(GameTooltip.__shown and added == rows[2].tip, "the controller's cursor arriving on a row shows its tip too")
    AFTERS = {}
    JunkMateOptions.SmartNavigationOnSelect(JunkMateOptions, JunkMateOptions)
    check(not GameTooltip.__shown, "and it goes when the cursor moves on")

    -- The banker row's tip follows who owns the setting.
    local bagMate = ns.BagMateBanker
    ns.BagMateBanker = function() return true end
    check(rows[29].tip():find("BagMate", 1, true), "with BagMate the banker tip says it's BagMate's setting")
    ns.BagMateBanker = bagMate

    -- Ammo: hunters, warriors and rogues see the row; others don't, and the
    -- rows under it move up.
    local realClass = UnitClass
    UnitClass = function() return "Mage", "MAGE" end
    ns.RefreshOptions()
    check(not rows[26]:IsShown(), "a mage doesn't see the ammo row")
    check(rows[28].__point[3] == -306, "and the row under it moves up into its place")
    check(rows[8].__point[3] == -496, "the tooltip rows stay where they are")
    for _, class in ipairs({ "HUNTER", "WARRIOR", "ROGUE" }) do
        UnitClass = function() return "x", class end
        ns.RefreshOptions()
        assert(rows[26]:IsShown() and rows[28].__point[3] == -334, class)
    end
    check(true, "hunters, warriors and rogues see it, in its place")
    UnitClass = realClass
    GameTooltip.AddLine, GameTooltip.GetOwner = nil, nil
end

-- 0.23.1: someone who already had JunkMate keeps their settings and gets no welcome.
do
    for _, f in ipairs(Frames()) do f.__events = {} end
    JunkMateDB = { sellJunk = true, repair = true }
    local again = LoadAddon(ADDON_DIR, "JunkMate")
    -- From here on this copy is the one the game's events reach.
    LIVE_NS = again
    Fire("ADDON_LOADED", "JunkMate")
    check(again.db.sellExtras == true and again.db.welcomed == true and not again.Welcome(),
        "an existing install keeps selling outgrown food and gets no welcome")
    check(not again.db.howToDue, "nor How to use by itself")
end

-- 0.45.2: a map pin's position as Forever gives it (plain x and y) is read too.
do
    local x, y = ns.XY({ x = 0.25, y = 0.75 })
    check(x == 0.25 and y == 0.75, "a plain position table is read")
    local vx, vy = ns.XY({ GetXY = function() return 0.1, 0.2 end })
    check(vx == 0.1 and vy == 0.2, "and so is a position object")
    check(ns.XY(nil) == nil, "and nothing at all gives nothing, without an error")
end

-- 0.46.0: with SwiftQuest, "is it an upgrade?" is its answer.
do
    SwiftQuest_IsUpgrade = function(link) if link == "item:9001" then return true, "over your Old Gloves: +6 armor" end return false, "not better than your Old Gloves (-2 armor)" end
    local up, why = ns.IsUpgrade({ classID = 4, link = "item:9001", equipLoc = "INVTYPE_HAND", itemLevel = 1 }, {})
    check(up == true and why == "over your Old Gloves: +6 armor", "SwiftQuest's verdict is used, with its reason")
    up = ns.IsUpgrade({ classID = 4, link = "item:9002", equipLoc = "INVTYPE_HAND", itemLevel = 99 }, {})
    check(up == false, "even when the item level alone would say otherwise")
    check(ns.IsUpgrade({ classID = 7, link = "item:9001" }, {}) == false, "and only gear is asked about")
    SwiftQuest_IsUpgrade = nil
end

-- 0.48.0: an Options > AddOns page, a Shift hint only for mouse players,
-- and the options window remembers where it was put.
do
    check(SETTINGS_PAGES[1] and SETTINGS_PAGES[1].name == "JunkMate", "JunkMate has a page in Options > AddOns")
    check(SECURE_ATTRIBUTES.type == "click" and SECURE_ATTRIBUTES.clickbutton == SettingsPanel.CloseButton,
        "its button closes the game's Settings with a secure click on the game's own Close (never HideUIPanel)")
    if JunkMateOptions:IsShown() then ns.ToggleOptions() end
    NOW = (NOW or 0) + 10
    ns.settingsButton.__scripts.PostClick(ns.settingsButton, "LeftButton", false)
    check(JunkMateOptions:IsShown(), "and then opens JunkMate's options")
    ns.settingsButton.__scripts.PostClick(ns.settingsButton, "LeftButton", true)
    check(JunkMateOptions:IsShown(), "the down and up of one press open it once, not open and close")

    local realPadUsed = ns.PadUsed
    ns.PadUsed = function() return false end
    check(ns.SkipHint():find("Hold Shift", 1, true), "mouse players are told to hold Shift")
    ns.PadUsed = function() return true end
    check(not ns.SkipHint():find("Shift", 1, true) and ns.SkipHint():find("Skip JunkMate at the next vendor or bank", 1, true),
        "controller players are pointed at the skip key binding instead")
    ns.PadUsed = realPadUsed

    JunkMateOptions.__scripts.OnDragStop(JunkMateOptions)
    check(type(ns.db.optionsPoint) == "table" and ns.db.optionsPoint[1] == "CENTER", "moving the options window saves where it is")
end

-- 0.50.0: the always-sell list.
do
    local ns = LIVE_NS or ns
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function Bag(list, size)
        local bag = {}
        for i = 1, size do bag[i] = list[i] or false end
        return bag
    end
    local function Said() return PRINTED[#PRINTED] or "" end
    local function SaidSince(from) return table.concat(PRINTED, " | ", from + 1, #PRINTED) end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")
    LOOTS, AFTERS = {}, {}
    ns.db.keep, ns.db.alwaysSell, ns.db.sellMarked, ns.db.toVendor = {}, {}, nil, nil
    ITEMS[9061] = { name = "Odd Pebble", q = 1, price = 0, class = 15, sub = 0 }
    for bag = 1, 4 do BAGS[bag] = {} end
    BAGS[-1] = {}
    BAGS[0] = Bag({ Item(9001), Item(2589, 5), Item(9061), Item(9022) }, 16)
    ns.InvalidateSurvey()

    -- Adding and taking off: a link (shift-clicked into chat) or a name.
    SlashCmdList.JUNKMATE("sell |cffffffff|Hitem:2589::::::::22:::::|h[Linen Cloth]|h|r")
    check(ns.IsAlwaysSell(2589) and Said():find("JunkMate will sell item:2589 at every vendor", 1, true),
        "/junkmate sell with a link puts the item on the list, and says so: " .. Said())
    SlashCmdList.JUNKMATE("sell linen cloth")
    check(not ns.IsAlwaysSell(2589) and Said():find("Took item:2589 off your always-sell list", 1, true),
        "the same again, by name, takes it off: " .. Said())
    SlashCmdList.JUNKMATE("sell Linen Cloth")
    check(ns.IsAlwaysSell(2589), "a name from your bags works too")
    SlashCmdList.JUNKMATE("sell Dragon Scale")
    check(Said():find("can't find \"Dragon Scale\"", 1, true), "an item it can't find says how to give a link: " .. Said())

    -- One list or the other, never both.
    ns.db.keep[9022] = true
    local before = #PRINTED
    SlashCmdList.JUNKMATE("sell item:9022")
    check(ns.IsAlwaysSell(9022) and not ns.db.keep[9022] and SaidSince(before):find("item:9022 was on your keep list: taken off it", 1, true),
        "adding an item on the keep list takes it off that list, with a chat line: " .. SaidSince(before))
    ns.KeepVendorEntry({ itemID = 9022, name = "Cloth Gloves" })
    check(ns.db.keep[9022] and not ns.IsAlwaysSell(9022) and Said():find("was on your always-sell list: taken off it", 1, true),
        "and keeping it takes it off the always-sell list: " .. Said())
    ns.db.keep[9022] = nil

    -- An item vendors won't buy: said when it's added.
    SlashCmdList.JUNKMATE("sell item:9061")
    check(ns.IsAlwaysSell(9061) and Said():find("vendors won't buy it", 1, true), "adding something vendors won't buy says it won't be sold: " .. Said())

    -- Tooltips and the make-room order.
    ns.InvalidateSurvey()
    check(ns.WhyLine(0, 2, 2589) == "JunkMate: always sold at vendors (your always-sell list)", "the item's tooltip says it's always sold: " .. tostring(ns.WhyLine(0, 2, 2589)))
    check(ns.WhyLine(0, 3, 9061):find("vendors won't buy it", 1, true), "and one vendors won't buy says so")
    local offered = {}
    for _, item in ipairs(ns.RoomCandidates()) do offered[#offered + 1] = item.name end
    check(table.concat(offered, ","):find("Broken Fang,Odd Pebble,Linen Cloth", 1, true) == 1,
        "when loot won't fit, always-sell items are offered right after the grays: " .. table.concat(offered, ","))
    check(ns.JunkToSell() == 6, "the junk count includes the always-sell item a vendor buys: " .. tostring(ns.JunkToSell()))

    -- At a vendor: sold with the greys, named in chat; the one with no price is skipped, said once.
    local tickers = {}
    local realTicker = C_Timer.NewTicker
    C_Timer.NewTicker = function(_, fn)
        local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
        tickers[#tickers + 1] = t
        return t
    end
    local function RunTickers()
        for _, t in ipairs(tickers) do
            for _ = 1, 50 do if t.cancelled then break end; t.fn(t) end
        end
        tickers = {}
    end
    local function Vendor()
        local from = #PRINTED
        Fire("MERCHANT_SHOW")
        local timers = AFTERS; AFTERS = {}
        for _, fn in ipairs(timers) do fn() end
        RunTickers()
        Fire("MERCHANT_CLOSED")
        return SaidSince(from)
    end
    ns.db.sellExtras, ns.db.report = false, true
    JUNK, JUNK_VALUE, USED = 1, 5, {}
    local calls = SELL_CALLS
    local said = Vendor()
    check(SELL_CALLS == calls + 1 and table.concat(USED, " ") == "0:2", "the grays go as usual, and the always-sell linen with them (even with selling extras off): " .. table.concat(USED, " "))
    check(said:find("Sold from your always-sell list: Linen Cloth x5 (65c).", 1, true), "chat names what was sold from the list: " .. said)
    check(said:find("Not sold from your always-sell list: Odd Pebble. Vendors won't buy it.", 1, true), "and which item was skipped, and why")
    USED = {}
    said = Vendor()
    check(not said:find("Odd Pebble", 1, true), "the skipped item is said once, not at every vendor")
    -- Skip this time.
    USED = {}
    JunkMate_SkipNext()
    said = Vendor()
    for _ = 1, 2 do local timers = AFTERS; AFTERS = {}; for _, fn in ipairs(timers) do fn() end end
    check(#USED == 0 and said:find("Skipped this vendor", 1, true), "skipping a vendor skips the always-sell list too")
    C_Timer.NewTicker = realTicker

    -- In the options: a row with a tip, and its own window to take items off or add from the bags.
    if not ns.OptionsShown() then ns.ToggleOptions() end
    ns.RefreshOptions()
    -- The live copy's row (an earlier copy of the addon is loaded too).
    local row
    for _, f in ipairs(Frames()) do
        if rawget(f, "Refresh") and f.__scripts.OnClick and f.label and (f.label:GetText() or ""):find("^Always sell") then row = f end
    end
    check(row.label:GetText() == "Always sell: 2 items..." and type(row.tip) == "string" and row.tip:find("every vendor", 1, true),
        "the options have an Always sell row with a tip: " .. tostring(row.label:GetText()))
    row.__scripts.OnClick(row)
    local w = JunkMateAlwaysSell
    check(w and w:IsShown() and not ns.OptionsShown(), "it opens the always-sell window in the options' place")
    local function Shown(itemID)
        for _, f in ipairs(Frames()) do
            if rawget(f, "itemID") == itemID and f.__scripts.OnClick then return f end
        end
    end
    local takeOff = Shown(2589)
    check(takeOff and takeOff.label:GetText() == "Take off", "each item on the list has a Take off button")
    takeOff.__scripts.OnClick(takeOff)
    check(not ns.IsAlwaysSell(2589), "which takes it off")
    w.switch.__scripts.OnClick(w.switch)
    check(w.title:GetText():find("add from your bags", 1, true), "Add from your bags shows what's in the bags")
    local candidates = {}
    for _, entry in ipairs(ns.AlwaysSellCandidates()) do candidates[#candidates + 1] = entry.name end
    check(table.concat(candidates, ",") == "Cloth Gloves,Linen Cloth",
        "only items a vendor buys and that aren't gray or on the list: " .. table.concat(candidates, ","))
    local add = Shown(2589)
    ns.RefreshAlwaysSell()
    check(add.label:GetText() == "Add", "with an Add button each")
    add.__scripts.OnClick(add)
    check(ns.IsAlwaysSell(2589), "which puts it on the list")
    check(type(w.padClose) == "table", "the controller's B closes it, and the D-pad moves between its buttons")
    w:Hide(); w.__scripts.OnHide(w)
    check(ns.OptionsShown(), "closing it goes back to the options")
    ns.ToggleOptions()

    -- Help.
    local from = #PRINTED
    SlashCmdList.JUNKMATE("help")
    check(SaidSince(from):find("/junkmate sell <item>", 1, true), "the short help has /junkmate sell")
    from = #PRINTED
    SlashCmdList.JUNKMATE("help all")
    check(SaidSince(from):find("/junkmate sell <item>", 1, true), "and so does help all")
    from = #PRINTED
    SlashCmdList.JUNKMATE("sell list")
    check(SaidSince(from):find("Always sold at vendors (2): item:2589, item:9061.", 1, true), "/junkmate sell list names them in chat: " .. SaidSince(from))
    SlashCmdList.JUNKMATE("sell clear")
    check(next(ns.db.alwaysSell) == nil, "/junkmate sell clear empties it")
end

-- 0.50.0: several items that won't fit: the offer moves on to the next,
-- and opening the loot window again brings it back.
do
    local ns = LIVE_NS or ns
    local function Item(id, count)
        return { itemID = id, stackCount = count or 1, quality = ITEMS[id].q, hyperlink = "item:" .. id, iconFileID = 1, isBound = true }
    end
    local function RunAfters()
        for _ = 1, 3 do
            local timers = AFTERS; AFTERS = {}
            for _, fn in ipairs(timers) do fn() end
        end
    end
    local room = JunkMateRoom
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")
    AFTERS = {}
    ns.db.keep, ns.db.alwaysSell = {}, {}
    local function FullBags()
        local list = {}
        for i = 1, 13 do list[i] = Item(9020) end
        list[14], list[15], list[16] = Item(9001), Item(9002), Item(9022)
        BAGS[0] = list
        for bag = 1, 4 do BAGS[bag] = {} end
        ns.InvalidateSurvey()
    end
    FullBags()
    local bound = {}
    SetOverrideBinding = function(_, _, key, command) bound[key] = command end
    ClearOverrideBindings = function(owner) if owner == room then bound = {} end end

    -- Opening a loot window with full bags offers at once: no need to try looting first.
    LOOTS = { { link = "item:2589", name = "Linen Cloth", q = 1, count = 5 }, { link = "item:9040", name = "Green Bracers", q = 2 } }
    Fire("LOOT_OPENED")
    RunAfters()
    check(room:IsShown() and room.why:GetText():find("item:2589", 1, true) and room.what:GetText():find("item:9001", 1, true),
        "a loot window opening with full bags offers room for the best loot: " .. tostring(room.why:GetText()))
    check(room.why:GetText():find("After this: 1 more item in the loot window.", 1, true), "and says one more item is waiting")
    room.__scripts.OnShow(room)
    HandsOff(3, ns)
    check(bound.PAD4 ~= nil, "(the controller's buttons are on the offer)")

    -- Destroy: the offer stays up, the linen is looted, then it moves to the bracers.
    NOW = NOW + 1
    local looted = #LOOTED
    room.destroy.__scripts.OnClick(room.destroy)
    check(room:IsShown() and ns.RoomWaiting() and bound.PAD4 ~= nil, "after Destroy the offer waits, keeping the controller's buttons")
    BAGS[0][14] = Item(2589, 5)
    LOOTS[1].link = nil
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    RunAfters()
    check(LOOTED[looted + 1] == 1, "the linen is looted")
    check(room:IsShown() and not ns.RoomWaiting() and room.why:GetText():find("item:9040", 1, true)
        and room.what:GetText():find("item:9002", 1, true), "and the offer moves straight on to the bracers: " .. tostring(room.why:GetText()))
    check(not room.why:GetText():find("After this", 1, true), "the last one says nothing more is waiting")

    -- Not this one: the next thing to destroy, same loot.
    NOW = NOW + 1
    room.next.__scripts.OnClick(room.next)
    check(room:IsShown() and room.what:GetText():find("item:9022", 1, true) and room.why:GetText():find("item:9040", 1, true),
        "Not this one offers the next thing, for the same loot: " .. tostring(room.what:GetText()))

    -- The last one: once it's looted, the offer closes with a line.
    NOW = NOW + 1
    room.destroy.__scripts.OnClick(room.destroy)
    BAGS[0][16] = Item(9040)
    LOOTS[2].link = nil
    Fire("BAG_UPDATE_DELAYED"); ns.FlushSoon()
    RunAfters()
    check(not room:IsShown() and PRINTED[#PRINTED]:find("Done: nothing left in the loot window needs room.", 1, true),
        "with nothing left, the offer closes and says so: " .. PRINTED[#PRINTED])
    room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")

    -- Closed, then the same corpse looted again: the offer comes back, and
    -- "Not this one" is forgotten with the old loot window.
    FullBags()
    LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
    Fire("LOOT_OPENED")
    RunAfters()
    check(room:IsShown() and room.what:GetText():find("item:9001", 1, true), "(an offer for the bracers)")
    NOW = NOW + 1
    room.next.__scripts.OnClick(room.next)
    check(room.what:GetText():find("item:9002", 1, true), "(Not this one: the next)")
    room.padClose.__scripts.OnClick(room.padClose)
    room.__scripts.OnHide(room)
    check(not room:IsShown(), "B closes the offer")
    Fire("UI_ERROR_MESSAGE", 3, "Inventory is full.")
    RunAfters()
    check(room:IsShown() and room.what:GetText():find("item:9002", 1, true), "trying to loot again brings it back; in the same loot window the skip still holds")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")
    Fire("LOOT_OPENED")
    RunAfters()
    check(room:IsShown() and room.what:GetText():find("item:9001", 1, true),
        "opening the corpse again brings the offer back, with the skip forgotten")
    room:Hide(); room.__scripts.OnHide(room)
    Fire("LOOT_CLOSED")

    -- A loot window that opens with a free slot: nothing is looted for you.
    BAGS[0][16] = false
    ns.InvalidateSurvey()
    looted = #LOOTED
    Fire("LOOT_OPENED")
    RunAfters()
    check(#LOOTED == looted and not room:IsShown(), "with room in the bags, opening a loot window loots nothing and offers nothing")
    -- Loot that stacks onto what you carry needs no room.
    FullBags()
    BAGS[0][16] = Item(2589, 5)
    LOOTS = { { link = "item:2589", name = "Linen Cloth", q = 1, count = 5 } }
    Fire("LOOT_CLOSED"); Fire("LOOT_OPENED")
    RunAfters()
    check(not room:IsShown(), "loot that stacks onto a stack you carry gets no offer")
    Fire("LOOT_CLOSED")
    -- Nothing to throw away: said once, not for every corpse.
    do
        local realSurvey, full = ns.Survey, 0
        ns.Survey = function() return { list = {}, spare = {}, bySlot = {} } end
        local function Corpse()
            LOOTS = { { link = "item:9040", name = "Green Bracers", q = 2 } }
            Fire("LOOT_OPENED"); RunAfters()
            Fire("UI_ERROR_MESSAGE", 3, "Inventory is full."); RunAfters()
            Fire("LOOT_CLOSED")
            full = 0
            for _, line in ipairs(PRINTED) do if line:find("nothing in them is something", 1, true) then full = full + 1 end end
            return full
        end
        FullBags()
        local first = Corpse()
        check(first >= 1 and Corpse() == first and Corpse() == first, "full bags with nothing to throw away: said once, not for every corpse")
        BAGS[0][16] = Item(9041)
        check(Corpse() == first + 1, "and again once what's in the bags has changed")
        ns.Survey = realSurvey
    end
    LOOTS = {}
    SetOverrideBinding, ClearOverrideBindings = nil, nil
end

-- 0.50.2: the Make room window is as tall as its words.
do
    local room = FIRST_ROOM
    local saved = { rawget(room.what, "GetStringHeight"), rawget(room.why, "GetStringHeight"), rawget(room.reason, "GetStringHeight") }
    local height
    local savedSet = rawget(room, "SetHeight")
    rawset(room, "SetHeight", function(_, h) height = h end)
    local tall = 14
    for _, label in ipairs({ room.what, room.why, room.reason }) do rawset(label, "GetStringHeight", function() return tall end) end
    room.greys:Hide(); ns.FitRoomWindow()
    check(height == 216, "short words: the usual size, " .. tostring(height))
    tall = 60
    ns.FitRoomWindow()
    check(height >= 42 + 180 + 56, "long words: taller, so nothing runs under the buttons, " .. tostring(height))
    local without = height
    room.greys:Show(); ns.FitRoomWindow()
    check(height == without + 30, "and room for the gray items button")
    room.greys:Hide()
    for i, label in ipairs({ room.what, room.why, room.reason }) do rawset(label, "GetStringHeight", saved[i]) end
    rawset(room, "SetHeight", savedSet)
end

-- 0.57.1: recipes noted under the right profession; ore for the bars.
do
    local saved = { ns.db.chars, ns.db.reagentUse, C_TradeSkillUI, GetProfessions, GetProfessionInfo, AltGlanceDB, C_Timer.After, ns.db.reagentUseVersion }
    AltGlanceDB = nil
    local realRealm, realSide = GetRealmName, UnitFactionGroup
    GetRealmName = function() return "Forever" end
    UnitFactionGroup = function() return "Alliance" end
    local realPerson, realGUID = UNITS.player, UnitGUID
    UNITS.player, UnitGUID = { name = "Berta", player = true }, nil
    local mine = (ns.MyCharacter())
    local side, realm = "Alliance", "Forever"
    local function Person(name, ...) return { name = name, fullName = name .. " Test", realm = realm, faction = side, profVersion = 2, professions = { ... } } end
    -- Each profession's materials, for the made-up window.
    local BOOKS = {
        Mining = { [1] = 2770, [2] = 2771, [3] = 2772, [4] = 2775 },
        ["First Aid"] = { [11] = 2589, [12] = 2592, [13] = 4306, [14] = 4338 },
    }
    local name, shows, owners, timers
    local function Open(new, list) name, shows = new, list or new end
    C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
    local function Run(times)
        for _ = 1, times or 30 do
            local list = timers
            timers = {}
            for _, fn in ipairs(list) do fn() end
        end
    end
    GetProfessions = function() return 1, 2 end
    GetProfessionInfo = function(i) if i == 1 then return "Mining", 1, 80, 150, 1, 0, 186 end return "First Aid", 1, 20, 75, 1, 0, 129 end
    C_TradeSkillUI = {
        GetBaseProfessionInfo = function() return { professionName = name } end,
        GetAllRecipeIDs = function()
            local ids = {}
            for id in pairs(BOOKS[shows]) do ids[#ids + 1] = id end
            table.sort(ids)
            return ids
        end,
        GetRecipeInfo = function() return { learned = true, relativeDifficulty = 0 } end,
        GetRecipeSchematic = function(id)
            local item = BOOKS.Mining[id] or BOOKS["First Aid"][id]
            return { reagentSlotSchematics = { { reagents = { { itemID = item } }, quantityRequired = 1, required = true } } }
        end,
        GetProfessionInfoByRecipeID = function(id)
            if not owners then return nil end
            return BOOKS.Mining[id] and { professionName = "Mining", professionID = 186 } or { professionName = "First Aid", professionID = 129 }
        end,
    }
    -- Both ways of finding out: the game says whose recipe it is, or says nothing.
    for _, says in ipairs({ true, false }) do
        owners, timers = says, {}
        ns.ForgetRead()
        ns.db.chars = { [mine] = Person("Berta", { name = "Mining", level = 80 }, { name = "First Aid", level = 20 }) }
        ns.db.reagentUse = { [2770] = { ["First Aid"] = true } }   -- noted wrongly before
        Open("Mining"); ns.LearnReagents(); Run()
        check(ns.db.reagentUse[2770].Mining, "Mining uses copper ore")
        -- Straight to First Aid: its name, still with Mining's recipes.
        Open("First Aid", "Mining"); ns.LearnReagents(); Run(2)
        check(not (ns.db.chars[mine].laterUse or {})["First Aid"], "the last profession's recipes aren't noted under the new name")
        Open("First Aid"); Run()
        check(ns.db.reagentUse[2589] and ns.db.reagentUse[2589]["First Aid"], "once the right list is there, it's noted")
        check(ns.db.reagentUse[2770].Mining and not ns.db.reagentUse[2770]["First Aid"], "and the old mistake is gone")
    end
    ns.ForgetRead()
    C_TradeSkillUI.IsTradeSkillLinked = function() return true end
    ns.db.reagentUse = {}
    ns.LearnReagents(); Run()
    check(next(ns.db.reagentUse) == nil, "someone else's profession, from a link, isn't noted as yours")
    -- The one-time clean up of what was learned before.
    local clean = Person("Berta", { name = "Mining", level = 80 })
    clean.levelling = { Mining = { [2770] = true } }
    clean.laterUse = { Mining = { [2772] = true } }
    local mixed = Person("Zoe")
    mixed.laterUse = { Cooking = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }, Tailoring = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true } }
    ns.db.chars = { [mine] = clean, ["Forever-Zoe"] = mixed }
    ns.db.reagentUse = { [2770] = { Mining = true, ["First Aid"] = true } }
    ns.db.reagentUseVersion = nil
    ns.CleanReagentUse()
    check(ns.db.reagentUse[2770].Mining and not ns.db.reagentUse[2770]["First Aid"] and ns.db.reagentUse[2772].Mining, "cleaned up from each character's own last look")
    check(ns.db.reagentUse[1] == nil and mixed.laterUse.Cooking == nil and mixed.laterUse.Tailoring == nil, "two professions with the very same materials: neither counts")
    -- Copper ore: not to a First Aid character; a miner keeps it for the bars.
    ns.db.chars = { [mine] = Person("Berta", { name = "Mining", level = 99 }, { name = "Blacksmithing", level = 84 }),
        ["Forever-Zoe"] = Person("Zoe", { name = "First Aid", level = 23 }) }
    ns.db.reagentUse = {}
    local who = ns.WhoNeeds(2770)
    check(#who == 1 and who[1].me and ns.NeedText(2770) == "your Blacksmithing uses the bars it smelts into", "ore stays with the miner who needs the bars: " .. tostring(ns.NeedText(2770)))
    ns.db.chars = { [mine] = Person("Berta", { name = "Mining", level = 99 }), ["Forever-Zoe"] = Person("Zoe", { name = "Blacksmithing", level = 84 }) }
    check(ns.WhoNeeds(2770)[1].me and ns.NeedText(2770) == "Zoe needs the bars you can smelt from it (Blacksmithing)", "or for bars another character needs: " .. tostring(ns.NeedText(2770)))
    ns.db.chars = { [mine] = Person("Berta", { name = "Tailoring", level = 99 }), ["Forever-Zoe"] = Person("Zoe", { name = "Blacksmithing", level = 84 }) }
    check(#ns.WhoNeeds(2770) == 0, "nobody mines: the ore isn't sent to someone who can't smelt it")
    -- Every material of every profession: offered now only from the skill its first recipe takes.
    local asked, early, missed = 0, 0, 0
    for profession, items in pairs(ns.FIRST_USE) do
        for id, from in pairs(items) do
            asked = asked + 1
            ns.db.chars = { [mine] = Person("Berta"), ["Forever-Zoe"] = Person("Zoe", { name = profession, level = from }) }
            local need = ns.WhoNeeds(id)[1]
            if not need or need.later then
                if not (need or (ns.LEVELLING[id] or {})[profession]) then missed = missed + 1 end
                if need and need.later then missed = missed + 1 end
            end
            if from > 1 then
                ns.db.chars["Forever-Zoe"].professions[1].level = from - 1
                local before = ns.WhoNeeds(id)[1]
                if before and not before.later and not before.bars then early = early + 1 end
            end
        end
    end
    check(asked > 900 and early == 0 and missed == 0, ("all %d materials: none offered too early (%d), none missed (%d)"):format(asked, early, missed))
    ns.db.chars, ns.db.reagentUse, C_TradeSkillUI, GetProfessions, GetProfessionInfo, AltGlanceDB, C_Timer.After, ns.db.reagentUseVersion = unpack(saved, 1, 8)
    GetRealmName, UnitFactionGroup, UNITS.player, UnitGUID = realRealm, realSide, realPerson, realGUID
end

-- What a controller can't do is said, with what to do instead.
do
    local was = ns.PadHints.PadUI
    local function Pad(on) ns.PadHints.PadUI = function() return on end end
    Pad(true); ns.ShowErrorCopy()
    local copy, focus = _G.JunkMateErrorCopy, 0
    copy.box.SetFocus = function() focus = focus + 1 end
    ns.ShowErrorCopy()
    check(copy.how:GetText():find("takes a keyboard", 1, true) and copy.how:GetText():find("screenshot", 1, true) and focus == 0,
        "controller: the bug report page says copying takes a keyboard, and doesn't open one over itself")
    Pad(false); ns.ShowErrorCopy()
    check(copy.how:GetText():find("Press Ctrl+C", 1, true) and focus == 1, "mouse: the bug report page as before")
    copy:Hide()
    ns.PadHints.PadUI = was
end
