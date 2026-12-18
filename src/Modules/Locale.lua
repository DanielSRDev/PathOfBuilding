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
-- Game texts (passive tree names/stats...) shown in the interface only. Calculations keep using the English text.
local treeStrings = { }
local gemStrings -- loaded on first use: nil = not loaded yet, false = not available
local modTranslator -- built on first use: nil = not built yet, false = not available

-- The SimpleGraphic bitmap fonts only contain ASCII glyphs, so accented letters cannot be drawn.
-- Translations are written with correct accents and converted to plain ASCII on load.
-- Set to true once the renderer supports these characters.
local renderAccents = false

local accentMap = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
	["ç"] = "c",
	["Á"] = "A", ["À"] = "A", ["Â"] = "A", ["Ã"] = "A",
	["É"] = "E", ["Ê"] = "E",
	["Í"] = "I", ["È"] = "E",
	["Ó"] = "O", ["Ô"] = "O", ["Õ"] = "O",
	["Ú"] = "U",
	["Ç"] = "C",
	["º"] = "o", ["ª"] = "a", ["\194\160"] = " ",
}

--- Replace accented letters (UTF-8, 2 bytes) with their ASCII base letter.
---@param text string
---@return string
local function stripAccents(text)
	return (text:gsub("[\194\195][\128-\191]", accentMap))
end

--- Load a language table from src/Locale/<lang>.lua. "en" (or a missing file) clears the table.
---@param lang string
function SetLanguage(lang)
	currentLanguage = "en"
	strings = { }
	treeStrings = { }
	gemStrings = nil
	modTranslator = nil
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
	-- Optional passive tree texts: src/Locale/<lang>/Tree.lua (generated)
	local treeOk, tree = pcall(LoadModule, "Locale/" .. lang .. "/Tree")
	if treeOk and type(tree) == "table" then
		for _, section in pairs(tree) do
			if not renderAccents then
				for key, value in pairs(section) do
					section[key] = stripAccents(value)
				end
			end
		end
		treeStrings = tree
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

--- Translate a passive tree text for display. Never use the result for parsing or matching.
---@param kind string "names", "stats", "misc" (reminder text) or "flavour"
---@param text string English text from the tree data
---@return string
function TTree(kind, text)
	local section = treeStrings[kind]
	return section and section[text] or text
end

--- Load a game data translation table from src/Locale/<lang>/<name>.lua for the current language.
--- Strings are converted like the interface texts (accents removed while the fonts lack them).
---@param name string
---@return table|nil
local localeDataCache = { }
function LoadLocaleData(name)
	if currentLanguage == "en" then
		return nil
	end
	local cacheKey = currentLanguage .. "/" .. name
	if localeDataCache[cacheKey] ~= nil then
		return localeDataCache[cacheKey] or nil
	end
	localeDataCache[cacheKey] = false
	local ok, loaded = pcall(LoadModule, "Locale/" .. currentLanguage .. "/" .. name)
	if not ok or type(loaded) ~= "table" then
		return nil
	end
	if not renderAccents then
		local function strip(t)
			for k, v in pairs(t) do
				if type(v) == "string" then
					t[k] = stripAccents(v)
				elseif type(v) == "table" then
					strip(v)
				end
			end
		end
		strip(loaded)
	end
	localeDataCache[cacheKey] = loaded
	return loaded
end

--- Translate an English modifier line (item mods) for display. Lines that cannot be matched stay in English.
---@param line string
---@return string
function TMod(line)
	if currentLanguage == "en" or not line then
		return line
	end
	if modTranslator == nil then
		modTranslator = false
		local translated = LoadLocaleData("StatDescriptions/stat_descriptions")
		if translated then
			local ok, translator = pcall(function()
				return LoadModule("Modules/LocaleModLines")(LoadModule("Data/StatDescriptions/stat_descriptions"), translated)
			end)
			if ok then
				modTranslator = translator
			else
				ConPrintf("Locale: mod line translator failed: %s", tostring(translator))
			end
		end
	end
	return modTranslator and modTranslator(line) or line
end

--- Translate a gem/skill text for display ("names", "descriptions" or "tags"). Never use the result for matching.
---@param kind string
---@param text string English text from the gem data
---@return string
function TGem(kind, text)
	if currentLanguage == "en" or not text then
		return text
	end
	if gemStrings == nil then
		gemStrings = LoadLocaleData("Gems") or false
	end
	local section = gemStrings and gemStrings[kind]
	return section and section[text] or text
end

--- Translate an item text for display ("bases", "uniques" or "classes"). Never use the result for matching.
---@param kind string
---@param text string English text from the item data
---@return string
function TItem(kind, text)
	if currentLanguage == "en" or not text then
		return text
	end
	local items = LoadLocaleData("Items")
	local section = items and items[kind]
	return section and section[text] or text
end

--- Translate a comma separated gem tag string ("Spell, AoE, Duration") for display.
---@param tagString string
---@return string
function TGemTags(tagString)
	if currentLanguage == "en" or not tagString then
		return tagString
	end
	return (tagString:gsub("[^,]+", function(tag)
		local name = tag:match("^%s*(.-)%s*$")
		return tag:gsub(name:gsub("%p", "%%%0"), (TGem("tags", name):gsub("%%", "%%%%")))
	end))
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
