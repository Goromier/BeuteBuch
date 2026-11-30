-- BeuteBuch – Export als CSV (für Google Sheets, Excel, Discord)
-- WoW kann keine Dateien schreiben: Der Text wird markiert angezeigt und mit Strg+C kopiert.

local ADDON, ns = ...
local L = ns.L
local BB = ns.BB
local X = {}
BB.Export = X

local frame
local mode = "points"

local function csv(v)
    v = tostring(v or "")
    v = v:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cnIQ%d+:", ""):gsub("|r", "")
    v = v:gsub("|H.-|h(.-)|h", "%1")
    if v:find('[;"\n]') then v = '"' .. v:gsub('"', '""') .. '"' end
    return v
end

local function line(t)
    local out = {}
    for i, v in ipairs(t) do out[i] = csv(v) end
    return table.concat(out, ";")
end

function X:BuildPoints()
    local lines = { line({ L["Spieler"], L["Klasse"], L["Punkte"], "Items", L["Bosse"], L["Letztes Item"] }) }
    for _, e in ipairs(BB:SortedPlayers(false)) do
        local p = e.p
        lines[#lines + 1] = line({ BB:Short(e.name), p.class or "", p.points, p.items, p.bosses or 0,
            (p.lastItem or 0) > 0 and date(L["%d.%m.%Y"], p.lastItem) or "" })
    end
    return table.concat(lines, "\n")
end

function X:BuildLoot()
    local lines = { line({ L["Datum"], L["Uhrzeit"], "Raid", "Boss", L["Gegenstand"], "Item-ID", L["Empfänger"], L["Kosten"] }) }
    for i = #BB.db.loot, 1, -1 do
        local e = BB.db.loot[i]
        local raid = BB:FindRaid(e.raidId)
        lines[#lines + 1] = line({ date(L["%d.%m.%Y"], e.time), date("%H:%M", e.time),
            raid and (raid.name or raid.zone) or e.zone or "", e.boss, e.link, e.itemID, BB:Short(e.player), e.cost })
    end
    return table.concat(lines, "\n")
end

function X:BuildRaids()
    local lines = { line({ L["Datum"], "Raid", L["Notiz"], L["Spieler"], L["Bosse (dabei/gesamt)"], L["Verdient"], L["Ausgegeben"], "Items" }) }
    for r = #BB.db.raids, 1, -1 do
        local raid = BB.db.raids[r]
        local names = {}
        for name in pairs(raid.stats or {}) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do
            local t = raid.stats[name]
            lines[#lines + 1] = line({ date(L["%d.%m.%Y"], raid.start or 0), raid.name or raid.zone or "", raid.note or "",
                BB:Short(name), ("%d/%d"):format(t.bosses or 0, #raid.bosses), t.earned or 0, t.spent or 0, t.items or 0 })
        end
    end
    return table.concat(lines, "\n")
end

function X:BuildDiscord()
    local list = BB:SortedPlayers(false)
    local out = { L["**BeuteBuch – Punktestand "] .. date(L["%d.%m.%Y"]) .. "**", "```" }
    for i, e in ipairs(list) do
        out[#out + 1] = (L["%2d. %-14s %5d Pkt  %2d Items"]):format(i, BB:Short(e.name), e.p.points, e.p.items)
        if i >= 40 then break end
    end
    out[#out + 1] = "```"
    return table.concat(out, "\n")
end

local BUILDERS = {
    points  = { label = L["Punkte"],   fn = "BuildPoints" },
    loot    = { label = "Loot",     fn = "BuildLoot" },
    raids   = { label = "Raids",    fn = "BuildRaids" },
    discord = { label = "Discord",  fn = "BuildDiscord" },
}
local ORDER = { "points", "loot", "raids", "discord" }

local function create()
    frame = CreateFrame("Frame", "BeuteBuchExportFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(600, 440)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    tinsert(UISpecialFrames, "BeuteBuchExportFrame")
    local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not frame.TitleText then title:SetPoint("TOP", 0, -5) end
    title:SetText(L["BeuteBuch – Export"])

    frame.buttons = {}
    local prev
    for _, key in ipairs(ORDER) do
        local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        b:SetSize(100, 22)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 14, -30) end
        b:SetText(BUILDERS[key].label)
        b:SetScript("OnClick", function() X:Fill(key) end)
        b.key = key
        frame.buttons[#frame.buttons + 1] = b
        prev = b
    end

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 16, -58)
    hint:SetPoint("RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText(L["Text ist markiert: |cffffd100Strg+C|r zum Kopieren. In Google Sheets/Excel einfügen (Trennzeichen: Semikolon)."])
    frame.hint = hint

    local sf = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 14, -78)
    sf:SetPoint("BOTTOMRIGHT", -34, 14)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(540)
    eb:SetScript("OnEscapePressed", function() frame:Hide() end)
    eb:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText(frame.text or ""); self:HighlightText() end -- schreibgeschützt
    end)
    sf:SetScrollChild(eb)
    frame.edit = eb
end

function X:Fill(key)
    mode = key
    local text = self[BUILDERS[key].fn](self)
    frame.text = text
    frame.edit:SetText(text)
    frame.edit:SetFocus()
    frame.edit:HighlightText()
    for _, b in ipairs(frame.buttons) do
        if b.key == key then b:LockHighlight() else b:UnlockHighlight() end
    end
end

function X:Show()
    if not frame then create() end
    frame:Show()
    self:Fill(mode)
end
