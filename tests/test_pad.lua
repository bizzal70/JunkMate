-- Where the D-pad goes (Pad.lua), on made-up layouts. Pure geometry: no
-- game needed. Boxes are given as left, top, width, height (y grows upward).

local ns = { H = {} }
local chunk = assert(loadfile(ADDON_DIR .. "/DPad.lua"))
chunk("Test", ns)
local Pad = ns.H.Pad

local failed = 0
local function check(ok, what)
    print((ok and "pass  " or "FAIL  ") .. what)
    if not ok then failed = failed + 1 end
end

local function B(name, l, t, w, h, part)
    return { l = l, t = t, r = l + w, b = t - h, w = w, h = h, cx = l + w / 2, cy = t - h / 2, frame = name, part = part }
end
local function Go(from, boxes, way, strict)
    local best = Pad.Best(from, boxes, way, strict)
    return best and best.frame
end

-- The bags as in the screenshot: groups side by side, slots 42 apart.
do
    local S = 37
    local quest1, quest2 = B("quest1", 8, 500, S, S), B("quest2", 50, 500, S, S)
    local gear = B("gear", 134, 500, S, S)
    local cons1, cons2 = B("cons1", 218, 500, S, S), B("cons2", 260, 500, S, S)
    local mat1, mat2 = B("mat1", 8, 441, S, S), B("mat2", 50, 441, S, S)
    local other = B("other", 134, 441, S, S)
    local free = {}
    for i = 1, 10 do free[i] = B("free" .. i, 8 + (i - 1) * 42, 382, S, S) end
    local search = B("search", 50, 560, 360, 20)
    local all = { quest1, quest2, gear, cons1, cons2, mat1, mat2, other, search }
    for _, f in ipairs(free) do all[#all + 1] = f end
    check(Go(mat2, all, "RIGHT", true) == "other", "bags: Right from the second material goes to Other, level with it")
    check(Go(other, all, "RIGHT", true) == nil, "bags: Right from the last of a row stays put (the game's own then decides)")
    check(Go(other, all, "DOWN", true) == "free4", "bags: Down from Other goes to the free slot straight below")
    check(Go(cons2, all, "DOWN", true) == "free7", "bags: Down from the second consumable skips the empty gap to the slot below it")
    check(Go(other, all, "UP", true) == "gear", "bags: Up from Other goes to Gear above it")
    check(Go(free[1], all, "UP", true) == "mat1", "bags: Up from the first free slot goes to the first material")
    check(Go(quest2, all, "UP", true) == "search", "bags: Up from the top row goes to the search box")
    check(Go(search, all, "DOWN", true) == "quest2", "bags: Down from the search box goes to the slot under its left end")
    check(Go(gear, all, "LEFT", true) == "quest2", "bags: Left from Gear goes to the quest item level with it")
end

-- A window: a list on the left, buttons on the right, a bar on top.
do
    local tabs = { B("tab1", 10, 600, 88, 30, "head"), B("tab2", 104, 600, 88, 30, "head"), B("close", 700, 600, 36, 30, "head") }
    local rows = {}
    for i = 1, 8 do rows[i] = B("row" .. i, 10, 550 - (i - 1) * 40, 400, 40, "page") end
    local post = B("post", 450, 300, 200, 40, "page")
    local price = B("price", 450, 500, 200, 30, "page")
    local all = { tabs[1], tabs[2], tabs[3], post, price }
    for _, r in ipairs(rows) do all[#all + 1] = r end
    check(Go(rows[1], all, "UP", false) == "tab1", "window: Up from a wide row goes to the tab over its left end, not the middle")
    check(Go(tabs[2], all, "DOWN", false) == "row1", "window: Down from a tab goes to the list under it")
    check(Go(rows[2], all, "RIGHT", false) == "price", "window: Right from a row goes to what is level with it")
    check(Go(rows[7], all, "RIGHT", false) == "post", "window: Right from a lower row goes to the button level with it")
    check(Go(post, all, "LEFT", false) == "row7", "window: Left from a button goes to the row level with it")
    check(Go(price, all, "DOWN", false) == "post", "window: Down from the price box goes to Post below it")
    check(Go(tabs[3], all, "DOWN", false) == "price", "window: Down from the close button reaches the right-hand panel")
    check(Go(tabs[3], all, "LEFT", false) == "tab2", "window: Left along the top bar stays on it")
    local foot = B("foot", 10, 100, 120, 30, "foot")
    local more = { post, foot }
    check(Go(post, more, "LEFT", false) == nil, "window: Left never jumps to a lower bar that isn't level")
end

-- The bank's Deposit tab: kinds on the left, a short list top right and
-- the big button bottom right.
do
    local kinds = {}
    for i = 1, 12 do kinds[i] = B("kind" .. i, 8, 600 - (i - 1) * 33, 280, 33, "page") end
    local items = { B("item1", 330, 590, 410, 33, "page"), B("item2", 330, 557, 410, 33, "page") }
    local put = B("put", 577, 250, 180, 36, "page")
    local all = { put, items[1], items[2] }
    for _, k in ipairs(kinds) do all[#all + 1] = k end
    check(Go(kinds[9], all, "RIGHT", false) == "put", "deposit: Right from a low kind goes to the button nearest its height, not the list far above")
    check(Go(kinds[2], all, "RIGHT", false) == "item2", "deposit: Right from a high kind goes to the list row level with it")
    check(Go(items[2], all, "DOWN", false) == "put", "deposit: Down from the list's last row reaches the button")
    check(Go(put, all, "LEFT", false) == "kind12", "deposit: Left from the button goes to the kind level with it")
end

-- Y: the main button on screen gets the Y, and Y is bound to press it.
do
    local made = {}
    local function Frame(_, name)
        local f = { shown = true, enabled = true, scripts = {}, kids = {} }
        function f:SetSize() end
        function f:SetPoint(point, rel, relPoint, x, y)
            self.points = self.points or {}
            self.points[#self.points + 1] = { point, rel, relPoint or point, x or 0, y or 0 }
        end
        function f:ClearAllPoints() self.points = {} end
        function f:GetNumPoints() return #(self.points or {}) end
        function f:GetPoint(i) return unpack(self.points[i]) end
        function f:SetAllPoints() end; function f:SetTexture() end; function f:SetVertexColor() end
        function f:SetText() end; function f:SetTextColor() end; function f:SetAtlas() end
        function f:GetHeight() return 22 end
        function f:CreateTexture() return Frame() end
        function f:CreateFontString() return Frame() end
        function f:Hide() self.shown = false end; function f:Show() self.shown = true end
        function f:SetShown(on) self.shown = on and true or false end
        function f:IsVisible() return self.shown end
        function f:IsEnabled() return self.enabled end
        function f:EnableMouse() end; function f:RegisterForClicks() end; function f:RegisterEvent() end
        function f:SetScript(k, fn) self.scripts[k] = fn end
        function f:Click() self.clicked = (self.clicked or 0) + 1 end
        made[#made + 1] = f
        if name then _G[name] = f end
        return f
    end
    CreateFrame = Frame
    InputUtil = { IsGamepadUIEnabled = function() return true end }
    local bound = {}
    SetOverrideBindingClick = function(owner, _, key, name) bound[key] = name end
    ClearOverrideBindings = function() bound = {} end
    GetBindingAction = function(key) return bound[key] and ("CLICK " .. bound[key] .. ":LeftButton") or "" end
    local main, other = Frame(), Frame()
    main.label, other.label = Frame(), Frame()
    main.label:SetPoint("CENTER")
    other.label:SetPoint("LEFT", other, "LEFT", 8, 0); other.label:SetPoint("RIGHT", other, "RIGHT", -8, 0)
    Pad.Go(main, 1)
    Pad.Go(other, 2)
    local function Tick() for _, f in ipairs(made) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 1) end end end
    Tick()
    check(Pad.GoTarget() == main and main.yGlyph.shown and not other.yGlyph.shown, "Y: the main button on screen shows the Y")
    check(bound.PAD4 == "TestPadGo" and _G.TestPadGo, "Y: Y is bound to press it")
    _G.TestPadGo.scripts.OnClick()
    check(main.clicked == 1 and not other.clicked, "Y: and pressing Y presses it")
    main:Hide(); Tick()
    check(Pad.GoTarget() == other and other.yGlyph.shown, "Y: when it goes, the next one takes the Y")
    check(main.label.points[1][4] == 0 and other.label.points[1][4] == 26 and other.label.points[2][4] == -8,
        "Y: the words go back, or move clear of the Y")
    bound.PAD4 = "SomeoneElse"; Tick()
    check(bound.PAD4 == "TestPadGo", "Y: taken back when the game's menus take it")
    bound.PAD4 = "BagMateHouseGo"; Tick()
    check(bound.PAD4 == "BagMateHouseGo", "Y: but left alone while another addon's window has it")
    other:Hide(); bound.PAD4 = "TestPadGo"; Tick()
    check(bound.PAD4 == nil, "Y: let go when no such button is on screen")
    main:Show(); other:Show(); main.enabled = false; Tick()
    check(Pad.GoTarget() == other and other.yGlyph.shown and not main.yGlyph.shown, "Y: a greyed-out button is passed over")
    main.enabled = true
    local put = false
    GamepadMode = { FrameControlsManager = { GetShownFrameCount = function() return 0 end } }
    SmartNavigation = { IsShown = function() return true end, GetAlpha = function() return 1 end, HideCursor = function() put = true end }
    check(Pad.PointerLeftOver() and put, "the game's pointer left up with no window open is put away")
    GamepadMode.FrameControlsManager.GetShownFrameCount = function() return 1 end
    put = false
    check(not Pad.PointerLeftOver() and not put, "while a game window is open the pointer is left alone")
    GamepadMode, SmartNavigation = nil, nil
    CreateFrame, InputUtil, SetOverrideBindingClick, ClearOverrideBindings, GetBindingAction = nil, nil, nil, nil, nil
end

if failed > 0 then error(failed .. " D-pad test(s) failed") end
