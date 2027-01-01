-- Runtime language switching. Every locale file registers a table; this copies
-- English, then the chosen language on top, into the EASYMAIL_* globals.

local applied = "enUS";

function EasyMail_ApplyStrings(choice)
    local code = choice;
    if (not code or code == "auto") then
        code = GetLocale();
    end
    if (not EasyMail_Locales[code]) then
        code = "enUS";
    end

    -- Clear keys left over from the previous language
    for _, strings in pairs(EasyMail_Locales) do
        for key in pairs(strings) do
            _G[key] = nil;
        end
    end
    for key, value in pairs(EasyMail_Locales.enUS) do
        _G[key] = value;
    end
    for key, value in pairs(EasyMail_Locales[code]) do
        _G[key] = value;
    end
    applied = code;
end

-- Western clients' default UI fonts may lack Cyrillic, so Russian on a
-- non-Russian client uses Arial Narrow for EasyMail's own text.
local cyrillicFonts = {};

local function CyrillicFont(base)
    local name = "EasyMailCyr_" .. base;
    if (not cyrillicFonts[name]) then
        local font = CreateFont(name);
        font:CopyFontObject(_G[base]);
        local _, size, flags = _G[base]:GetFont();
        font:SetFont("Fonts\\ARIALN.TTF", size, flags or "");
        cyrillicFonts[name] = font;
    end
    return cyrillicFonts[name];
end

-- base is the name of a Blizzard font object, e.g. "GameFontNormal"
function EasyMail_Font(base, forceCyrillic)
    if (GetLocale() ~= "ruRU" and (forceCyrillic or applied == "ruRU")) then
        return CyrillicFont(base);
    end
    return _G[base];
end

-- Own tooltip frame, so changing its font never affects other addons
local tip;

function EasyMail_ShowTip(owner, anchor, lines)
    tip = tip or CreateFrame("GameTooltip", "EasyMail_Tooltip", UIParent, "GameTooltipTemplate");
    tip:SetOwner(owner, anchor or "ANCHOR_RIGHT");
    tip:ClearLines();
    for i, line in ipairs(lines) do
        if (type(line) == "table") then
            tip:AddDoubleLine(line[1], line[2], 1, 1, 1, 1, 1, 1);
        elseif (i == 1) then
            tip:AddLine(line, 1, .82, 0, true);
        else
            tip:AddLine(line, 1, 1, 1, true);
        end
    end
    for i = 1, #lines do
        local base = (i == 1) and "GameTooltipHeaderText" or "GameTooltipText";
        for _, side in ipairs({ "TextLeft", "TextRight" }) do
            local fs = _G["EasyMail_Tooltip" .. side .. i];
            if (fs) then
                fs:SetFontObject(EasyMail_Font(base));
            end
        end
    end
    tip:Show();
end

function EasyMail_HideTip()
    if (tip) then
        tip:Hide();
    end
end

-- Start with the client's language; the saved choice is applied at login
EasyMail_ApplyStrings("auto");
