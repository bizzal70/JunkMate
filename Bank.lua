local addonName, ns = ...

-- At the bank: when the bank opens, JunkMate
--   1. puts partial stacks in the bank together, freeing bank slots, then
--   2. tops up the bank's partial stacks of crafting materials from the
--      bags (15 Linen Cloth in the bank and 7 in the bags: 5 go in, making
--      20, and 2 stay in the bags).
-- Only crafting materials go from the bags to the bank, so food, potions,
-- ammo and reagents you carry are never taken. Nothing goes into an empty
-- bank slot, so your bags are never emptied into the bank. Holding Shift
-- while opening the bank (or the skip key first) skips it, as at a vendor.

local CRAFTING = 7
-- A moment after the bank opens, so the game has filled it in.
local OPEN_DELAY = 0.3

ns.bankOpen = false

local function Number(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value)) and type(value) == "number" and value or nil
end

-- The bank's containers: the bank itself and its bags, or its tabs on a
-- client that has bank tabs. Never the player's own bags.
function ns.BankContainers()
    local ids, seen = {}, {}
    local function Add(id)
        id = Number(id)
        if id and not seen[id] then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    local index = Enum and Enum.BagIndex
    local named = 0
    if type(index) == "table" then
        Add(index.Bank)
        for name, id in pairs(index) do
            if type(name) == "string" and (name:match("^BankBag_%d+$") or name:match("^CharacterBankTab_%d+$")) then
                Add(id)
                named = named + 1
            end
        end
    end
    if named == 0 then
        -- No bank bags by name: the classic numbering, never the player's
        -- own reagent bag.
        local reagentBag = type(index) == "table" and Number(index.ReagentBag)
        Add(BANK_CONTAINER or -1)
        for bag = 5, 4 + (Number(NUM_BANKBAGSLOTS) or 7) do
            if bag ~= reagentBag then Add(bag) end
        end
    end
    table.sort(ids)
    return ids
end

-- Moves that top up the bank's partial stacks of crafting materials from
-- the bags: moves, how many items go, and how many bag slots that frees.
-- The fullest bank stack is filled first, from the smallest bag stack.
function ns.BankFillPlan()
    local targets = {}
    for _, item in ipairs(ns.ContainerItems(ns.BankContainers())) do
        if not item.locked then
            local facts = ns.ItemFacts(item.itemID)
            if facts and facts.classID == CRAFTING and facts.maxStack > 1 and item.count < facts.maxStack then
                local list = targets[item.itemID]
                if not list then
                    list = { max = facts.maxStack }
                    targets[item.itemID] = list
                end
                list[#list + 1] = item
            end
        end
    end
    local sources = {}
    for _, item in ipairs(ns.BagItems()) do
        -- Not what Tidy up took out for an alt or to sell.
        local wanted = ns.TidyKeepsInBags and ns.TidyKeepsInBags(item.itemID)
        if targets[item.itemID] and not item.locked and not wanted then
            local list = sources[item.itemID] or {}
            sources[item.itemID] = list
            list[#list + 1] = item
        end
    end
    local moves, moved, freed = {}, 0, 0
    for itemID, list in pairs(targets) do
        local from = sources[itemID]
        if from then
            table.sort(list, function(a, b) return a.count > b.count end)
            table.sort(from, function(a, b) return a.count < b.count end)
            local have, left = {}, {}
            for index, item in ipairs(list) do have[index] = item.count end
            for index, item in ipairs(from) do left[index] = item.count end
            local fill, take = 1, 1
            while fill <= #list and take <= #from do
                local room = list.max - have[fill]
                if room <= 0 then
                    fill = fill + 1
                else
                    local amount = math.min(room, left[take])
                    moves[#moves + 1] = { itemID = itemID, from = from[take], to = list[fill], amount = amount, max = list.max }
                    have[fill], left[take], moved = have[fill] + amount, left[take] - amount, moved + amount
                    if left[take] == 0 then
                        freed = freed + 1
                        take = take + 1
                    end
                end
            end
        end
    end
    return moves, moved, freed
end

local busy = false
local function BankStillOpen() return ns.bankOpen end

local function Plural(count, word)
    return ("%d %s%s"):format(count, word, count == 1 and "" or "s")
end

-- Tidies the bank (see the top of this file). byHand: from /junkmate bank,
-- so it says something even when there is nothing to do.
function ns.TidyBank(byHand)
    if busy or ns.Restacking() then return end
    if not ns.bankOpen then
        if byHand then ns.Print("Open your bank first.") end
        return
    end
    busy = true
    local said = {}
    local function Finish(finished)
        busy = false
        if finished == false then
            ns.Print("The bank closed before JunkMate was done tidying it.")
        elseif #said > 0 then
            ns.Print("At the bank: " .. table.concat(said, "; ") .. ".")
        elseif byHand then
            ns.Print("The bank's stacks are already neat: nothing to put together or top up.")
        end
    end
    local function Fill(finished)
        if finished == false then return Finish(false) end
        local moves, moved, freed = ns.BankFillPlan()
        if #moves == 0 then return Finish(true) end
        said[#said + 1] = ("moved %s from your bags onto bank stacks (%s freed)"):format(Plural(moved, "item"), Plural(freed, "bag slot"))
        if not ns.RunMoves(moves, Finish, BankStillOpen) then Finish(true) end
    end
    local moves, freed = ns.RestackPlan(ns.ContainerItems(ns.BankContainers()))
    if #moves == 0 then return Fill(true) end
    said[#said + 1] = "put partial bank stacks together" .. (freed > 0 and (" (%s freed)"):format(Plural(freed, "bank slot")) or "")
    if not ns.RunMoves(moves, Fill, BankStillOpen) then
        busy = false
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "BANKFRAME_OPENED" then
        ns.bankOpen = true
        if not (ns.db and ns.db.bankTidy) or ns.SkipThisTime() then return end
        C_Timer.After(OPEN_DELAY, function()
            local ok, problem = ns.Try("TidyBank", ns.TidyBank)
            if not ok then
                busy = false
                ns.Print("Something went wrong tidying the bank, so it was left: " .. tostring(problem))
            end
        end)
    else
        ns.bankOpen = false
    end
end)
for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED" }) do
    pcall(events.RegisterEvent, events, event)
end

----------------------------------------------------------------------------
-- Straight to the bank (db.skipBanker): a banker whose only choice is the
-- bank opens it at once, without the "I would like to check my deposit
-- box" step. A banker with anything else to offer (a quest, another
-- choice) shows the chat as usual, and so does any banker with Shift held (or the
-- skip key pressed first).
----------------------------------------------------------------------------

local BANK_ICON = 132050    -- the game's banker chat icon

local function IsBankOption(option)
    if type(option) ~= "table" then return false end
    if option.icon == BANK_ICON or option.type == "banker" then return true end
    local text = type(option.name) == "string" and option.name:lower() or ""
    return text:find("deposit box", 1, true) ~= nil or text:find("check my bank", 1, true) ~= nil
        or text:find("my bank", 1, true) ~= nil and text:find("would like", 1, true) ~= nil
end

local function Count(fn)
    if not fn then return 0 end
    local ok, value = pcall(fn)
    if not ok then return 0 end
    if type(value) == "table" then return #value end
    return tonumber(value) or 0
end

-- The banker's one choice to pick, or nil when there's more to the chat.
function ns.BankerChoice()
    local gossip = C_GossipInfo
    if not (gossip and gossip.GetOptions) then return nil end
    local ok, options = pcall(gossip.GetOptions)
    if not ok or type(options) ~= "table" or #options ~= 1 or not IsBankOption(options[1]) then return nil end
    if Count(gossip.GetAvailableQuests) > 0 or Count(gossip.GetActiveQuests) > 0 then return nil end
    return options[1]
end

-- With BagMate loaded, "skip the banker's chat" is BagMate's setting, so
-- the two ticks can't undo each other: nil when BagMate isn't there, else
-- BagMate's choice (true = skip). BagMate_SkipBanker is in BagMate 1.3.1+;
-- an older BagMate still has BagMate_BankerChat, so it owns it too (on).
function ns.BagMateBanker()
    if type(BagMate_SkipBanker) == "function" then
        local ok, skip = pcall(BagMate_SkipBanker)
        return ok and skip and true or false
    end
    if type(BagMate_BankerChat) == "function" then return true end
    return nil
end

function ns.SayBankerInBagMate()
    ns.Print(("With BagMate installed, BagMate decides this (now %s): Options > AddOns > BagMate, or type /bagmate.")
        :format(ns.BagMateBanker() and "bankers open the bank straight away" or "bankers show their chat first"))
end

function ns.SkipBankerChat()
    if not ns.db then return false end
    local bagMate = ns.BagMateBanker()
    if bagMate == false then return false end
    if bagMate == nil and ns.db.skipBanker == false then return false end
    if ns.SkipThisTime() then return false end
    -- BagMate does the same, and keeps the chat out of sight. When it
    -- doesn't (its own window off), its choice is still followed here.
    if bagMate and BagMate_BankerChat and BagMate_BankerChat() then return true end
    local option = ns.BankerChoice()
    if not option then return false end
    local gossip = C_GossipInfo
    if option.gossipOptionID and gossip.SelectOption and pcall(gossip.SelectOption, option.gossipOptionID) then return true end
    if option.orderIndex and gossip.SelectOptionByIndex and pcall(gossip.SelectOptionByIndex, option.orderIndex) then return true end
    if SelectGossipOption and pcall(SelectGossipOption, 1) then return true end
    return false
end

do
    local gossipEvents = CreateFrame("Frame")
    pcall(gossipEvents.RegisterEvent, gossipEvents, "GOSSIP_SHOW")
    gossipEvents:SetScript("OnEvent", function() ns.Try("SkipBankerChat", ns.SkipBankerChat) end)
end
