-- Path of Building
--
-- Module: Locale
-- Interface text translation layer (proof of concept).
--
-- Usage: wrap UI-only strings with T("English text"). The English text is the key,
-- so untranslated strings fall back to English automatically.
-- Never wrap strings that are parsed, matched, saved to build XML or sent to/received
-- from the game/trade site (item text, mod lines, gem names, config values, etc).
--

local currentLanguage = "en"
local strings = { }

-- The SimpleGraphic bitmap fonts only contain ASCII glyphs, so accented letters cannot be drawn.
-- Translations are written with correct accents and converted to plain ASCII on load.
-- Set to true once the renderer supports these characters.
local renderAccents = false

local accentMap = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
	["ç"] = "c",
	["Á"] = "A", ["À"] = "A", ["Â"] = "A", ["Ã"] = "A",
	["É"] = "E", ["Ê"] = "E",
	["Í"] = "I",
	["Ó"] = "O", ["Ô"] = "O", ["Õ"] = "O",
	["Ú"] = "U",
	["Ç"] = "C",
}

--- Replace accented letters (UTF-8, 2 bytes) with their ASCII base letter.
---@param text string
---@return string
local function stripAccents(text)
	return (text:gsub("[\195][\128-\191]", accentMap))
end

--- Load a language table from src/Locale/<lang>.lua. "en" (or a missing file) clears the table.
---@param lang string
function SetLanguage(lang)
	currentLanguage = "en"
	strings = { }
	if not lang or lang == "en" then
		return
	end
	local ok, loaded = pcall(LoadModule, "Locale/" .. lang)
	if not ok then
		ConPrintf("Locale: failed to load '%s': %s", lang, tostring(loaded))
		return
	end
	if type(loaded) == "table" then
		if not renderAccents then
			for key, value in pairs(loaded) do
				loaded[key] = stripAccents(value)
			end
		end
		strings = loaded
		currentLanguage = lang
	end
end

function GetLanguage()
	return currentLanguage
end

--- Translate interface text. Accepts format arguments like string.format.
---@param text string English source text (also the lookup key)
---@return string
function T(text, ...)
	local translated = strings[text] or text
	if select("#", ...) > 0 then
		return string.format(translated, ...)
	end
	return translated
end

--- Return a display copy of a dropdown list with translated labels.
--- Entries are shallow-copied so values used as keys (val, id, gemLevel...) stay untouched.
--- Use this when building a control from a table defined at module load time.
---@param list table
---@return table
function TranslateList(list)
	local out = { }
	for i, entry in ipairs(list) do
		if type(entry) == "table" then
			local copy = { }
			for k, v in pairs(entry) do
				copy[k] = v
			end
			if type(entry.label) == "string" then
				copy.label = T(entry.label)
			end
			out[i] = copy
		else
			out[i] = type(entry) == "string" and T(entry) or entry
		end
	end
	return out
end
