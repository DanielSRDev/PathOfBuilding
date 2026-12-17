-- Path of Building
--
-- Module: Stat Describer
-- Manages stat description files, and provides stat descriptions
--
local pairs = pairs
local ipairs = ipairs
local t_insert = table.insert
local s_format = string.format
local t_concat = table.concat

local scopes = { }

local function getScope(scopeName)
	if not scopes[scopeName] then
		local scope = LoadModule("Data/StatDescriptions/"..scopeName)
		scope.name = scopeName
		if scope.parent then
			local parentScope = getScope(scope.parent)
			scope.scopeList = copyTable(parentScope.scopeList, true)
		else
			scope.scopeList = { }
		end
		t_insert(scope.scopeList, 1, scope)
		scopes[scopeName] = scope
		return scope
	else
		return scopes[scopeName]
	end
end

local function matchLimit(lang, val, quality) 
	for _, desc in ipairs(lang) do
		if quality or not desc.gem_quality then -- Skip gem_quality lines for regular mods
			local match = true
			for i, limit in ipairs(desc.limit) do
				if limit[1] == "!" then
					if val[i].min == limit[2] then
						match = false
						break
					end
				elseif (limit[2] ~= "#" and val[i].min > limit[2]) or (limit[1] ~= "#" and val[i].min < limit[1]) then
					match = false
					break
				end
			end
			if match then
				return desc
			end
		end
	end
end

local indexableNonActiveSupports = require("Data.PearlSupports")
local formatterNames = require("Data.StatDescriptionFormatters")
local function applySpecial(val, spec)
	if spec.k == "negate" then
		val[spec.v].max, val[spec.v].min = -val[spec.v].min, -val[spec.v].max
	elseif spec.k == "invert_chance" then
		val[spec.v].max, val[spec.v].min = 100 - val[spec.v].min, 100 - val[spec.v].max
	elseif spec.k == "negate_and_double" then
		val[spec.v].max, val[spec.v].min = -2 * val[spec.v].min, -2 * val[spec.v].max
	elseif spec.k == "divide_by_two_0dp" then
		val[spec.v].min = val[spec.v].min / 2
		val[spec.v].max = val[spec.v].max / 2
	elseif spec.k == "divide_by_ten_0dp" then
		val[spec.v].min = val[spec.v].min / 10
		val[spec.v].max = val[spec.v].max / 10
	elseif spec.k == "divide_by_fifteen_0dp" then
		val[spec.v].min = val[spec.v].min / 15
		val[spec.v].max = val[spec.v].max / 15
	elseif spec.k == "divide_by_four" then
		val[spec.v].min = val[spec.v].min / 4
		val[spec.v].max = val[spec.v].max / 4
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_five" then
		val[spec.v].min = val[spec.v].min / 5
		val[spec.v].max = val[spec.v].max / 5
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_six" then
		val[spec.v].min = val[spec.v].min / 6
		val[spec.v].max = val[spec.v].max / 6
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_ten_1dp_if_required" or spec.k == "divide_by_ten_1dp" then
		val[spec.v].min = round(val[spec.v].min / 10, 1)
		val[spec.v].max = round(val[spec.v].max / 10, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_twelve" then
		val[spec.v].min = val[spec.v].min / 12
		val[spec.v].max = val[spec.v].max / 12
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_twenty" then
		val[spec.v].min = val[spec.v].min / 20
		val[spec.v].max = val[spec.v].max / 20
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_one_hundred" then
		val[spec.v].min = val[spec.v].min / 100
		val[spec.v].max = val[spec.v].max / 100
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_one_hundred_1dp" then
		val[spec.v].min = round(val[spec.v].min / 100, 1)
		val[spec.v].max = round(val[spec.v].max / 100, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_one_hundred_2dp_if_required" or spec.k == "divide_by_one_hundred_2dp" then
		val[spec.v].min = round(val[spec.v].min / 100, 2)
		val[spec.v].max = round(val[spec.v].max / 100, 2)
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_one_hundred_and_negate" then
		val[spec.v].min = -round(val[spec.v].min / 100, 1)
		val[spec.v].max = -round(val[spec.v].max / 100, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "divide_by_twenty_then_double_0dp" then -- O_O
		val[spec.v].min = round(val[spec.v].min / 20) * 2
		val[spec.v].max = round(val[spec.v].max / 20) * 2
	elseif spec.k == "divide_by_one_thousand" then
		val[spec.v].min = val[spec.v].min / 1000
		val[spec.v].max = val[spec.v].max / 1000
		val[spec.v].fmt = "g"
	elseif spec.k == "per_minute_to_per_second" then
		val[spec.v].min = round(val[spec.v].min / 60, 1)
		val[spec.v].max = round(val[spec.v].max / 60, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "permyriad_per_minute_to_%_per_second" then
		val[spec.v].min = round(val[spec.v].min / 60 / 100, 1)
		val[spec.v].max = round(val[spec.v].max / 60 / 100, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "per_minute_to_per_second_0dp" then
		val[spec.v].min = val[spec.v].min / 60
		val[spec.v].max = val[spec.v].max / 60
	elseif spec.k == "per_minute_to_per_second_1dp" then
		val[spec.v].min = round(val[spec.v].min / 60, 1)
		val[spec.v].max = round(val[spec.v].max / 60, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "per_minute_to_per_second_2dp" then
		val[spec.v].min = round(val[spec.v].min / 60, 2)
		val[spec.v].max = round(val[spec.v].max / 60, 2)
		val[spec.v].fmt = "g"
	elseif spec.k == "per_minute_to_per_second_2dp_if_required" then
		val[spec.v].min = round(val[spec.v].min / 60, 2)
		val[spec.v].max = round(val[spec.v].max / 60, 2)
		val[spec.v].fmt = "g"
	elseif spec.k == "milliseconds_to_seconds" then
		val[spec.v].min = val[spec.v].min / 1000
		val[spec.v].max = val[spec.v].max / 1000
		val[spec.v].fmt = "g"
	elseif spec.k == "milliseconds_to_seconds_0dp" then
		val[spec.v].min = val[spec.v].min / 1000
		val[spec.v].max = val[spec.v].max / 1000
	elseif spec.k == "milliseconds_to_seconds_1dp" then
		val[spec.v].min = round(val[spec.v].min / 1000, 1)
		val[spec.v].max = round(val[spec.v].max / 1000, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "milliseconds_to_seconds_2dp" then
		val[spec.v].min = round(val[spec.v].min / 1000, 2)
		val[spec.v].max = round(val[spec.v].max / 1000, 2)
		val[spec.v].fmt = "g"					
	elseif spec.k == "milliseconds_to_seconds_2dp_if_required" then
		val[spec.v].min = round(val[spec.v].min / 1000, 2)
		val[spec.v].max = round(val[spec.v].max / 1000, 2)
		val[spec.v].fmt = "g"					
	elseif spec.k == "deciseconds_to_seconds" then
		val[spec.v].min = val[spec.v].min / 10
		val[spec.v].max = val[spec.v].max / 10
		val[spec.v].fmt = "g"
	elseif spec.k == "locations_to_metres" then
		val[spec.v].min = val[spec.v].min / 10
		val[spec.v].max = val[spec.v].max / 10
		val[spec.v].fmt = "g"
	elseif spec.k == "30%_of_value" then
		val[spec.v].min = val[spec.v].min * 0.3
		val[spec.v].max = val[spec.v].max * 0.3
	elseif spec.k == "60%_of_value" then
		val[spec.v].min = val[spec.v].min * 0.6
		val[spec.v].max = val[spec.v].max * 0.6
	elseif spec.k == "multiplicative_damage_modifier" then
		val[spec.v].min = 100 + val[spec.v].min
		val[spec.v].max = 100 + val[spec.v].max
	elseif spec.k == "multiplicative_permyriad_damage_modifier" then
		val[spec.v].min = 100 + round(val[spec.v].min / 100, 1)
		val[spec.v].max = 100 + round(val[spec.v].max / 100, 1)
		val[spec.v].fmt = "g"
	elseif spec.k == "multiply_by_four" then
		val[spec.v].min = val[spec.v].min * 4
		val[spec.v].max = val[spec.v].max * 4
	elseif spec.k == "times_one_point_five" then
		val[spec.v].min = val[spec.v].min * 1.5
		val[spec.v].max = val[spec.v].max * 1.5
	elseif spec.k == "times_twenty" then
		val[spec.v].min = val[spec.v].min * 20
		val[spec.v].max = val[spec.v].max * 20
	elseif spec.k == "double" then
		val[spec.v].min = val[spec.v].min * 2
		val[spec.v].max = val[spec.v].max * 2
	elseif spec.k == "plus_two_hundred" then
		val[spec.v].min = val[spec.v].min + 200
		val[spec.v].max = val[spec.v].max + 200
	elseif spec.k == "reminderstring" or spec.k == "canonical_line" or spec.k == "canonical_stat" or spec.k == "_stat" then
	elseif spec.k == "display_indexable_non_active_support" then
		local gem = indexableNonActiveSupports[val[spec.v].min]
		local gemText = gem and gem.baseItemName and gem.baseItemName:gsub(" Support", "") or ""
		val[spec.v].fmt = "s"
		val[spec.v].min = gemText
		val[spec.v].max = gemText
	elseif formatterNames[spec.k] then
		-- Ranges describe the lowest value, as the per-value descriptions did before 3.30
		val[spec.v].min = formatterNames[spec.k][val[spec.v].min] or val[spec.v].min
		val[spec.v].max = val[spec.v].min
		val[spec.v].fmt = "s"
	elseif spec.k then
		ConPrintf("Unknown description function: %s", spec.k)
	end
end

local function buildValues(statList, stats, copy)
	local val = { }
	local stat
	for i, s in ipairs(statList) do
		if stats[s] then
			if type(stats[s]) == "number" then
				val[i] = { min = stats[s], max = stats[s] }
			else
				val[i] = copy and copyTable(stats[s]) or stats[s]
			end
			stat = s
		else
			val[i] = { min = 0, max = 0 }
		end
		val[i].fmt = "d"
	end
	return val, stat
end

local function formatDescription(desc, val)
	for _, spec in ipairs(desc) do
		applySpecial(val, spec)
	end
	return (desc.text:gsub("{(%d)}", function(n) 
		local v = val[tonumber(n)+1]
		if v.min == v.max then
			return s_format("%"..v.fmt, v.min)
		else
			return s_format("(%"..v.fmt.."-%"..v.fmt..")", v.min, v.max)
		end
	end):gsub("{}", function() 
		local v = val[1]
		if v.min == v.max then
			return s_format("%"..v.fmt, v.min)
		else
			return s_format("(%"..v.fmt.."-%"..v.fmt..")", v.min, v.max)
		end
	end):gsub("{:%+?d}", function() 
		local v = val[1]
		if v.min == v.max then
			return s_format("%"..v.fmt, v.min)
		else
			return s_format("(%"..v.fmt.."-%"..v.fmt..")", v.min, v.max)
		end
	end):gsub("{(%d):(%+?)d}", function(n, fmt)
		local v = val[tonumber(n)+1]
		if v.min == v.max then
			return s_format("%"..fmt..v.fmt, v.min)
		elseif fmt == "+" then
			if v.max < 0 then
				return s_format("-(%d-%d)", -v.min, -v.max)
			else
				return s_format("+(%d-%d)", v.min, v.max)
			end
		else
			return s_format("(%"..fmt..v.fmt.."-%"..fmt..v.fmt..")", v.min, v.max)
		end
	end):gsub("%%%%","%%"))
end

-- Translated descriptions for the current interface language (display only), loaded on first use
local translationCache = { }
local function getTranslations(scopeName)
	local lang = GetLanguage and GetLanguage() or "en"
	if lang == "en" then
		return nil
	end
	local key = lang .. "/" .. scopeName
	if translationCache[key] == nil then
		translationCache[key] = LoadLocaleData and LoadLocaleData("StatDescriptions/" .. scopeName) or false
	end
	return translationCache[key] or nil
end

return function(stats, scopeName, quality)
	local rootScope = getScope(scopeName)

	-- Figure out which descriptions we need, and identify them by the first stat that they describe
	local describeStats = { }
	for s, v in pairs(stats) do
		if (type(v) == "number" and v ~= 0) or (type(v) == "table" and (v.min ~= 0 or v.max ~= 0)) then	
			for depth, scope in ipairs(rootScope.scopeList) do
				if scope[s] then
					local descriptor = scope[scope[s]]
					if descriptor[1] then
						describeStats[descriptor.stats[1]] = { depth = depth, order = scope[s], description = scope[scope[s]], scope = scope }
					end
					break
				end
			end
		end
	end

	-- Sort them by depth/order
	local descOrdered = { }
	for s, descriptor in pairs(describeStats) do
		t_insert(descOrdered, descriptor)
	end
	table.sort(descOrdered, function(a, b) if a.depth ~= b.depth then return a.depth > b.depth else return a.order < b.order end end)

	-- Describe the stats
	local out = { }
	local lineMap = { }
	local translated = { }
	for _, descriptor in ipairs(descOrdered) do
		local val, stat = buildValues(descriptor.description.stats, stats)
		local desc = matchLimit(descriptor.description[1], val, quality)
		if desc then
			local statDesc = formatDescription(desc, val)
			local lines = { }
			for line in (statDesc.."\\n"):gmatch("([^\\]+)\\n") do
				t_insert(out, line)
				t_insert(lines, line)
				lineMap[line] = stat
			end
			-- Display translation (the English lines stay the reference for parsing and lineMap)
			local translations = getTranslations(descriptor.scope.name)
			local translatedDescs = translations and translations[t_concat(descriptor.description.stats, "|")]
			if translatedDescs then
				local tVal = buildValues(descriptor.description.stats, stats, true)
				local tDesc = matchLimit(translatedDescs, tVal, quality)
				if tDesc then
					local tLines = { }
					for line in (formatDescription(tDesc, tVal).."\\n"):gmatch("([^\\]+)\\n") do
						t_insert(tLines, line)
					end
					for i, line in ipairs(lines) do
						if #tLines == #lines then
							translated[line] = tLines[i]
						else
							-- Different line count: show the whole translation on the first line
							translated[line] = i == 1 and t_concat(tLines, " ") or ""
						end
					end
				end
			end
		end
	end
	return out, lineMap, translated
end
