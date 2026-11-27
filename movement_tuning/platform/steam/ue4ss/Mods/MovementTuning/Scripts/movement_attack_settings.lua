-- The attack rows of the settings: Attacks, the speed of every attack, and one row per kind of attack
-- (movement_moves.lua's ATTACK_KINDS), which follows the Attacks row or has a speed of its own. Kevin, 27 November 2026,
-- from a player's wish for the Phantom Edges apart from the weapon's attacks. Every kind follows Attacks by default,
-- so that a player who updates keeps the attacks they know.

local Moves = require("movement_moves")
local V = require("movement_values")

local M = {}

M.KEY = "Attacks"       -- the row of every attack; a kind set to this word follows it, as a move set to Global
M.DEFAULT = 1.0         -- the game's own speed

local function refused(warn, name, range, alone, using)
	warn(string.format("%s must be %s%s to %s; using %s", name, alone and "" or M.KEY .. " or ", V.show(range.min),
		V.show(range.max), using))
end

-- raw: the file's keys, lowercased. range: { min, max, step }, the speeds' (movement_settings.lua). Sets in s the
-- speed of each kind and of the attacks of no kind (s.rates), the kinds with a speed of their own (s.own), and
-- attacks_neutral: every attack is at the game's speed.
function M.resolve(raw, warn, s, range)
	local all = M.DEFAULT
	if raw[M.KEY:lower()] ~= nil then
		all = V.in_range(raw[M.KEY:lower()], range)
		if all == nil then
			all = M.DEFAULT
			refused(warn, M.KEY, range, true, V.show(all))
		end
	end
	s.rates[Moves.ATTACKS], s.attacks_neutral = all, all == 1
	for _, kind in ipairs(Moves.ATTACK_KINDS) do
		local value, own = raw[kind.setting:lower()], nil
		if value ~= nil and V.word(value) ~= M.KEY:lower() then
			own = V.in_range(value, range)
			if own == nil then refused(warn, kind.setting, range, false, M.KEY) end
		end
		s.own[kind.key], s.rates[kind.key] = own, own or all
		s.attacks_neutral = s.attacks_neutral and s.rates[kind.key] == 1
	end
end

-- "1.0", then the kinds with a speed of their own: "1.0 (LightAttacks x1.5, PhantomEdges x2.0)".
function M.describe(s)
	local parts = {}
	for _, kind in ipairs(Moves.ATTACK_KINDS) do
		if s.own[kind.key] then parts[#parts + 1] = string.format("%s x%s", kind.setting, V.show(s.own[kind.key])) end
	end
	local all = V.show(s.rates[Moves.ATTACKS])
	return #parts == 0 and all or string.format("%s (%s)", all, table.concat(parts, ", "))
end

-- The kinds' keys and their default, added to the settings file's list.
function M.entries(list)
	for _, kind in ipairs(Moves.ATTACK_KINDS) do list[#list + 1] = { kind.setting, M.KEY } end
end

return M
