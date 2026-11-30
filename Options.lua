-- BeuteBuch – Einstellungsseite unter Esc → Optionen → AddOns → BeuteBuch

local ADDON, ns = ...
local L = ns.L
local BB = ns.BB
local O = {}
BB.Options = O

local function addHeader(layout, text)
    if layout and CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
    end
end

local function addButton(layout, label, buttonText, onClick, tooltip)
    if layout and CreateSettingsButtonInitializer then
        pcall(function()
            layout:AddInitializer(CreateSettingsButtonInitializer(label, buttonText, onClick, tooltip, true))
        end)
    end
end

function O:Register()
    if self.category or not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
    local s = BB.db.settings
    local category, layout = Settings.RegisterVerticalLayoutCategory("BeuteBuch")
    self.category = category

    local function register(key, varType, label, default, onChange)
        local setting = Settings.RegisterAddOnSetting(category, "BeuteBuch_" .. key, key, s, varType, label, default)
        if setting and setting.SetValueChangedCallback then
            setting:SetValueChangedCallback(function(_, value)
                if onChange then onChange(value) end
                BB:Refresh()
            end)
        end
        return setting
    end

    local function slider(key, label, minV, maxV, step, default, tooltip, suffix)
        local setting = register(key, Settings.VarType.Number, label, default)
        local opts = Settings.CreateSliderOptions(minV, maxV, step)
        opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v)
            return suffix and (math.floor(v + 0.5) .. " " .. suffix) or tostring(math.floor(v + 0.5))
        end)
        Settings.CreateSlider(category, setting, opts, tooltip)
    end

    local function checkbox(key, label, default, tooltip, onChange)
        local setting = register(key, Settings.VarType.Boolean, label, default, onChange)
        Settings.CreateCheckbox(category, setting, tooltip)
    end

    local function dropdown(key, varType, label, default, choices, tooltip)
        local setting = register(key, varType, label, default)
        local function getOptions()
            local container = Settings.CreateControlTextContainer()
            for _, c in ipairs(choices) do container:Add(c[1], c[2]) end
            return container:GetData()
        end
        Settings.CreateDropdown(category, setting, getOptions, tooltip)
    end

    local leaderNote = L["\n\n|cff999999Gilt für die Person, die das BeuteBuch führt.|r"]

    ------------------------------------------------------------------
    addHeader(layout, L["Punktesystem"])
    slider("bossPoints", L["Punkte pro Boss-Kill"], 0, 50, 1, 10,
        L["So viele Punkte bekommt jeder Anwesende bei einem Boss-Kill."] .. leaderNote)
    checkbox("autoBossPoints", L["Boss-Punkte automatisch vergeben"], true,
        L["Vergibt die Boss-Punkte automatisch nach jedem Kill. Aus: Punkte nur von Hand."] .. leaderNote)
    slider("itemCost", L["Kosten pro Gegenstand"], 0, 100, 1, 20,
        L["So viele Punkte kostet ein Gegenstand, der ohne Versteigerung vergeben wird."] .. leaderNote)
    slider("startPoints", L["Startpunkte für neue Spieler"], 0, 100, 1, 0,
        L["Mit so vielen Punkten startet ein Spieler beim ersten Eintrag."] .. leaderNote)

    addHeader(layout, L["Punkteverfall & Obergrenze"])
    slider("decayPercent", L["Wöchentlicher Punkteverfall"], 0, 50, 1, 0,
        L["Jede Woche verlieren alle Spieler diesen Prozentsatz ihrer Punkte. So können Veteranen nicht endlos Punkte horten und Neue holen schneller auf.\n\n0 = aus. Üblich sind 10–20 %.\n\nVerpasste Wochen werden beim nächsten Einloggen nachgeholt."] .. leaderNote, "%")
    dropdown("decayWeekday", Settings.VarType.Number, L["Verfall am"], 4, {
        { 2, L["Montag"] }, { 3, L["Dienstag"] }, { 4, L["Mittwoch (EU-Reset)"] }, { 5, L["Donnerstag"] },
        { 6, L["Freitag"] }, { 7, L["Samstag"] }, { 1, L["Sonntag"] },
    }, L["An diesem Wochentag (ab 9 Uhr) wird der Verfall angewendet."])
    slider("maxPoints", L["Punkte-Obergrenze"], 0, 1000, 25, 0,
        L["Mehr Punkte kann niemand ansammeln. 0 = keine Obergrenze."] .. leaderNote)

    addHeader(layout, L["Erfassung"])
    dropdown("minQuality", Settings.VarType.Number, L["Mindestqualität"], 4, {
        { 2, L["|cff1eff00Gut (grün)|r"] },
        { 3, L["|cff0070ddSelten (blau)|r"] },
        { 4, L["|cffa335eeEpisch (lila)|r"] },
        { 5, L["|cffff8000Legendär (orange)|r"] },
    }, L["Nur Beute ab dieser Qualität wird ins BeuteBuch eingetragen."])
    checkbox("trackDungeons", L["Auch in 5er-Dungeons mitschreiben"], false,
        L["Normalerweise schreibt BeuteBuch nur in Schlachtzügen mit. Praktisch zum Testen."])

    addHeader(layout, L["Bietsystem"])
    slider("bidDuration", L["Bietzeit"], 10, 120, 5, 30,
        L["So lange läuft eine Versteigerung. Im Leiter-Fenster lässt sie sich um 15 Sekunden verlängern."], L["Sek."])
    slider("minBid", L["Mindestgebot"], 0, 50, 1, 1, L["Niedrigstes erlaubtes Gebot."])
    dropdown("bidMode", Settings.VarType.String, L["Preis"], "erst", {
        { "erst", L["Höchstgebot zahlt"] },
        { "zweit", L["Zweitpreis (+1)"] },
    }, L["Höchstgebot zahlt: Der Gewinner zahlt sein eigenes Gebot.\nZweitpreis: Der Gewinner zahlt das zweithöchste Gebot + 1 – das ermutigt zu ehrlichen Geboten."])
    checkbox("openBids", L["Höchstgebot sichtbar"], false,
        L["An: Alle sehen im Bietfenster das aktuelle Höchstgebot. Aus: verdeckte Gebote."])
    checkbox("allowNegative", L["Mehr bieten als man Punkte hat"], false,
        L["Erlaubt Gebote über den eigenen Punktestand – der Punktestand kann dann negativ werden."])
    checkbox("whisperBids", L["Gebote per Flüstern annehmen"], true,
        L["Spieler ohne Addon können bieten, indem sie dir eine Zahl (oder „passe“) flüstern."])

    addHeader(layout, L["Gilde"])
    checkbox("guildSync", L["Gilden-Synchronisierung"], false,
        L["Alle Gildenmitglieder mit BeuteBuch teilen ein gemeinsames Gilden-BeuteBuch – auch außerhalb des Raids. Wer sich einloggt, bekommt automatisch den neuesten Stand.\n\nEin Offizier legt das Gilden-Buch einmalig an (Knopf unten oder /bb gilde start). Außerhalb des Raids können nur Offiziere Punkte ändern."],
        function(value) if BB.Sync then BB.Sync:SetGuildSync(value) end end)
    addButton(layout, L["Gilden-BeuteBuch anlegen"], L["Anlegen"], function() BB.Sync:GuildStart() end,
        L["Nur für Offiziere: Dein aktueller Stand wird zum gemeinsamen Gilden-BeuteBuch."])

    addHeader(layout, "Community")
    addButton(layout, L["Discord: Hilfe, Bugs & Ideen"], L["Link anzeigen"], function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        BB:ShowDiscord()
    end, L["Unser Discord-Server Forever-Addons: discord.gg/uEaAeNwx8R\n\nHier bekommst du Hilfe, meldest Bugs und reichst Ideen ein."])

    addHeader(layout, L["Aktionen"])
    addButton(layout, L["Export (Sheets/Excel/Discord)"], L["Exportieren"], function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        BB.Export:Show()
    end, L["Punkte, Loot und Raids als Tabelle zum Kopieren."])
    addButton(layout, L["Punkteverfall jetzt anwenden"], L["Anwenden"], function()
        local pct = BB.db.settings.decayPercent or 0
        if pct <= 0 then BB:Print(L["Stelle zuerst einen Prozentsatz für den Punkteverfall ein."]) return end
        StaticPopup_Show("BEUTEBUCH_DECAY", tostring(pct), nil, pct)
    end, L["Wendet den eingestellten Verfall sofort einmal an."])
    addButton(layout, L["Wer hat BeuteBuch?"], L["Prüfen"], function() BB.Sync:CheckVersions() end,
        L["Zeigt im Chat, wer in deiner Gruppe BeuteBuch installiert hat (und welche Version)."])
    addButton(layout, L["BeuteBuch-Fenster"], L["Öffnen"], function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        BB.UI:Toggle()
    end, L["Öffnet Verlauf, Boss-Drops und Punkte."])
    addButton(layout, L["Probe-Versteigerung"], L["Starten"], function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        BB.Auction:RunTest()
    end, L["Startet eine Test-Versteigerung mit zwei erfundenen Mitbietern (nur ohne Gruppe)."])
    addButton(layout, L["Alle Daten löschen"], L["Zurücksetzen"], function()
        StaticPopup_Show("BEUTEBUCH_RESET")
    end, L["Löscht Loot-Verlauf, Raids und Punkte. Die Einstellungen bleiben erhalten."])

    Settings.RegisterAddOnCategory(category)
end

function O:Open()
    if not self.category then self:Register() end
    if self.category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(self.category:GetID())
    else
        BB:Print(L["Die Einstellungsseite ist in dieser Spielversion nicht verfügbar – nutze /bb hilfe."])
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    local ok, err = pcall(O.Register, O)
    if not ok then BB:Print(L["Einstellungsseite konnte nicht geladen werden: "] .. tostring(err)) end
end)
