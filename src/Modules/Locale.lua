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

-- PROOF OF CONCEPT: hardcoded language until a selector exists in Options.
SetLanguage("pt-BR")
