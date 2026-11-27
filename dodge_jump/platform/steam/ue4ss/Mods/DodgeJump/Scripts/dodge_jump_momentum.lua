-- The speed an air jump keeps (1.0.9, the Keep momentum setting), asked by a player on Nexus on 26 November 2026:
-- running fast, a double or triple jump slowed the character down to its dodge's own speed.
-- A dodge played by the mod moves the character by its animation (dodge_jump_air.lua), at about 740 units/s for the
-- double jump and 500 for the triple, whatever the speed before it. The character has a setting that stretches every
-- animation's movement, AnimRootMotionTranslationScale; written as a property it works, and the speed follows it
-- exactly (MomentumProbe, session 2 of 26 November 2026: every speed doubled at 2; the engine's function of the same
-- name cannot be called from here). So each air jump stretches its dodge by the speed to keep, over the dodge's own
-- speed, never less than 1. A plain run (750) is already faster than the triple jump's dodge: it goes 1.5 times
-- faster than before 1.0.9, the double jump as before.
-- The speed to keep is the highest of three: on the ground just before the takeoff, at the takeoff, and just before
-- the first air jump of the flight. The game's own jump moves at its own speed from its first tick in the air: a
-- sprint at 1,900 or 2,850 reads 950 there, then about 1,100 (trials of 27 November 2026, sessions 3 and 4, Movement
-- Tuning's sprint at 2 and 3 times; Kevin saw at once that the air jumps were the same at every speed). So the
-- speed on the ground is read at each tick there while the setting is on: nothing later still holds it.
-- A second setting keeps only a share of that speed, 0.4 to 1 (Kevin, 27 November 2026: with movement 2 or 3 times
-- faster, some will find the air jumps too long).
-- That setting stretches the game's own dodges and attacks too, so it is ours only while our dodge is the montage
-- playing: checked first thing each tick, mod on or off, and put back at the landing, at a new pawn, and as soon as
-- anything else plays. One pawn at most is held. A setting that cannot be put back switches this off for good,
-- rather than stretching again at each air jump.
-- Not kept: the end of a dodge played to its end in the air still slows down, as before (nothing to stretch there).

local U = require("dodge_jump_unreal")
local Objects = require("dodge_jump_objects")

local M = {}

local FIELD = "AnimRootMotionTranslationScale"
local CHARACTER = "/Script/Engine.Character"
-- Units/s each dodge moves at by itself at speed setting 1, in the order of dodge_jump_air.lua's DODGES: the mean of
-- its moving part (MomentumProbe, session 2: 613 to 997 for the double jump, 203 to 618 for the triple).
M.OWN_SPEED = { 740, 500 }
-- The most a dodge is stretched: a sprint at 3 times its speed (2,850) keeps it through a triple jump (5.7). Up to
-- 5.66 was run in game on 27 November 2026 (session 5).
M.MAX_STRETCH = 6
local MAX_TRIES = 3               -- writes the game may refuse before the setting is left as it is
-- Seconds on the ground under which a flight keeps no more speed than the one before it. A stretched dodge's speed
-- swings around the speed kept (1,283 at its top for 950), and a landing reads it: a few brushes with the ground, a
-- step or a ledge's edge, would raise the speed kept from flight to flight (code review of 27 November 2026). The
-- game takes no jump before 0.27 s on the ground (landing enquiry, 3 November 2026), so no run-up is this short.
M.SHORT_GROUND = 0.2
local KEPT = "air jumps keep the speed before them: %.0f units/s this time, the %s jump's movement stretched %.2f "
	.. "times; said once"
local REFUSED = "could not stretch an air jump's movement (the game's value reads %s): air jumps move at their "
	.. "dodge's own speed; said once"
local STUCK = "could not put back how far animations move the character after an air jump, in %d tries: it stays "
	.. "until the next loaded save, and air jumps keep no more speed; said once"
local UNREAD = "could not read the speed before an air jump: it moves at its dodge's own speed; said once"

-- speed: the speed kept for this flight; nil before its first air jump, false when it could not be read.
-- ground: the speed along the ground at the last tick there; takeoff: the higher of it and the speed at the takeoff;
-- nil when not read. last, landed: the speed the last flight kept and the clock of its landing; most: the most
-- this flight keeps, or nil.
-- pawn, m, rest: the pawn whose setting is stretched, for which dodge, and the value to put back.
local K = { speed = nil, ground = nil, takeoff = nil, last = nil, landed = nil, most = nil, pawn = nil, m = nil,
	rest = nil, tries = 0, off = false, said = {} }

local function once(log, key, fmt, ...)
	if K.said[key] then return end
	K.said[key] = true
	log(fmt, ...)
end

local function drop()
	K.pawn, K.m, K.rest, K.tries = nil, nil, nil, 0
end

local function speed_of(cmc)
	local v = cmc.Velocity
	local x, y = U.num(v.X), U.num(v.Y)
	if x ~= nil and y ~= nil then return math.sqrt(x * x + y * y) end
end

local function speed_of_pawn(pawn)
	return speed_of(pawn.CharacterMovement)
end

-- The speed along the ground read by one of the two functions above, or nil.
local function along(read, object)
	local ok, speed = pcall(read, object)
	return ok and speed or nil
end

local function is_playing(pawn, m)
	return pawn.Mesh:GetAnimInstance():Montage_IsPlaying(m)
end

-- Puts the game's value back. While the game refuses, the pawn is kept and the next tick tries again. A write that
-- goes through says nothing of what it did (UE4SS does not fail on a field an object has not): the value is read
-- again, and anything but the game's is a refusal.
function M.release(log)
	local pawn = K.pawn
	if pawn == nil then return end
	-- The pawn gone, its setting went with it.
	if not Objects.usable(pawn, CHARACTER) then return drop() end
	if U.write(pawn, FIELD, K.rest) and U.read(pawn, FIELD) == K.rest then return drop() end
	K.tries = K.tries + 1
	if K.tries < MAX_TRIES then return end
	K.off = true
	once(log, "stuck", STUCK, MAX_TRIES)
	drop()
end
local release = M.release

-- An air jump is about to play dodge m (which: 1 double, 2 triple) at rate, and keeps share of the speed before it.
-- Returns the speed it keeps, or nil when none is.
function M.stretch(pawn, m, which, rate, share, log)
	if K.off then return nil end
	if K.speed == nil then
		local before = along(speed_of_pawn, pawn)
		K.speed = (before or K.takeoff) and math.max(before or 0, K.takeoff or 0) or false
		if K.speed and K.most ~= nil then K.speed = math.min(K.speed, K.most) end
	end
	local speed = K.speed and K.speed * share
	if not speed then
		release(log)
		once(log, "unread", UNREAD)
		return nil
	end
	local stretch = math.min(speed / (M.OWN_SPEED[which] * rate), M.MAX_STRETCH)
	-- Another pawn's is put back first. While the game refuses, no second one is stretched: only one can be followed.
	if stretch <= 1 or (K.pawn ~= nil and U.address(K.pawn) ~= U.address(pawn)) then
		release(log)
		if stretch <= 1 or K.pawn ~= nil then return speed end
	end
	-- The game's value is read only while ours is not in place.
	local rest = K.rest or U.read(pawn, FIELD)
	local written = rest ~= nil and rest > 0 and U.write(pawn, FIELD, rest * stretch)
	-- Read again, as in release: a write that changed nothing is a refusal too. An unreadable value is not: the
	-- write may have gone through, and the pawn must be followed for the game's value to be put back.
	if not written or U.read(pawn, FIELD) == rest then
		once(log, "refused", REFUSED, tostring(rest))
		return speed
	end
	K.pawn, K.m, K.rest, K.tries = pawn, m, rest, 0
	once(log, "kept", KEPT, speed, which == 1 and "double" or "triple", stretch)
	return speed
end

-- First thing each tick. allowed: the mod and its Keep momentum setting are on. Anything but our dodge playing, an
-- attack started in the air say, and the game's value is back.
function M.frame(allowed, log)
	-- Off, the ground is not read: its last speed must not be the one kept once the setting is back on in the air.
	if not allowed then K.ground = nil end
	if K.pawn == nil then return end
	local playing = nil
	if allowed and Objects.usable(K.pawn, CHARACTER) and Objects.usable(K.m, Objects.MONTAGE) then
		local ok, answer = pcall(is_playing, K.pawn, K.m)
		playing = ok and answer
	end
	if playing ~= true then release(log) end
end

-- Each tick on the ground while the setting is on. cmc: the player's movement component.
function M.ground(cmc)
	if K.off then return end
	K.ground = along(speed_of, cmc)
end

-- Landing: the game's value is back, and the speed this flight kept bounds a flight that follows at once.
function M.landed(now, log)
	K.last, K.landed = K.speed or K.most or nil, now
	release(log)
end

-- Takeoff: the next air jump reads the speed to keep. cmc: the player's movement component, or nil when the setting
-- is off, and nothing is read.
function M.takeoff(cmc, now)
	if K.off then return end
	local first = cmc ~= nil and along(speed_of, cmc) or nil
	local ground = cmc ~= nil and K.ground or nil
	K.speed, K.ground, K.takeoff = nil, nil, (first or ground) and math.max(first or 0, ground or 0) or nil
	K.most = K.last ~= nil and now - K.landed < M.SHORT_GROUND and K.last or nil
	K.last = nil
end

-- A new pawn (a loaded save, a respawn): the old one gets the game's value back if it is still there.
function M.forget(log)
	K.speed, K.ground, K.takeoff, K.last, K.most = nil, nil, nil, nil, nil
	release(log)
end

return M
