--!strict
-- Mission steps: arson, chases, tailing, car smashing.
return function(E: any): any
local call, player, say, say_now, near, alive, dist_to = E.call, E.player, E.say, E.say_now, E.near, E.alive, E.dist_to
local WorldNav, Runs, Make, SPOTS, goal = E.WorldNav, E.Runs, E.Make, E.SPOTS, E.goal

local function V(pool: string): { string }
	local out = {}
	for _, l in require("fc_voices")[pool] or {} do
		table.insert(out, (string.gsub(l[1], "^@", "Biker")))
	end
	return out
end

local MOLOTOV, BAT = 0x517AB3F0, 0x29E48687
local Jobs: any = { crate = nil :: any }

local function give(ped: string, item: number, n: number)
	pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", ped, item, n)
end

local function keep(r: any, e: string?): boolean
	if e == nil then
		return false
	end
	if Runs.now ~= r then
		Make.delete(e)
		return false
	end
	table.insert(r.cast, e)
	return true
end

local function here(): (number, number, number)
	local _, x, y, z = WorldNav.player_coords()
	return x, y, z
end

local function set_down(e: string, still: boolean)
	pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, still)
end

local function crate(r: any, x: number, y: number, z: number, n: number, again: boolean): any
	local c = { x = x, y = y, z = z, n = n, again = again, rest = 0.0, bottles = {} :: { string } }
	Make.add("run", "object", "prop_am_crate_beer_patriot_01a", x, y, z + 0.05, 0, function(e: string?)
		if keep(r, e) then
			set_down(e :: string, true)
		end
	end)
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.6
		Make.add("run", "object", "prop_am_con_molotov_01a", x + math.cos(a) * 0.42, y + math.sin(a) * 0.42, z + 0.05, a, function(e: string?)
			if keep(r, e) then
				set_down(e :: string, true)
				table.insert(c.bottles, e :: string)
			end
		end)
	end
	return c
end

local POCKET = 5
local function bottles(): number
	local ok, kind = pcall(call, "WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON", "h,u32->u32", player(), MOLOTOV)
	if not ok or type(kind) ~= "number" or kind == 0 then
		return 0
	end
	local ok_n, n = pcall(call, "WEAPON::GET_PED_AMMO_BY_TYPE", "h,u32->i32", player(), kind)
	return if ok_n and type(n) == "number" then n else 0
end

local function grab_bottles(c: any, done: (() -> ())?)
	Runs.grab = { x = c.x, y = c.y, z = c.z + 0.5, text = if c.again then "REPRENDRE DES MOLOTOVS" else "PRENDRE LES MOLOTOVS", run = function()
		Runs.grab = nil
		Runs.stoop(false)
		c.rest = 12
		local had = bottles()
		local more = math.clamp(POCKET - had, 0, c.n)
		if more > 0 then
			give(player(), MOLOTOV, more)
		end
		if not c.again then
			for _, e in c.bottles do
				Make.delete(e)
			end
			table.clear(c.bottles)
		end
		say_now(if more > 0 then string.format("%d Molotov sur toi. Cinq maximum. Évite de fumer.", had + more) else "T'en as déjà plein les poches.", 4)
		if done ~= nil then
			done()
		end
	end }
end

Runs.extra.molo = function(_st: any, s: any, spot: any, words: any): any
	local place, text = spot(s[2]), words(s[4])
	local c, taken = nil :: any, nil :: number?
	local full = false
	return {
		hint = text,
		enter = function()
			if bottles() >= math.min(s[3], 3) then
				full = true
				vise.log(string.format("[FC] Molotov : déjà %d sur lui, étape sautée", bottles()))
				say("T'as déjà des Molotov sur toi. Pas besoin de détour.", 4)
				return
			end
			E.gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now
			local px, py = here()
			if full then
				return true
			end
			if taken ~= nil then
				taken -= dt
				if taken <= 0 and taken > -10 then
					Runs.unpose(player())
					taken = -20
				end
				return taken < 0 and not E.talking()
			end
			if c == nil then
				if not near(place, 60) then
					return false
				end
				local x, y, z = Runs.meet_spot(place, nil, 1.3, true)
				if x == nil then
					return false
				end
				c = crate(r, x, y, z, s[3], false)
				E.gps_off()
				goal.add(x, y, z, true)
				return false
			end
			Runs.hint = "Les Molotov sont au point jaune. Sers-toi : F."
			r.waiting = WorldNav.dist2d(px, py, c.x, c.y) < 8
			if WorldNav.dist2d(px, py, c.x, c.y) < 2.4 and Runs.on_foot() then
				grab_bottles(c, function()
					taken = 0.8
					for _, l in s[5] do
						say(l, 4)
					end
				end)
				if r.key and Runs.grab ~= nil then
					Runs.grab.run()
				end
			else
				Runs.grab = nil
			end
			return false
		end,
	}
end

local function fires(x: number, y: number, z: number, reach: number): boolean
	local ok, n = pcall(call, "FIRE::GET_NUMBER_OF_FIRES_IN_RANGE", "v3,f32->i32", x, y, z, reach)
	return ok and type(n) == "number" and n > 0
end

Runs.extra.burn = function(_st: any, s: any, spot: any, words: any): any
	local place, kind, what, guards, text = spot(s[2]), s[3], s[4], s[5], words(s[6])
	local points = nil :: { any }?
	local spare = nil :: any
	local gang: { string } = {}
	local wait, after, lit, alert = 0.0, nil :: number?, 0, false

	local function add(list: { any }, x: number, y: number, z: number): any
		local p = { x = x, y = y, z = z, lit = false, e = nil :: string?, mark = nil :: number? }
		table.insert(list, p)
		return p
	end

	local function find(): { any }?
		local r = Runs.now
		local list = {} :: { any }
		if kind == "car" then
			local x, y, z = Runs.park(place)
			if x == nil then
				return nil
			end
			local p = add(list, x, y, z)
			Make.add("run", "vehicle", what, x, y, z + 0.6, math.random() * 6, function(e: string?)
				if keep(r, e) then
					p.e = e
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", e, true, 0, true)
					pcall(call, "VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", e, 2)
				end
			end)
			return list
		end
		local x, y, z = Runs.meet_spot(place, nil, 1.6, true)
		if x == nil then
			return nil
		end
		if kind == "wall" then
			for i = 0, 23 do
				local wx, wy, nx, ny = Runs.wall(x, y, z + 1, (i * 7 % 24) / 24 * 2 * math.pi, 26)
				if wx ~= nil and #list < what then
					local free = true
					for _, p in list do
						free = free and WorldNav.dist2d(wx, wy, p.x, p.y) > 5
					end
					if free then
						add(list, wx + nx * 0.6, wy + ny * 0.6, z)
					end
				end
			end
		end
		while #list < (if type(what) == "number" then what else 1) do
			local a = #list * 2.1
			local p = add(list, x + math.cos(a) * 2.6, y + math.sin(a) * 2.6, z)
			Make.add("run", "object", "prop_am_crate_wood_04a", p.x, p.y, z + 0.05, a, function(e: string?)
				if keep(r, e) then
					p.e = e
					set_down(e :: string, true)
				end
			end)
		end
		return list
	end

	return {
		hint = text,
		enter = function()
			E.gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now
			local px, py = here()
			if after ~= nil then
				after -= dt
				Runs.hint = "Recule, ou tu vas perdre tes sourcils."
				return after <= 0 and not E.talking()
			end
			if points == nil then
				if not near(place, 60) then
					return false
				end
				local list = find()
				if list == nil then
					return false
				end
				points = list
				E.gps_off()
				for i, p in list do
					p.mark = goal.add(p.x, p.y, p.z, i == 1)
				end
				local sx, sy, sz = Runs.meet_spot(place, list, 1.2, true)
				if sx ~= nil then
					spare = crate(r, sx, sy, sz, 3, true)
				end
				local crew = Runs.crew()
				for i = 1, guards do
					Make.add("run", "ped", crew(i), list[1].x + math.cos(i * 1.7) * 5, list[1].y + math.sin(i * 1.7) * 5, list[1].z + 1, i, function(p: string?)
						if p ~= nil then
							table.insert(r.foes, p)
							table.insert(gang, p)
							give(p, if i % 2 == 0 then E.GUNS[1] else BAT, 1)
							Runs.pose(p, Runs.POSES[i % #Runs.POSES + 1])
						end
					end)
				end
				return false
			end
			if not alert and #gang > 0 and (lit > 0 or WorldNav.dist2d(px, py, points[1].x, points[1].y) < 12) then
				alert = true
				say_now("Rival : C'est lui ! Il a des bouteilles ! Butez-le !", 3)
				for _, p in gang do
					Runs.hostile(p)
				end
			end
			if spare ~= nil then
				spare.rest -= dt
				if spare.rest < 11.2 and spare.rest + dt >= 11.2 then
					Runs.unpose(player())
				end
				if spare.rest <= 0 and Runs.on_foot() and WorldNav.dist2d(px, py, spare.x, spare.y) < 2 then
					grab_bottles(spare)
				else
					Runs.grab = nil
				end
			end
			wait += dt
			if wait < 0.3 then
				return false
			end
			wait = 0
			for _, p in points do
				if not p.lit then
					local burning = fires(p.x, p.y, p.z + 0.4, if kind == "car" then 3.4 else 2.8)
					if not burning and kind == "car" and p.e ~= nil then
						local ok, on = pcall(call, "FIRE::IS_ENTITY_ON_FIRE", "h->b", p.e)
						local ok_d, works = pcall(call, "VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", p.e, false, false)
						burning = ok and on == true or ok_d and works == false
					end
					if burning then
						p.lit = true
						lit += 1
						if p.mark ~= nil then
							E.blips:remove_blip(p.mark)
						end
						if #points > 1 then
							say_now(string.format("Ça crame bien. %d sur %d.", lit, #points), 2.5)
						end
					end
				end
			end
			if lit >= #points then
				after = 3
				Runs.grab = nil
				for _, l in s[7] do
					say(l, 4)
				end
				return false
			end
			Runs.hint = (if #points > 1 then string.format("Un Molotov sur chaque point jaune : %d sur %d.", lit, #points) else "Balance un Molotov dessus, et pas de trop près.")
				.. " Plus de bouteilles ? Il y a une caisse à côté."
			return false
		end,
	}
end

local calls = {} :: { any }
local angry = {} :: { [string]: boolean }
local RIVALS, made = vise.joaat("FC_RIVALS"), false
local BRAVE = { [6] = true, [7] = true, [8] = false, [16] = true, [17] = true, [23] = true, [36] = true, [38] = true, [42] = true, [43] = true, [50] = true, [65] = false, [75] = true, [96] = true, [107] = true }
local FOES = 0x7F850CC4
function Runs.brave(ped: string)
	for trait, on in BRAVE do
		pcall(call, "PED::SET_PED_COMBAT_ATTRIBUTES", "h,i32,b->", ped, trait, on)
	end
	pcall(call, "PED::SET_PED_FLEE_ATTRIBUTES", "h,i32,b->", ped, 0, false)
	pcall(call, "PED::SET_PED_COMBAT_ABILITY", "h,i32->", ped, 2)
	pcall(call, "PED::SET_PED_TARGET_LOSS_RESPONSE", "h,i32->", ped, 1)
end

function Runs.rival(ped: string)
	E.disown(ped)
	local ok_f, faction = pcall(call, "ENTITY::_GET_ENTITY_FACTION", "h->i32", ped)
	local ok_m, own = pcall(call, "ENTITY::_GET_ENTITY_FACTION", "h->i32", player())
	if ok_f and type(faction) == "number" and faction ~= 0 and (faction == E.gang_faction() or ok_m and faction == own) then
		pcall(call, "ENTITY::_SET_ENTITY_FACTION", "h,i32->b", ped, FOES)
	end
end

function Runs.hostile(ped: string, target: string?, rage: boolean?)
	Runs.rival(ped)
	angry[ped] = true
	if not made then
		made = true
		local ok, done = pcall(call, "PED::ADD_RELATIONSHIP_GROUP", "u32,buf->b", RIVALS, buffer.create(16))
		vise.log("[FC] groupe des rivaux : " .. tostring(ok and done))
	end
	local ok, mine = pcall(call, "PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", player())
	for _, group in { if ok and type(mine) == "number" then mine else 0, E.gang_group(), 0x6F0783F5, 0x434F5D4F } do
		if group ~= 0 and group ~= RIVALS then
			pcall(call, "PED::SET_RELATIONSHIP_BETWEEN_GROUPS", "i32,u32,u32->", 5, RIVALS, group)
			pcall(call, "PED::SET_RELATIONSHIP_BETWEEN_GROUPS", "i32,u32,u32->", 5, group, RIVALS)
		end
	end
	pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH", "h,u32->", ped, RIVALS)
	pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", ped, RIVALS)
	Runs.brave(ped)
	pcall(call, "PED::SET_PED_COMBAT_MOVEMENT", "h,i32->", ped, if rage == true then 3 else 2)
	pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, true)
	E.leave_home()
	E.hold_fight()
	local ok_r, runs = pcall(call, "PED::IS_PED_FLEEING", "h->b", ped)
	if ok_r and runs == true then
		pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
		local ok_a, armed = pcall(call, "WEAPON::IS_PED_ARMED", "h,i32->b", ped, 7)
		if ok_a and armed ~= true then
			give(ped, E.GUNS[1], 1)
		end
		table.insert(calls, { ped = ped, target = target, wait = 0.5 })
		return
	end
	pcall(call, "TASK::TASK_COMBAT_PED", "h,h,u32,i32,i32,i32->", ped, target or player(), 0, 16, 0, 0)
end

local VESTS: { [number]: any } = {
	{ model = "0xF409F72CEE49EDE6", outfit = 1531704240, items = { "0x44E21C907AD6BE59", "0x44E21C90B78C7A5B", "0x1E2F0834B3E461C9", "0x44E21C90E7C9E641", "0x44E21C903BBAAE4E", "0x44E21C905DA15F68", "0x44E21C90C8638B0A", "0x44E21C90D0AC86AD", "0x44E21C908989F992", "0x44E21C90A3D1F0EB", "0x44E21C90C46C85FA", "0x44E21C90144A70E6", "0x44E21C90A1264612", "0x44E21C90776B20B8", "0x44E21C9072C83830", "0x44E21C90AA2CA605", "0x44E21C9065E69BE0", "0x44E21C904FDBED36", "0x44E21C90EEE934FF", "0x44E21C90F7010698" } },
	{ model = "0xF409F72CEE49EDE6", outfit = 54576027, items = { "0x44E21C904C172372", "0x1E2F083475FFBC4E", "0x44E21C906025F002", "0x44E21C905DA15F68", "0x44E21C90D838108D", "0x44E21C90A7DE82DB", "0x44E21C9085DE0416", "0x44E21C90C46C85FA", "0x44E21C90B6E729CE", "0x44E21C90DBF5A232", "0x44E21C90E80180AA", "0x44E21C90AB93890A", "0xAF819F228A610A52", "0x9F7141FD3D959FB4", "0x44E21C903B3B9482", "0x44E21C906B9E37CE", "0x44E21C9034978B80", "0x44E21C90776B20B8", "0x44E21C9072C83830", "0x44E21C90A50C87DC", "0x44E21C90EBFFEF47", "0x44E21C9011C8CC14", "0x44E21C9058157BCD", "0x44E21C904AD6AC1F", "0x44E21C9020D5BEF1", "0x44E21C90E3A5B95A", "0x44E21C90E16C7C32", "0x44E21C908C15BC00", "0x44E21C9029DFDF79", "0x44E21C9055BC168D", "0x44E21C900246007A", "0x44E21C902DBD62D3", "0x44E21C904CD94FAB", "0x44E21C903845E72B", "0x44E21C90C5591E92", "0x44E21C90BC186131", "0x44E21C90C2516E7D", "0x44E21C9044C4DC7C", "0x44E21C901F79CDAE", "0x44E21C908B938886", "0x44E21C90F21716C8", "0x44E21C903B5365DB", "0x44E21C90A0FC5799", "0x44E21C9025386D04", "0x44E21C90128A6180", "0x44E21C90BEC15F6B", "0x44E21C902A64BA2D", "0x44E21C9037BD1CAC", "0x44E21C90A2570F84" } },
	{ model = "0xF409F72CEE49EDE6", outfit = 940515527, items = { "0x44E21C90806C14DB", "0x44E21C90E20B79D7", "0x44E21C90B709688D", "0x44E21C906B9E37CE", "0x1E2F0834035BCB25", "0x9F7141FD63BDDA43", "0x9DBBFB978A610A52", "0xA2061B139C4C037E", "0x44E21C908A47E061", "0x44E21C90FD3BEAA7", "0x44E21C90017C0858", "0x44E21C90103632D5", "0x44E21C90BB3DDF58", "0x44E21C9094693412", "0x44E21C908989F992", "0x44E21C90A0808F7B", "0x44E21C904F4EA24F", "0x44E21C90C16B785B", "0x44E21C900246007A", "0x44E21C90ABDC539C", "0x44E21C90B0B8830D", "0x44E21C9032A6F6A9", "0x44E21C90976632D6", "0x44E21C900E9A1F67", "0x44E21C9072C83830", "0x44E21C90AA2CA605" } },
	{ model = "0x82CE64EDB982F29B", outfit = 3699274651, items = { "0xB2A5860B841BEE09", "0x44E21C9067D2D61F", "0x4733C7705B823180", "0x44E21C9033BC15D1", "0x44E21C904D95465A", "0x44E21C907410B425", "0x7374B3765AA7B7A9", "0x44E21C903ABDDADA", "0x44E21C9072C83830", "0x44E21C909E10814C", "0x44E21C90D6D0A8E0", "0x1465A09B3C5CC138", "0x44E21C906EA43D5E", "0x44E21C9052E888ED", "0x44E21C903DA66CA2", "0x44E21C90609C31B9", "0x44E21C90C4AE7C26", "0x44E21C902D3C0DB5", "0x44E21C9020D5BEF1", "0x44E21C90F21716C8", "0x44E21C90F10DB4EE", "0x44E21C90452EA98B", "0x44E21C9097E8810D", "0x44E21C9059D3F793", "0x44E21C90BECE486B", "0x44E21C90265A4ABA", "0x44E21C905D6E2763", "0x44E21C9053F9A174", "0x44E21C90917F47D3", "0x44E21C9055B34694", "0x44E21C9058157BCD", "0x44E21C90AA2CA605", "0x44E21C90BADDDF6E", "0x44E21C90CD9BA012" } },
	{ model = "0x82CE64EDB982F29B", outfit = 1062025515, items = { "0x44E21C908A47E061", "0x44E21C903EBF066C", "0x44E21C9042450FCE", "0x44E21C90B2363114", "0xEBFD59B52E31DEBB", "0x44E21C90647CA72D", "0x44E21C90954D0906", "0x44E21C90A930175B", "0x44E21C90E6DA4E2A", "0x44E21C90DB2F3AF2", "0x44E21C90C16B785B", "0x44E21C90B0B8830D", "0x44E21C90A8FAA208", "0x44E21C9072C83830", "0x44E21C900B0F99BF", "0x44E21C90DD9AA7CD", "0x44E21C9009694D1C" } },
}
local fresh = vise.storage.get("vests_v") ~= 3
for i, v in VESTS do
	local name = E.RANKS[i].name
	E.Colors.ship[name] = v
	if fresh then
		E.Colors.all[name] = if E.member() and i <= E.Colors.level() then v else nil
		if E.member() and E.Colors.rank == name then
			vise.storage.set("vest", v)
		end
	end
end
if fresh then
	vise.storage.set("vests", E.Colors.all)
end
vise.storage.set("vests_v", 3)

local AK, PISTOL, GOT = 0x5DD5E66D, 0x5875B5DC, 0xE5191663
local filling = {} :: { any }
function Runs.arm()
	for _, w in { { AK, 300 }, { PISTOL, 150 } } do
		give(player(), w[1], 1)
		table.insert(filling, { item = w[1], want = w[2], wait = 0.4, tries = 0 })
	end
	local ok, most = pcall(call, "ENTITY::GET_ENTITY_MAX_HEALTH", "h,b->i32", player(), false)
	if ok and type(most) == "number" and most > 0 then
		pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", player(), most, E.NO_ONE, false, false)
	end
end

local calm_down: (number) -> ()
local regroup: (number) -> ()
local orphans: (number) -> ()
local let_out: (number) -> ()
local mark_tick: (number) -> ()
function Runs.fill(dt: number)
	regroup(dt)
	calm_down(dt)
	orphans(dt)
	let_out(dt)
	mark_tick(dt)
	for i = #calls, 1, -1 do
		local c = calls[i]
		c.wait -= dt
		if c.wait <= 0 then
			table.remove(calls, i)
			if alive(c.ped) then
				pcall(call, "TASK::TASK_COMBAT_PED", "h,h,u32,i32,i32,i32->", c.ped, c.target or player(), 0, 16, 0, 0)
			end
		end
	end
	for i = #filling, 1, -1 do
		local f = filling[i]
		f.wait -= dt
		if f.wait <= 0 then
			f.wait, f.tries = 0.5, f.tries + 1
			local ok, kind = pcall(call, "WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON", "h,u32->u32", player(), f.item)
			if ok and type(kind) == "number" and kind ~= 0 then
				local ok_n, n = pcall(call, "WEAPON::GET_PED_AMMO_BY_TYPE", "h,u32->i32", player(), kind)
				if ok_n and type(n) == "number" and n >= f.want * 0.6 then
					vise.log(string.format("[FC] munitions : %d", n))
					table.remove(filling, i)
				else
					pcall(call, "WEAPON::SET_PED_AMMO_BY_TYPE", "h,u32,i32,u32->", player(), kind, f.want, GOT)
				end
			end
			if f.tries > 8 and filling[i] == f then
				vise.log("[FC] munitions : le jeu ne répond pas")
				table.remove(filling, i)
			end
		end
	end
end

local truce, beat, hot = 0.0, 0.0, false

local function settle(ped: string)
	pcall(call, "PED::_SET_ENEMY_ALERT_LEVEL", "h,i32->", ped, 1)
	local ok, armed = pcall(call, "WEAPON::IS_PED_ARMED", "h,i32->b", ped, 7)
	if ok and armed == true then
		local ok_u, fists = pcall(call, "WEAPON::_GET_DEFAULT_UNARMED_WEAPON_HASH", "h->u32", ped)
		if ok_u and type(fists) == "number" and fists ~= 0 then
			pcall(call, "WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", ped, fists, false, 0, false, false, 0)
		end
	end
end

function Runs.stand_down(foes: { string })
	local fought = false
	for _, p in foes do
		if angry[p] then
			fought = true
			angry[p] = nil
			local ok, life = pcall(call, "ENTITY::GET_ENTITY_HEALTH", "h->i32", p)
			if not ok or not alive(p) then
				continue
			end
			if type(life) == "number" and life <= 10 then
				pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", p, 0, E.NO_ONE, false, false)
			else
				local civil = vise.joaat("CIVMALE")
				pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH", "h,u32->", p, civil)
				pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", p, civil)
				if not Runs.beaten(p) then
					if E.vehicle_of(p) == nil then
						pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", p, false, false)
					end
					E.flee(p)
				end
			end
		end
	end
	if fought then
		E.calm()
		truce, beat = 20, 1
		pcall(call, "MISC::_CLEAR_RETALIATION_FOR_FACTION", "u32->", 0x7F850CC4)
		vise.log("[FC] fin de la bagarre : retour au calme")
	end
end

calm_down = function(dt: number)
	local now_hot = E.fighting()
	if hot and not now_hot and truce <= 0 and E.step() ~= "job" and E.raid_on() == nil then
		truce, beat = 20, 1
	end
	hot = now_hot
	if truce <= 0 then
		return
	end
	if now_hot then
		truce = 0
		return
	end
	truce -= dt
	beat += dt
	if beat < 1 then
		return
	end
	beat = 0
	local ok_a, area = pcall(call, "SCRIPT::_GET_SCRIPT_AREA_PED_IS_IN", "h,b->u32", player(), true)
	if ok_a and type(area) == "number" and area ~= 0 then
		pcall(call, "SCRIPT::_TRIGGER_ROBBERY_CALM_PEDS", "u32->", area)
	end
	local px, py = here()
	for ped in E.allies do
		if alive(ped) and dist_to(ped, px, py) < 120 then
			local ok, busy = pcall(call, "PED::IS_PED_IN_COMBAT", "h,h->b", ped, E.NO_ONE)
			local ok_f, runs = pcall(call, "PED::IS_PED_FLEEING", "h->b", ped)
			if (ok and busy == true or ok_f and runs == true) and E.vehicle_of(ped) == nil then
				pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
			end
			local ok_h, life = pcall(call, "ENTITY::GET_ENTITY_HEALTH", "h->i32", ped)
			if ok_h and type(life) == "number" and life > 0 and life <= 10 then
				pcall(call, "PED::REVIVE_INJURED_PED", "h->", ped)
				pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", ped, 150, E.NO_ONE, false, false)
				pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
			end
			settle(ped)
		end
	end
end

local look, left = 7.0, {} :: { [string]: number }
orphans = function(dt: number)
	look += dt
	if look < 10 then
		return
	end
	look = 0
	if E.step() == "job" or E.raid_on() ~= nil then
		return
	end
	local list, gone = {}, 0
	for _, p in E.all_peds() do
		local ok, group = pcall(call, "PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", p)
		if ok and group == RIVALS and not angry[p] then
			local times = (left[p] or 0) + 1
			left[p] = times
			if times < 3 and alive(p) and (times == 2 or Runs.beaten(p)) then
				pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", p, 0, E.NO_ONE, false, false)
			elseif times == 1 and alive(p) then
				angry[p] = true
				table.insert(list, p)
			elseif (times >= 3 or dist_to(p, here()) > 45) and (times >= 18 or #Runs.sweep({ p }) == 0) then
				left[p] = nil
				gone += 1
				Make.delete(p)
			end
		end
	end
	if gone > 0 then
		vise.log(string.format("[FC] %d ennemis retirés", gone))
	end
	if #list > 0 then
		vise.log(string.format("[FC] %d ennemis oubliés : renvoyés chez eux", #list))
		Runs.stand_down(list)
	end
end

local tags, standing, sort_out = {} :: { any }, {} :: { string }, 1.0
mark_tick = function(dt: number)
	sort_out += dt
	local px, py = here()
	if sort_out > 0.4 then
		sort_out = 0
		standing = {}
		for p in angry do
			if p ~= goal.aim and alive(p) and dist_to(p, px, py) < 120 and not Runs.beaten(p) then
				table.insert(standing, p)
			end
		end
	end
	local out = {}
	for _, p in standing do
		local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
		if ok and type(z) == "number" then
			local sx, sy = E.project(x, y, z + 1.15)
			if sx ~= nil and sy ~= nil then
				table.insert(out, { x = sx, y = sy, d = WorldNav.dist2d(x, y, px, py) })
			end
		end
	end
	tags = out
end

E.Talk.hud(function()
	if #tags == 0 then
		return
	end
	local w, h = vise.ui.viewport_size()
	for _, t in tags do
		local size = h * math.clamp(0.2 / math.max(t.d, 6), 0.007, 0.018)
		local x, y = t.x * w, t.y * h
		vise.ui.draw_rect(x - size, y - size * 1.5, size * 2, size * 0.7, 0.95, 0.12, 0.1, 0.92)
		vise.ui.draw_rect(x - size * 0.45, y - size * 0.8, size * 0.9, size * 0.7, 0.95, 0.12, 0.1, 0.92)
	end
end)

local held, tour = {} :: { [string]: any }, 0.0
let_out = function(dt: number)
	tour += dt
	if tour < 3 then
		return
	end
	tour = 0
	local ok_p, px, py, pz = WorldNav.player_coords()
	if not ok_p then
		return
	end
	for p in held do
		if not angry[p] then
			held[p] = nil
		end
	end
	for p in angry do
		if not alive(p) then
			held[p] = nil
			continue
		end
		local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
		if not ok or type(z) ~= "number" or WorldNav.dist2d(x, y, px, py) > 260 or Runs.beaten(p) then
			continue
		end
		local was = held[p]
		if was == nil then
			was = { x = x, y = y, n = 0, moved = 0 }
			held[p] = was
		end
		local lost = math.abs(z - pz) > 7 or Make.ray(px, py, pz + 0.6, x, y, z + 0.6)
		if WorldNav.dist2d(x, y, was.x, was.y) > 2.5 or not lost then
			was.x, was.y, was.n = x, y, 0
			continue
		end
		was.n += if Make.shut_in(p) then 2 else 1
		if was.n < 6 then
			continue
		end
		was.n = 0
		was.moved += 1
		if was.moved > 1 then
			vise.log("[FC] un ennemi encore coincé : éliminé")
			pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", p, 0, E.NO_ONE, false, false)
			if was.moved > 2 then
				Make.delete(p)
			end
			continue
		end
		if E.vehicle_of(p) ~= nil then
			pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", p, false, false)
		end
		local nx, ny, nz = Make.around(22, math.atan2(y - py, x - px))
		pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", p, nx, ny, nz + 1, false, false, false, 0)
		was.x, was.y = nx, ny
		Runs.hostile(p)
		vise.log("[FC] un ennemi était coincé : remis dehors")
	end
end

local release = Runs.release
function Runs.release(r: any)
	if Runs.watch_gates ~= nil then
		Runs.shut_gates(Runs.watch_gates)
		Runs.watch_gates = nil
	end
	Runs.stand_down(r.foes)
	release(r)
end

local PICTURES = { jewel = "nuit", molo = "cour", burn = "cour", hunt = "pont", escort = "route", watch = "rue", deal = "depot", kill = "fus", fight = "fus", tail = "soir", van = "bar", shake = "nuit" }
function Runs.picture(m: any, seed: number): string
	for _, s in m.steps do
		if PICTURES[s[1]] ~= nil then
			return PICTURES[s[1]]
		end
	end
	return ({ "table", "bar", "nuit", "soir", "salon" })[seed % 5 + 1]
end

local born = nil :: number?
E.Talk.show_title = vise.storage.get("title") ~= false
E.Talk.hud(function()
	local now = E.clock()
	if born == nil then
		born = now
	end
	local since = if E.Talk.title ~= nil then now - E.Talk.title - 1 elseif E.Talk.show_title and not E.Talk.again then now - (born :: number) - 3 else 99
	if since < 0 or since > 6 then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local a = math.min(1, since * 1.2, (6 - since) * 1.2)
	local high = h * (if E.Talk.title ~= nil then 0.7 else 0.42)
	local wide = high * 16 / 9
	local x, y = (w - wide) / 2, (h - high) * 0.42
	local edge = h * 0.004
	ui.draw_rect(x - edge, y - edge, wide + edge * 2, high + edge * 2, 0.95, 0.72, 0.13, a * 0.9, edge)
	ui.draw_image("fc/titre.jpg", x, y, wide, high, 1, 1, 1, a)
end)

local function road(x: number, y: number, z: number): any
	local at, way = buffer.create(16), buffer.create(16)
	local ok, found = pcall(call, "PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "v3,buf,buf,i32,f32,b->b", x, y, z, at, way, 1, 3, false)
	if not ok or found ~= true then
		return nil
	end
	return { x = buffer.readf32(at, 0), y = buffer.readf32(at, 4), z = buffer.readf32(at, 8), h = WorldNav.normalize_heading(buffer.readf32(way, 0)) }
end

local function road_around(x: number, y: number, z: number, low: number, high: number): any
	local px, py = here()
	local first = math.random() * 2 * math.pi
	for k = 1, 24 do
		local a, d = first + k * 2.4, low + math.random() * (high - low)
		local n = road(x + math.cos(a) * d, y + math.sin(a) * d, z)
		if n ~= nil and math.abs(n.z - z) < 14 then
			local gap = WorldNav.dist2d(n.x, n.y, x, y)
			if gap > low * 0.6 and gap < high * 1.4 and WorldNav.dist2d(n.x, n.y, px, py) > 18 then
				return n
			end
		end
	end
	return nil
end

Runs.road_around = road_around

local function road_near(x: number, y: number, z: number): any
	local best, best_d = road(x, y, z), math.huge
	if best ~= nil then
		return best
	end
	for _, far in { 25, 50 } do
		for k = 0, 7 do
			local n = road(x + math.cos(k * math.pi / 4) * far, y + math.sin(k * math.pi / 4) * far, z)
			if n ~= nil and math.abs(n.z - z) < 14 then
				local d = WorldNav.dist2d(n.x, n.y, x, y)
				if d < best_d then
					best, best_d = n, d
				end
			end
		end
		if best ~= nil then
			return best
		end
	end
	return nil
end

local function seat(ped: string, car: string, i: number)
	pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, car, i)
	pcall(call, "VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", car, true, true, false)
end

local function crewed(n: any, model: string, men: number, foe: boolean, o: any, man: string?): any
	local r = Runs.now
	local owner = if o ~= nil then o.owner else "run"
	local function live(): boolean
		return if o ~= nil then o.live() else Runs.now == r
	end
	local t = { x = n.x, y = n.y, men = {} :: { string }, pending = 1, still = 0.0, lx = n.x, ly = n.y, stuck = 0 } :: any
	Make.add(owner, "vehicle", model, n.x, n.y, n.z + 0.5, n.h, function(v: string?)
		t.pending -= 1
		if v == nil or not live() then
			t.failed = true
			if v ~= nil then
				Make.delete(v)
			end
			return
		end
		table.insert(if o ~= nil then o.cast else r.cast, v)
		t.car = v
		pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
		local crew = if o ~= nil then o.crew else Runs.crew()
		for i = 1, men do
			t.pending += 1
			Make.add(owner, "ped", man or crew(i), n.x + 2.5, n.y + i, n.z + 1, 0, function(p: string?)
				t.pending -= 1
				if p == nil or not live() then
					if p ~= nil then
						Make.let_go(p)
					end
					if i == 1 then
						t.failed = true
					end
					return
				end
				if foe then
					Runs.rival(p)
				end
				table.insert(if o ~= nil then o.men elseif foe then r.foes else r.cast, p)
				if i == 1 then
					table.insert(t.men, 1, p)
					t.ped = p
				else
					table.insert(t.men, p)
				end
				pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
				seat(p, v :: string, i - 2)
			end)
		end
	end)
	return t
end

local function seated(t: any): boolean
	if t.ped == nil or t.pending > 0 then
		return false
	end
	local ok, who = pcall(call, "VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", t.car, -1)
	if ok and who == t.ped then
		return true
	end
	t.tries = (t.tries or 0) + 1
	if t.tries % 30 == 1 then
		seat(t.ped, t.car, -1)
	end
	return false
end

local function wander(t: any, speed: number, style: number)
	pcall(call, "TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", t.ped, t.car, speed, style, false)
end

local function drive_to(t: any, to: any, speed: number, style: number, stop: number)
	pcall(call, "TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", t.ped, t.car, to.x, to.y, to.z, speed, 0, 0, style, stop, -1)
end

local function roll(t: any, dt: number, speed: number, style: number, again: (() -> ())?)
	t.still += dt
	if t.still < 5 then
		return
	end
	t.still = 0
	local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", t.car, true)
	if not ok or type(x) ~= "number" then
		return
	end
	if WorldNav.dist2d(x, y, t.lx, t.ly) > 6 then
		t.stuck = 0
	else
		t.stuck += 1
		if t.stuck >= 2 then
			local n = road(x, y, z)
			if n ~= nil then
				pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", t.car, n.x, n.y, n.z + 0.7, false, false, false, 0)
				pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", t.car, n.h)
				pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", t.car, true, 0, true)
			end
			vise.log(string.format("[FC] voiture bloquée, remise sur la route : %.0f %.0f", x, y))
			t.stuck = 0
		end
		seat(t.ped, t.car, -1)
		if again ~= nil then
			again()
		else
			wander(t, speed, style)
		end
	end
	t.lx, t.ly = x, y
end

Jobs.eye = nil :: any
local function watch_car(t: any, dt: number, text: string)
	Jobs.eye = { e = t.car, text = text, run = Runs.now }
	t.route = (t.route or 9) + dt
	if t.route > 2.5 then
		t.route = 0
		local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", t.car, true)
		if ok and type(x) == "number" then
			E.blips:start_gps_route(3, x, y, z, { color = WorldNav.COLORS.YELLOW })
		end
	end
end

E.Talk.hud(function()
	local r = Runs.now
	if r == nil or not r.story then
		return
	end
	local menu = E.Deal ~= nil and E.Deal.ui
	if menu and menu.open() then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local s = h * 0.02
	local age = E.clock() - Runs.since
	local story, order = nil :: string?, nil :: string?
	if r.brief ~= nil then
		story, order = string.match(r.brief, "^(.-) § (.*)$")
		story = story or r.brief
	end
	local now = if Runs.hint ~= nil then Runs.wrap(Runs.hint, 60) else {}
	local why = if story ~= nil and (r.at == 1 or age < 40) then Runs.wrap(story, 66) else {}
	local sum = if order ~= nil then Runs.wrap(order, 62) else {}
	if #now + #why + #sum == 0 then
		return
	end
	local x, y, wide = w * 0.018, h * 0.2, h * 0.42
	if r.pic ~= nil and age < 12 then
		local a = math.min(1, age * 3, (12 - age) * 2)
		local up = wide * 400 / 1040
		ui.draw_image("fc/m_" .. r.pic .. ".jpg", x, y - up, wide, up, 1, 1, 1, a)
	end
	local at_why = 1.7
	local at_sum = at_why + (if #why > 0 then #why * 1.15 + 0.35 else 0)
	local low = if #why + #sum > 0 then at_sum + #sum * 1.2 + 0.5 else 1.6
	local tall = s * (low + (if #now > 0 then 0.3 + #now * 1.35 else 0) + 0.3)
	ui.draw_rect(x, y, wide, tall, 0.03, 0.03, 0.04, 0.66, h * 0.005)
	ui.draw_rect(x, y, h * 0.004, tall, 0.95, 0.72, 0.13, 0.9)
	ui.draw_text_px(x + s * 0.7, y + s * 0.4, r.title .. (if r.left ~= nil then string.format("   %d:%02d", r.left // 60, r.left % 60) else ""), s * 0.9, 0.95, 0.72, 0.13, 1, 2, 0)
	for i, l in why do
		ui.draw_text_px(x + s * 0.7, y + s * (at_why + (i - 1) * 1.15), l, s * 0.74, 0.74, 0.71, 0.64, 1, 1, 0)
	end
	for i, l in sum do
		ui.draw_text_px(x + s * 0.7, y + s * (at_sum + (i - 1) * 1.2), l, s * 0.78, 1, 0.88, 0.66, 1, 2, 0)
	end
	if low > 1.6 and #now > 0 then
		ui.draw_rect(x + s * 0.7, y + s * (low - 0.1), wide - s * 1.4, math.max(1, h * 0.001), 0.95, 0.72, 0.13, 0.45)
	end
	for i, l in now do
		ui.draw_text_px(x + s * 0.7, y + s * (low + 0.3 + (i - 1) * 1.35), l, s * 0.86, 1, 1, 1, 1, 2, 0)
	end
end)

E.Talk.hud(function()
	local eye = Jobs.eye
	local aim = goal.aim
	if eye == nil and aim ~= nil and Runs.now ~= nil and alive(aim) and not Runs.beaten(aim) then
		eye = { e = aim, text = "CIBLE", run = Runs.now, low = true }
	end
	if eye == nil then
		return
	end
	if Runs.now ~= eye.run then
		Jobs.eye = nil
		return
	end
	local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", eye.e, true)
	if not ok or type(x) ~= "number" then
		return
	end
	local sx, sy = E.project(x, y, z + (if eye.low then 1.2 else 2.2))
	if sx == nil or sy == nil then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local px, py = here()
	local s = h * 0.017
	ui.draw_image("fc/but.png", sx * w - s * 0.7, sy * h - s * 1.4, s * 1.4, s * 1.4, 1, 1, 1, 0.95)
	ui.draw_text_px(sx * w, sy * h - s * 2.7, string.format("%s  %d m", eye.text, math.floor(WorldNav.dist2d(px, py, x, y))), s, 0.95, 0.72, 0.13, 1, 2, 1)
end)

local CARS = { "granger", "dubsta", "buffalo", "emperor", "buccaneer", "burrito" }
function Runs.sweep(list: { string }): { string }
	local px, py = here()
	local stay = {}
	for _, p in list do
		local ok, seen = pcall(call, "ENTITY::IS_ENTITY_ON_SCREEN", "h->b", p)
		if ok and seen == false and dist_to(p, px, py) > 15 then
			Make.delete(p)
		else
			table.insert(stay, p)
		end
	end
	return stay
end

function Runs.horde(o: any): any
	local h = { o = o, cars = {} :: { any }, sent = 0, gap = 0.0, up = 0, down = 0, done = false, cried = false } :: any
	local marked = {} :: { [string]: boolean }
	local late = 0.0
	local hurt = {} :: { [string]: number }

	local function finish(p: string)
		if alive(p) then
			pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", p, 0, E.NO_ONE, false, false)
		end
	end

	local function close()
		h.done = true
		for _, t in h.cars do
			for _, p in t.men do
				finish(p)
			end
		end
	end

	local function free(x: number, y: number): (number?, number, number)
		local px, py = here()
		local z, exact = WorldNav.resolve_ground_z(x, y, o.at.z, o.at.z, {
			request_collision = false, probe_offsets = { 4 }, fallback_heights = {}, use_approx_fallback = false,
		})
		if exact and math.abs(z - o.at.z) < 5 and WorldNav.dist2d(x, y, px, py) > 16 and not Make.roof(x, y, z) and not Make.covered(x, y, z) then
			return x, y, z
		end
		return nil, 0, 0
	end

	local axes = {} :: { any }
	local function find_axes()
		local first = if o.from ~= nil then math.atan2(o.from.y - o.at.y, o.from.x - o.at.x) else math.random() * 2 * math.pi
		for k = 0, 2 do
			for try = 0, 29 do
				local side = (try % 5 + 1) // 2 * (if try % 2 == 0 then 1 else -1) * 0.25
				local a = first + k * 2 * math.pi / 3 + side
				local far = ({ 42, 36, 50, 30, 58, 25 })[try // 5 + 1]
				local cx, cy = o.at.x + math.cos(a) * far, o.at.y + math.sin(a) * far
				if k == 0 and o.from ~= nil and try < 15 then
					local b = try / 15 * 2 * math.pi
					cx, cy = o.from.x + math.cos(b) * (8 + try % 3 * 3), o.from.y + math.sin(b) * (8 + try % 3 * 3)
				end
				local x, y, z = free(cx, cy)
				if x ~= nil then
					table.insert(axes, { x = x, y = y, z = z })
					break
				end
			end
		end
		vise.log(string.format("[FC] attaque : %d côtés trouvés", #axes))
	end

	local function send()
		if #axes == 0 then
			find_axes()
		end
		local men = math.min(4, o.total - h.sent)
		local turn = h.sent // 4
		h.sent += men
		local from = axes[turn % math.max(1, #axes) + 1]
		local t = { men = {} :: { string }, pending = men, age = 0, out = true, nag = 0, size = men } :: any
		if from ~= nil and turn < #axes and o.cars ~= false then
			local n = road(from.x, from.y, from.z)
			if n ~= nil and WorldNav.dist2d(n.x, n.y, from.x, from.y) < 25 and math.abs(n.z - from.z) < 5 then
				Make.add(o.owner, "vehicle", CARS[math.random(1, #CARS)], n.x, n.y, n.z + 0.5, n.h, function(v: string?)
					if v == nil then
						return
					end
					if not o.live() then
						Make.delete(v)
						return
					end
					t.car = v
					table.insert(o.cast, v)
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
				end)
			end
		end
		for i = 1, men do
			local x, y, z
			if from ~= nil then
				x, y, z = free(from.x + (i % 2) * 2.2 - 1.1, from.y + (i // 2) * 2.2 - 2.2)
				if x == nil then
					x, y, z = from.x, from.y, from.z
				end
			else
				x, y, z = Make.around(30 + i * 2, turn * 2.1 + i * 0.12)
			end
			Make.add(o.owner, "ped", o.crew(h.sent - men + i), x, y, z + 1, 0, function(p: string?)
				t.pending -= 1
				if p == nil or not o.live() then
					if p ~= nil then
						Make.let_go(p)
					end
					return
				end
				table.insert(o.men, p)
				table.insert(t.men, p)
				give(p, if i == 2 then AK else E.GUNS[i % #E.GUNS + 1], 1)
				pcall(call, "PED::SET_PED_ACCURACY", "h,i32->", p, 16 + math.min(16, E.rep() // 10))
				Runs.hostile(p)
				if o.mark then
					E.mark(p)
				end
				if not h.cried then
					h.cried = true
					say_now("Rival : Final Chapter ! Crevez tous !", 3)
				end
			end)
		end
		table.insert(h.cars, t)
	end

	function h.tick(dt: number)
		if h.done then
			return
		end
		h.gap -= dt
		local px, py = here()
		local up, coming = 0, 0
		for _, t in h.cars do
			t.nag += dt
			local ask = t.out and t.nag > 4
			if ask then
				t.nag = 0
			end
			local here_up = 0
			for _, p in t.men do
				local beaten = Runs.beaten(p)
				if beaten and alive(p) then
					hurt[p] = (hurt[p] or 0) + dt
					if hurt[p] > 6 then
						hurt[p] = -5
						finish(p)
					end
				end
				if not beaten and dist_to(p, px, py) < 230 then
					here_up += 1
					if ask then
						local ok, busy = pcall(call, "PED::IS_PED_IN_COMBAT", "h,h->b", p, E.NO_ONE)
						if h.last or not (ok and busy == true) then
							Runs.hostile(p, nil, h.last)
						end
					end
					if h.last and not t.out then
						t.age = 99
					end
					if h.last and not marked[p] then
						marked[p] = true
						if not o.mark then
							E.mark(p)
						end
					end
				end
			end
			up += here_up
			if t.pending > 0 or not t.out and not (t.failed and #t.men == 0) then
				coming += math.max(0, (t.size or 0) - here_up)
			elseif here_up == 0 and not t.gone then
				t.gone, t.fell = true, 0
			end
		end
		for _, t in h.cars do
			if t.fell ~= nil then
				t.fell += dt
				if t.fell > 25 then
					t.fell = 23
					for _, p in t.men do
						Runs.out[p] = Runs.out[p] or 0
					end
					t.bodies = Runs.sweep(t.bodies or t.men)
					if #t.bodies == 0 then
						t.fell = nil
					end
				end
			end
		end
		h.up, h.down = up, math.max(0, h.sent - up - coming)
		h.left = o.total - h.down
		if h.sent < o.total then
			if h.gap <= 0 and up + coming + 4 <= o.most + 1 then
				h.gap = if h.sent < 12 then 0.4 else 4
				send()
			end
		elseif up == 0 and coming == 0 then
			close()
		elseif up + coming <= 4 then
			late += dt
			h.last = late > 6
			if late > 20 and not h.fetched or late > 45 then
				local kill = late > 45
				h.fetched = true
				for _, t in h.cars do
					for k, p in t.men do
						if alive(p) and not Runs.beaten(p) then
							if kill then
								pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", p, 0, E.NO_ONE, false, false)
							elseif dist_to(p, px, py) > 30 then
								if E.vehicle_of(p) ~= nil then
									pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", p, false, false)
								end
								local nx, ny, nz = Make.around(20 + k, k * 1.3)
								pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", p, nx, ny, nz + 1, false, false, false, 0)
								Runs.hostile(p, nil, true)
							end
						end
					end
				end
				vise.log(if kill then "[FC] derniers ennemis introuvables : éliminés" else "[FC] derniers ennemis ramenés près du joueur")
				if kill then
					close()
				end
			end
		else
			late, h.last = 0, false
		end
	end
	return h
end

local function ready(place: string, model: string, box: any): boolean
	if box.t == nil then
		if near(place, 110) then
			local s = SPOTS[place]
			local _, _, pz = here()
			local n = road_around(s.x, s.y, pz - 1, 25, 80)
			box.tries = (box.tries or 0) + 1
			if n == nil and box.tries > 40 then
				local x, y, z = Runs.park(place)
				n = if x ~= nil then { x = x, y = y, z = z, h = 0 } else nil
			end
			if n ~= nil then
				box.t = crewed(n, model, 1, box.calm ~= true, nil, box.man)
			end
		end
		return false
	end
	local t = box.t
	if t.failed then
		box.again = (box.again or 0) + 1
		if box.again > 2 then
			Runs.fail("il est déjà parti.")
		end
		box.t = nil
		return false
	end
	if not seated(t) then
		return false
	end
	if not t.shown then
		t.shown = true
		E.gps_off()
		Runs.aim(t.ped)
	end
	return true
end

local FAST, CALM = 0x104007, 0x104087
Runs.extra.hunt = function(_st: any, s: any, spot: any, words: any): any
	local place, text = spot(s[2]), words(s[4])
	local box = { man = s[7] } :: any
	local on, wait, lost, foot = false, 0.0, 0.0, false
	return {
		hint = text,
		enter = function()
			E.gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local px, py = here()
			local t = box.t
			if t ~= nil and t.shown and (Runs.beaten(t.ped) or not alive(t.ped)) then
				Jobs.eye = nil
				if not t.told then
					t.told = true
					Runs.mark_body(t.ped)
					for _, l in s[6] do
						say(l, 4)
					end
				end
				return not E.talking()
			end
			if not on and not ready(place, s[3], box) then
				return false
			end
			t = box.t
			local d = dist_to(t.ped, px, py)
			watch_car(t, dt, "ARRÊTE-LE")
			if not on then
				Runs.hint = "Il est dans sa caisse, au point jaune. Dès qu'il entend ta bécane, il se tire."
				if d < 22 or d < 60 and not Runs.on_foot() then
					on = true
					say_now(s[5], 3.5)
					wander(t, 34, FAST)
				end
				return false
			end
			wait += dt
			if not foot then
				local ok, works = pcall(call, "VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", t.car, false, false)
				if ok and works == false or wait > 3 and E.vehicle_of(t.ped) == nil then
					foot = true
					Jobs.eye = nil
					say_now("Il continue à pied, l'abruti. Finis-le.", 3)
					Runs.hostile(t.ped)
				else
					roll(t, dt, 34, FAST)
				end
			end
			lost = if d > 420 then lost + dt else 0
			if lost > 15 then
				Runs.fail("il t'a semé.")
				return false
			end
			Runs.hint = string.format("Arrête-moi cette caisse. Tire, rentre-lui dedans, je m'en fous. %d m.", math.floor(d))
			return false
		end,
	}
end

local function far_road(x: number, y: number, z: number): any
	local best, best_d = nil :: any, math.huge
	local first = math.random() * 2 * math.pi
	for k = 1, 30 do
		local a, d = first + k * 2.4, 500 + k % 6 * 110
		local n = road(x + math.cos(a) * d, y + math.sin(a) * d, z)
		if n ~= nil then
			local gap = WorldNav.dist2d(n.x, n.y, x, y)
			if gap > 260 and math.abs(gap - 800) < best_d then
				best, best_d = n, math.abs(gap - 800)
			end
		end
	end
	return best
end

local function kerb(n: any): any
	for far = 5, 17, 3 do
		for k = 0, 7 do
			local x, y = n.x + math.cos(k * math.pi / 4) * far, n.y + math.sin(k * math.pi / 4) * far
			local z, exact = WorldNav.resolve_ground_z(x, y, n.z, n.z, {
				request_collision = false, probe_offsets = { 3 }, fallback_heights = {}, use_approx_fallback = false,
			})
			if exact and math.abs(z - n.z) < 2.5 and not Make.roof(x, y, z) then
				local ok, tar = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", x, y, z)
				if not (ok and tar == true) then
					return { x = x, y = y, z = z }
				end
			end
		end
	end
	return { x = n.x + 4, y = n.y + 4, z = n.z }
end

Runs.extra.trunk = function(_st: any, s: any, spot: any, words: any): any
	local place, text = spot(s[2]), words(s[4])
	local car, asked, left, done, shown, stuck = nil :: string?, false, nil :: number?, false, false, 0.0
	return {
		hint = text,
		enter = function()
			E.gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now
			local px, py = here()
			if done then
				return not E.talking()
			end
			if not asked then
				if not near(place, 60) then
					return false
				end
				local x, y, z = Runs.park(place)
				if x == nil then
					return false
				end
				asked = true
				Make.add("run", "vehicle", s[3], x, y, z + 0.6, math.random() * 6, function(v: string?)
					if not keep(r, v) then
						asked = false
						return
					end
					car = v
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
					pcall(call, "VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", v, 2)
					E.gps_off()
				end)
				return false
			end
			if car == nil then
				return false
			end
			local ok, x, y, z = pcall(call, "ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", car, 0, -2.9, 0)
			if not ok or type(x) ~= "number" then
				return false
			end
			if not shown then
				shown = true
				goal.add(x, y, z, true)
			end
			local d = WorldNav.dist2d(px, py, x, y)
			r.waiting = d < 8
			local ok_o, gap = pcall(call, "VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "h,i32->f32", car, 5)
			local ok_b, torn = pcall(call, "VEHICLE::_IS_VEHICLE_DOOR_BROKEN", "h,i32->b", car, 5)
			if ok_o and type(gap) == "number" and gap > 0.25 or ok_b and torn == true then
				done = true
				vise.log(string.format("[FC] coffre ouvert avec le geste du jeu : %.2f", if type(gap) == "number" then gap else -1))
				Runs.bar, Runs.grab = nil, nil
				local ok_t, tx, ty, tz = pcall(call, "ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", car, 0, -2.05, 0.18)
				Runs.body = if ok_t and type(tx) == "number" then { x = tx, y = ty, z = tz, inside = true } else { x = x, y = y, z = z - 0.5 }
				r.waiting = false
				for _, l in s[5] do
					say(l, 4)
				end
				return false
			end
			if left ~= nil then
				left -= dt
				Runs.bar = { part = 1 - math.max(0, left) / 9, text = "FORCER LE COFFRE" }
				if left <= 0 or d > 4 then
					Runs.bar = nil
					Runs.unpose(player())
					if d > 4 then
						left = nil
						return false
					end
					done = true
					pcall(call, "VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", car, 1)
					pcall(call, "VEHICLE::SET_VEHICLE_DOOR_OPEN", "h,i32,b,b->", car, 5, false, false)
					pcall(call, "VEHICLE::SET_VEHICLE_ALARM", "h,b->", car, true)
					pcall(call, "VEHICLE::START_VEHICLE_ALARM", "h->", car)
					Runs.body = { x = x, y = y, z = z - 0.5 }
					r.waiting = false
					for _, l in s[5] do
						say(l, 4)
					end
				end
				return false
			end
			Runs.hint = "Sa caisse est au point jaune. Passe derrière et force le coffre avec F."
			stuck += if d < 2 and Runs.on_foot() then dt else 0
			if d < 2 and Runs.on_foot() and stuck > 25 then
				Runs.grab = { x = x, y = y, z = z + 0.3, text = "FORCER LE COFFRE", run = function()
					if left ~= nil or done then
						return
					end
					Runs.grab = nil
					left = 9
					local ok_h, cx, cy = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", car, true)
					if ok_h and type(cx) == "number" then
						pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", player(), WorldNav.heading_between(px, py, cx, cy))
					end
					Runs.pose(player(), Runs.ANIMS.forcer)
				end }
			else
				Runs.grab = nil
			end
			return false
		end,
	}
end

Runs.extra.tail = function(_st: any, s: any, spot: any, words: any): any
	local place, text = spot(s[2]), words(s[4])
	local box = { man = s[5], calm = true } :: any
	local leg, age, sus, lost = "wait", 0.0, 0.0, 0.0
	local warned, told, paused = false, false, false
	local goto_, long, spot_, other, asked = nil :: any, 0.0, nil :: any, nil :: string?, false
	local function face(a: string, b: string)
		pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", a, b, -1)
	end
	local function stop()
		Runs.bar, Runs.grab, Runs.tail, Jobs.eye = nil, nil, nil, nil
	end
	local function next_leg(name: string)
		leg, age = name, 0
		vise.log("[FC] filature : " .. name)
	end
	return {
		hint = text,
		enter = function()
			E.gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local px, py, pz = here()
			local r = Runs.now
			local t = box.t
			if leg ~= "strike" and (t ~= nil and t.shown and not alive(t.ped) or other ~= nil and not alive(other)) then
				stop()
				Runs.fail("t'as tué le seul qui savait quelque chose.")
				return false
			end
			if leg == "wait" then
				if not ready(place, s[3], box) then
					return false
				end
				t = box.t
				watch_car(t, dt, "À SUIVRE")
				Runs.hint = if Runs.on_foot() then "Il est dans sa caisse, au point jaune. Prends ta moto avant de te montrer."
					else "Il est dans sa caisse, au point jaune. Approche tranquille."
				if dist_to(t.ped, px, py) < 90 and not Runs.on_foot() then
					local _, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", t.car, true)
					goto_ = if type(x) == "number" then far_road(x, y, z) else nil
					if goto_ ~= nil then
						long = WorldNav.dist2d(x, y, goto_.x, goto_.y)
						drive_to(t, goto_, 14, CALM, 6)
					else
						wander(t, 14, CALM)
					end
					vise.log(string.format("[FC] filature : rendez-vous à %d m", math.floor(long)))
					say_now("Il démarre, et il a rendez-vous. Suis-le, on veut savoir avec qui et pourquoi.", 6)
					next_leg("drive")
				end
				return false
			end
			t = box.t
			age += dt
			if leg == "strike" then
				local up = (if Runs.beaten(t.ped) then 0 else 1) + (if other == nil or Runs.beaten(other) then 0 else 1)
				Runs.tail = nil
				Runs.hint = if up == 2 then "Ils en savent trop, tous les deux. Couche-les." else "Encore un debout. Il doit pas repartir."
				if age > 8 and up > 0 then
					age = 0
					for _, p in { t.ped, other or t.ped } do
						if not Runs.beaten(p) then
							Runs.hostile(p)
						end
					end
				end
				if up == 0 then
					stop()
					r.waiting = false
				end
				return up == 0 and not E.talking()
			end
			local d = dist_to(t.ped, px, py)
			local far = if leg == "drive" then 20 elseif leg == "pause" then 32 else 8
			r.waiting = leg == "spy" or leg == "listen"

			if d < far or leg ~= "drive" and leg ~= "pause" and d < 22 and not Runs.on_foot() then
				sus += dt / (if leg == "pause" then 4 else 5)
				if not warned then
					warned = true
					say_now(if leg == "drive" then "Trop près ! Il te mate dans son rétro." elseif leg == "pause" then "Il t'a dans l'œil ! Recule !" else "Trop près ! Il a tourné la tête.", 2.5)
				end
			else
				sus = math.max(0, sus - dt * 0.07)
				warned = warned and sus > 0.05
			end
			Runs.bar = { part = math.min(1, sus), text = "SA MÉFIANCE" }
			if sus >= 1 then
				stop()
				Runs.fail("il t'a repéré.")
				return false
			end

			if leg == "drive" or leg == "pause" then
				watch_car(t, dt, "À SUIVRE")
				Runs.tail = { e = t.ped, far = 45 }
				lost = if d > 220 then lost + dt else 0
				if lost > 4 and not told then
					told = true
					say_now("Tu le perds ! Mets du gaz, point jaune !", 3)
				elseif lost == 0 then
					told = false
				end
				if lost > 25 then
					stop()
					Runs.fail("tu l'as perdu.")
					return false
				end
			end

			if leg == "pause" then
				Runs.hint = string.format("Il flaire quelque chose. Arrête-toi et fais le mort, pas moins de 35 m. Là, t'es à %d m.", math.floor(d))
				if age > 8 then
					paused = true
					say_now("Il a rien vu. Il repart.", 3)
					drive_to(t, goto_, 14, CALM, 6)
					next_leg("drive")
				end
				return false
			elseif leg == "drive" then
				Runs.hint = string.format("Colle pas, perds pas. Entre 25 et 150 m derrière lui. Là, t'es à %d m.", math.floor(d))
				local left = if goto_ ~= nil then dist_to(t.car, goto_.x, goto_.y) else 999
				roll(t, dt, 14, CALM, if goto_ ~= nil then function()
					drive_to(t, goto_, 14, CALM, 6)
				end else nil)
				box.total = (box.total or 0) + dt
				if goto_ ~= nil and not paused and left < long * 0.55 and left > 120 then
					pcall(call, "TASK::TASK_VEHICLE_TEMP_ACTION", "h,h,i32,i32->", t.ped, t.car, 1, 8000)
					say_now("Il freine ! Stop, il surveille ses arrières !", 3.5)
					next_leg("pause")
					return false
				end
				if left < 130 and other == nil and not asked and dist_to(t.car, px, py) < 200 then
					asked = true
					spot_ = kerb(goto_)
				end
				if left < 20 or left < 70 and t.stuck >= 1 or box.total > (if goto_ ~= nil then 170 else 70) then
					if spot_ == nil or left > 60 then
						local _, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", t.car, true)
						spot_ = kerb(if type(x) == "number" then { x = x, y = y, z = z } else { x = px, y = py, z = pz - 1 })
					end
					E.gps_off()
					pcall(call, "TASK::TASK_VEHICLE_TEMP_ACTION", "h,h,i32,i32->", t.ped, t.car, 1, 1500)
					say_now("Il se gare. Tiens, tiens, y a du monde qui l'attend.", 4)
					next_leg("walk")
				end
			end

			if spot_ ~= nil and box.sent == nil then
				box.sent = true
				Make.add("run", "ped", s[6], spot_.x, spot_.y, spot_.z + 1, 0, function(p: string?)
					if p == nil or Runs.now ~= r then
						if p ~= nil then
							Make.let_go(p)
						end
						box.alone = true
						return
					end
					table.insert(r.cast, p)
					other = p
					pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
					Runs.pose(p, Runs.POSES[1])
				end)
			end
			if leg == "drive" then
				return false
			end

			Jobs.eye = { e = t.ped, text = "À ÉCOUTER", run = r }
			Runs.tail = { e = t.ped, far = 18 }
			if leg == "walk" then
				Runs.hint = if Runs.on_foot() then "Il retrouve quelqu'un. Vas-y à pied, sur la pointe des bottes." else "Il retrouve quelqu'un. Planque la bécane et finis à pied."
				if age > 1.5 and not box.out then
					box.out = true
					pcall(call, "TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", t.ped, 0, 0)
				end
				if age > 4 and not box.walk then
					box.walk = true
					pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", t.ped, spot_.x + 0.9, spot_.y + 0.7, spot_.z, 1.3, E.NO_ONE, false, 0, -1)
				end
				if box.walk and (other ~= nil or box.alone) and (dist_to(t.ped, spot_.x, spot_.y) < 2.4 or age > 18) then
					pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", t.ped, true, false)
					if other ~= nil then
						pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", other, true, false)
						face(t.ped, other)
						face(other, t.ped)
					end
					next_leg("spy")
				end
			elseif leg == "spy" then
				Runs.grab = nil
				if not Runs.on_foot() then
					Runs.hint = "Ta bécane s'entend à trois rues. Laisse-la et finis à pied."
				elseif d > 26 then
					Runs.hint = string.format("D'ici t'entends rien. Approche encore, moins de 25 m. T'es à %d m.", math.floor(d))
				else
					Runs.hint = "Là, c'est bon. Ferme-la et écoute."
					box.near = (box.near or 0) + dt
					if box.near > 1 then
						for i, l in s[7] do
							local line = words(l)
							local name = string.match(line, "^(.-) : ")
							if name ~= nil then
								E.Talk.cast[name] = if i % 2 == 1 or other == nil then t.ped else other
							end
							say(line, 4.5)
						end
						next_leg("listen")
					end
				end
			elseif leg == "listen" then
				Runs.hint = "Ferme-la et écoute. Un pas de plus et ils te grillent."
				if age > 1 and not E.talking() then
					for _, l in s[8] do
						say(l, 4)
					end
					if s[9] then
						Runs.bar = nil
						r.waiting = false
						for _, p in { t.ped, other or t.ped } do
							Runs.aim(p)
							Runs.hostile(p)
						end
						next_leg("strike")
						return false
					end
					say("T'en sais assez. Tire-toi, et sans bruit.", 4)
					next_leg("leave")
				end
			elseif leg == "leave" then
				Runs.tail = { e = t.ped, far = 60 }
				Runs.hint = string.format("Dégage de là tranquillement, à 40 m d'eux. T'es à %d m.", math.floor(d))
				if d > 40 and not E.talking() then
					stop()
					r.waiting = false
					return true
				end
			end
			return false
		end,
	}
end

local ASSAULT = 30
local PASS = { "Une voiture ralentit devant.", "Encore une. Elle roule au pas.", "Celle-là, tu l'as déjà vue passer." }
local STOP = { "Elle s'arrête. Moteur allumé. Garde la main près de ton arme.", "Elle s'arrête juste en face. Personne ne descend." }
local BACK = { "Elle recule... et elle repart. Un type perdu, peut-être.", "Marche arrière. Ils comptent combien vous êtes." }
local MODELS = { "emperor", "primo", "buccaneer", "stanier", "manana", "bison" }
local RIDES, CLUB_RIDES = { "esskey", "enduro", "sanchez" }, { "zombieb", "nightblade2", "avarus", "sovereign107" }
local CIVIL = { "a_m_x_aa_genpopredneckrural_00", "a_m_x_aa_genpoprural_casual_xxl_mid_00", "a_m_x_aa_genpoprural_mixed_mixed_mid_00" }
local HOME = V("guard_start")
local WALK = V("guard_go")
local QUIET = V("guard_end")
Runs.extra.watch = function(_st: any, s: any, spot: any, words: any): any
	local place, secs, text = spot(s[2]), s[3], words(s[4])
	local posts = nil :: { any }?
	local round, left, started = 1, secs, false
	local flow = {} :: { any }
	local raided, raid_round, raid_part = math.random() < 0.3, math.random(2, 3), 0.35 + math.random() * 0.5
	local gates = nil :: any
	local plan, at = {} :: { any }, 1
	local horde, crate_, mates, rest = nil :: any, nil :: any, {} :: { string }, 0.0
	local phase, wait = "guard", 0.0
	local posed = nil :: number?

	local function make_plan()
		at = 1
		plan = {}
		local t, last = 2, ""
		while t < secs - 6 do
			local dice = math.random()
			local kind = if dice < 0.36 then "pass" elseif dice < 0.5 then "stop" elseif dice < 0.58 then "back" elseif dice < 0.8 then "home" else "walk"
			if kind == last and kind ~= "pass" then
				kind = "pass"
			end
			last = kind
			table.insert(plan, { t = t, kind = kind })
			t += 5 + math.random() * 4
		end
	end

	local function let(c: any)
		for _, p in c.men do
			Make.let_go(p)
		end
		if c.car ~= nil then
			Make.let_go(c.car)
		end
	end

	local function clear()
		for _, c in flow do
			let(c)
		end
		table.clear(flow)
	end

	local function walk_in(p: string, speed: number)
		local to = SPOTS[place]
		pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", p, to.x, to.y, to.z, speed, E.NO_ONE, false, 0, -1)
	end

	local function live_one(c: any, dt: number): boolean
		c.age += dt
		if c.failed or c.age > 75 then
			return true
		end
		local px, py = here()
		if c.kind == "walk" then
			local p = c.men[1]
			if p == nil then
				return false
			end
			if not alive(p) then
				return true
			end
			c.nag = (c.nag or 6) + dt
			if c.nag > 6 then
				c.nag = 0
				walk_in(p, 1.2)
			end
			if not c.spoke and dist_to(p, px, py) < 7 and not E.talking() then
				c.spoke = true
				E.Talk.cast["Biker"] = p
				say_now(WALK[math.random(1, #WALK)], 3)
			end
			return dist_to(p, SPOTS[place].x, SPOTS[place].y) < 3.5
		end
		if c.leg == "in" then
			local p = c.men[1]
			c.nag += dt
			if p == nil or not alive(p) then
				return true
			end
			if c.nag > 5 and E.vehicle_of(p) == nil then
				c.nag = 0
				walk_in(p, 1.2)
			end
			if not c.spoke and dist_to(p, px, py) < 9 and not E.talking() then
				c.spoke = true
				E.Talk.cast["Biker"] = p
				say_now(HOME[math.random(1, #HOME)], 3)
			end
			return dist_to(p, SPOTS[place].x, SPOTS[place].y) < 3.5
		end
		if not seated(c) then
			return false
		end
		if c.leg == nil then
			c.leg = "come"
			drive_to(c, c.to, if c.kind == "home" then 13 else 8 + math.random() * 3, CALM, if c.kind == "home" then 5 else 8)
			return false
		end
		local gap = dist_to(c.car, c.to.x, c.to.y)
		if c.leg == "come" and (gap < (if c.kind == "home" then 9 else 14) or c.age > 26) then
			c.leg, c.hold = c.kind, 0
			if c.kind == "home" then
				c.leg, c.nag = "in", 2
				pcall(call, "TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", c.ped, 0, 0)
			elseif c.kind == "pass" then
				if math.random() < 0.3 and not E.talking() then
					say_now(PASS[math.random(1, #PASS)], 3)
				end
				wander(c, 9, CALM)
			else
				say_now(STOP[math.random(1, #STOP)], 4)
			end
		elseif c.leg == "pass" then
			c.hold += dt
			return c.hold > 14
		elseif c.leg == "stop" or c.leg == "back" then
			c.hold += dt
			if c.leg == "back" and c.hold > 6 and not c.reversed then
				c.reversed = true
				say_now(BACK[math.random(1, #BACK)], 4)
				drive_to(c, c.from, 6, CALM + 0x400, 5)
			end
			if c.hold > (if c.leg == "back" then 12 else 8) then
				c.leg, c.hold = "pass", 0
				wander(c, 14, CALM)
			end
		end
		return false
	end

	local function traffic(dt: number)
		for k = #flow, 1, -1 do
			if live_one(flow[k], dt) then
				let(flow[k])
				table.remove(flow, k)
			end
		end
	end

	local function visit(kind: string)
		if #flow >= 5 then
			return
		end
		local r = Runs.now
		local p = (posts :: { any })[(round - 1) % 2 + 1]
		local s0 = SPOTS[place]
		local brother = kind == "home" or kind == "walk"
		local function crew(_i: number): string
			return if not brother then CIVIL[math.random(1, #CIVIL)] elseif math.random() < 0.3 then E.MODELS.guard else E.MODELS.member
		end
		if kind == "walk" then
			local c = { men = {} :: { string }, kind = kind, age = 0 } :: any
			local n = road_around(s0.x, s0.y, p.z, 35, 65)
			if n == nil then
				return
			end
			table.insert(flow, c)
			Make.add("run", "ped", crew(1), n.x, n.y, n.z + 1, 0, function(e: string?)
				if not keep(r, e) then
					c.failed = true
					return
				end
				table.insert(c.men, e)
				table.insert(r.cast, e)
				if E.gang_group() ~= 0 then
					pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", e, E.gang_group())
				end
			end)
			return
		end
		local to = road_near(p.x, p.y, p.z)
		local from = if to ~= nil then road_around(to.x, to.y, to.z, 60, 120) else nil
		if to == nil or from == nil then
			vise.log("[FC] garde : pas de route par ici")
			return
		end
		local bike = brother or math.random() < 0.3
		local list = if brother then CLUB_RIDES elseif bike and kind ~= "back" then RIDES else MODELS
		local c = crewed(from, list[math.random(1, #list)], 1, false, { owner = "run", live = function(): boolean
			return Runs.now == r
		end, cast = r.cast, men = r.cast, crew = crew })
		c.to, c.from, c.kind, c.age = if brother then { x = s0.x, y = s0.y, z = p.z } else to, from, kind, 0
		table.insert(flow, c)
	end

	local function arm_up()
		Runs.grab = nil
		rest = 10
		Runs.stoop(false)
		Runs.arm()
		say_now("Un fusil d'assaut, un pistolet et des balles. Tu es soigné aussi.", 4)
	end

	return {
		hint = text,
		enter = function()
			E.gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now
			local px, py = here()
			if posts == nil then
				if not near(place, 45) then
					return false
				end
				local list = {}
				for _ = 1, 2 do
					local x, y, z = Runs.meet_spot(place, list, 1.3)
					if x == nil then
						return false
					end
					table.insert(list, { x = x, y = y, z = z })
				end
				posts = list
				E.gps_off()
				goal.add(list[1].x, list[1].y, list[1].z, true)
				make_plan()
				local cx, cy, cz = Runs.meet_spot(place, list, 1.2)
				if cx ~= nil then
					crate_ = { x = cx, y = cy, z = cz }
					Make.add("run", "object", "prop_am_ammo_crate_01a", cx, cy, cz + 0.05, 0, function(e: string?)
						if keep(r, e) then
							set_down(e :: string, true)
						end
					end)
				end
				return false
			end
			if phase == "done" then
				traffic(dt)
				return not E.talking()
			end
			if Runs.hold_gates ~= nil then
				gates = gates or { b = { place = place } }
				Runs.watch_gates = gates
				Runs.hold_gates(gates, dt)
			end
			if phase == "fight" then
				E.hold_fight()
				horde.tick(dt)
				wait += dt
				if wait > 5 then
					wait = 0
					for i, p in mates do
						local foe = r.foes[#r.foes - (i - 1) % math.max(1, #r.foes)]
						if alive(p) and foe ~= nil then
							E.shoot(p, foe)
						end
					end
				end
				Runs.bar = { part = math.min(1, horde.down / ASSAULT), text = string.format("RIVAUX  %d / %d", horde.down, ASSAULT) }
				Runs.hint = string.format("Ils veulent ta maison ! Encore %d à coucher. À sec ? La caisse d'armes est au point jaune.", horde.left or ASSAULT)
				rest -= dt
				if crate_ ~= nil and rest <= 0 and Runs.on_foot() and WorldNav.dist2d(px, py, crate_.x, crate_.y) < 2.4 then
					Runs.grab = { x = crate_.x, y = crate_.y, z = crate_.z + 0.6, text = "RECHARGER ET SE SOIGNER", run = arm_up, fight = true }
				else
					Runs.grab = nil
				end
				local p = posts[1]
				if WorldNav.dist2d(px, py, p.x, p.y) > 180 then
					Runs.fail("t'as déserté ton poste.")
					return false
				end
				if horde.done then
					phase = "done"
					Runs.bar, Runs.grab = nil, nil
					for _, p in mates do
						E.unfriend(p)
					end
					E.blips:cleanup()
					for _, l in s[5] do
						say(l, 4)
					end
				end
				return false
			end
			local p = posts[(round - 1) % 2 + 1]
			local d = WorldNav.dist2d(px, py, p.x, p.y)
			if not started then
				Runs.hint = string.format("Tour %d sur 3. Ton poste est au point jaune : F.", round)
				r.waiting = d < 6
				local function begin()
					Runs.grab = nil
					started, left = true, secs
					Runs.pose(player(), Runs.ANIMS.garde)
					posed = 4
					say_now(if round == 3 then "Dernier tour. Le pire arrive toujours au dernier. Y a des armes dans la caisse." else "Ouvre l'œil. Marche si tu veux, mais t'éloigne pas.", 4)
				end
				if d < 2.4 and Runs.on_foot() then
					Runs.grab = { x = p.x, y = p.y, z = p.z + 0.8, text = "MONTER LA GARDE", run = begin }
					if r.key then
						begin()
					end
				else
					Runs.grab = nil
				end
				return false
			end
			rest -= dt
			if crate_ ~= nil and rest <= 0 and Runs.on_foot() and WorldNav.dist2d(px, py, crate_.x, crate_.y) < 2.2 then
				Runs.grab = { x = crate_.x, y = crate_.y, z = crate_.z + 0.6, text = "S'ARMER", run = arm_up }
			else
				Runs.grab = nil
			end
			traffic(dt)
			if posed ~= nil then
				posed -= dt
				if posed <= 0 then
					posed = nil
					Runs.unpose(player())
				end
			end
			local part = 1 - left / secs
			if d > 32 then
				Runs.hint = "Reviens à ton poste, vite !"
				return false
			end
			left -= dt
			Runs.hint = string.format("Tour %d sur 3. Surveille la route et t'éloigne pas.", round)
			Runs.bar = { part = math.min(1, part), text = string.format("GARDE  %d:%02d", math.max(0, left) // 60, math.max(0, left) % 60) }
			local e = plan[at]
			if e ~= nil and secs - left > e.t then
				at += 1
				visit(e.kind)
			end
			if raided and round == raid_round and part > raid_part then
				phase, wait = "fight", 0
				Runs.bar = nil
				Runs.unpose(player())
				clear()
				r.pay += 600
				say_now("Ça arrive à fond ! À COUVERT !", 3)
				E.blips:cleanup()
				if crate_ ~= nil then
					goal.add(crate_.x, crate_.y, crate_.z, false)
				end
				horde = Runs.horde({ at = posts[(round - 1) % 2 + 1], total = ASSAULT, most = 14, owner = "run", live = function(): boolean
					return Runs.now == r
				end, cast = r.cast, men = r.foes, crew = Runs.crew(), mark = true })
				for i = 1, 5 do
					local x, y, z = Make.around(5 + i, i * 1.25)
					Make.add("run", "ped", if i % 3 == 0 then E.MODELS.guard else E.MODELS.member, x, y, z + 1, 0, function(e: string?)
						if keep(r, e) then
							table.insert(mates, e :: string)
							E.friend(e, i)
						end
					end)
				end
				return false
			end
			if left <= 0 then
				Runs.bar = nil
				Runs.unpose(player())
				if round == 3 then
					phase = "done"
					Runs.grab = nil
					E.blips:cleanup()
					say_now(QUIET[math.random(1, #QUIET)], 4)
					return false
				end
				round += 1
				started = false
				make_plan()
				E.blips:cleanup()
				local q = posts[(round - 1) % 2 + 1]
				goal.add(q.x, q.y, q.z, false)
				say_now(string.format("Pas un chat. Change de poste. Tour %d sur 3.", round), 4)
			end
			return false
		end,
	}
end

local HAULS = {
	bijou = { item = 0xF0C21B48, x = -1220.9, y = 2906.3, z = 12.2, all = 3, quiet = 2.5, strike = true, text = "PRENDRE LE COLLIER" },
	planque = { item = 0x446B2FFD, x = -3383.4, y = 2816.1, z = 13.4, all = 4, quiet = 9, strike = false, text = "RAFLER LES SACHETS" },
} :: { [string]: any }
local function owned(item: number): number
	local ok, id = pcall(call, "INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED", "h->i32", player())
	if not ok then
		return 0
	end
	local ok_n, n = pcall(call, "INVENTORY::_INVENTORY_GET_ITEM_QUANTITY_WITH_ITEMID", "i32,u32,b->u64", id, item, false)
	return if ok_n then (if type(n) == "number" then n else tonumber(n) or 0) else 0
end

Runs.extra.jewel = function(_st: any, s: any, spot: any, _words: any): any
	local place, at = spot(s[2]), HAULS[s[2]]
	local phase, had, last, rest, close, calm, look = "go", 0, 0, 0.0, 0.0, 0.0, 0.0
	local hello, outside = false, 0.0
	local function tell(text: string)
		Runs.hint = text
		say(text, 5)
	end
	local function speak(list: { string })
		for _, l in list do
			say(l, 4)
		end
	end
	local function taken()
		phase, calm = "run", 0
		Runs.grab = nil
		E.gps_off()
		speak(s[8])
		if s[6] ~= "" then
			tell(s[6])
		end
	end
	return {
		hint = s[3],
		enter = function()
			E.gps_to(place)
			say(s[3], 5)
		end,
		tick = function(dt: number): boolean
			local px, py, pz = here()
			local d = WorldNav.dist2d(px, py, at.x, at.y)
			if phase == "run" then
				if s[6] == "" then
					return not E.talking()
				end
				local ok, stars = pcall(call, "PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player())
				local hot = ok and type(stars) == "number" and stars > 0
				calm = if hot or d < 60 then 0 else calm + dt
				return calm > 5 and not E.talking()
			end
			if phase == "go" then
				if d > 22 or math.abs(pz - at.z) > 4 then
					return false
				end
				phase = "there"
				had = owned(at.item)
				last = had
				E.gps_off()
				goal.add(at.x, at.y, at.z, false)
				if not at.strike and not hello then
					hello = true
					speak(s[7])
				end
				tell(s[4])
				return false
			end
			if d > 90 then
				phase, close = "go", 0
				Runs.grab = nil
				E.gps_to(place)
				tell(s[3])
				return false
			end
			look += dt
			if look > 0.3 then
				look = 0
				local n = owned(at.item)
				if n ~= last then
					last, rest = n, 0
					vise.log(string.format("[FC] butin du jeu : %d", n))
				end
				had = math.min(had, last)
			end
			local on_it = d < 2.2 and Runs.on_foot()
			local pressed = on_it and vise.input.just_pressed("F")
			outside = if d > 3 and phase == "there" and Runs.on_foot() then outside + dt else 0
			if outside > 40 then
				outside = -60
				Runs.hint = s[4] .. " Si c'est fermé, va dormir et reviens en journée."
				say("C'est fermé ? Va dormir et reviens en journée. Je garde la mission.", 6)
			end
			if phase == "there" and (pressed or not at.strike and on_it or last > had) then
				phase = "take"
				if at.strike and not hello then
					hello = true
					speak(s[7])
				end
				tell(s[5])
			end
			if last > had then
				rest += dt
				if rest > (if last - had >= at.all then 1.5 else at.quiet) then
					taken()
				end
				return false
			end
			close = if not on_it then 0 elseif pressed then math.min(close, 8) else close + dt
			if close > 20 and Runs.grab == nil then
				Runs.grab = { x = at.x, y = at.y, z = at.z, text = at.text, run = function()
					Runs.grab = nil
					vise.log("[FC] rien à prendre ici, le mod donne le butin")
					taken()
				end }
			elseif not on_it then
				Runs.grab = nil
			end
			return false
		end,
	}
end

Runs.extra.smash = function(_st: any, s: any, spot: any, words: any): any
	local place, text = spot(s[2]), words(s[5])
	local car, asked, hits, wait, armed = nil :: string?, false, 0, 0.0, false
	return {
		hint = text,
		enter = function()
			E.gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now
			local px, py = here()
			if not asked then
				if not near(place, 60) then
					return false
				end
				local x, y, z = Runs.park(place)
				if x == nil then
					return false
				end
				asked = true
				Make.add("run", "vehicle", s[3], x, y, z + 0.6, math.random() * 6, function(v: string?)
					if not keep(r, v) then
						asked = false
						return
					end
					car = v
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
					pcall(call, "VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", v, 2)
					E.gps_off()
					goal.add(x, y, z, true)
				end)
				return false
			end
			if car == nil then
				return false
			end
			if hits >= s[4] then
				Runs.bar = nil
				return not E.talking()
			end
			local d = dist_to(car, px, py)
			if not armed and d < 20 and Runs.on_foot() then
				armed = true
				give(player(), BAT, 1)
				say_now("T'as une batte dans tes armes. Fais-toi plaisir.", 3)
			end
			wait += dt
			if wait > 0.25 then
				wait = 0
				local ok, hit = pcall(call, "ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b,b->b", car, player(), true, true)
				local ok_d, works = pcall(call, "VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", car, false, false)
				if ok_d and works == false then
					hits = s[4]
				elseif ok and hit == true then
					hits += 1
					pcall(call, "ENTITY::CLEAR_ENTITY_LAST_DAMAGE_ENTITY", "h->", car)
				end
				if hits >= s[4] then
					for _, l in s[6] do
						say(l, 4)
					end
				end
			end
			Runs.bar = if d < 12 then { part = math.min(1, hits / s[4]), text = "TÔLERIE" } else nil
			Runs.hint = "La caisse est au point jaune. Démonte-la à la batte."
			return false
		end,
	}
end

local HELLO = {
	"Livreur : Livraison ! Je mets ça où ? Non, me dites pas, au fond.",
	"Livreur : C'est lourd, c'est fragile, et j'ai rien vu.",
	"Livreur : Je signe pour vous. Comme d'habitude.",
	"Livreur : Dites au chien de me lâcher. Ah, c'est un biker.",
}
local BYE = { "Livreur : Tout est rentré. On s'est jamais vus.", "Livreur : Voilà. Mon pourboire, c'est de repartir vivant.", "Livreur : Le compte y est. Vous pouvez vérifier. Ou pas." }
local courier = nil :: any

local function let_courier()
	local c = courier
	courier = nil
	if c == nil then
		return
	end
	Make.cancel("livreur")
	if c.box ~= nil then
		Make.delete(c.box)
	end
	for _, e in c.cast do
		Make.let_go(e)
	end
end

function Runs.delivered(t: any): boolean
	if courier ~= nil and courier.order == t then
		return courier.dropped or t.left < -90
	end
	return t.left <= 0
end

local function call_courier(t: any)
	local s = SPOTS[t.b.place]
	local _, _, z = here()
	t.tries = (t.tries or 0) + 1
	local to = road_near(s.x, s.y, z - 1)
	local from = if to ~= nil then road_around(to.x, to.y, to.z, 60, 120) else nil
	if to == nil or from == nil then
		return
	end
	local c = { order = t, place = t.b.place, to = to, cast = {} :: { string }, leg = "come", age = 0.0, nag = 10.0, dropped = false } :: any
	courier = c
	c.t = crewed(from, "burrito", 1, false, { owner = "livreur", live = function(): boolean
		return courier == c
	end, cast = c.cast, men = c.cast, crew = function(_i: number): string
		return CIVIL[math.random(1, #CIVIL)]
	end })
	say("Livreur : Je suis au coin de la rue. Ouvrez.", 3)
	vise.log("[FC] livreur : il arrive à " .. s.name)
end

local function courier_tick(dt: number)
	local order = E.Biz.truck
	local c = courier
	if c == nil then
		if order ~= nil and order.left < 30 and (order.tries or 0) < 8 and near(order.b.place, 130) and not E.fighting() and E.raid_on() == nil then
			order.ask = (order.ask or 0) - dt
			if order.ask <= 0 then
				order.ask = 2
				call_courier(order)
			end
		end
		return
	end
	local t, s = c.t, SPOTS[c.place]
	local px, py = here()
	c.age += dt
	c.nag += dt
	if t.failed or E.fighting() or WorldNav.dist2d(px, py, s.x, s.y) > 220 or t.ped ~= nil and not alive(t.ped) then
		c.dropped = true
		let_courier()
		return
	end
	if c.leg == "come" then
		if not seated(t) then
			return
		end
		local gap = dist_to(t.car, c.to.x, c.to.y)
		if c.nag > 7 then
			c.nag = 0
			drive_to(t, c.to, 12, CALM, 6)
		end
		if c.age > 40 and not c.moved and gap > 25 and WorldNav.dist2d(px, py, c.to.x, c.to.y) > 12 then
			c.moved = true
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", t.car, c.to.x, c.to.y, c.to.z + 0.7, false, false, false, 0)
			pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", t.car, c.to.h)
			pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", t.car, true, 0, true)
		end
		if gap < 12 or c.age > 55 then
			c.leg, c.age = "out", 0
			pcall(call, "TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", t.ped, 0, 0)
			Runs.trunk(t.car, true)
			E.Talk.cast["Livreur"] = t.ped
			say(HELLO[math.random(1, #HELLO)], 4)
		end
	elseif c.leg == "out" then
		if c.age < 3 then
			return
		end
		c.leg, c.age, c.nag = "carry", 0, 10
		local x, y, z = here()
		Make.add("livreur", "object", c.order.b.box, x, y, z - 0.5, 0, function(e: string?)
			if e == nil then
				return
			end
			if courier ~= c or c.leg ~= "carry" then
				Make.delete(e)
				return
			end
			c.box = e
			pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
			pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", e, t.ped, -1, 0, 0.42, 0, 0, 0, 0, false, false, false, false, 2)
		end)
	elseif c.leg == "carry" then
		if c.nag > 5 then
			c.nag = 0
			pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", t.ped, s.x, s.y, s.z, 1.4, E.NO_ONE, false, 0, -1)
		end
		if dist_to(t.ped, s.x, s.y) < 3.5 or c.age > 28 then
			c.dropped = true
			if c.box ~= nil then
				Make.delete(c.box)
				c.box = nil
			end
			say(BYE[math.random(1, #BYE)], 4)
			c.leg, c.age = "back", 0
			pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", t.ped, t.car, 20000, -1, 1.4, 1)
		end
	elseif c.leg == "back" then
		local ok, who = pcall(call, "VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", t.car, -1)
		if ok and who == t.ped or c.age > 22 then
			if who ~= t.ped then
				seat(t.ped, t.car, -1)
			end
			Runs.trunk(t.car, false)
			wander(t, 12, CALM)
			c.leg, c.age = "gone", 0
		end
	elseif c.age > 14 then
		let_courier()
	end
end

local fill_before = Runs.fill
function Runs.fill(dt: number)
	fill_before(dt)
	courier_tick(dt)
end

E.Talk.hud(function()
	local t = E.Biz.truck
	if t == nil then
		return
	end
	local ui = vise.ui
	local _, h = ui.viewport_size()
	local u = h / 100
	local x, y, wide = 1.2 * u, 10.2 * u, 30 * u
	ui.draw_rect(x, y, wide, 4.6 * u, 0.03, 0.03, 0.04, 0.78, 0.4 * u)
	ui.draw_text_px(x + 1.1 * u, y + 0.8 * u, "LIVRAISON", 1.7 * u, 0.95, 0.72, 0.13, 1, 2, 0)
	ui.draw_text_px(x + 10.6 * u, y + 0.8 * u, t.b.name, 1.7 * u, 1, 1, 1, 1, 1, 0)
	ui.draw_text_px(x + wide - 1.1 * u, y + 0.8 * u, E.Biz.eta(), 1.7 * u, 1, 1, 1, 1, 2, 2)
	local full = wide - 2.2 * u
	ui.draw_rect(x + 1.1 * u, y + 3.4 * u, full, 0.45 * u, 0.3, 0.3, 0.3, 0.8)
	ui.draw_rect(x + 1.1 * u, y + 3.4 * u, full * math.clamp(1 - t.left / E.Biz.TRIP, 0.01, 1), 0.45 * u, 0.95, 0.72, 0.13, 1)
end)

Runs.LOOT = {
	coke = "prop_am_com_drugs_coke_bagged_01a", meth = "prop_am_com_drugs_meth_bagged_01a", herbe = "prop_am_com_drugs_weed_bagged_01a",
	pilules = "prop_am_com_drugs_pharma_bagged_01a", argent = "prop_am_com_cash_strap_bagged_01a",
	bijoux = "prop_am_com_jewelrybag_01a", ecsta = "prop_am_com_drugs_ecstacy_bagged_01a",
	champis = "prop_am_com_drugs_mushrooms_bagged_01a", steroides = "prop_am_com_drugs_steroids_bagged_01a",
} :: { [string]: string }

local function is_there(e: string): boolean
	local ok, yes = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", e)
	return ok and yes == true
end

local late, look_wait, path_wait = {} :: { [string]: number }, 0.0, 0.0
regroup = function(dt: number)
	look_wait += dt
	if look_wait < 0.5 then
		return
	end
	dt, look_wait = look_wait, 0
	path_wait += dt
	local aim = goal.aim
	if aim ~= nil and Runs.now ~= nil and path_wait > 2.5 and goal.route and Jobs.eye == nil then
		path_wait = 0
		local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", aim, true)
		if ok and type(x) == "number" and alive(aim) and dist_to(aim, here()) > 50 then
			E.blips:start_gps_route(3, x, y, z, { color = WorldNav.COLORS.YELLOW })
		end
	end
	local team = {} :: { any }
	for _, e in Runs.Escort.riders do
		table.insert(team, e)
	end
	for _, m in Runs.Crew.mates do
		table.insert(team, m)
	end
	if #team == 0 then
		table.clear(late)
		return
	end
	local px, py, pz = here()
	local mine = E.vehicle_of(player())
	local most = if mine ~= nil then 110 else 45
	for i, m in team do
		if not alive(m.ped) then
			continue
		end
		local d = dist_to(m.ped, px, py)
		late[m.ped] = if d > most then (late[m.ped] or 0) + dt else 0
		if late[m.ped] < (if d > 250 then 1 else 3) then
			continue
		end
		local bx, by, bz = nil :: number?, 0, 0
		if mine ~= nil then
			for k = #Runs.Escort.trail, 1, -1 do
				local t = Runs.Escort.trail[k]
				local back = WorldNav.dist2d(t.x, t.y, px, py)
				if back > 14 and back < 90 and E.project(t.x, t.y, t.z + 0.5) == nil then
					bx, by, bz = t.x, t.y, t.z
					break
				end
			end
		end
		for try = 0, 15 do
			if bx ~= nil then
				break
			end
			local a = try * 2.4 + i
			local far = 12 + try % 4 * 4
			local x, y = px + math.cos(a) * far, py + math.sin(a) * far
			local z, exact = WorldNav.resolve_ground_z(x, y, pz, pz - 1, { request_collision = false, probe_offsets = { 2.5 }, fallback_heights = {}, use_approx_fallback = false })
			if exact and math.abs(z - (pz - 1)) < 3 and not Make.roof(x, y, z) and (E.project(x, y, z + 1) == nil or late[m.ped] > 6) then
				bx, by, bz = x, y, z
			end
		end
		if bx == nil then
			continue
		end
		late[m.ped] = 0
		local bike = E.vehicle_of(m.ped) or m.bike
		if bike ~= nil and is_there(bike) and bike ~= mine then
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", bike, bx, by, bz + 0.6, false, false, false, 0)
			pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", bike, WorldNav.heading_between(bx, by, px, py))
			pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", bike, true, 0, true)
			if mine ~= nil then
				seat(m.ped, bike, -1)
			elseif E.vehicle_of(m.ped) ~= nil then
				pcall(call, "TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", m.ped, 0, 0)
			end
		end
		if E.vehicle_of(m.ped) == nil then
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", m.ped, (bx :: number) + 1.2, by, bz + 1, false, false, false, 0)
			pcall(call, "TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", m.ped, player(), -1, 4, 2)
		end
		if m.order ~= nil then
			m.order = -100
		end
		if m.order_at ~= nil then
			m.order_at = -100
		end
		vise.log(string.format("[FC] frère semé à %d m : ramené près de toi", math.floor(d)))
	end
end

local function contact(place: string, model: string?): any
	local r = Runs.now
	local x, y, z = Runs.meet_spot(place)
	if x == nil then
		return nil
	end
	local px, py = here()
	local h = WorldNav.heading_between(x, y, px, py)
	local c = { x = x, y = y, z = z, h = h, hx = x, hy = y, hz = z, ped = nil :: string? } :: any
	if model ~= nil then
		c.hx, c.hy = x - math.sin(h) * 0.9, y + math.cos(h) * 0.9
		Make.add("run", "ped", model, x, y, z + 1, h, function(p: string?)
			if keep(r, p) then
				c.ped = p
				E.Talk.contact = p
				pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
				Runs.pose(p :: string, Runs.POSES[math.random(1, #Runs.POSES)])
			end
		end)
	end
	E.gps_off()
	goal.add(c.hx, c.hy, c.hz, true)
	return c
end

local handover = Runs.handover
function Runs.handover(take: boolean, place: string, kind: string, model: string?, text: string, prompt: string, words: { string }, at: any): any
	local plain = handover(take, place, kind, model, text, prompt, words, at)
	if Runs.LOOT[kind] == nil or at ~= nil then
		return plain
	end
	local mode, c = nil :: string?, nil :: any
	local bits, got, told, idle, rest = {} :: { string }, 0, false, 0.0, 0.0

	local function pick(dt: number): boolean
		local r = Runs.now
		local px, py = here()
		local d = WorldNav.dist2d(px, py, c.hx, c.hy)
		Runs.grab = nil
		r.waiting = d < 8
		if c.ped ~= nil and not alive(c.ped) and got == 0 then
			c.ped = nil
		end
		for i = #bits, 1, -1 do
			if not is_there(bits[i]) or dist_to(bits[i], c.hx, c.hy) > 2.5 then
				table.remove(bits, i)
				got += 1
				if got == 1 then
					for _, l in words do
						say(l, 4)
					end
				end
			end
		end
		Runs.hint = if got == 0 then "Ramasse " .. Runs.said(kind) .. " au point jaune avec F."
			else string.format("Ramasse tout : encore %d.", #bits)
		if got > 0 and #bits == 0 then
			rest += dt
			if rest > 1.5 then
				Runs.load_up(kind, nil)
				r.loot = if Runs.bag() == "worn" then kind else nil
				vise.log("[FC] marchandise du jeu prise, sac : " .. tostring(Runs.bag()))
				say_now("Tu as " .. Runs.said(kind) .. (if r.loot ~= nil then ". C'est dans ton sac." else "."), 2.5)
				r.waiting = false
				mode = "end"
			end
		elseif got == 0 and c.asked >= 2 and d < 2 then
			idle += dt
			if idle > 25 then
				Runs.grab = { x = c.hx, y = c.hy, z = c.hz + 0.5, text = prompt, run = function()
					Runs.grab = nil
					Runs.stoop(false)
					for _, e in bits do
						Make.delete(e)
					end
					bits, got = {}, 1
				end }
			end
		end
		return false
	end

	local function leave(dt: number): boolean
		local r = Runs.now
		local px, py = here()
		local d = WorldNav.dist2d(px, py, c.hx, c.hy)
		Runs.grab = nil
		r.waiting = d < 8
		if c.ped ~= nil and not alive(c.ped) then
			Runs.fail("ton contact s'est fait buter.")
			return false
		end
		local function done()
			Runs.load_down(0, 0, 0)
			r.loot, r.waiting = nil, false
			Runs.grab = nil
			for _, l in words do
				say(l, 4)
			end
			if c.ped ~= nil then
				Runs.Hand.give(c.ped)
			end
			mode = "end"
		end
		local state = Runs.bag()
		if told then
			rest += dt
			if rest > 1.2 then
				if c.bag ~= nil and is_there(c.bag) then
					Make.delete(c.bag)
				end
				vise.log("[FC] sac laissé au contact")
				done()
			end
			return false
		end
		if state == "ground" and Runs.bag_entity ~= nil and dist_to(Runs.bag_entity, c.x, c.y) < 5 then
			told, rest, c.bag = true, 0, Runs.bag_entity
			return false
		end
		Runs.hint = if d > 6 then "Porte le sac au gars du point jaune."
			elseif state == "worn" then "Pose le sac devant lui : ouvre la roue des armes, Objets, Sac à butin, puis R pour le lâcher."
			else "T'as paumé le sac ? Retourne le chercher !"
		if d < 2.6 and Runs.on_foot() then
			idle += dt
			if state ~= "worn" and idle > 8 or idle > 45 then
				Runs.grab = { x = c.hx, y = c.hy, z = c.hz + 0.5, text = prompt, run = done }
			end
		end
		return false
	end

	return {
		hint = text,
		enter = plain.enter,
		tick = function(dt: number): boolean
			local r = Runs.now
			if mode == nil then
				if not near(place, 65) then
					return plain.tick(dt) and false
				end
				mode = if take and Runs.bag() == nil or not take and r.loot == kind then "game" else "plain"
			end
			if mode == "plain" then
				return plain.tick(dt)
			elseif mode == "end" then
				return not E.talking()
			end
			if c == nil then
				c = contact(place, model)
				if c == nil then
					return false
				end
				c.asked = 0
				if take then
					for i = 0, 1 do
						Make.add("run", "object", Runs.LOOT[kind], c.hx + i * 0.24 - 0.12, c.hy + i * 0.12, c.hz + 0.05, i * 0.7, function(e: string?)
							c.asked += 1
							if keep(r, e) then
								set_down(e :: string, true)
								table.insert(bits, e :: string)
							end
						end)
					end
				end
				return false
			end
			if take then
				return if c.asked < 2 or #bits + got == 0 then false else pick(dt)
			end
			return leave(dt)
		end,
	}
end

Runs.BAGS.collier = "prop_am_jewel_necklace_02a"
for kind, name in { bijoux = "LES BIJOUX", ecsta = "LES ECSTAS", champis = "LES CHAMPIGNONS", steroides = "LES STÉROÏDES" } do
	Runs.BAGS[kind], Runs.NAMES[kind] = Runs.LOOT[kind], name
end

local RIDE = V("van")
local LOADS = V("van_load")
local FIGHT = V("van_fight")
local mate = nil :: any

function Runs.copilot(van: string, r: any)
	local m = { van = van, r = r, wait = 4.0, nag = 0.0, said = {} :: { [string]: boolean }, ped = nil :: string? } :: any
	mate = m
	local _, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", van, true)
	Make.add("run", "ped", E.MODELS.member, x + 2.4, y, z + 1, 0, function(p: string?)
		if p == nil then
			return
		end
		if Runs.now ~= r then
			Make.delete(p)
			return
		end
		table.insert(r.cast, p)
		m.ped = p
		if E.gang_group() ~= 0 then
			pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", p, E.gang_group())
		end
		pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
		seat(p, van, 0)
		vise.log("[FC] frère passager : à sa place")
	end)
end

local function mate_says(m: any, list: { string })
	local left = {}
	for _, l in list do
		if not m.said[l] then
			table.insert(left, l)
		end
	end
	if #left == 0 or E.talking() then
		return
	end
	local l = left[math.random(1, #left)]
	m.said[l] = true
	E.Talk.cast["Biker"] = m.ped
	say(l, 4)
end

local function mate_tick(dt: number)
	local m = mate
	if m == nil then
		return
	end
	if Runs.now ~= m.r or m.r == nil then
		mate = nil
		return
	end
	if m.ped == nil or not alive(m.ped) then
		return
	end
	m.nag += dt
	if m.nag > 3 then
		m.nag = 0
		if E.vehicle_of(m.ped) ~= m.van and is_there(m.van) then
			seat(m.ped, m.van, 0)
		end
	end
	m.wait -= dt
	if m.wait > 0 then
		return
	end
	local mine = E.vehicle_of(player()) == m.van
	local hot = E.fighting()
	if hot ~= m.hot then
		m.hot = hot
		if hot then
			m.wait = 12
			mate_says(m, FIGHT)
			return
		end
	end
	local px, py = here()
	if hot or dist_to(m.van, px, py) > 25 then
		m.wait = 3
	elseif mine then
		m.wait = 24 + math.random() * 22
		mate_says(m, RIDE)
	elseif m.driven then
		m.wait = 20 + math.random() * 18
		mate_says(m, LOADS)
	end
	m.driven = m.driven or mine
end

local fill_mate = Runs.fill
function Runs.fill(dt: number)
	fill_mate(dt)
	mate_tick(dt)
end

return Jobs
end
