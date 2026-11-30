-- BeuteBuch – Raid-Loot-Protokoll mit Punktesystem für World of Warcraft: Forever
-- Kern: Datenhaltung, Ereignisse, Punktelogik, Slash-Befehle

local ADDON, ns = ...
local L = ns.L
local BB = {}
ns.BB = BB
_G.BeuteBuch = BB

local PREFIX = "|cff33ccffBeuteBuch|r: "

local DEFAULTS = {
    settings = {
        minQuality     = 4,     -- 2 = grün, 3 = blau, 4 = episch, 5 = legendär
        bossPoints     = 10,    -- Punkte pro Boss-Kill für jeden Anwesenden
        itemCost       = 20,    -- Standardkosten pro Gegenstand
        startPoints    = 0,     -- Startpunkte für neue Spieler
        autoBossPoints = true,  -- Boss-Punkte automatisch vergeben
        trackDungeons  = false, -- auch in 5er-Dungeons mitschreiben
        ignore         = {},    -- [itemID] = true -> wird nicht erfasst
        -- Bietsystem
        bidDuration    = 30,    -- Sekunden pro Versteigerung
        minBid         = 1,     -- Mindestgebot
        bidMode        = "erst",-- "erst" = Höchstgebot zahlt, "zweit" = zweithöchstes Gebot + 1
        openBids       = false, -- Höchstgebot für alle sichtbar
        allowNegative  = false, -- darf man mehr bieten, als man Punkte hat?
        whisperBids    = true,  -- Gebote per Flüstern annehmen (für Spieler ohne Addon)
        -- Punkteverfall & Obergrenze
        decayPercent   = 0,     -- wöchentlicher Verfall in Prozent (0 = aus)
        decayWeekday   = 4,     -- 1 = So, 2 = Mo, ... 4 = Mi (EU-Reset)
        maxPoints      = 0,     -- Obergrenze (0 = keine)
        -- Gilde
        guildSync      = false, -- Gilden-Synchronisierung
    },
    players = {},  -- ["Name-Realm"] = { points, items, bosses, lastItem, class }
    loot    = {},  -- Liste von Loot-Einträgen
    raids   = {},  -- Liste von Raid-Abenden inkl. Boss-Kills und Drops
    log     = {},  -- Punkte-Protokoll für Transparenz
    sync    = { version = 0, counter = 0, backups = {} }, -- Synchronisierung (dataId wird beim Start erzeugt)
}

local MAX_LOG = 3000

----------------------------------------------------------------------
-- Hilfsfunktionen
----------------------------------------------------------------------

-- WoW Forever nutzt "Secret Values": geheime Werte dürfen Addons nicht auswerten.
local function isSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end
BB.isSecret = isSecret

local function copyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            copyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function BB:Print(msg)
    print(PREFIX .. tostring(msg))
end

function BB:FullName(name)
    if not name or name == "" or isSecret(name) then return nil end
    if not name:find("-", 1, true) then
        local realm = GetNormalizedRealmName and GetNormalizedRealmName()
        if realm and realm ~= "" then
            name = name .. "-" .. realm
        end
    end
    return name
end

function BB:Short(name)
    if not name then return "?" end
    if Ambiguate then return Ambiguate(name, "short") end
    return (name:gsub("%-.*$", ""))
end

function BB:FormatDate(t)
    return date(L["%d.%m. %H:%M"], t or time())
end

function BB:ItemIDFromLink(link)
    return link and tonumber(link:match("item:(%d+)"))
end

function BB:GetQuality(link)
    if not link then return nil end
    -- Neues Linkformat: |cnIQ4:|Hitem:...
    local q = link:match("|cnIQ(%d+):")
    if q then return tonumber(q) end
    if C_Item and C_Item.GetItemQualityByID then
        local ok, res = pcall(C_Item.GetItemQualityByID, link)
        if ok and res then return res end
    end
    -- Altes Linkformat: |cffa335ee
    local hex = link:match("|c(%x%x%x%x%x%x%x%x)")
    if hex and ITEM_QUALITY_COLORS then
        hex = hex:lower()
        for i, c in pairs(ITEM_QUALITY_COLORS) do
            if c.hex and c.hex:lower():find(hex, 1, true) then return i end
        end
    end
    return nil
end

----------------------------------------------------------------------
-- Gruppe / Raid
----------------------------------------------------------------------

function BB:GetRoster()
    local list = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local name, _, _, _, _, classFile = GetRaidRosterInfo(i)
            local full = self:FullName(name)
            if full then list[#list + 1] = { name = full, class = classFile } end
        end
    else
        local units = { "player" }
        if IsInGroup() then
            for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
        end
        for _, unit in ipairs(units) do
            local n, r = UnitFullName(unit)
            if n and not isSecret(n) then
                local full = (r and r ~= "") and (n .. "-" .. r) or self:FullName(n)
                local _, classFile = UnitClass(unit)
                list[#list + 1] = { name = full, class = classFile }
            end
        end
    end
    return list
end

function BB:RosterSet()
    local set = {}
    for _, m in ipairs(self:GetRoster()) do set[m.name] = m.class or true end
    return set
end

function BB:FindClass(fullName)
    for _, m in ipairs(self:GetRoster()) do
        if m.name == fullName then return m.class end
    end
    local p = self.db.players[fullName]
    return p and p.class
end

function BB:IsTracking()
    if self.forceTracking then return true end
    local inInstance, instanceType = IsInInstance()
    if not inInstance then return false end
    return instanceType == "raid" or (instanceType == "party" and self.db.settings.trackDungeons)
end

function BB:CurrentRaid()
    local zone = GetInstanceInfo() or GetRealZoneText() or "?"
    local raids = self.db.raids
    local last = raids[#raids]
    if last and last.zone == zone and (time() - (last.lastActivity or last.start)) < 6 * 3600 then
        return last
    end
    local r = { id = (last and last.id or 0) + 1, zone = zone, start = time(), lastActivity = time(), bosses = {} }
    raids[#raids + 1] = r
    return r
end

----------------------------------------------------------------------
-- Punkte
----------------------------------------------------------------------

function BB:GetPlayer(name, class)
    local p = self.db.players[name]
    if not p then
        p = { points = self.db.settings.startPoints, items = 0, bosses = 0, lastItem = 0 }
        self.db.players[name] = p
    end
    if class and class ~= true and class ~= "" then p.class = class end
    return p
end

-- Darf ich Daten ändern? Nein, wenn jemand anderes in der Gruppe das BeuteBuch führt.
function BB:CanEdit(warn)
    local S = self.Sync
    local reason
    if S and S:IsFollower() then
        reason = (L["%s führt das BeuteBuch – nur dort können Punkte und Loot geändert werden."]):format(self:Short(S.authority))
    elseif S and S:IsGuildBook() and not IsInGroup() and not S.IsGuildOfficer() then
        reason = L["Im Gilden-BeuteBuch können außerhalb des Raids nur Offiziere etwas ändern."]
    end
    if not reason then return true end
    if warn and (not self.lastDenied or GetTime() - self.lastDenied > 3) then
        self.lastDenied = GetTime()
        self:Print(reason)
    end
    return false
end

function BB:Mark(kind, a, b)
    if not self.Sync then return end
    if kind == "player" then self.Sync:MarkPlayer(a)
    elseif kind == "loot" then self.Sync:MarkLoot(a)
    elseif kind == "boss" then self.Sync:MarkBoss(a, b)
    elseif kind == "deleted" then self.Sync:MarkDeleted(a)
    elseif kind == "raid" then self.Sync:MarkRaid(a) end
end

----------------------------------------------------------------------
-- Punkteverfall
----------------------------------------------------------------------

local WEEKDAY_NAMES = { L["Sonntag"], L["Montag"], L["Dienstag"], L["Mittwoch"], L["Donnerstag"], L["Freitag"], L["Samstag"] }
BB.WEEKDAY_NAMES = WEEKDAY_NAMES

-- Letzter Verfall-Zeitpunkt (Wochentag, 9 Uhr) vor "now"
local function lastBoundary(now, wday)
    local t = date("*t", now)
    local daysBack = (t.wday - wday) % 7
    local b = time({ year = t.year, month = t.month, day = t.day - daysBack, hour = 9, min = 0, sec = 0 })
    if b > now then b = b - 7 * 86400 end
    return b
end

function BB:ApplyDecay(percent, reason)
    percent = tonumber(percent)
    if not percent or percent <= 0 or percent >= 100 then return 0 end
    if not self:CanEdit(true) then return 0 end
    local factor = 1 - percent / 100
    local count = 0
    for name, p in pairs(self.db.players) do
        local v = p.points * factor
        local new = v >= 0 and math.floor(v + 0.5) or -math.floor(-v + 0.5)
        local delta = new - p.points
        if delta ~= 0 then
            self:AddPoints(name, delta, reason or (L["Verfall "] .. percent .. " %"), true)
            count = count + 1
        end
    end
    self.db.sync.decayLast = time()
    if self.Sync then self.Sync:MarkMeta() end
    self:Print((L["Punkteverfall %s %% angewendet (%d Spieler)."]):format(tostring(math.floor(percent * 10 + 0.5) / 10), count))
    self:Refresh()
    return count
end

-- Wird beim Einloggen und bei Übernahme der Führung geprüft: wöchentlichen Verfall nachholen
function BB:CheckDecay()
    local s = self.db.settings
    if (s.decayPercent or 0) <= 0 then return end
    if not self:CanEdit() then return end
    local S = self.Sync
    if IsInGroup() and S and not S:IsAuthority() then return end
    if S and S:GuildActive() and not S:IsGuildBook() then return end -- erst Gilden-Buch übernehmen
    local now = time()
    local last = self.db.sync.decayLast
    if not last then self.db.sync.decayLast = now; if S then S:MarkMeta() end return end
    local weeks, b = 0, lastBoundary(now, s.decayWeekday or 4)
    while b > last and weeks < 8 do weeks = weeks + 1; b = b - 7 * 86400 end
    if weeks == 0 then return end
    local pct = 100 - 100 * (1 - s.decayPercent / 100) ^ weeks
    self:ApplyDecay(pct, (L["Wöchentlicher Verfall (%d Woche%s à %d %%)"]):format(weeks, weeks > 1 and L["n"] or "", s.decayPercent))
end

function BB:NextDecayText()
    local s = self.db.settings
    if (s.decayPercent or 0) <= 0 then return L["Punkteverfall: aus"] end
    local next = lastBoundary(time(), s.decayWeekday or 4) + 7 * 86400
    return (L["Punkteverfall: %d %% jeden %s – nächster am %s"]):format(s.decayPercent, WEEKDAY_NAMES[s.decayWeekday or 4], date(L["%d.%m.%y"], next))
end

----------------------------------------------------------------------
-- Raid-Verlauf: Statistik pro Raidabend
----------------------------------------------------------------------

function BB:FindRaid(id)
    if not id then return nil end
    for _, r in ipairs(self.db.raids) do if r.id == id then return r end end
end

-- field: "bosses", "earned", "spent" oder "items"
function BB:RaidStat(raid, name, field, delta)
    if not raid or not name or not delta or delta == 0 then return end
    raid.stats = raid.stats or {}
    local st = raid.stats[name]
    if not st then
        st = { bosses = 0, earned = 0, spent = 0, items = 0 }
        raid.stats[name] = st
    end
    st[field] = (st[field] or 0) + delta
    self:Mark("raid", raid)
end

function BB:RenameRaid(raid, name)
    if not raid or not self:CanEdit(true) then return end
    name = (name or ""):gsub("\t", " "):gsub("^%s+", ""):gsub("%s+$", "")
    raid.name = (name ~= "" and name ~= raid.zone) and name or nil
    self:Mark("raid", raid)
    self:Print((L["Raid vom %s heißt jetzt „%s“."]):format(date(L["%d.%m.%y"], raid.start), raid.name or raid.zone))
    self:Refresh()
end

function BB:SetRaidNote(raid, note)
    if not raid or not self:CanEdit(true) then return end
    note = (note or ""):gsub("\t", " "):gsub("^%s+", ""):gsub("%s+$", "")
    raid.note = note ~= "" and note or nil
    self:Mark("raid", raid)
    self:Refresh()
end

function BB:AddPoints(name, delta, reason, silent)
    if not name or not delta or delta == 0 then return end
    if not self:CanEdit(not silent) then return end
    local p = self:GetPlayer(name)
    local cap = self.db.settings.maxPoints or 0
    if delta > 0 and cap > 0 and p.points + delta > cap then
        delta = math.max(0, cap - p.points)
        if delta == 0 then return end
        reason = (reason or "") .. L[" (Obergrenze)"]
    end
    p.points = p.points + delta
    local log = self.db.log
    log[#log + 1] = { time = time(), player = name, delta = delta, reason = reason or "" }
    while #log > MAX_LOG do table.remove(log, 1) end
    self:Mark("player", name)
    if not silent then
        self:Print((L["%s: %+d Punkte (%s) – jetzt %d"]):format(self:Short(name), delta, reason or L["manuell"], p.points))
    end
end

function BB:AwardGroup(amount, reason)
    if not self:CanEdit(true) then return end
    local roster = self:GetRoster()
    local raid = self:IsTracking() and self:CurrentRaid() or nil
    for _, m in ipairs(roster) do
        self:GetPlayer(m.name, m.class)
        self:AddPoints(m.name, amount, reason, true)
        if raid then self:RaidStat(raid, m.name, "earned", amount) end
    end
    self:Print((L["%d Spieler erhalten je %+d Punkte (%s)."]):format(#roster, amount, reason))
    self:Refresh()
end

----------------------------------------------------------------------
-- Boss-Kills
----------------------------------------------------------------------

function BB:OnEncounterEnd(encounterID, encounterName, difficultyID, groupSize, success)
    if isSecret(success) or success ~= 1 then return end
    if not self:IsTracking() or not self:CanEdit() then return end
    if isSecret(encounterName) or not encounterName then
        encounterName = "Boss #" .. tostring(isSecret(encounterID) and "?" or encounterID)
    end

    local raid = self:CurrentRaid()
    local members = {}
    local s = self.db.settings
    for _, m in ipairs(self:GetRoster()) do
        members[#members + 1] = m.name
        local p = self:GetPlayer(m.name, m.class)
        p.bosses = (p.bosses or 0) + 1
        self:Mark("player", m.name)
        self:RaidStat(raid, m.name, "bosses", 1)
        if s.autoBossPoints and s.bossPoints ~= 0 then
            self:AddPoints(m.name, s.bossPoints, L["Boss: "] .. encounterName, true)
            self:RaidStat(raid, m.name, "earned", s.bossPoints)
        end
    end

    local boss = { name = encounterName, encounterID = encounterID, time = time(), members = members,
        memberCount = #members, drops = {}, index = #raid.bosses + 1,
        points = (s.autoBossPoints and s.bossPoints) or 0 }
    raid.bosses[#raid.bosses + 1] = boss
    self:Mark("boss", raid, boss)
    raid.lastActivity = time()
    self.lastBoss = boss
    self.lastBossRaid = raid

    if s.autoBossPoints and s.bossPoints ~= 0 then
        self:Print((L["%s besiegt! %d Anwesende erhalten je %d Punkte."]):format(encounterName, #members, s.bossPoints))
    else
        self:Print((L["%s besiegt (%d Anwesende)."]):format(encounterName, #members))
    end
    self:Refresh()
end

-- Merkt sich, was im Loot-Fenster eines frisch getöteten Bosses liegt.
function BB:OnLootOpened()
    if not self:IsTracking() or not self:CanEdit() then return end
    local boss = self.lastBoss
    if not boss or (time() - boss.time) > 300 then return end
    local minQ = self.db.settings.minQuality
    local seen = {}
    for _, d in ipairs(boss.drops) do seen[d.itemID] = (seen[d.itemID] or 0) + 1 end
    local found = {}
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        if link and not isSecret(link) then
            local _, _, _, _, quality = GetLootSlotInfo(slot)
            if isSecret(quality) then quality = nil end
            quality = quality or self:GetQuality(link)
            local id = self:ItemIDFromLink(link)
            if id and quality and quality >= minQ then
                found[id] = (found[id] or 0) + 1
                if found[id] > (seen[id] or 0) then
                    boss.drops[#boss.drops + 1] = { itemID = id, link = link }
                    seen[id] = (seen[id] or 0) + 1
                    self:Mark("boss", self.lastBossRaid, boss)
                end
            end
        end
    end
    self:Refresh()
end

----------------------------------------------------------------------
-- Loot-Erfassung
----------------------------------------------------------------------

local function fmtToPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("%%%d%$", "%%")                         -- "%1$s" -> "%s"
    p = p:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")           -- Lua-Sonderzeichen maskieren
    p = p:gsub("%%s", "(.+)")
    p = p:gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end

function BB:BuildPatterns()
    self.patterns = {}
    local defs = {
        { LOOT_ITEM_MULTIPLE,        false },
        { LOOT_ITEM,                 false },
        { LOOT_ITEM_SELF_MULTIPLE,   true },
        { LOOT_ITEM_SELF,            true },
        { LOOT_ITEM_PUSHED_SELF_MULTIPLE, true },
        { LOOT_ITEM_PUSHED_SELF,     true },
    }
    for _, d in ipairs(defs) do
        local pat = fmtToPattern(d[1])
        if pat then self.patterns[#self.patterns + 1] = { pat = pat, self = d[2] } end
    end
end

function BB:ParseLootMessage(msg)
    for _, e in ipairs(self.patterns) do
        local a, b = msg:match(e.pat)
        if a then
            if e.self then
                return UnitName("player"), a
            else
                return a, b
            end
        end
    end
end

function BB:OnChatLoot(msg)
    if not msg or isSecret(msg) or not self:IsTracking() then return end
    local player, itemText = self:ParseLootMessage(msg)
    if not player or not itemText then return end
    local link = itemText:match("(|c.-|r)") or itemText
    self:RecordLoot(player, link, nil)
end

function BB:OnEncounterLoot(encounterID, itemID, itemLink, quantity, playerName, className)
    if isSecret(itemLink) or isSecret(playerName) or not self:IsTracking() then return end
    if isSecret(className) then className = nil end
    self:RecordLoot(playerName, itemLink, className)
end

-- opts (optional): { cost = Zahl, force = true, boss = "Name", raidId = Zahl, zone = "Name", reason = "Text" }
function BB:RecordLoot(player, link, class, opts)
    if not player or not link then return end
    if not self:CanEdit() then return end
    local itemID = self:ItemIDFromLink(link)
    if not itemID then return end
    local s = self.db.settings
    opts = opts or {}
    if not opts.force then
        if s.ignore[itemID] then return end
        local q = self:GetQuality(link)
        if not q or q < s.minQuality then return end
    end

    player = self:FullName(player)
    if not player then return end

    -- Bereits per Versteigerung eingetragen? Dann die spätere Loot-Meldung nicht doppelt zählen.
    if not opts.force and self.Auction and self.Auction:ConsumePending(player, itemID) then return end

    -- Doppelte Meldungen (Chat + Encounter-Event) zusammenfassen
    self.recent = self.recent or {}
    local key = player .. "#" .. itemID
    local now = GetTime()
    if not opts.force then
        if self.recent[key] and (now - self.recent[key]) < 3 then return end
    end
    self.recent[key] = now

    class = class or self:FindClass(player)
    local raid
    if opts.raidId then
        for _, r in ipairs(self.db.raids) do if r.id == opts.raidId then raid = r end end
    end
    raid = raid or self:CurrentRaid()
    raid.lastActivity = time()
    local bossName = "Trash"
    if opts.boss then
        bossName = opts.boss
    elseif self.lastBoss and (time() - self.lastBoss.time) < 900 then
        bossName = self.lastBoss.name
        -- Falls niemand das Loot-Fenster geöffnet hat, Drop trotzdem beim Boss vermerken
        local matched = 0
        for _, e in ipairs(self.db.loot) do
            if e.raidId == raid.id and e.boss == bossName and e.itemID == itemID then matched = matched + 1 end
        end
        local drops = 0
        for _, d in ipairs(self.lastBoss.drops) do if d.itemID == itemID then drops = drops + 1 end end
        if drops <= matched then
            self.lastBoss.drops[#self.lastBoss.drops + 1] = { itemID = itemID, link = link }
            self:Mark("boss", self.lastBossRaid, self.lastBoss)
        end
    end

    local entry = {
        time = time(), zone = raid.zone, raidId = raid.id, boss = bossName,
        link = link, itemID = itemID, player = player, class = class, cost = opts.cost or s.itemCost,
        auction = opts.cost ~= nil or nil,
        uid = self.Sync and self.Sync:NewUid() or nil,
    }
    self.db.loot[#self.db.loot + 1] = entry
    self:Mark("loot", entry)
    self:Mark("player", player)
    self:RaidStat(raid, player, "items", 1)
    self:RaidStat(raid, player, "spent", entry.cost)

    local p = self:GetPlayer(player, class)
    p.items = p.items + 1
    p.lastItem = entry.time
    if entry.cost ~= 0 then
        self:AddPoints(player, -entry.cost, L["Loot: "] .. (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID) or link), true)
    end
    self:Print((L["%s erhält %s (%s) – %d Punkte, jetzt %d."]):format(self:Short(player), link, bossName, entry.cost, p.points))
    self:Refresh()
end

----------------------------------------------------------------------
-- Nachträgliches Bearbeiten (Korrekturen)
----------------------------------------------------------------------

function BB:SetLootCost(entry, newCost)
    newCost = tonumber(newCost)
    if not entry or not newCost then return end
    if not self:CanEdit(true) then return end
    local diff = (entry.cost or 0) - newCost
    entry.cost = newCost
    self:Mark("loot", entry)
    self:RaidStat(self:FindRaid(entry.raidId), entry.player, "spent", -diff)
    if diff ~= 0 then self:AddPoints(entry.player, diff, L["Kosten korrigiert: "] .. entry.link) end
    self:Refresh()
end

function BB:SetLootPlayer(entry, newName)
    if not entry or not newName or newName == "" then return end
    if not self:CanEdit(true) then return end
    newName = self:FullName(newName:gsub("^%s+", ""):gsub("%s+$", ""))
    if not newName or newName == entry.player then return end
    local old = self:GetPlayer(entry.player)
    old.items = math.max(0, old.items - 1)
    self:Mark("player", entry.player)
    local lraid = self:FindRaid(entry.raidId)
    self:RaidStat(lraid, entry.player, "items", -1)
    self:RaidStat(lraid, entry.player, "spent", -(entry.cost or 0))
    self:RaidStat(lraid, newName, "items", 1)
    self:RaidStat(lraid, newName, "spent", entry.cost or 0)
    if entry.cost ~= 0 then self:AddPoints(entry.player, entry.cost, L["Loot umverteilt: "] .. entry.link, true) end
    entry.player = newName
    entry.class = self:FindClass(newName)
    local p = self:GetPlayer(newName, entry.class)
    p.items = p.items + 1
    p.lastItem = math.max(p.lastItem or 0, entry.time)
    self:Mark("player", newName)
    self:Mark("loot", entry)
    if entry.cost ~= 0 then self:AddPoints(newName, -entry.cost, L["Loot umverteilt: "] .. entry.link, true) end
    self:Print((L["%s gehört jetzt %s."]):format(entry.link, self:Short(newName)))
    self:Refresh()
end

function BB:DeleteLoot(entry)
    if not self:CanEdit(true) then return end
    for i, e in ipairs(self.db.loot) do
        if e == entry then
            table.remove(self.db.loot, i)
            local p = self:GetPlayer(e.player)
            p.items = math.max(0, p.items - 1)
            self:Mark("player", e.player)
            self:Mark("deleted", e.uid)
            local lraid = self:FindRaid(e.raidId)
            self:RaidStat(lraid, e.player, "items", -1)
            self:RaidStat(lraid, e.player, "spent", -(e.cost or 0))
            if e.cost ~= 0 then self:AddPoints(e.player, e.cost, L["Loot gelöscht: "] .. e.link, true) end
            self:Print((L["Eintrag gelöscht: %s (%s), %d Punkte erstattet."]):format(e.link, self:Short(e.player), e.cost))
            break
        end
    end
    self:Refresh()
end

function BB:IgnoreItem(entry)
    if not entry then return end
    self.db.settings.ignore[entry.itemID] = true
    self:Print((L["%s wird künftig ignoriert."]):format(entry.link))
end

function BB:ResetAll()
    if not self:CanEdit(true) then return end
    local settings = self.db.settings
    BeuteBuchDB = { settings = settings }
    self.db = BeuteBuchDB
    copyDefaults(DEFAULTS, self.db)
    self.lastBoss = nil
    if self.Sync then self.Sync:OnReset() end
    self:Print(L["Alle Daten wurden zurückgesetzt (Einstellungen bleiben erhalten)."])
    self:Refresh()
end

----------------------------------------------------------------------
-- Ansage im Raid-Chat
----------------------------------------------------------------------

function BB:SortedPlayers(onlyRoster)
    local roster = onlyRoster and self:RosterSet() or nil
    local list = {}
    for name, p in pairs(self.db.players) do
        if not roster or roster[name] then list[#list + 1] = { name = name, p = p } end
    end
    table.sort(list, function(a, b)
        if a.p.points ~= b.p.points then return a.p.points > b.p.points end
        if a.p.items ~= b.p.items then return a.p.items < b.p.items end
        return a.name < b.name
    end)
    return list
end

function BB:Announce(count)
    count = tonumber(count) or 10
    local channel = IsInRaid() and "RAID" or (IsInGroup() and "PARTY") or nil
    local list = self:SortedPlayers(channel ~= nil)
    if #list == 0 then self:Print(L["Keine Spieler mit Punkten gefunden."]) return end
    local lines = { L["BeuteBuch – Punktestand:"] }
    for i = 1, math.min(count, #list) do
        local e = list[i]
        lines[#lines + 1] = (L["%d. %s – %d Pkt (%d Items)"]):format(i, self:Short(e.name), e.p.points, e.p.items)
    end
    for _, line in ipairs(lines) do
        if channel then
            local ok = pcall(SendChatMessage, line, channel)
            if not ok then self:Print(line) end
        else
            self:Print(line)
        end
    end
end

----------------------------------------------------------------------
-- Test
----------------------------------------------------------------------

function BB:RunTest()
    self.forceTracking = true
    self:OnEncounterEnd(0, L["Testboss"], 0, 1, 1)
    local link = L["|cffa335ee|Hitem:19019::::::::60:::::|h[Testgegenstand]|h|r"]
    self.recent = {}
    self:RecordLoot(UnitName("player"), link, select(2, UnitClass("player")))
    self.forceTracking = nil
    self:Print(L["Test abgeschlossen – öffne /bb, um das Ergebnis zu sehen. Einträge kannst du dort wieder löschen."])
end

----------------------------------------------------------------------
-- Slash-Befehle
----------------------------------------------------------------------

local HELP = {
    L["/bb – Fenster öffnen/schließen"],
    L["/bb optionen – Einstellungen öffnen (auch unter Esc → Optionen → AddOns)"],
    L["/bb punkte <Name> <+/-Zahl> [Grund] – Punkte manuell ändern"],
    L["/bb raid <Zahl> [Grund] – allen in der Gruppe Punkte geben (z. B. Pünktlichkeit)"],
    L["/bb ansage [Anzahl] – Punktestand der Anwesenden in den Raid-Chat posten"],
    L["/bb bosspunkte <Zahl> – Punkte pro Boss-Kill (aktuell %d)"],
    L["/bb kosten <Zahl> – Standardkosten pro Gegenstand (aktuell %d)"],
    L["/bb qualitaet <2-5> – Mindestqualität (aktuell %d; 4 = episch)"],
    L["/bb auto – automatische Boss-Punkte an/aus (aktuell %s)"],
    L["/bb dungeons – auch in Dungeons mitschreiben an/aus (aktuell %s)"],
    L["/bb test – Testboss + Testgegenstand anlegen"],
    L["/bb reset – alle Daten löschen"],
    L["|cffffd100Bietsystem:|r"],
    L["/bb bieten <Gegenstand> – Versteigerung starten (Gegenstand per Shift-Klick einfügen)"],
    L["/bb gebot <Zahl> · /bb passen – mitbieten oder passen"],
    L["/bb ende · /bb abbrechen – Versteigerung beenden oder abbrechen"],
    L["/bb bietzeit <Sek.> · /bb mindestgebot <Zahl>"],
    L["/bb modus – Höchstgebot zahlen ↔ Zweitpreis (+1)"],
    L["/bb offen – Höchstgebot sichtbar an/aus"],
    L["/bb minus – Bieten über den eigenen Punktestand an/aus"],
    L["/bb testbieten – Probe-Versteigerung (allein spielbar)"],
    L["|cffffd100Synchronisierung:|r"],
    L["/bb leiten – du führst das BeuteBuch für die Gruppe (Leiter/Assistent)"],
    L["/bb sync – Status bzw. aktuellen Stand neu anfordern · /bb sync voll – kompletten Verlauf holen"],
    L["/bb check – wer in der Gruppe hat BeuteBuch?"],
    L["|cffffd100Gilde, Verfall & Export:|r"],
    L["/bb gilde [an|aus|start] – Gilden-Synchronisierung · start = Gilden-Buch anlegen (Offiziere)"],
    L["/bb verfall [Prozent] – Verfall anzeigen bzw. sofort anwenden"],
    L["/bb obergrenze <Zahl> – Punkte-Obergrenze (0 = keine)"],
    L["/bb export – Punkte, Loot und Raids als Tabelle (CSV) kopieren"],
}

function BB:ShowHelp()
    local s = self.db.settings
    self:Print(L["Befehle:"])
    -- Die Platzhalter in HELP kommen in dieser Reihenfolge vor (unabhängig von der Sprache)
    local args = { s.bossPoints, s.itemCost, s.minQuality,
        s.autoBossPoints and L["an"] or L["aus"], s.trackDungeons and L["an"] or L["aus"] }
    local nextArg = 1
    for _, line in ipairs(HELP) do
        if line:find("%%[ds]") then
            line = line:format(args[nextArg])
            nextArg = nextArg + 1
        end
        print("  " .. line)
    end
end

-- Englische Befehle -> interne (deutsche) Befehle
local SLASH_ALIASES = {
    bosspoints = "bosspunkte", cost = "kosten", quality = "qualitaet",
    bid = "bieten", offer = "gebot", ["pass"] = "passen", ["end"] = "ende", cancel = "abbrechen",
    bidtime = "bietzeit", minbid = "mindestgebot", mode = "modus", open = "offen", negative = "minus",
    decay = "verfall", cap = "obergrenze", guild = "gilde", lead = "leiten", testbid = "testbieten",
}

function BB:HandleSlash(input)
    input = input or ""
    local cmd, rest = input:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    cmd = SLASH_ALIASES[cmd] or cmd
    -- "/bb bid 25" (Zahl statt Gegenstand) = mitbieten
    if cmd == "bieten" and tonumber(rest) then cmd = "gebot" end
    local s = self.db.settings

    if cmd == "" then
        self.UI:Toggle()
    elseif cmd == "optionen" or cmd == "einstellungen" or cmd == "options" then
        self.Options:Open()
    elseif cmd == "hilfe" or cmd == "help" or cmd == "?" then
        self:ShowHelp()
    elseif cmd == "punkte" or cmd == "points" then
        local name, amount, reason = rest:match("^(%S+)%s+([%+%-]?%d+)%s*(.*)$")
        if not name then self:Print(L["Benutzung: /bb punkte <Name> <+/-Zahl> [Grund]"]) return end
        name = self:FullName(name:sub(1, 1):upper() .. name:sub(2))
        self:AddPoints(name, tonumber(amount), reason ~= "" and reason or L["manuell"])
        self:Refresh()
    elseif cmd == "raid" then
        local amount, reason = rest:match("^([%+%-]?%d+)%s*(.*)$")
        if not amount then self:Print(L["Benutzung: /bb raid <Zahl> [Grund]"]) return end
        self:AwardGroup(tonumber(amount), reason ~= "" and reason or L["Raid-Bonus"])
    elseif cmd == "ansage" or cmd == "announce" then
        self:Announce(rest)
    elseif cmd == "bosspunkte" then
        local n = tonumber(rest)
        if n then s.bossPoints = n end
        self:Print(L["Punkte pro Boss-Kill: "] .. s.bossPoints)
    elseif cmd == "kosten" then
        local n = tonumber(rest)
        if n then s.itemCost = n end
        self:Print(L["Standardkosten pro Gegenstand: "] .. s.itemCost)
    elseif cmd == "qualitaet" or cmd == "qualität" then
        local n = tonumber(rest)
        if n and n >= 0 and n <= 7 then s.minQuality = n end
        self:Print(L["Mindestqualität: "] .. s.minQuality)
    elseif cmd == "auto" then
        s.autoBossPoints = not s.autoBossPoints
        self:Print(L["Automatische Boss-Punkte: "] .. (s.autoBossPoints and L["an"] or L["aus"]))
    elseif cmd == "dungeons" then
        s.trackDungeons = not s.trackDungeons
        self:Print(L["In Dungeons mitschreiben: "] .. (s.trackDungeons and L["an"] or L["aus"]))
    elseif cmd == "test" then
        self:RunTest()
    elseif cmd == "bieten" or cmd == "auktion" then
        self.Auction:Start(rest:match("(|c.-|r)"))
    elseif cmd == "gebot" then
        self.Auction:SendBid(tonumber(rest))
    elseif cmd == "passen" then
        self.Auction:SendPass()
    elseif cmd == "ende" or cmd == "beenden" then
        self.Auction:Finish()
    elseif cmd == "abbrechen" then
        self.Auction:Cancel()
    elseif cmd == "bietzeit" then
        local n = tonumber(rest)
        if n and n >= 5 then s.bidDuration = math.floor(n) end
        self:Print(L["Bietzeit: "] .. s.bidDuration .. L[" Sekunden"])
    elseif cmd == "mindestgebot" then
        local n = tonumber(rest)
        if n and n >= 0 then s.minBid = math.floor(n) end
        self:Print(L["Mindestgebot: "] .. s.minBid)
    elseif cmd == "modus" then
        s.bidMode = (s.bidMode == "erst") and "zweit" or "erst"
        self:Print(L["Preis-Modus: "] .. (s.bidMode == "erst" and L["Höchstgebot zahlt"] or L["Zweitpreis (+1)"]))
    elseif cmd == "offen" then
        s.openBids = not s.openBids
        self:Print(L["Höchstgebot sichtbar: "] .. (s.openBids and L["an"] or L["aus (verdeckt)"]))
    elseif cmd == "minus" then
        s.allowNegative = not s.allowNegative
        self:Print(L["Über eigenen Punktestand bieten: "] .. (s.allowNegative and L["erlaubt"] or L["nicht erlaubt"]))
    elseif cmd == "verfall" then
        local n = tonumber(rest)
        if n then
            StaticPopup_Show("BEUTEBUCH_DECAY", tostring(n), nil, n)
        else
            self:Print(self:NextDecayText())
            self:Print(L["Sofort anwenden: /bb verfall <Prozent> · Einstellen: /bb optionen"])
        end
    elseif cmd == "obergrenze" then
        local n = tonumber(rest)
        if n and n >= 0 then s.maxPoints = math.floor(n) end
        self:Print(L["Punkte-Obergrenze: "] .. (s.maxPoints > 0 and s.maxPoints or L["keine"]))
    elseif cmd == "gilde" then
        local sub = rest:lower()
        if sub == "an" or sub == "on" then self.Sync:SetGuildSync(true)
        elseif sub == "aus" or sub == "off" then self.Sync:SetGuildSync(false)
        elseif sub == "start" then self.Sync:GuildStart()
        else self.Sync:GuildStatus() end
    elseif cmd == "check" or cmd == "wer" then
        self.Sync:CheckVersions()
    elseif cmd == "export" then
        self.Export:Show()
    elseif cmd == "leiten" or cmd == "führen" then
        self.Sync:Claim(true)
    elseif cmd == "sync" then
        if rest:lower() == "voll" or rest:lower() == "full" then
            self.Sync:RequestFull(true)
        elseif self.Sync:IsFollower() then
            self.Sync:RequestFull(false)
        else
            self:Print(L["Synchronisierung: "] .. self.Sync:StatusText())
        end
    elseif cmd == "testbieten" then
        self.Auction:RunTest()
    elseif cmd == "reset" then
        StaticPopup_Show("BEUTEBUCH_RESET")
    else
        self:ShowHelp()
    end
end

SLASH_BEUTEBUCH1 = "/bb"
SLASH_BEUTEBUCH2 = "/beutebuch"
SlashCmdList["BEUTEBUCH"] = function(msg) BB:HandleSlash(msg) end

----------------------------------------------------------------------
-- Addon-Kompartiment (Addon-Knopf an der Minimap)
----------------------------------------------------------------------

function BeuteBuch_OnCompartmentClick(_, buttonName)
    if buttonName == "RightButton" then BB.Options:Open() else BB.UI:Toggle() end
end

function BeuteBuch_OnCompartmentEnter(_, button)
    GameTooltip:SetOwner(button or UIParent, "ANCHOR_LEFT")
    GameTooltip:AddLine("BeuteBuch")
    GameTooltip:AddLine(L["Linksklick: Raid-Loot & Punkte anzeigen"], 1, 1, 1)
    GameTooltip:AddLine(L["Rechtsklick: Einstellungen"], 1, 1, 1)
    GameTooltip:Show()
end

function BeuteBuch_OnCompartmentLeave()
    GameTooltip:Hide()
end

----------------------------------------------------------------------
-- Ereignisse
----------------------------------------------------------------------

function BB:Refresh()
    if self.UI and self.UI.Refresh then self.UI:Refresh() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        BeuteBuchDB = BeuteBuchDB or {}
        copyDefaults(DEFAULTS, BeuteBuchDB)
        BB.db = BeuteBuchDB
        local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
        BB.VERSION = getMeta and getMeta(ADDON, "Version") or "?"
        BB:BuildPatterns()
        C_Timer.After(20, function() BB:CheckDecay() end)
        events:UnregisterEvent("ADDON_LOADED")
        events:RegisterEvent("ENCOUNTER_END")
        events:RegisterEvent("CHAT_MSG_LOOT")
        events:RegisterEvent("LOOT_OPENED")
        pcall(events.RegisterEvent, events, "ENCOUNTER_LOOT_RECEIVED")
    elseif event == "ENCOUNTER_END" then
        BB:OnEncounterEnd(...)
    elseif event == "CHAT_MSG_LOOT" then
        BB:OnChatLoot(...)
    elseif event == "LOOT_OPENED" then
        BB:OnLootOpened()
    elseif event == "ENCOUNTER_LOOT_RECEIVED" then
        BB:OnEncounterLoot(...)
    end
end)
