-- Path of Building
--
-- Module: Locale Mod Lines
-- Translates English modifier lines (as shown on items) into the interface language, for display only.
-- The line is matched against the English stat descriptions to recover the stat values, then the
-- translated description of the same stats is rendered with the same numbers.
-- Lines that cannot be matched exactly are left in English.
--
local t_insert = table.insert
local t_concat = table.concat
local m_abs = math.abs

-- Inverse of the description value handlers (display value -> stat value), applied to {min, max}
local inverse = {
	negate = function(v) return -v[2], -v[1] end,
	negate_and_double = function(v) return -v[2] / 2, -v[1] / 2 end,
	double = function(v) return v[1] / 2, v[2] / 2 end,
	divide_by_one_hundred_and_negate = function(v) return -v[2] * 100, -v[1] * 100 end,
	plus_two_hundred = function(v) return v[1] - 200, v[2] - 200 end,
	multiplicative_damage_modifier = function(v) return v[1] - 100, v[2] - 100 end,
}
local function scale(f) return function(v) return v[1] * f, v[2] * f end end
for name, f in pairs({
	divide_by_two_0dp = 2, divide_by_three = 3, divide_by_four = 4, divide_by_five = 5, divide_by_six = 6,
	divide_by_ten_0dp = 10, divide_by_ten_1dp = 10, divide_by_ten_1dp_if_required = 10, divide_by_twelve = 12,
	divide_by_fifteen_0dp = 15, divide_by_twenty = 20, divide_by_twenty_then_double_0dp = 10,
	divide_by_one_hundred = 100, divide_by_one_hundred_1dp = 100, divide_by_one_hundred_2dp = 100, divide_by_one_hundred_2dp_if_required = 100,
	divide_by_one_thousand = 1000,
	per_minute_to_per_second = 60, per_minute_to_per_second_0dp = 60, per_minute_to_per_second_1dp = 60,
	per_minute_to_per_second_2dp = 60, per_minute_to_per_second_2dp_if_required = 60,
	["permyriad_per_minute_to_%_per_second"] = 6000,
	milliseconds_to_seconds = 1000, milliseconds_to_seconds_0dp = 1000, milliseconds_to_seconds_1dp = 1000,
	milliseconds_to_seconds_2dp = 1000, milliseconds_to_seconds_2dp_if_required = 1000,
	deciseconds_to_seconds = 10, locations_to_metres = 10,
	times_twenty = 1 / 20, times_one_point_five = 1 / 1.5, ["30%_of_value"] = 1 / 0.3, ["60%_of_value"] = 1 / 0.6,
}) do
	inverse[name] = scale(f)
end
local noop = { reminderstring = true, canonical_line = true, canonical_stat = true, _stat = true }

-- Split a text into a skeleton (numbers replaced by "#") and the list of numeric tokens.
-- Tokens: "(a-b)" ranges, optionally signed, or signed numbers.
local function tokenize(text)
	local skeleton, tokens = { }, { }
	local pos = 1
	while true do
		local s, e = text:find("[%+%-]?%(%-?%d+%.?%d*%-%-?%d+%.?%d*%)", pos)
		local s2, e2 = text:find("[%+%-]?%d+%.?%d*", pos)
		if s2 and (not s or s2 < s) then
			s, e = s2, e2
		end
		if not s then
			break
		end
		t_insert(skeleton, text:sub(pos, s - 1))
		t_insert(skeleton, "#")
		t_insert(tokens, text:sub(s, e))
		pos = e + 1
	end
	t_insert(skeleton, text:sub(pos))
	return t_concat(skeleton), tokens
end

local function parseToken(token)
	local sign, a, b = token:match("^([%+%-]?)%((%-?[%d%.]+)%-(%-?[%d%.]+)%)$")
	if a then
		a, b = tonumber(a), tonumber(b)
		if sign == "-" then
			a, b = -b, -a
		end
		return a, b
	end
	local n = tonumber((token:gsub("^%+", "")))
	return n, n
end

-- Template text -> skeleton and the slot list ({ index = n, plus = bool } or { literal = "text" })
local placeholder = "{(%d*):?(%+?)d?}"
local function parseTemplate(text)
	local slots = { }
	-- Mark placeholders, absorbing a literal sign written before them
	local marked = text:gsub("(%+?){(%d*):?(%+?)d?}", function(lit, n, plus)
		t_insert(slots, { index = (tonumber(n) or 0) + 1, plus = plus == "+" or lit == "+" })
		return "\1"
	end)
	-- Numbers written in the text are literal slots, merged in reading order with the placeholders
	local skeleton, ordered, ph = { }, { }, 0
	local pos = 1
	while true do
		local s, e = marked:find("[%+%-]?%d+%.?%d*", pos)
		local m = marked:find("\1", pos, true)
		if m and (not s or m < s) then
			t_insert(skeleton, marked:sub(pos, m - 1))
			t_insert(skeleton, "#")
			ph = ph + 1
			t_insert(ordered, slots[ph])
			pos = m + 1
		elseif s then
			t_insert(skeleton, marked:sub(pos, s - 1))
			t_insert(skeleton, "#")
			t_insert(ordered, { literal = marked:sub(s, e) })
			pos = e + 1
		else
			break
		end
	end
	t_insert(skeleton, marked:sub(pos))
	return t_concat(skeleton), ordered
end

local function matchLimit(variants, val)
	for _, desc in ipairs(variants) do
		if not desc.gem_quality then
			local match = true
			for i, limit in ipairs(desc.limit) do
				local v = val[i] or 0
				if limit[1] == "!" then
					if v == limit[2] then
						match = false
						break
					end
				elseif (limit[2] ~= "#" and v > limit[2]) or (limit[1] ~= "#" and v < limit[1]) then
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

local function specsFor(desc, index)
	local list = { }
	for _, spec in ipairs(desc) do
		if spec.v == index and not noop[spec.k] then
			t_insert(list, spec.k)
		end
	end
	return t_concat(list, ",")
end

-- A value that satisfies the variant's limit, for stats the line does not show
local function limitValue(limit)
	if not limit then
		return 0
	elseif limit[1] == "!" then
		return limit[2] + 1
	elseif limit[1] ~= "#" then
		return limit[1]
	elseif limit[2] ~= "#" then
		return limit[2]
	end
	return 1
end

return function(englishScope, translatedScope)
	local index = { }
	for _, descriptor in ipairs(englishScope) do
		if descriptor.stats and descriptor[1] then
			local key = t_concat(descriptor.stats, "|")
			for _, variant in ipairs(descriptor[1]) do
				if variant.text and not variant.text:find("\n") and not variant.gem_quality then
					local skeleton, slots = parseTemplate(variant.text)
					index[skeleton] = index[skeleton] or { }
					t_insert(index[skeleton], { descriptor = descriptor, variant = variant, slots = slots, key = key })
				end
			end
		end
	end

	local cache = { }
	local function translate(line)
		local skeleton, tokens = tokenize(line)
		for _, cand in ipairs(index[skeleton] or { }) do
			local variant = cand.variant
			local shown = { }
			local ok = true
			for k, slot in ipairs(cand.slots) do
				if slot.literal then
					if tonumber(slot.literal) ~= tonumber(tokens[k]) then
						ok = false
						break
					end
				else
					shown[slot.index] = tokens[k]
				end
			end
			local translatedVariants = ok and translatedScope[cand.key]
			if translatedVariants then
				-- Recover the stat values
				local val = { }
				for i = 1, #cand.descriptor.stats do
					if shown[i] then
						local v = { parseToken(shown[i]) }
						for s = #variant, 1, -1 do
							local spec = variant[s]
							if spec.v == i and not noop[spec.k] then
								if not inverse[spec.k] then
									ok = false
									break
								end
								v[1], v[2] = inverse[spec.k](v)
							end
						end
						val[i] = v[1]
					else
						val[i] = limitValue(variant.limit[i])
					end
				end
				if ok and matchLimit(cand.descriptor[1], val) == variant then
					local tVariant = matchLimit(translatedVariants, val)
					if tVariant then
						local text = tVariant.text:gsub("(%+?){(%d*):?(%+?)d?}", function(lit, n, plus)
							local i = (tonumber(n) or 0) + 1
							local token = shown[i]
							if not token or specsFor(tVariant, i) ~= specsFor(variant, i) then
								ok = false
								return ""
							end
							token = token:gsub("^%+", "")
							if (plus == "+" or lit == "+") and not token:match("^%-") then
								token = "+" .. token
							end
							return token
						end)
						if ok and not text:find("\n") then
							return text
						end
					end
				end
			end
		end
	end

	return function(line)
		local result = cache[line]
		if result == nil then
			result = translate(line) or false
			cache[line] = result
		end
		return result or line
	end
end
