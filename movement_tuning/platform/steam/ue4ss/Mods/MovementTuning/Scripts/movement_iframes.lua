-- The game's dodges' invulnerability, set from 0.15 to 0.50 s (Kevin, 26 November 2026), counted from the dodge's start
-- even when an attack or the next dodge cuts it (Kevin's choice, the same day).
--
-- 0.15 s is the game's floor, left alone: each dodge also gives GE_PerfectDash, the perfect dodge's window, 0.15 s long,
-- whose tag (CharacterState.Stand.Invulnerable.Dodge.Perfect) is a child of the dodge's own (read in the game's files).
-- Seen in game with a trial version set to 0.10 s: the player stayed invulnerable 0.15 to 0.17 s (36 dodges).
--
-- Read in the game's files (BP_PlayerDodge_Base, 26 November 2026): each start of the dodge with
-- Use Base Dash Invulnerable on gives GE_DodgeInvulnerable, keeps its handle in Invulnerable Handle, and takes it back by
-- that handle after Invulnerable Duration (0.25 s), or sooner at the dodge's Combo phase or its end: 0.268 s into the
-- first sword dodge's timeline, which faster dodges reach sooner. Each start is seen here by a new handle on the ability
-- of one of the player's new dodge tasks (movement_speed.lua's news), a frame after it as a rule, four at most (a task
-- that cannot be read yet waits): the mod's own effect (movement_iframe_effect.lua) holds the player to the time set,
-- and a shorter time takes the game's back by its handle. Verified in game the same day: the fields are read, the
-- times set are kept at 0.15, 0.25 and 0.50 s, and the game takes its effect back when asked by that handle.

local U = require("movement_unreal")
local Moves = require("movement_moves")
local Effect = require("movement_iframe_effect")

local M = {}

local MAX_CUTS = 4          -- the game's effects waiting to be taken back sooner: a dodge lasts 0.25 s at most
local UNREADABLE_SAID = 8   -- dodges whose fields cannot be read, while none could, before it is said
local EPSILON = 1e-6

-- highest: the highest dodge handle seen, the game making each handle new and higher. cuts: { asc, handle, from, at }.
-- read: a dodge's fields were read once; unreadable: dodges whose fields could not be, until then. cut_told: the first
-- of the game's effects taken back sooner was said (the game answers false for one its dodge already ended).
local I = { highest = -1, cuts = {}, read = false, unreadable = 0, said = false, told = false, cut_told = false }

local function fields(ability)
	return ability["Use Base Dash Invulnerable"], ability["Invulnerable Handle"].Handle, ability["Invulnerable Duration"]
end

-- The dodge's fields: whether it gives the game's invulnerability, its handle and the game's time; nil when unreadable.
local function dodge_of(entry)
	local ability = nil
	pcall(function() ability = entry.task.Ability end)
	if not U.is_valid(ability) then return nil end
	local ok, base, handle, game = pcall(fields, ability)
	if not ok or type(base) ~= "boolean" then return nil end
	return base, U.num(handle), U.num(game)
end

local function unreadable(log)
	if I.read or I.said then return end
	I.unreadable = I.unreadable + 1
	if I.unreadable < UNREADABLE_SAID then return end
	I.said = true
	log("the game's dodge invulnerability cannot be read from %d dodges: they keep the game's own; said once",
		I.unreadable)
end

local function begin(asc, handle, game, now, seconds, log)
	-- Without the mod's own effect (its class not in memory, the game refusing it, the part stopped), the dodge is
	-- left whole to the game, as the log then says: its effect is not taken back sooner either.
	if not Effect.hold(asc, now + seconds, log) then return end
	if game ~= nil and seconds < game - EPSILON and #I.cuts < MAX_CUTS then
		I.cuts[#I.cuts + 1] = { asc = asc, handle = handle, from = now, at = now + seconds }
	end
	if not I.told then
		I.told = true
		log("the game's dodges are invulnerable for %s s from their start (the game's own: %s s)", tostring(seconds),
			game and tostring(game) or "unknown")
	end
end

-- First thing each tick, mod on or off: the effects whose time is up are taken back. allowed: the mod and its dodges'
-- time are on; off, the mod's goes now and the game's end as the game ends them.
function M.expire(now, allowed, log)
	Effect.frame(now, allowed, log)
	if #I.cuts == 0 then return end
	if not allowed then
		I.cuts = {}
		return
	end
	local left = {}
	for _, cut in ipairs(I.cuts) do
		if now < cut.at - EPSILON then
			left[#left + 1] = cut
		elseif Effect.cut(cut.asc, cut.handle) and not I.cut_told then
			I.cut_told = true
			log("the game's own dodge invulnerability taken back %.2f s after a dodge's start; said once", now - cut.from)
		end
	end
	I.cuts = left
end

-- The player's tasks kept this frame (news, nil for none) on asc, the player's ability system; seconds: the time set,
-- nil while the game's own dodge is kept.
function M.start(asc, news, now, seconds, log)
	if news == nil or seconds == nil then return end
	for _, entry in ipairs(news) do
		if entry.key == Moves.DODGES then
			local base, handle, game = dodge_of(entry)
			if base == nil then
				unreadable(log)
			else
				I.read = true
				if base and handle ~= nil and handle > I.highest then
					I.highest = handle
					begin(asc, handle, game, now, seconds, log)
				end
			end
		end
	end
end

-- A new pawn (a loaded save, a respawn): the mod's effect goes now, and the game's end as the game ends them.
function M.forget(log)
	Effect.forget(log)
	I.cuts = {}
end

return M
