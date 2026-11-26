-- The scrolls of the list's and the rows' boxes at each frame of the open panel. First the one the navigation asked
-- for, a move the player could lose sight of (mod_panel_nav.lua); then the right stick's (D190). Pushed up or down, it
-- scrolls the column the selection is in: the list while an item of its head is chosen, or the list itself in the
-- Classic navigation; else the chosen mod's rows. The view glides (D192), from SLOWEST for the lightest push to
-- FASTEST for a full one, along a square so that a light push stays slow; let go, it goes on to the next item's edge
-- that way and rests there, so a flick still moves an item. The selection follows the view (Kevin, 13 November 2026):
-- a row, or Classic's entry, that leaves it gives way to the item whole at that edge, so Cross acts on what the
-- player sees and the D-pad goes on from there; an item of the head stays chosen, the head not scrolling. While the
-- selection follows, its band is pinned to that edge, faint, and no item is lit: under a view that glides, a band on
-- its item went along with it then jumped back an item, again and again (trial of D190), and a view stepping by
-- whole items to keep that band still (D191) was not smooth (Kevin, 14 November 2026). At rest the band goes back to
-- the chosen item, lit again. The axis is read with the left stick's (mod_panel_stick.lua); which of its ways is up
-- is learnt from the stick's own direction held as a button, and the stick scrolls as that button, at FALLBACK's
-- push, only when its axis cannot be read (D193). Not while a key or a button is awaited, nor without the
-- controller's input context; what is held when the panel opens, or when such a wait ends, scrolls nothing until
-- let go, as the buttons (mod_panel_pad_commands.lua).

local L = require("mod_panel_layout")
local Scroll = require("mod_panel_scroll")
local Stick = require("mod_panel_stick")
local Pad = require("mod_panel_pad")
local Places = require("mod_panel_places")
local Usage = require("mod_panel_usage")

local M = {}

-- Of a full push: under DEAD, nothing (the engine has its own dead zone before it, a quarter by default); FALLBACK,
-- the push of the stick held as a button. Units a second: SLOWEST and FASTEST, about 2 and 45 rows (FASTEST twice
-- the first trial's, Kevin); REST, the least speed of a view going to its rest and of the band going back to its
-- item, a row in under a tenth of a second. LONGEST: seconds, the longest frame counted, so that a hitch does not
-- jump. NEAR: units, how close to its item the band is the item's own again.
local DEAD, FALLBACK, SLOWEST, FASTEST, REST, LONGEST, NEAR = 0.1, 0.7, 90, 2000, 500, 0.05, 0.5
local UP, DOWN = "Gamepad_RightStick_Up", "Gamepad_RightStick_Down"
-- The axis' sign for a push up until the stick's buttons tell it: negative in this game with the controller tried
-- (D191), where the left stick's is positive.
local UPWARDS = -1

-- d: nav, listing (mod_panel_listing.lua), on() (whether the controller is read), waiting() (whether a key or a
-- button is awaited).
function M.new(d)
	local nav, listing = d.nav, d.listing
	-- last: the clock at the last frame (nil before an opening's first); held: pushed since the opening; way: -1 up or
	-- 1 down while the view moves, pushed or going to its rest, nil at rest; speed: the last push's, units a second;
	-- in_list, chosen: the column the selection was in at the last frame, and its place there. pin: the band pinned
	-- to an edge, for the screen (mod_panel_screen.lua), nil for none: { list (in the list, not the rows), edge (-1
	-- the top, 1 the bottom), item (the item whose band it is), shift (how far under that item: 0, or less) }.
	-- up: the axis' sign for a push up; told: whether the stick's buttons told it. Both kept from an opening to the
	-- next.
	local S = { last = nil, held = false, way = nil, speed = 0, in_list = nil, chosen = nil, pin = nil, up = UPWARDS,
		told = false }
	local pin = {}                    -- S.pin's table, used again

	-- The stick's push, up positive, 0 under DEAD; then whether it is the stick's as a button, its axis not read.
	-- With the axis read, the button only tells which way is up, so that a game option or a controller that turns the
	-- axis round turns the scroll with it. As a push it made a light one scroll fast and a further one slowly: the
	-- engine holds it from 0.27 of the stick's course, and its axis passes DEAD at 0.33 (XInputInterface.cpp line
	-- 289 and BaseInput.ini line 29 in Unreal 5.7; review of 14 November 2026).
	local function push()
		local y, down = Stick.right(), Pad.held()
		local way = (down[UP] and 1 or 0) - (down[DOWN] and 1 or 0)
		if y == nil then return way * FALLBACK, true end
		if way ~= 0 and y ~= 0 then S.up, S.told = (y > 0) == (way > 0) and 1 or -1, true end
		y = y * S.up
		return math.abs(y) < DEAD and 0 or y, false
	end

	-- The column the selection is in: whether it is the list, its box in F, its items' count and height, and the
	-- chosen item's place in it (nil for none: in the list, an item of the head is chosen).
	local function column(F)
		if nav.head == nil and not nav.in_list() then return false, F.rows, #nav.rows(), L.ROW_HEIGHT, nav.row end
		local list = listing.list(nav.mod)
		return true, F.list, #list, L.ENTRY_HEIGHT, nav.head == nil and Places.place(list, nav.mod) or nil
	end

	-- The chosen item kept among first to last, the items a view shows whole: one that left them gives way to the
	-- one at that edge. Returns the chosen item's place then, and the edge it left by (-1 the top, 1 the bottom) when
	-- it did.
	local function follow(in_list, chosen, first, last)
		if first > last or (chosen >= first and chosen <= last) then return chosen end
		local edge = chosen < first and -1 or 1
		chosen = edge < 0 and first or last
		if in_list then nav.pick(chosen) else nav.hover(chosen) end
		return chosen, edge
	end

	-- The pinned band's place at this frame. riding: the view moved away from the band's edge, where the band stays,
	-- over the item under it. Else it goes back to the chosen item at REST; once there it is that item's own again.
	local function ride(riding, chosen, offset, view, h, dt)
		local p = S.pin
		if riding then
			p.item, p.shift = Scroll.slot(p.edge < 0 and offset or offset + view - h, h)
			if S.way ~= nil then return end
		else
			local goal = (chosen - p.item) * h
			p.shift = p.shift < goal and math.min(p.shift + REST * dt, goal) or math.max(p.shift - REST * dt, goal)
		end
		if math.abs(p.shift - (chosen - p.item) * h) < NEAR then S.pin = nil end
	end

	-- At each opening, before its first frame.
	function S.start()
		S.last, S.held, S.way, S.pin, S.in_list, S.chosen = nil, true, nil, nil, nil, nil
	end

	-- At each frame of the open panel, F its frame (mod_panel_frame.lua), now the clock.
	function S.frame(F, now)
		local rows_to, list_to = nav.take_scroll()
		if rows_to ~= nil then Scroll.to(F.rows, rows_to, #nav.rows(), L.ROW_HEIGHT) end
		if list_to ~= nil then Scroll.to(F.list, list_to, #listing.list(nav.mod), L.ENTRY_HEIGHT) end
		local dt = math.min(now - (S.last or now), LONGEST)
		S.last = now
		local y, as_button = 0, false
		if d.on() then y, as_button = push() end
		-- Pushed while a key or a button is awaited: nothing, then nothing until let go, as the buttons.
		if d.waiting() then S.held = true end
		if y == 0 then S.held = false elseif S.held then y = 0 end
		local in_list, box, n, h, chosen = column(F)
		if in_list ~= S.in_list or chosen ~= S.chosen then
			-- Another hand moved the selection: its band is on it at once, and the view stays where that hand put it.
			S.pin = nil
			if y == 0 then S.way = nil end
		end
		if y ~= 0 then
			local share = (math.abs(y) - DEAD) / (1 - DEAD)
			S.way, S.speed = y > 0 and -1 or 1, SLOWEST + (FASTEST - SLOWEST) * share * share
		end
		local way, riding, offset, view = S.way, false, nil, nil
		if way ~= nil then
			local resting, arrived, moved = y == 0, nil, nil
			local speed = resting and math.max(S.speed, REST) or S.speed
			offset, view, arrived, moved = Scroll.by(box, n, h, way, speed * dt, resting)
			if offset == nil or arrived then S.way = nil end
			if offset ~= nil then
				-- For the closing's line: what the view really scrolled, not a push against its end.
				if moved ~= 0 then Usage.scrolled(math.abs(moved) / h, math.abs(y), as_button, S.told and S.up or 0) end
				if chosen ~= nil then
					local first, last = Scroll.whole(offset, view, h)
					local edge
					chosen, edge = follow(in_list, chosen, first, last)
					if edge == -way and moved ~= 0 then S.pin, pin.list, pin.edge = pin, in_list, edge end
					-- At its edge only while the chosen item is the one there: another hand may have moved the view.
					local p = S.pin
					riding = p ~= nil and p.edge == -way and moved ~= 0 and chosen == (p.edge < 0 and first or last)
				end
			end
		end
		if S.pin ~= nil then
			if chosen == nil then S.pin = nil else ride(riding, chosen, offset, view, h, dt) end
		end
		S.in_list, S.chosen = in_list, chosen
	end

	return S
end

return M
