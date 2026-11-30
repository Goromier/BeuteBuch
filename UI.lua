-- BeuteBuch – Oberfläche: Verlauf, Boss-Drops und Punktetabelle

local ADDON, ns = ...
local L = ns.L
local BB = ns.BB
local UI = {}
BB.UI = UI

local ROW_H = 18
local CONTENT_W = 580
local frame, scroll, content
local rows = {}
local headers = {}
local currentTab = "loot"
local onlyRoster = false
local selectedRaid = nil -- Raid-ID in der Detailansicht des Reiters "Raids"

local TABS = {
    { key = "loot",    label = L["Verlauf"] },
    { key = "bosses",  label = L["Boss-Drops"] },
    { key = "players", label = L["Punkte"] },
    { key = "raids",   label = "Raids" },
}

local COLUMNS = {
    loot    = { { L["Datum"], 80 }, { "Boss", 120 }, { L["Gegenstand"], 210 }, { L["Empfänger"], 110 }, { L["Kosten"], 50 } },
    bosses  = { { L["Datum"], 80 }, { L["Boss / Raid"], 120 }, { "Drop", 210 }, { L["Empfänger"], 110 }, { L["Anw."], 50 } },
    players = { { L["Spieler"], 140 }, { L["Punkte"], 70 }, { "Items", 60 }, { L["Bosse"], 60 }, { L["Letztes Item"], 240 } },
    raids   = { { L["Datum"], 100 }, { "Raid", 250 }, { L["Bosse"], 60 }, { "Items", 60 }, { L["Spieler"], 70 } },
    raidDetail = { { L["Zeit"], 80 }, { L["Boss / Spieler"], 130 }, { L["Drop / Punkte"], 200 }, { L["Empfänger"], 110 }, { L["Anw."], 50 } },
}

local WEEKDAYS = { L["So"], L["Mo"], L["Di"], L["Mi"], L["Do"], L["Fr"], L["Sa"] }
local function raidDate(t)
    local d = date("*t", t)
    return WEEKDAYS[d.wday] .. " " .. date(L["%d.%m.%y"], t)
end

----------------------------------------------------------------------
-- Hilfen
----------------------------------------------------------------------

local function classColored(class, text)
    if class and class ~= true then
        local c = (C_ClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
        if c and c.WrapTextInColorCode then return c:WrapTextInColorCode(text) end
    end
    return text
end

local function getEditBox(popup)
    return (popup.GetEditBox and popup:GetEditBox()) or popup.editBox
end

local function acceptOnEnter(editBox)
    local popup = editBox:GetParent()
    local def = StaticPopupDialogs[popup.which]
    if def and def.OnAccept then def.OnAccept(popup, popup.data) end
    popup:Hide()
end

----------------------------------------------------------------------
-- Dialoge
----------------------------------------------------------------------

StaticPopupDialogs["BEUTEBUCH_COST"] = {
    text = L["Neue Kosten für %s:"],
    button1 = ACCEPT, button2 = CANCEL,
    hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self, data) local eb = getEditBox(self); eb:SetText(tostring(data.cost or 0)); eb:HighlightText() end,
    OnAccept = function(self, data) BB:SetLootCost(data, getEditBox(self):GetText()) end,
    EditBoxOnEnterPressed = acceptOnEnter,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
}

StaticPopupDialogs["BEUTEBUCH_PLAYER"] = {
    text = L["Neuer Empfänger für %s (Name oder Name-Realm):"],
    button1 = ACCEPT, button2 = CANCEL,
    hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self, data) local eb = getEditBox(self); eb:SetText(BB:Short(data.player)); eb:HighlightText() end,
    OnAccept = function(self, data) BB:SetLootPlayer(data, getEditBox(self):GetText()) end,
    EditBoxOnEnterPressed = acceptOnEnter,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
}

StaticPopupDialogs["BEUTEBUCH_DELETE"] = {
    text = L["Eintrag %s von %s wirklich löschen? Die Punkte werden erstattet."],
    button1 = YES, button2 = NO,
    timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, data) BB:DeleteLoot(data) end,
}

StaticPopupDialogs["BEUTEBUCH_POINTS"] = {
    text = L["Punkte für %s ändern (z. B. 15 oder -10):"],
    button1 = ACCEPT, button2 = CANCEL,
    hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self) getEditBox(self):SetText("") end,
    OnAccept = function(self, data)
        local n = tonumber(getEditBox(self):GetText())
        if n then BB:AddPoints(data, n, L["manuell (Fenster)"]); BB:Refresh() end
    end,
    EditBoxOnEnterPressed = acceptOnEnter,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
}

StaticPopupDialogs["BEUTEBUCH_AWARD"] = {
    text = L["Wie viele Punkte sollen alle aktuellen Gruppenmitglieder bekommen?"],
    button1 = ACCEPT, button2 = CANCEL,
    hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self) getEditBox(self):SetText("5") end,
    OnAccept = function(self)
        local n = tonumber(getEditBox(self):GetText())
        if n then BB:AwardGroup(n, L["Raid-Bonus"]) end
    end,
    EditBoxOnEnterPressed = acceptOnEnter,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
}

StaticPopupDialogs["BEUTEBUCH_RAIDNAME"] = {
    text = L["Name für den Raid vom %s (z. B. UBRS):"],
    button1 = ACCEPT, button2 = CANCEL,
    hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self, data) local eb = getEditBox(self); eb:SetText(data.name or data.zone or ""); eb:HighlightText() end,
    OnAccept = function(self, data) BB:RenameRaid(data, getEditBox(self):GetText()) end,
    EditBoxOnEnterPressed = acceptOnEnter,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
}

StaticPopupDialogs["BEUTEBUCH_RAIDNOTE"] = {
    text = L["Notiz zum Raid vom %s (z. B. „Endboss bei 2 %% – fast!“):"],
    button1 = ACCEPT, button2 = CANCEL,
    hasEditBox = true, timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self, data) local eb = getEditBox(self); eb:SetText(data.note or ""); eb:HighlightText() end,
    OnAccept = function(self, data) BB:SetRaidNote(data, getEditBox(self):GetText()) end,
    EditBoxOnEnterPressed = acceptOnEnter,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
}

StaticPopupDialogs["BEUTEBUCH_DECAY"] = {
    text = L["Punkteverfall von %s %% jetzt auf ALLE Spieler anwenden?"],
    button1 = YES, button2 = NO,
    timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, data) BB:ApplyDecay(data, L["Verfall (manuell)"]) end,
}

StaticPopupDialogs["BEUTEBUCH_RESET"] = {
    text = L["BeuteBuch: Wirklich ALLE Loot-Einträge, Raids und Punkte löschen?"],
    button1 = YES, button2 = NO,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    OnAccept = function() BB:ResetAll() end,
}

----------------------------------------------------------------------
-- Kontextmenüs
----------------------------------------------------------------------

local function lootMenu(owner, entry)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            root:CreateTitle(entry.link)
            root:CreateButton(L["|cffffd100Versteigern (neu vergeben)|r"], function() BB.Auction:Start(entry.link, { entry = entry }) end)
            root:CreateButton(L["Kosten ändern"], function() StaticPopup_Show("BEUTEBUCH_COST", entry.link, nil, entry) end)
            root:CreateButton(L["Empfänger ändern"], function() StaticPopup_Show("BEUTEBUCH_PLAYER", entry.link, nil, entry) end)
            root:CreateButton(L["Gegenstand künftig ignorieren"], function() BB:IgnoreItem(entry) end)
            root:CreateButton(L["|cffff4040Eintrag löschen|r"], function() StaticPopup_Show("BEUTEBUCH_DELETE", entry.link, BB:Short(entry.player), entry) end)
        end)
    else
        -- Fallback ohne Menü-API
        if IsShiftKeyDown() then
            StaticPopup_Show("BEUTEBUCH_DELETE", entry.link, BB:Short(entry.player), entry)
        elseif IsControlKeyDown() then
            StaticPopup_Show("BEUTEBUCH_PLAYER", entry.link, nil, entry)
        else
            StaticPopup_Show("BEUTEBUCH_COST", entry.link, nil, entry)
        end
    end
end

----------------------------------------------------------------------
-- Zeilen
----------------------------------------------------------------------

local function raidMenu(owner, raid)
    local d = date(L["%d.%m.%y"], raid.start)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            root:CreateTitle((raid.name or raid.zone or "Raid") .. " – " .. d)
            root:CreateButton(L["Details anzeigen"], function() selectedRaid = raid.id; UI:Refresh() end)
            root:CreateButton(L["Name ändern"], function() StaticPopup_Show("BEUTEBUCH_RAIDNAME", d, nil, raid) end)
            root:CreateButton(L["Notiz ändern"], function() StaticPopup_Show("BEUTEBUCH_RAIDNOTE", d, nil, raid) end)
        end)
    elseif IsShiftKeyDown() then
        StaticPopup_Show("BEUTEBUCH_RAIDNOTE", d, nil, raid)
    else
        StaticPopup_Show("BEUTEBUCH_RAIDNAME", d, nil, raid)
    end
end

local function layoutRow(row, cols)
    local x = 4
    for i = 1, 5 do
        local fs = row.cols[i]
        fs:ClearAllPoints()
        if cols[i] then
            fs:SetPoint("LEFT", row, "LEFT", x, 0)
            fs:SetWidth(cols[i][2] - 6)
            fs:Show()
            x = x + cols[i][2]
        else
            fs:Hide()
        end
    end
end

local function getRow(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetPoint("RIGHT", content, "RIGHT")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.2, 0.6, 1, 0.15)

    row.cols = {}
    for c = 1, 5 do
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        row.cols[c] = fs
    end

    row:SetScript("OnEnter", function(self)
        if self.link then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetHyperlink(self.link)
            if self.hint then GameTooltip:AddLine(self.hint, 0.6, 0.8, 1, true) end
            GameTooltip:Show()
        elseif self.hint then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:AddLine(self.hint, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self, button)
        if self.link and IsModifiedClick("CHATLINK") then
            local insert = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
            if insert then insert(self.link) end
            return
        end
        if self.onClick then self.onClick(self, button) end
    end)

    rows[i] = row
    return row
end

local function setRow(i, cols, texts, opts)
    local row = getRow(i)
    layoutRow(row, cols)
    for c = 1, 5 do row.cols[c]:SetText(texts[c] or "") end
    row.link = opts and opts.link
    row.hint = opts and opts.hint
    row.onClick = opts and opts.onClick
    row:Show()
end

----------------------------------------------------------------------
-- Tabellen-Inhalte
----------------------------------------------------------------------

local function fillLoot(cols)
    local n = 0
    local loot = BB.db.loot
    for i = #loot, 1, -1 do
        local e = loot[i]
        n = n + 1
        setRow(n, cols, {
            BB:FormatDate(e.time),
            e.boss,
            e.link,
            classColored(e.class, BB:Short(e.player)),
            tostring(e.cost),
        }, {
            link = e.link,
            hint = (L["%s – %s\nRechtsklick: Bearbeiten · Shift-Klick: In Chat verlinken"]):format(e.zone or "?", e.boss),
            onClick = function(row) lootMenu(row, e) end,
        })
    end
    return n
end

local function addRaidBosses(n, cols, raid, newestFirst)
        -- Empfänger pro Drop zuordnen
        local pool = {}
        for _, e in ipairs(BB.db.loot) do
            if e.raidId == raid.id then
                local key = e.boss .. "#" .. e.itemID
                pool[key] = pool[key] or {}
                table.insert(pool[key], e)
            end
        end
        local from, to, step = 1, #raid.bosses, 1
        if newestFirst then from, to, step = #raid.bosses, 1, -1 end
        for b = from, to, step do
            local boss = raid.bosses[b]
            n = n + 1
            setRow(n, cols, {
                "|cffffd100" .. BB:FormatDate(boss.time) .. "|r",
                "|cffffd100" .. boss.name .. "|r",
                "|cff999999" .. (raid.zone or "") .. "|r",
                "",
                tostring(boss.memberCount or #(boss.members or {})),
            }, { hint = (#(boss.members or {}) > 0) and (L["Anwesend: "] .. table.concat((function()
                    local t = {}
                    for _, m in ipairs(boss.members) do t[#t + 1] = BB:Short(m) end
                    return t
                end)(), ", ")) or (L["%d Anwesende"]):format(boss.memberCount or 0) })
            if #boss.drops == 0 then
                n = n + 1
                setRow(n, cols, { "", "", L["|cff777777(keine Drops erfasst)|r"], "", "" })
            end
            for _, d in ipairs(boss.drops) do
                local key = boss.name .. "#" .. d.itemID
                local list = pool[key]
                local e = list and table.remove(list, 1)
                n = n + 1
                setRow(n, cols, {
                    "", "",
                    "  " .. d.link,
                    e and classColored(e.class, BB:Short(e.player)) or L["|cffff8040(offen)|r"],
                    "",
                }, {
                    link = d.link,
                    hint = e and L["Klick: Eintrag bearbeiten"] or L["Noch niemandem zugeordnet – Klick: versteigern"],
                    onClick = e and function(row) lootMenu(row, e) end
                        or function() BB.Auction:Start(d.link, { boss = boss.name, raidId = raid.id }) end,
                })
            end
        end
    return n, pool
end

local function fillBosses(cols)
    local n = 0
    local raids = BB.db.raids
    for r = #raids, 1, -1 do
        n = addRaidBosses(n, cols, raids[r], true)
    end
    return n
end

local function raidName(raid)
    local name = raid.name or raid.zone or "?"
    if raid.name and raid.zone and raid.name ~= raid.zone then
        name = name .. " |cff999999(" .. raid.zone .. ")|r"
    end
    return name
end

local function raidCounts(raid)
    local items, players = 0, 0
    for _, e in ipairs(BB.db.loot) do if e.raidId == raid.id then items = items + 1 end end
    for _ in pairs(raid.stats or {}) do players = players + 1 end
    if players == 0 then
        for _, b in ipairs(raid.bosses) do players = math.max(players, b.memberCount or #(b.members or {})) end
    end
    return items, players
end

local function fillRaids(cols)
    local n = 0
    local raids = BB.db.raids
    for r = #raids, 1, -1 do
        local raid = raids[r]
        local items, players = raidCounts(raid)
        n = n + 1
        setRow(n, cols, {
            raidDate(raid.start or 0),
            raidName(raid) .. (raid.note and (" |cff33ccff– " .. raid.note .. "|r") or ""),
            tostring(#raid.bosses),
            tostring(items),
            tostring(players),
        }, {
            hint = (L["%s · %s Uhr\nLinksklick: Details · Rechtsklick: Name/Notiz"]):format(raidName(raid), date("%H:%M", raid.start or 0)),
            onClick = function(row, button)
                if button == "RightButton" then raidMenu(row, raid)
                else selectedRaid = raid.id; UI:Refresh() end
            end,
        })
    end
    return n
end

local function fillRaidDetail(cols)
    local raid = BB:FindRaid(selectedRaid)
    if not raid then selectedRaid = nil return fillRaids(COLUMNS.raids) end
    local items, players = raidCounts(raid)
    local n = 1
    setRow(n, cols, { L["|cff33ccff◀ Zurück|r"], L["|cff33ccffzur Raid-Übersicht|r"], "", "", "" },
        { onClick = function() selectedRaid = nil; UI:Refresh() end, hint = L["Zurück zur Liste aller Raids"] })
    n = n + 1
    setRow(n, cols, {
        "|cffffd100" .. raidDate(raid.start or 0) .. "|r",
        "|cffffd100" .. (raid.name or raid.zone or "?") .. "|r",
        (L["|cff999999%s · %d Bosse · %d Items|r"]):format(raid.zone or "", #raid.bosses, items),
        raid.note and ("|cff33ccff" .. raid.note .. "|r") or "",
        tostring(players),
    }, { hint = L["Klick: Name oder Notiz ändern"], onClick = function(row) raidMenu(row, raid) end })

    -- Bosse und Beute
    n = n + 1
    setRow(n, cols, { "", L["|cffffd100Bosse & Beute|r"], "", "", "" })
    local pool
    n, pool = addRaidBosses(n, cols, raid, false)

    -- Beute ohne Boss (Trash) bzw. nicht als Drop erfasst
    local extra = {}
    for _, list in pairs(pool) do for _, e in ipairs(list) do extra[#extra + 1] = e end end
    table.sort(extra, function(a, b) return a.time < b.time end)
    if #extra > 0 then
        n = n + 1
        setRow(n, cols, { "", L["|cffffd100Weitere Beute|r"], "", "", "" })
        for _, e in ipairs(extra) do
            n = n + 1
            setRow(n, cols, { date("%H:%M", e.time), e.boss, "  " .. e.link, classColored(e.class, BB:Short(e.player)), "" },
                { link = e.link, hint = L["Klick: Eintrag bearbeiten"], onClick = function(row) lootMenu(row, e) end })
        end
    end

    -- Teilnehmer mit Punkten dieses Abends
    n = n + 1
    setRow(n, cols, { "", L["|cffffd100Teilnehmer|r"], L["|cff999999verdient / ausgegeben|r"], L["|cff999999Items|r"], L["|cff999999Bosse|r"] })
    local list = {}
    for name, t in pairs(raid.stats or {}) do list[#list + 1] = { name = name, t = t } end
    table.sort(list, function(a, b)
        if a.t.bosses ~= b.t.bosses then return a.t.bosses > b.t.bosses end
        return a.name < b.name
    end)
    if #list == 0 then
        n = n + 1
        setRow(n, cols, { "", "", L["|cff777777(keine Teilnehmerdaten)|r"], "", "" })
    end
    for _, e in ipairs(list) do
        local p = BB.db.players[e.name]
        n = n + 1
        setRow(n, cols, {
            "",
            classColored(p and p.class, BB:Short(e.name)),
            ("|cff40ff40+%d|r / |cffff4040-%d|r"):format(e.t.earned or 0, e.t.spent or 0),
            tostring(e.t.items or 0),
            ("%d/%d"):format(e.t.bosses or 0, #raid.bosses),
        }, { hint = (L["Bilanz an diesem Abend: %+d Punkte"]):format((e.t.earned or 0) - (e.t.spent or 0)) })
    end
    return n
end

local function fillPlayers(cols)
    local n = 0
    local lastItem = {}
    for _, e in ipairs(BB.db.loot) do lastItem[e.player] = e end
    for _, entry in ipairs(BB:SortedPlayers(onlyRoster)) do
        local p = entry.p
        local li = lastItem[entry.name]
        local color = p.points >= 0 and "|cff40ff40" or "|cffff4040"
        n = n + 1
        setRow(n, cols, {
            classColored(p.class, BB:Short(entry.name)),
            color .. p.points .. "|r",
            tostring(p.items),
            tostring(p.bosses or 0),
            li and (li.link .. " |cff999999" .. date(L["%d.%m."], li.time) .. "|r") or "|cff777777–|r",
        }, {
            link = li and li.link,
            hint = L["Klick: Punkte ändern"],
            onClick = function() StaticPopup_Show("BEUTEBUCH_POINTS", BB:Short(entry.name), nil, entry.name) end,
        })
    end
    return n
end

----------------------------------------------------------------------
-- Fenster
----------------------------------------------------------------------

function UI:SelectTab(key)
    if key ~= currentTab then selectedRaid = nil end
    currentTab = key
    for _, b in ipairs(frame.tabs) do
        if b.key == key then b:LockHighlight() else b:UnlockHighlight() end
    end
    frame.rosterCheck:SetShown(key == "players")
    frame.rosterLabel:SetShown(key == "players")
    self:Refresh()
end

function UI:Create()
    frame = CreateFrame("Frame", "BeuteBuchFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(CONTENT_W + 60, 470)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    tinsert(UISpecialFrames, "BeuteBuchFrame")

    local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not frame.TitleText then title:SetPoint("TOP", 0, -5) end
    title:SetText(L["BeuteBuch – Raid-Loot & Punkte"])

    -- Zahnrad: Einstellungen
    local gear = CreateFrame("Button", nil, frame)
    gear:SetSize(18, 18)
    gear:SetPoint("TOPRIGHT", -28, -3)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    gear:SetScript("OnClick", function() BB.Options:Open() end)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Einstellungen"])
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Reiter
    frame.tabs = {}
    local prev
    for _, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        b:SetSize(100, 22)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 14, -30) end
        b:SetText(t.label)
        b.key = t.key
        b:SetScript("OnClick", function() UI:SelectTab(t.key) end)
        frame.tabs[#frame.tabs + 1] = b
        prev = b
    end

    -- Filter "nur Anwesende"
    local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb:SetPoint("TOPRIGHT", -150, -30)
    cb:SetScript("OnClick", function(self) onlyRoster = self:GetChecked() and true or false; UI:Refresh() end)
    frame.rosterCheck = cb
    local cbl = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cbl:SetText(L["Nur aktuelle Gruppe"])
    frame.rosterLabel = cbl

    -- Spaltenköpfe
    for i = 1, 5 do
        local h = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetJustifyH("LEFT")
        headers[i] = h
    end

    -- Scrollbereich
    scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -80)
    scroll:SetPoint("BOTTOMRIGHT", -34, 44)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CONTENT_W, 1)
    scroll:SetScrollChild(content)

    -- Fußleiste
    local award = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    award:SetSize(112, 22)
    award:SetPoint("BOTTOMLEFT", 14, 12)
    award:SetText(L["Gruppe +Punkte"])
    award:SetScript("OnClick", function() StaticPopup_Show("BEUTEBUCH_AWARD") end)

    local announce = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    announce:SetSize(112, 22)
    announce:SetPoint("LEFT", award, "RIGHT", 4, 0)
    announce:SetText(L["Punkte ansagen"])
    announce:SetScript("OnClick", function() BB:Announce(10) end)

    local auction = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    auction:SetSize(112, 22)
    auction:SetPoint("LEFT", announce, "RIGHT", 4, 0)
    auction:SetText(L["Versteigerung"])
    auction:SetScript("OnClick", function()
        if BB.Auction.current or BB.Auction.last then
            BB.AuctionUI:ShowLeader()
        else
            BB:Print(L["Starte eine Versteigerung mit /bb bieten [Gegenstand] oder per Klick auf einen offenen Drop im Reiter Boss-Drops."])
        end
    end)

    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    status:SetPoint("BOTTOMRIGHT", -16, 14)
    status:SetJustifyH("RIGHT")
    frame.status = status

    -- Sync-Anzeige oben rechts (Klick: Stand neu anfordern)
    local sync = CreateFrame("Button", nil, frame)
    sync:SetSize(250, 13)
    sync:SetPoint("BOTTOMRIGHT", -16, 28)
    sync.text = sync:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sync.text:SetAllPoints()
    sync.text:SetJustifyH("RIGHT")
    sync.SetText = function(self, t) self.text:SetText(t) end
    sync:SetScript("OnClick", function() BB:HandleSlash("sync") end)
    sync:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Synchronisierung"])
        GameTooltip:AddLine(L["Wer das BeuteBuch führt (Raidleiter oder /bb leiten), verteilt seinen Stand automatisch an alle mit BeuteBuch. Alle anderen sehen eine schreibgeschützte Kopie."], 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(BB:NextDecayText(), 1, 0.82, 0, true)
        if (BB.db.settings.maxPoints or 0) > 0 then
            GameTooltip:AddLine(L["Punkte-Obergrenze: "] .. BB.db.settings.maxPoints, 1, 0.82, 0)
        end
        GameTooltip:AddLine(L["Klick: Stand neu anfordern"], 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    sync:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.sync = sync

    frame:SetScript("OnShow", function() UI:Refresh() end)
    UI:SelectTab(currentTab)
end

function UI:Refresh()
    if not frame or not frame:IsShown() then return end
    local cols = COLUMNS[currentTab]
    if currentTab == "raids" and selectedRaid then cols = COLUMNS.raidDetail end

    local x = 18
    for i = 1, 5 do
        local h = headers[i]
        h:ClearAllPoints()
        if cols[i] then
            h:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -64)
            h:SetText(cols[i][1])
            h:Show()
            x = x + cols[i][2]
        else
            h:Hide()
        end
    end

    -- Beim Wechsel der Ansicht nach oben scrollen
    local view = currentTab .. "#" .. tostring(selectedRaid)
    if view ~= self.lastView then scroll:SetVerticalScroll(0); self.lastView = view end

    local n
    if currentTab == "loot" then n = fillLoot(cols)
    elseif currentTab == "bosses" then n = fillBosses(cols)
    elseif currentTab == "raids" then
        if selectedRaid then n = fillRaidDetail(cols) else n = fillRaids(cols) end
    else n = fillPlayers(cols) end

    for i = n + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(1, n * ROW_H))

    if n == 0 then
        frame.status:SetText(L["Noch keine Einträge – tipp /bb test zum Ausprobieren."])
    else
        local s = BB.db.settings
        local track = BB.Sync:IsFollower() and L["nur lesen"] or (BB:IsTracking() and L["|cff40ff40schreibt mit|r"] or L["wartet auf Raid"])
        frame.status:SetText((L["Boss +%d · Item -%d · %s"]):format(s.bossPoints, s.itemCost, track))
    end
    frame.sync:SetText("Sync: " .. BB.Sync:StatusText())
end

function UI:Toggle()
    if not frame then self:Create() end
    frame:SetShown(not frame:IsShown())
end
