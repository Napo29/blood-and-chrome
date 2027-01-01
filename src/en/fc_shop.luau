--!strict
-- Bike workshop: decor, paint, tuning.
return function(E: any): any
local call, player, say, say_now = E.call, E.player, E.say, E.say_now
local WorldNav, Runs, Make, Money, Bikes, SPOTS = E.WorldNav, E.Runs, E.Make, E.Money, E.Bikes, E.SPOTS

local Shop: any = {
	at = nil :: any, open_ = false, props = {} :: { string }, look = 0.0, turn = 0, tries = 0, job = nil :: any, scan = nil :: any, list = nil :: any, ui = nil :: any, man = nil :: string?, told = false,
	SET = {
		{ "prop_am_gazebo_10a", 0, -1.68, math.pi / 2 },
		{ "prop_am_gazebo_10a", 0, 1.68, math.pi / 2 },
		{ "prop_am_container_02a", 0, 4.75, math.pi / 2 },
		{ "prop_am_bike_lift_01a", 0, 0.9, 0 },
		{ "prop_am_workbench_metal_01a", -1.7, 2.75, 0 },
		{ "prop_am_tool_cabinet_01a", 0.3, 2.85, 0 },
		{ "prop_am_compressor_02a", 1.9, 2.6, 0 },
		{ "prop_am_engine_hoist_01a", 2.3, 0.6, -0.6 },
		{ "prop_am_car_engine_block_new_01a", 2.4, -0.6, 0.9 },
		{ "prop_am_barrel_oildrum_rack_01a", -2.5, 1.0, math.pi / 2 },
		{ "prop_am_motorbike_tyre_rear_01a", -2.5, -0.5, 0.4 },
		{ "prop_am_motorbike_tyre_front_01a", -2.6, -1.1, 1.7 },
		{ "prop_am_paint_tin_01a", -0.7, 2.75, 0 },
		{ "prop_am_paint_tin_02a", -0.45, 2.55, 0.7 },
		{ "prop_am_excon_toolbox_01a", 1.2, 2.5, 0.2 },
		{ "prop_am_car_creeper_01a", 1.5, -0.8, 1.2 },
		{ "prop_am_roadcone_01a", -3.3, -3.9, 0 },
		{ "prop_am_roadcone_01a", 3.3, -3.9, 0 },
	},
	COLORS = {
		{ "Charcoal black", 12, 12, 14 }, { "Steel gray", 110, 114, 120 }, { "Off-white", 228, 226, 218 }, { "Blood red", 130, 10, 14 }, { "Bright red", 205, 24, 26 },
		{ "Burnt orange", 200, 84, 14 }, { "Club yellow", 240, 180, 24 }, { "Bottle green", 14, 62, 36 }, { "Khaki", 84, 86, 52 }, { "Midnight blue", 14, 24, 66 },
		{ "Electric blue", 24, 84, 200 }, { "Purple", 82, 26, 116 }, { "Vice pink", 236, 84, 160 }, { "Sand", 186, 160, 116 }, { "Copper", 150, 82, 46 },
	},
	SLOTS = { 0xFDB508CB, 0x96853611 },
	paints = {} :: { [string]: { number } },
}
do
	local s = vise.storage.get("shop") :: any
	if type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" and type(s.z) == "number" and type(s.h) == "number" then
		Shop.at = { x = s.x, y = s.y, z = s.z, h = s.h }
	end
	local p = vise.storage.get("bike_paint") :: any
	if type(p) == "table" then
		for model, two in p do
			if type(two) == "table" and type(two[1]) == "number" and type(two[2]) == "number" then
				Shop.paints[tostring(model)] = { two[1], two[2] }
			end
		end
	end
end

local function place(right: number, ahead: number): (number, number)
	local a = Shop.at
	return a.x + math.cos(a.h) * right - math.sin(a.h) * ahead, a.y + math.sin(a.h) * right + math.cos(a.h) * ahead
end

local function ground(x: number, y: number, z: number, up: number): (number, boolean)
	return WorldNav.resolve_ground_z(x, y, z, z, { request_collision = false, probe_offsets = { up }, fallback_heights = {}, use_approx_fallback = false })
end

function Shop.fits(x: number, y: number, z: number): number?
	local low, high = math.huge, -math.huge
	for _, o in { { 0, 0 }, { 3.6, 3.2 }, { -3.6, 3.2 }, { 3.6, -3.2 }, { -3.6, -3.2 }, { 0, 3.6 }, { 0, -3.6 }, { 3.8, 0 }, { -3.8, 0 } } do
		local gz, exact = ground(x + o[1], y + o[2], z, 6)
		if not exact or math.abs(gz - z) > 2 then
			return nil
		end
		low, high = math.min(low, gz), math.max(high, gz)
	end
	if high - low > 0.22 then
		return nil
	end
	for i = 0, 7 do
		if E.wall(x, y, low + 1, i * math.pi / 4, 5) ~= nil then
			return nil
		end
	end
	local ok, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", x, y, low)
	return if ok and road == true then nil else low
end

function Shop.search()
	local s = SPOTS.garage
	local ok, _, _, pz = WorldNav.player_coords()
	if not ok then
		return
	end
	for _ = 1, 3 do
		local n = Shop.turn
		Shop.turn += 1
		if n >= 14 * 9 then
			Shop.turn, Shop.tries = 0, Shop.tries + 1
			return
		end
		local radius, a = 12 + n // 14 * 5, (n % 14) / 14 * 2 * math.pi
		local x, y = s.x + math.cos(a) * radius, s.y + math.sin(a) * radius
		local z = Shop.fits(x, y, pz - 1)
		if z ~= nil then
			Shop.set(x, y, z, WorldNav.heading_between(x, y, s.x, s.y) + math.pi)
			vise.log(string.format("[FC] atelier : place trouvée, %.1f, %.1f", x, y))
			return
		end
	end
end

function Shop.set(x: number, y: number, z: number, h: number)
	Shop.close()
	Shop.at = { x = x, y = y, z = z, h = h }
	vise.storage.set("shop", Shop.at)
end

function Shop.put_here()
	local ok, x, y, z = WorldNav.player_coords()
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if not ok or not ok_h then
		return
	end
	local cx, cy = x - math.sin(h) * 5, y + math.cos(h) * 5
	local gz = Shop.fits(cx, cy, z - 1)
	if gz == nil then
		say_now("Not here: I need eight meters of flat, clear ground in front of you.", 4)
		return
	end
	Shop.set(cx, cy, gz, h)
	say_now("Mechanic : All right. We're moving the shop here.", 3)
end

local function foot(model: string): number?
	local low, high = buffer.create(16), buffer.create(16)
	local hash = E.model_hash(model)
	if hash == nil or not pcall(call, "MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", hash, low, high) then
		return nil
	end
	local a, b = buffer.readf32(low, 8), buffer.readf32(high, 8)
	return if b - a > 0.05 and b - a < 12 then -a else nil
end

function Shop.settle(e: string, model: string, x: number, y: number, h: number)
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
	pcall(call, "PHYSICS::SET_DISABLE_BREAKING", "h,b->", e, true)
	pcall(call, "PHYSICS::SET_DISABLE_FRAG_DAMAGE", "h,b->", e, true)
	local big = string.find(model, "gazebo", 1, true) ~= nil or string.find(model, "container", 1, true) ~= nil
	local z = if big then Shop.at.z else ground(x, y, Shop.at.z, 1)
	if math.abs(z - Shop.at.z) > 0.6 then
		z = Shop.at.z
	end
	local up = foot(model)
	pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, x, y, z + (up or 0.02), false, false, false, 0)
	pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", e, WorldNav.normalize_heading(h))
	if up == nil and not big then
		pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
	end
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
end

function Shop.sweep()
	for _ = 1, 12 do
		local ok, e = pcall(call, "OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", Shop.at.x, Shop.at.y, Shop.at.z, 16, E.model_hash("prop_am_carport_01a"), 0, false)
		if not ok or type(e) ~= "string" or e == string.rep("\0", 16) then
			return
		end
		Make.delete(e)
	end
end

function Shop.build()
	Shop.sweep()
	Shop.open_ = true
	local a = Shop.at
	for i, p in Shop.SET do
		local x, y = place(p[2], p[3])
		Make.add("shop", "object", p[1], x, y, a.z + 40, 0, function(e: string?)
			if e == nil then
				vise.log("[FC] atelier : objet refusé " .. p[1])
				return
			end
			if not Shop.open_ then
				Make.delete(e)
				return
			end
			table.insert(Shop.props, e)
			Shop.settle(e, p[1], x, y, a.h + p[4])
			if i == 1 then
				vise.log("[FC] atelier monté")
			end
		end)
	end
	local mx, my = place(-1.2, 1.4)
	Make.add("shop", "ped", E.MECHANIC, mx, my, a.z + 1, a.h, function(e: string?)
		if e == nil then
			return
		end
		if not Shop.open_ then
			Make.delete(e)
			return
		end
		Shop.man = e
		pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
		Runs.pose(e, Runs.ANIMS.trier)
	end)
end

function Shop.close()
	Shop.room_close()
	Shop.stop_wash()
	Shop.end_fuel()
	if Shop.typing ~= nil then
		Shop.typing = nil
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", player(), false)
	end
	Make.cancel("shop")
	for _, e in Shop.props do
		Make.delete(e)
	end
	if Shop.man ~= nil then
		Make.delete(Shop.man)
	end
	table.clear(Shop.props)
	Shop.man, Shop.open_, Shop.job = nil, false, nil
end

-- Paint

local function hash_list(bike: string, slot: number): { number }
	local out = {}
	local cell = buffer.create(16)
	if not pcall(call, "VEHICLE::_GET_MOD_ITEMS_IN_SLOT_ON_VEHICLE", "h,u32,buf->", bike, slot, cell) then
		return out
	end
	local at = buffer.readu32(cell, 0) + buffer.readu32(cell, 4) * 4294967296
	if at < 65536 then
		return out
	end
	local head = vise.memory.read(at + 8, 12)
	if head == nil then
		return out
	end
	local n, cap, wide = buffer.readu32(head, 0), buffer.readu32(head, 4), buffer.readu32(head, 8)
	if n == 0 or n > cap or n > 1000 or (wide ~= 4 and wide ~= 8) then
		return out
	end
	local i = 0
	while i < n do
		local k = math.min(256, n - i)
		local b = vise.memory.read(at + 0x28 + i * wide, k * wide)
		if b == nil then
			break
		end
		for j = 0, k - 1 do
			local h = buffer.readu32(b, j * wide)
			if h ~= 0 then
				table.insert(out, h)
			end
		end
		i += k
	end
	return out
end

function Shop.scan_paints(bike: string, slot: number)
	say_now("Mechanic : Two seconds, I'm getting the cans out.", 2.5)
	Shop.scan = { bike = bike, slot = slot, hashes = hash_list(bike, Shop.SLOTS[slot]), at = 0, best = {} }
end

function Shop.scan_tick()
	local s = Shop.scan
	for _ = 1, 40 do
		s.at += 1
		local h = s.hashes[s.at]
		if h == nil then
			Shop.scan = nil
			Shop.show_paints(s)
			return
		end
		local r, g, b = buffer.create(16), buffer.create(16), buffer.create(16)
		local ok, yes = pcall(call, "VEHICLE::_GET_PURCHASABLE_PAINT_RGB", "u32,buf,buf,buf->b", h, r, g, b)
		if ok and yes == true then
			local cr, cg, cb = buffer.readi32(r, 0), buffer.readi32(g, 0), buffer.readi32(b, 0)
			for i, c in Shop.COLORS do
				local d = (cr - c[2]) ^ 2 + (cg - c[3]) ^ 2 + (cb - c[4]) ^ 2
				if s.best[i] == nil or d < s.best[i].d then
					s.best[i] = { d = d, hash = h }
				end
			end
		end
	end
end

function Shop.show_paints(s: any)
	local rows, used = {}, {}
	for i, c in Shop.COLORS do
		local b = s.best[i]
		if b ~= nil and b.d < 9000 and not used[b.hash] then
			used[b.hash] = true
			table.insert(rows, { text = c[1], tag = "$350", run = function()
				Shop.work("peinture", 350, "PAINT THE BIKE", 7, function(bike: string)
					pcall(call, "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", bike, b.hash, false)
					local model = Bikes.current
					if model ~= nil then
						local two = Shop.paints[model] or { 0, 0 }
						two[s.slot] = b.hash
						Shop.paints[model] = two
						vise.storage.set("bike_paint", Shop.paints)
					end
					say_now("Mechanic : " .. c[1] .. ". Don't touch it, it's wet.", 3)
				end)
			end })
		end
	end
	vise.log(string.format("[FC] peintures lues : %d, proposées : %d", #s.hashes, #rows))
	if #rows == 0 then
		say_now("Mechanic : I've got no paint that'll stick to this model.", 3)
		return
	end
	Shop.ui.list(rows, if s.slot == 1 then "THE BODY" else "THE FRAME AND DETAILS", Shop.menu)
end

function Shop.dress(bike: string, model: string)
	Shop.boost(bike, model)
	local two = Shop.paints[model]
	if two == nil then
		return
	end
	for i = 1, 2 do
		if two[i] ~= 0 then
			pcall(call, "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", bike, two[i], false)
		end
	end
end

-- Workshop jobs

function Shop.bike(): string?
	local e = Bikes.entity
	if e ~= nil and E.alive(e) and Shop.at ~= nil and E.dist_to(e, Shop.at.x, Shop.at.y) < 11 then
		return e
	end
	return nil
end

function Shop.work(anim: string, price: number, text: string, secs: number, done: (string) -> ())
	local bike = Shop.bike()
	if bike == nil or Shop.job ~= nil then
		say_now("Mechanic : Get your bike under the carport first.", 3)
		return
	end
	if price > 0 and not Money.take(price) then
		say_now(string.format("Mechanic : That's $%d. I don't do credit.", price), 3)
		return
	end
	local ok, x, y = WorldNav.player_coords()
	local ok_b, bx, by = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
	if ok and ok_b then
		pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", player(), WorldNav.heading_between(x, y, bx, by))
	end
	Runs.pose(player(), Runs.ANIMS[({ peinture = "taguer", moteur = "bricoler", soudure = "souder" })[anim] or "moto"])
	Shop.job = { left = secs, all = secs, text = text, bike = bike, done = done }
end

function Shop.park()
	local bike = Shop.bike()
	if bike == nil then
		return
	end
	local x, y = place(0, -0.7)
	pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", bike, x, y, Shop.at.z + 0.5, false, false, false, 0)
	pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", bike, Shop.at.h)
	pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", bike, true, 0, true)
end

function Shop.menu()
	local bike = Shop.bike()
	local rows = {} :: { any }
	if bike == nil then
		table.insert(rows, { text = "Call my bike", run = function()
			Bikes.bring()
		end, note = "It shows up next to you. Then push it under the carport." })
		Shop.ui.list(rows, "THE WORKSHOP")
		return
	end
	table.insert(rows, { text = "Put the bike under the carport", run = Shop.park, note = "The mechanic rolls it into place." })
	table.insert(rows, { text = "Full repair", tag = "FREE", run = function()
		Shop.work("soudure", 0, "BEAT OUT THE DENTS", 6, function(b: string)
			pcall(call, "VEHICLE::SET_VEHICLE_FIXED", "h->", b)
			say_now("Mechanic : Good as new. Well, good as before.", 3)
		end)
	end, note = "Body, tires, engine." })
	table.insert(rows, { text = "Wash", tag = "$15", run = function()
		if not Money.take(15) then
			say_now("Mechanic : That's $15. No credit here.", 3)
			return
		end
		Shop.start_wash(bike)
	end, note = "The mechanic hands you the pressure washer. Aim at the bike and walk around it." })
	table.insert(rows, { text = "Paint the body", tag = ">", run = function()
		Shop.scan_paints(bike, 1)
	end, note = "$350. The bike keeps its color, even when you call it again." })
	table.insert(rows, { text = "Paint the frame and details", tag = ">", run = function()
		Shop.scan_paints(bike, 2)
	end, note = "$350. Depending on the model: frame, rims or pinstripes." })
	Shop.ui.list(rows, "THE WORKSHOP", Shop.menu)
end

Shop.STEP, Shop.GAIN, Shop.MOST = 300, 0.003, 0.03
Shop.tuned = {} :: { [string]: number }
do
	local kept = vise.storage.get("bike_tune") :: any
	if type(kept) == "table" then
		for model, secs in kept do
			if type(secs) == "number" then
				Shop.tuned[tostring(model)] = math.clamp(secs, 0, 3000)
			end
		end
	end
end

function Shop.gain(model: string): number
	return math.min(Shop.MOST, (Shop.tuned[model] or 0) / Shop.STEP * Shop.GAIN)
end

function Shop.boost(bike: string, model: string)
	local k = Shop.gain(model)
	if k <= 0 then
		return
	end
	for _, field in { 0x69D41173, 0x8BF3CD78 } do
		pcall(call, "VISE::_SET_VEHICLE_HANDLING_F32", "h,u32,f32->b", bike, field, 1 + k)
	end
end

function Shop.model_of(bike: string): string?
	local ok, model = pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", bike)
	if ok and type(model) == "string" then
		for _, b in Bikes.list do
			if string.upper(vise.mm3_64(b.model)) == string.upper(model) then
				return b.model
			end
		end
	end
	return nil
end

local function level(bike: string, name: string): number
	local ok, v = pcall(call, name, "h->f32", bike)
	return if ok and type(v) == "number" then math.clamp(v, 0, 1) else 1
end

function Shop.state(bike: string): number
	return math.min(level(bike, "VEHICLE::GET_VEHICLE_ENGINE_HEALTH"), level(bike, "VEHICLE::GET_VEHICLE_BODY_HEALTH"))
end

Shop.bench = nil :: any
Shop.fixing = {} :: { [string]: { real: number, state: number } }

function Shop.tinker(dt: number, bike: string?, running: boolean)
	local b = Shop.bench
	if bike == nil then
		if b ~= nil then
			Shop.bench = nil
			if b.model ~= nil then
				vise.storage.set("bike_tune", Shop.tuned)
				Shop.boost(b.bike, b.model)
			end
			vise.log(string.format("[FC] bricolage : état %d %%, réglage +%.3f %%", b.state * 100, if b.model ~= nil then Shop.gain(b.model) * 100 else 0))
		end
		return
	end
	if b == nil or b.bike ~= bike then
		b = { bike = bike, model = Shop.model_of(bike), saved = 0, fixed = false, state = Shop.state(bike), dirt = level(bike, "VEHICLE::GET_VEHICLE_DIRT_LEVEL") }
		local real, kept = b.state, Shop.fixing[bike]
		if kept ~= nil and real >= kept.real - 0.01 then
			b.state = math.max(real, kept.state)
		end
		b.real = real
		b.fixed = b.state >= 0.995
		b.tank = Shop.tank(bike)
		Shop.bench = b
	end
	b.running = running
	if running then
		return
	end
	if not b.fixed then
		b.state = math.min(1, b.state + dt / 300)
		Shop.fixing[bike] = { real = b.real, state = b.state }
		if b.state >= 1 then
			b.fixed = true
			Shop.fixing[bike] = nil
			pcall(call, "VEHICLE::SET_VEHICLE_FIXED", "h->", bike)
			say_now("You : There. Good as new.", 3)
		end
	end
	if b.model ~= nil then
		local before = Shop.tuned[b.model] or 0
		local after = math.min(Shop.MOST / Shop.GAIN * Shop.STEP, before + dt)
		Shop.tuned[b.model] = after
		if before // Shop.STEP ~= after // Shop.STEP then
			Shop.boost(bike, b.model)
			E.noise("fc/marteau.wav", 0.5)
			say_now(string.format("Engine tuned: +%.1f%% power in total.", Shop.gain(b.model) * 100), 4)
		end
		b.saved += dt
		if b.saved > 15 then
			b.saved = 0
			vise.storage.set("bike_tune", Shop.tuned)
		end
	end
end

Shop.wash = nil :: any
Shop.LANCE = "ambient@scenarios@prop@pressurewasher@wall@male_a@average@base"

function Shop.start_wash(bike: string)
	if Shop.wash ~= nil or not E.alive(bike) then
		return
	end
	local dirt = level(bike, "VEHICLE::GET_VEHICLE_DIRT_LEVEL")
	local w = { bike = bike, dirt = dirt, from = dirt, t = 0, jet = {} :: { number }, on = false, set = 0, far = 0 } :: any
	Shop.wash = w
	pcall(function()
		vise.anim.request_dict(Shop.LANCE)
	end)
	local me = player()
	local _, x, y, z = WorldNav.player_coords()
	local ok, bx, by = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", bike)
	if ok and ok_h then
		local rx, ry = math.cos(h), math.sin(h)
		local side = if (x - bx) * rx + (y - by) * ry >= 0 then 1 else -1
		local sx, sy = bx + rx * side * 2.5, by + ry * side * 2.5
		local gz, exact = ground(sx, sy, z - 1, 1.2)
		if exact and math.abs(gz - (z - 1)) < 0.6 and Runs.wall(x, y, z, math.atan2(sy - y, sx - x), WorldNav.dist2d(x, y, sx, sy) + 0.3) == nil then
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", me, sx, sy, gz + 1, false, false, false, 0)
			x, y = sx, sy
		end
		pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", me, WorldNav.heading_between(x, y, bx, by))
		local mx, my = bx + rx * side * 3.3 - ry * 1.3, by + ry * side * 3.3 + rx * 1.3
		Make.add("rince", "object", "prop_am_pressurewasher_industrial_01a", mx, my, z - 1, h, function(e: string?)
			if e == nil then
				return
			end
			if Shop.wash ~= w then
				Make.delete(e)
				return
			end
			w.machine = e
			pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
			pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
		end)
	end
	Make.add("rince", "object", "prop_am_ped_pressurewasher_wand_anim_01a", x, y, z + 1, 0, function(e: string?)
		if e == nil then
			return
		end
		if Shop.wash ~= w then
			Make.delete(e)
			return
		end
		w.wand = e
		local ok_b, bone = pcall(call, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", me, vise.joaat("PH_R_HAND"))
		if not ok_b or type(bone) ~= "number" or bone < 0 then
			ok_b, bone = pcall(call, "PED::GET_PED_BONE_INDEX", "h,i32->i32", me, 28422)
		end
		pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
		pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", e, me, if ok_b and type(bone) == "number" then bone else -1, 0, 0, 0, 0, 0, 0, false, false, false, false, 2)
	end)
	say_now(if dirt < 0.02 then "It's already clean. A quick rinse won't hurt." else "Aim at the bike and it washes by itself. You can walk around it.", 4)
end

function Shop.spray(on: boolean)
	local w = Shop.wash
	if w == nil or w.on == on then
		return
	end
	w.on = on
	pcall(function()
		if on then
			vise.anim.play(player(), Shop.LANCE, "base", { loop = true, upper_body = true, secondary = true, blend_in = 0.25, blend_out = 0.25, timeout = 5 })
		else
			vise.anim.stop(player(), Shop.LANCE, "base", 4)
		end
	end)
	if not on then
		table.clear(w.jet)
		if w.sound ~= nil then
			pcall(vise.audio.stop, w.sound)
			w.sound = nil
		end
	end
end

function Shop.stop_wash()
	local w = Shop.wash
	if w == nil then
		return
	end
	Shop.spray(false)
	Shop.wash = nil
	Make.cancel("rince")
	for _, e in { w.wand or "", w.machine or "" } do
		if e ~= "" then
			Make.delete(e)
		end
	end
end

function Shop.wash_tick(dt: number)
	local w = Shop.wash
	if w == nil then
		return
	end
	local ok, x, y, z = WorldNav.player_coords()
	local ok_b, bx, by, bz = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", w.bike, true)
	if not ok or not ok_b or E.fighting() or not E.alive(w.bike) or not Runs.on_foot() or not E.alive(player()) then
		Shop.stop_wash()
		return
	end
	local d = WorldNav.dist2d(x, y, bx, by)
	w.far = if d > 9 then w.far + dt else 0
	if w.far > 2 then
		Shop.stop_wash()
		return
	end
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	local toward = WorldNav.heading_between(x, y, bx, by)
	local off = if ok_h and type(h) == "number" then math.abs(WorldNav.angle_delta(h, toward)) else 0
	Shop.spray(d < 5 and off < 0.9)
	if not w.on then
		return
	end
	w.t += dt
	w.dirt = math.max(0, w.dirt - dt / 20)
	w.set += dt
	if w.set > 0.2 then
		w.set = 0
		pcall(call, "VEHICLE::SET_VEHICLE_DIRT_LEVEL", "h,f32->", w.bike, w.dirt)
	end
	table.clear(w.jet)
	local fx, fy = -math.sin(toward), math.cos(toward)
	local sx, sy = E.project(x + fx * 1.1 + fy * 0.15, y + fy * 1.1 - fx * 0.15, z - 0.05)
	local ok_v, face = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", w.bike)
	if sx ~= nil and sy ~= nil and ok_v then
		table.insert(w.jet, sx)
		table.insert(w.jet, sy)
		local sweep = math.sin(w.t * 1.3) * 0.75
		for _ = 1, 14 do
			local a, up = sweep + (math.random() - 0.5) * 0.5, (math.random() - 0.5) * 0.7
			local ex, ey = E.project(bx - math.sin(face) * a, by + math.cos(face) * a, bz + 0.1 + up)
			if ex ~= nil and ey ~= nil then
				table.insert(w.jet, ex)
				table.insert(w.jet, ey)
			end
		end
	end
	pcall(function()
		vise.audio.listener(x, y, z, if type(h) == "number" then h else 0)
		if w.sound == nil or not vise.audio.playing(w.sound) then
			w.sound = vise.audio.play_at("fc/jet.wav", bx, by, bz, { volume = 0.5, near = 5, far = 30 })
		end
	end)
	if w.dirt <= 0 and w.t > 4 then
		pcall(call, "VEHICLE::SET_VEHICLE_DIRT_LEVEL", "h,f32->", w.bike, 0)
		Shop.stop_wash()
		say_now("You : There. You can finally see the paint.", 3)
	end
end

function Shop.tank(bike: string): number?
	local cap, left = buffer.create(16), buffer.create(16)
	if not pcall(call, "VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL", "h,buf,buf->", bike, cap, left) then
		return nil
	end
	local all = buffer.readf32(cap, 0)
	return if all > 0 then math.clamp(buffer.readf32(left, 0) / all, 0, 1) else nil
end

Shop.fuel = nil :: any
Shop.FUEL_PRICE, Shop.CAN = 55, "prop_am_jerrycan_01a"

function Shop.call_fuel()
	local bike = Bikes.entity
	if Shop.fuel ~= nil then
		say_now("Biker : I'm coming, I'm coming. I don't have wings.", 3)
		return
	end
	local ok, x, y, z = WorldNav.player_coords()
	if bike == nil or not ok or not E.alive(bike) or E.dist_to(bike, x, y) > 25 then
		say_now("Stay next to your bike to call him.", 3)
		return
	end
	if E.step() == "job" or E.raid_on() ~= nil or E.fighting() then
		say_now("Biker : Not now, @N!", 3)
		return
	end
	local level_ = Shop.tank(bike)
	if level_ ~= nil and level_ > 0.97 then
		say_now("The tank is already full.", 3)
		return
	end
	local n = Runs.road_around(x, y, z, 70, 130)
	if n == nil then
		say_now("Biker : I can't find you. Get closer to a road.", 4)
		return
	end
	local f = { bike = bike, phase = "coming", t = 0, order = 0, done = 0 } :: any
	Shop.fuel = f
	say_now("You : I'm out of gas. Got a jerrycan?", 3)
	say("Biker : Stay put, @N. I'm on my way. And you're paying for the gas.", 4)
	Make.add("fuel", "vehicle", "zombieb", n.x, n.y, n.z + 0.5, n.h, function(v: string?)
		if v == nil or Shop.fuel ~= f then
			if v ~= nil then
				Make.delete(v)
			elseif Shop.fuel == f then
				Shop.end_fuel()
			end
			return
		end
		f.ride = v
		pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
		Make.add("fuel", "ped", E.MODELS.member, n.x + 1.5, n.y, n.z + 1, 0, function(p: string?)
			if p == nil or Shop.fuel ~= f then
				if p ~= nil then
					Make.delete(p)
				elseif Shop.fuel == f then
					Shop.end_fuel()
				end
				return
			end
			f.man = p
			if E.gang_group() ~= 0 then
				pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", p, E.gang_group())
			end
			pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", p, v, -1)
			pcall(call, "VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", v, true, true, false)
			E.Talk.cast["Biker"] = p
		end)
	end)
end

function Shop.end_fuel()
	local f = Shop.fuel
	if f == nil then
		return
	end
	Shop.fuel = nil
	Runs.bar = nil
	Make.cancel("fuel")
	if f.can ~= nil then
		Runs.Hand.drop(f.can)
		Make.delete(f.can)
	end
	if f.pouring then
		Runs.unpose(player())
	end
	if f.man ~= nil and E.alive(f.man) then
		if f.ride ~= nil and E.alive(f.ride) then
			pcall(call, "TASK::CLEAR_PED_TASKS", "h->", f.man)
			pcall(call, "TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", f.man, f.ride, 16, 0x104087, false)
		end
		Make.let_go(f.man)
	end
	if f.ride ~= nil then
		Make.let_go(f.ride)
	end
end

local function hold_can(f: any, ped: string)
	local _, x, y, z = WorldNav.player_coords()
	if f.can ~= nil then
		Runs.Hand.drop(f.can)
		Runs.Hand.take(f.can, ped, "R")
		return
	end
	Make.add("fuel", "object", Shop.CAN, x, y, z - 3, 0, function(e: string?)
		if e == nil then
			return
		end
		if Shop.fuel ~= f then
			Make.delete(e)
			return
		end
		f.can = e
		Runs.Hand.take(e, if f.paid then player() else ped, "R")
	end)
end

function Shop.fuel_tick(dt: number)
	local f = Shop.fuel
	if f == nil then
		return
	end
	f.t += dt
	f.order -= dt
	local ok, x, y, z = WorldNav.player_coords()
	if not ok or E.fighting() or not E.alive(player()) or not E.alive(f.bike) or E.dist_to(f.bike, x, y) > 90 or f.t > 240 then
		Shop.end_fuel()
		return
	end
	if f.man == nil then
		return
	end
	if not E.alive(f.man) then
		Shop.end_fuel()
		return
	end
	local d = E.dist_to(f.man, x, y)
	if f.phase == "coming" then
		if d < 16 then
			f.phase, f.order = "walk", 0
			pcall(call, "TASK::TASK_LEAVE_ANY_VEHICLE", "h,i32,i32->", f.man, 0, 0)
			hold_can(f, f.man)
		elseif f.order <= 0 then
			f.order = 4
			pcall(call, "TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", f.man, f.ride, x, y, z, 18, 0, 0, 0x104087, 7, -1)
			if f.t > 50 and not f.moved then
				f.moved = true
				local nx, ny, nz = Make.around(22, f.t)
				pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", f.ride, nx, ny, nz + 0.6, false, false, false, 0)
			elseif f.t > 70 then
				f.phase, f.order = "walk", 0
				pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", f.man, false, false)
				hold_can(f, f.man)
			end
		end
	elseif f.phase == "walk" then
		if d < 2.2 then
			f.phase = "give"
			pcall(call, "TASK::CLEAR_PED_TASKS", "h->", f.man)
			pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", f.man, player(), 1500)
			say_now("Biker : Home delivery. That's 55 bucks, and that's the family rate.", 4)
		elseif f.order <= 0 and E.vehicle_of(f.man) == nil then
			f.order = 2
			pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", f.man, x, y, z, 1.6, E.NO_ONE, false, 0, -1)
		end
	elseif f.phase == "give" then
		if d > 4 then
			f.phase, f.order = "walk", 0
		end
	elseif f.phase == "pour" then
		f.done += dt
		local part = math.min(1, f.done / 9)
		Runs.bar = { part = f.from + (1 - f.from) * part, text = "FILL UP" }
		pcall(call, "VEHICLE::_SET_PETROL_LEVEL_FRACTION", "h,f32->", f.bike, f.from + (1 - f.from) * part)
		if part >= 1 then
			Shop.end_fuel()
			say_now("Biker : Full to the brim. Ride slow, @N. Nah, just kidding.", 4)
		end
	end
end

function Shop.fuel_target(px: number, py: number): any
	local f = Shop.fuel
	if f == nil then
		return nil
	end
	local _, _, _, z = WorldNav.player_coords()
	if f.phase == "give" and E.dist_to(f.man, px, py) < 3 then
		return { key = "jerrican", text = string.format("TAKE THE JERRYCAN ($%d)", Shop.FUEL_PRICE), entity = f.man, x = 0, y = 0, z = 0, run = function()
			if not Money.take(Shop.FUEL_PRICE) then
				say_now("Biker : You don't have 55 bucks? Seriously? Push it, then.", 4)
				Shop.end_fuel()
				return
			end
			f.paid, f.phase = true, "carry"
			Runs.Hand.give(f.man)
			hold_can(f, player())
			say_now("Pour it into your bike.", 3)
		end }
	elseif f.phase == "carry" and E.dist_to(f.bike, px, py) < 2.6 then
		return { key = "plein", text = "FILL UP", entity = nil, x = px, y = py, z = z + 0.4, run = function()
			f.phase, f.from, f.pouring = "pour", Shop.tank(f.bike) or 0, true
			local ok_b, bx, by = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", f.bike, true)
			if ok_b then
				pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", player(), WorldNav.heading_between(px, py, bx, by))
			end
			Runs.pose(player(), Runs.ANIMS.moto)
		end }
	end
	return nil
end

E.Talk.hud(function()
	local b, w = Shop.bench, Shop.wash
	if b == nil and w == nil then
		return
	end
	local ui = vise.ui
	local sw, sh = ui.viewport_size()
	local s = sh * 0.021
	local rows = {} :: { any }
	if w ~= nil then
		rows[1] = { "Cleanliness", 1 - w.dirt, string.format("%d %%", (1 - w.dirt) * 100), if w.on then "The dirt's coming off." else "Turn towards the bike.", 0.35, 0.72, 0.95 }
	else
		rows[1] = { "Bike condition", b.state, string.format("%.1f%%", b.state * 100), if b.fixed then "Nothing to repair." elseif b.real <= 0.01 and b.state < 0.02 then "She's dead. This will take a while." elseif b.running then "Turn off the engine to repair." else "Repair: 10% every 30 seconds.", if b.state < 0.35 then 0.9 else 0.45, if b.state < 0.35 then 0.3 else 0.82, 0.3 }
		if b.model ~= nil then
			local secs = Shop.tuned[b.model] or 0
			local full = Shop.gain(b.model) >= Shop.MOST
			local left = math.ceil(Shop.STEP - secs % Shop.STEP)
			rows[2] = { "Engine tuning", if full then 1 else secs % Shop.STEP / Shop.STEP, string.format("+%.2f%%", Shop.gain(b.model) * 100),
				if full then "Fully tuned." elseif b.running then "Turn off the engine to tune." else string.format("Next step in %d:%02d. Speed and power: +0.3%% per step.", left // 60, left % 60), 0.95, 0.72, 0.13 }
		end
		local tank = b.tank
		if tank ~= nil then
			rows[#rows + 1] = { "Gas", tank, string.format("%d %%", tank * 100), "Running dry? My bikes menu: call a brother.", 0.95, 0.5, 0.2 }
		end
		rows[#rows + 1] = { "Cleanliness", 1 - b.dirt, string.format("%d %%", (1 - b.dirt) * 100), "L: pressure wash.", 0.35, 0.72, 0.95 }
	end
	local wide, tall = sh * 0.56, s * (1.2 + #rows * 3)
	local x, y = (sw - wide) / 2, sh * 0.81 - tall
	ui.draw_rect(x, y, wide, tall, 0.03, 0.03, 0.04, 0.82, sh * 0.008)
	ui.draw_rect(x, y, wide, sh * 0.003, 0.95, 0.72, 0.13, 1)
	for i, g in rows do
		local top = y + s * (0.7 + (i - 1) * 3)
		ui.draw_text_px(x + s, top, g[1], s * 0.95, 1, 1, 1, 1, 2, 0)
		ui.draw_text_px(x + wide - s, top, g[3], s * 0.95, 1, 1, 1, 1, 2, 2)
		ui.draw_rect(x + s, top + s * 1.15, wide - s * 2, s * 0.42, 0.2, 0.2, 0.22, 1, s * 0.2)
		if g[2] > 0.005 then
			ui.draw_rect(x + s, top + s * 1.15, math.max(s * 0.42, (wide - s * 2) * math.clamp(g[2], 0, 1)), s * 0.42, g[5], g[6], g[7], 1, s * 0.2)
		end
		ui.draw_text_px(x + s, top + s * 1.72, g[4], s * 0.72, 0.72, 0.7, 0.64, 1, 1, 0)
	end
	local j = if w ~= nil then w.jet else {}
	for i = 3, #j - 1, 2 do
		ui.draw_line(j[1] * sw, j[2] * sh, j[i] * sw, j[i + 1] * sh, 0.88, 0.95, 1, 0.34, sh * 0.0022)
		ui.draw_rect(j[i] * sw - sh * 0.006, j[i + 1] * sh - sh * 0.004, sh * 0.012, sh * 0.008, 0.95, 0.98, 1, 0.3, sh * 0.004)
	end
end)

Shop.green = vise.storage.get("green") ~= false
Shop.lit, Shop.lit_wait = {} :: { [string]: boolean }, 0.0
Shop.grips = {} :: { [string]: number }
function Shop.paint_green(ped: string, on: boolean)
	if on then
		local ok, grip = pcall(call, "PLAYER::_REGISTER_ENTITY_INTERACTIVE_FOCUS", "h->u32", ped)
		if ok and type(grip) == "number" and grip ~= 0 then
			Shop.grips[ped] = grip
		end
	elseif Shop.grips[ped] ~= nil then
		local cell = buffer.create(16)
		buffer.writeu32(cell, 0, Shop.grips[ped])
		pcall(call, "PLAYER::_UNLINK_INTERACTIVE_FOCUS", "buf->", cell)
		Shop.grips[ped] = nil
	end
	pcall(call, "GRAPHICS::_SET_HIGHLIGHT_FOR_ENTITY", "h,b,v3->", ped, on, 0.08, 0.95, 0.2)
end

function Shop.focus_off()
	for ped in Shop.lit do
		Shop.paint_green(ped, false)
	end
	table.clear(Shop.lit)
end

function Shop.focus_tick(dt: number)
	local ok, pace = pcall(call, "MISC::_GET_SCRIPT_TIME_SCALE", "->f32")
	local slow = ok and type(pace) == "number" and pace > 0 and pace < 0.9
	local ok_a, aims = pcall(call, "PLAYER::IS_PLAYER_FREE_AIMING", "i32->b", 0)
	slow = slow or ok_a and aims == true
	if not slow or not Shop.green or not E.member() then
		if next(Shop.lit) ~= nil then
			Shop.focus_off()
		end
		Shop.lit_wait = 1
		return
	end
	Shop.lit_wait += dt
	if Shop.lit_wait < 0.3 then
		return
	end
	Shop.lit_wait = 0
	local _, x, y = WorldNav.player_coords()
	local function light(ped: string)
		if not Shop.lit[ped] and E.alive(ped) and E.dist_to(ped, x, y) < 90 then
			Shop.lit[ped] = true
			Shop.paint_green(ped, true)
		end
	end
	for ped in E.allies do
		light(ped)
	end
	if Shop.man ~= nil then
		light(Shop.man)
	end
end

local function switch(on: boolean): string
	return if on then "YES" else "NO"
end

local function page(rows: { any }, title: string, back: () -> ())
	Shop.main.Ui.list(rows, title)
	Shop.main.Ui.root = back
end

-- Crash pad

local ROOM = {
	bed = { model = "prop_am_bed_fold_01a", name = "My camp bed", price = 250, near = 1.9 },
	soda = { model = "prop_am_vending_soda_01a", name = "Drinks machine", price = 800, near = 1.5 },
	snack = { model = "prop_am_vending_snacks_01a", name = "Snack machine", price = 800, near = 1.5 },
}
local SLEEP, DRINK, SNACK, EAT = 0x382DEFF5, 0x3D027FC2, 0x508AB9DC, 0xA399EA23
local Room: any = { at = {} :: { [string]: any }, own = {} :: { [string]: boolean }, up = {} :: { [string]: string }, look = 0.0, doing = nil :: any, making = {} :: { [string]: boolean }, boost = 0.0, place = nil :: string? }
do
	local kept = vise.storage.get("room") :: any
	if type(kept) == "table" and type(kept.at) == "table" and type(kept.own) == "table" then
		for key, p in kept.at do
			if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" and type(p.z) == "number" and type(p.h) == "number" then
				Room.at[key] = p
			end
		end
		for key, yes in kept.own do
			Room.own[key] = yes == true
		end
	end
end
Shop.room = Room

local function keep_room()
	vise.storage.set("room", { at = Room.at, own = Room.own })
end

function Shop.room_close()
	Make.cancel("room")
	for key, e in Room.up do
		Make.delete(e)
		Room.up[key] = nil
	end
	Room.making = {}
	local me = player()
	if Room.doing ~= nil then
		Room.doing = nil
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", me, false)
		Runs.unpose(me)
	end
	if Room.boost > 0 then
		Room.boost = 0
		pcall(call, "PLAYER::_SET_PLAYER_STAMINA_BOOST_ACTIVE", "h,b,b->", me, false, false)
		pcall(call, "PLAYER::_SET_PLAYER_SPECIAL_ABILITY_BOOST_ACTIVE", "h,b,b->", me, false, false)
	end
end

local function room_drop(key: string)
	local e = Room.up[key]
	if e ~= nil then
		Room.up[key] = nil
		Make.delete(e)
	end
end

local function room_build(key: string, p: any)
	local kind = string.match(key, "^(%a+)") or ""
	local o = ROOM[kind]
	if o == nil or Room.making[key] then
		return
	end
	Room.making[key] = true
	Make.add("room", "object", o.model, p.x, p.y, p.z + 30, 0, function(e: string?)
		Room.making[key] = nil
		if e == nil then
			vise.log("[FC] piaule : objet refusé " .. o.model)
			return
		end
		if Room.at[key] ~= p then
			Make.delete(e)
			return
		end
		Room.up[key] = e
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
		pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, p.x, p.y, p.z + (foot(o.model) or 0), false, false, false, 0)
		pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", e, WorldNav.normalize_heading(p.h + (if p.turn and kind ~= "bed" then math.pi else 0)))
		vise.log("[FC] piaule : posé " .. kind)
	end)
end

local function room_put(kind: string)
	local place = Shop.main.Gang.place()
	local ok, x, y, z = WorldNav.player_coords()
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if place == nil or not ok or not ok_h or E.vehicle_of(player()) ~= nil then
		say_now("Walk into a club spot, right where you want it.", 4)
		return
	end
	local far = if kind == "bed" then 1.25 else 1.15
	local ox, oy = x - math.sin(h) * far, y + math.cos(h) * far
	local gz, exact = ground(ox, oy, z - 1, 1.2)
	if not exact or math.abs(gz - (z - 1)) > 0.5 then
		gz = z - 1
	end
	if E.wall(x, y, z, h + math.pi / 2, if kind == "bed" then 1.5 else 1.3) ~= nil then
		say_now("Too close to the wall. Take a step back.", 3)
		return
	end
	local o = ROOM[kind]
	if not Room.own[kind] then
		if not Money.take(o.price) then
			say_now(string.format("You need $%d.", o.price), 3)
			return
		end
		Room.own[kind] = true
	end
	local key = kind .. "_" .. place
	room_drop(key)
	Room.at[key] = { x = ox, y = oy, z = gz, h = if kind == "bed" then h + math.pi / 2 else h, place = place, turn = false }
	keep_room()
	room_build(key, Room.at[key])
	say_now(if kind == "bed" then "Biker : Don't snore too loud, @N." else "Biker : Finally, something useful around here.", 3)
end

function Shop.room_page()
	local rows = {} :: { any }
	local place = Shop.main.Gang.place()
	for _, kind in { "bed", "soda", "snack" } do
		local o = ROOM[kind]
		local here = place ~= nil and Room.at[kind .. "_" .. place] ~= nil
		table.insert(rows, { text = (if here then "Move: " else "Set up: ") .. o.name, tag = if Room.own[kind] then (if place ~= nil then "HERE" else "NOT HERE") else "$" .. o.price, run = function()
			room_put(kind)
		end, note = "Face the spot, one step away: it lands right in front of you. Buy it once, then you can put one in every clubhouse." })
		if here then
			table.insert(rows, { text = "Put away: " .. o.name, run = function()
				local key = kind .. "_" .. place
				room_drop(key)
				Room.at[key] = nil
				keep_room()
				Shop.room_page()
			end })
			table.insert(rows, { text = if kind == "bed" then "Sleep the other way round" else "Turn around: " .. o.name, run = function()
				local key = kind .. "_" .. place
				local p = Room.at[key]
				p.turn = not p.turn
				keep_room()
				room_drop(key)
				Shop.room_page()
			end, note = if kind == "bed" then "If your character sleeps with his head at the foot of the bed." else "If the machine shows you its back." })
		end
	end
	page(rows, "MY CRASH PAD", Shop.setup)
end

local function refill(life: number, energy: number, focus: number)
	local me = player()
	if life > 0 then
		local ok, now = pcall(call, "ENTITY::GET_ENTITY_HEALTH", "h->i32", me)
		local ok_m, most = pcall(call, "ENTITY::GET_ENTITY_MAX_HEALTH", "h,b->i32", me, false)
		if ok and ok_m and type(now) == "number" and type(most) == "number" and now > 0 then
			pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", me, math.min(most, math.floor(now + most * life)), E.NO_ONE, false, false)
		end
	end
	if energy > 0 then
		pcall(call, "PED::_RESTORE_PED_STAMINA", "h,f32->", me, energy)
	end
	if focus > 0 then
		local ok, on = pcall(call, "PLAYER::IS_SPECIAL_ABILITY_ENABLED", "h,i32->b", me, 0)
		if ok and on == true then
			pcall(call, "PLAYER::_CHANGE_PED_SPECIAL_ABILITY_METER", "h,i32,f32,b,b->", me, 0, focus * 100, true, false)
		end
	end
end

local function boost(secs: number)
	Room.boost = math.max(Room.boost, secs)
	pcall(call, "PLAYER::_SET_PLAYER_STAMINA_BOOST_ACTIVE", "h,b,b->", player(), true, false)
	pcall(call, "PLAYER::_SET_PLAYER_SPECIAL_ABILITY_BOOST_ACTIVE", "h,b,b->", player(), true, false)
end

local function clock_now(): (number, number)
	local ok, h = pcall(call, "CLOCK::GET_CLOCK_HOURS", "->i32")
	local ok_m, m = pcall(call, "CLOCK::GET_CLOCK_MINUTES", "->i32")
	return if ok and type(h) == "number" then h else 12, if ok_m and type(m) == "number" then m else 0
end

local function sleep(p: any, minutes: number)
	local me = player()
	local size = Runs.measure(E.model_hash(ROOM.bed.model))
	local top = if size ~= nil and size.high < 0.75 then size.high - 0.04 else 0.45
	local h = p.h + (if size ~= nil and size.long > size.wide then math.pi / 2 else 0) + (if p.turn then math.pi else 0)
	local _, x, y, z = WorldNav.player_coords()
	Room.doing = { kind = "sleep", t = 0.0, minutes = minutes, back = { x = x, y = y, z = z }, dark = 0.0, done = false }
	pcall(call, "TASK::TASK_START_SCENARIO_AT_POSITION", "h,u32,v3,f32,i32,b,b,i32,f32,b->", me, SLEEP, p.x, p.y, p.z + top, WorldNav.normalize_heading(h), -1, true, true, 0, 0, false)
	vise.log(string.format("[FC] piaule : dodo, %d minutes", minutes))
end

local function sleep_page(p: any)
	local h, m = clock_now()
	local rows = {} :: { any }
	for _, o in { { "Until morning", 7 }, { "Until noon", 12 }, { "Until evening", 19 }, { "Until midnight", 0 } } do
		local left = (o[2] * 60 - h * 60 - m) % 1440
		if left > 30 then
			table.insert(rows, { text = o[1], tag = string.format("%d:00", o[2]), run = function()
				sleep(p, left)
			end, note = string.format("%d h %02d of sleep. Health, stamina and focus back to full.", left // 60, left % 60) })
		end
	end
	table.insert(rows, { text = "A nap", tag = "2 h", run = function()
		sleep(p, 120)
	end, note = "Two hours. You get half of it back." })
	page(rows, string.format("SLEEP: IT'S %d:%02d", h, m))
end

local function serve(key: string, p: any, kind: string)
	local price = if kind == "soda" then 4 else 6
	if not Money.take(price) then
		say_now("You can't even pay the machine.", 3)
		return
	end
	local me = player()
	local _, x, y = WorldNav.player_coords()
	pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", me, WorldNav.heading_between(x, y, p.x, p.y))
	Runs.pose(me, if kind == "soda" then DRINK else SNACK)
	Room.doing = { kind = kind, t = 0.0, done = false }
	vise.log("[FC] piaule : machine " .. kind)
end

function Shop.room_target(px: number, py: number): any
	if Room.doing ~= nil or E.step() ~= "idle" or not E.member() or not Runs.on_foot() then
		return nil
	end
	local best, best_d, key_of = nil :: any, math.huge, ""
	for key in Room.up do
		local p = Room.at[key]
		local kind = string.match(key, "^(%a+)") or ""
		if p ~= nil and ROOM[kind] ~= nil then
			local d = WorldNav.dist2d(px, py, p.x, p.y)
			if d < ROOM[kind].near and d < best_d then
				best, best_d, key_of = p, d, key
			end
		end
	end
	if best == nil then
		return nil
	end
	local kind = string.match(key_of, "^(%a+)") or ""
	return { key = key_of, text = if kind == "bed" then "SLEEP" elseif kind == "soda" then "ENERGY DRINK ($4)" else "SOMETHING TO EAT ($6)", entity = nil, x = best.x, y = best.y, z = best.z + 1, run = function()
		if kind == "bed" then
			sleep_page(best)
		else
			serve(key_of, best, kind)
		end
	end }
end

local function room_doing(dt: number)
	local d = Room.doing
	local me = player()
	d.t += dt
	local function stop()
		Room.doing = nil
		Runs.unpose(me)
	end
	if not E.alive(me) or E.fighting() then
		stop()
		return
	end
	if d.kind == "sleep" then
		if d.t < 5 then
			d.dark = 0
		elseif d.t < 7 then
			d.dark = (d.t - 5) / 2
		elseif d.t < 9 then
			d.dark = 1
			if not d.done then
				d.done = true
				pcall(call, "CLOCK::ADD_TO_CLOCK_TIME", "i32,i32,i32->", d.minutes // 60, d.minutes % 60, 0)
				local full = d.minutes >= 240
				refill(if full then 1 else 0.5, if full then 1 else 0.5, if full then 1 else 0.5)
				if full then
					boost(600)
				end
				Shop.main.Ui.save.run()
			end
		elseif d.t < 11 then
			d.dark = 1 - (d.t - 9) / 2
		elseif d.t < 12.5 then
			d.dark = 0
			if not d.up then
				d.up = true
				pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", me, false, false)
				pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", me, d.back.x, d.back.y, d.back.z, false, false, false, 0)
				Runs.pose(me, 0x65591ABB)
			end
		elseif d.t > 17 then
			stop()
			say_now(({ "You : I dreamed I was honest. What a nightmare.", "You : My back. My poor back.", "You : Who touched my boots?" })[math.random(1, 3)], 3)
		end
	elseif d.kind == "soda" then
		if d.t > 7 then
			refill(0.05, 1, 0.35)
			boost(180)
			stop()
			say_now(({ "You : It burns. That's a good sign.", "You : I can hear my hair growing." })[math.random(1, 2)], 3)
		end
	elseif d.t > 7 and not d.done then
		d.done = true
		Runs.unpose(me)
		Runs.pose(me, EAT)
	elseif d.t > 14 then
		refill(0.45, 0.35, 0)
		stop()
		say_now(({ "You : Expired in March. Delicious.", "You : Sticks to your ribs. Mostly sticks to your teeth." })[math.random(1, 2)], 3)
	end
end

function Shop.room_tick(dt: number)
	if Room.boost > 0 then
		Room.boost -= dt
		if Room.boost <= 0 then
			Room.boost = 0
			pcall(call, "PLAYER::_SET_PLAYER_STAMINA_BOOST_ACTIVE", "h,b,b->", player(), false, false)
			pcall(call, "PLAYER::_SET_PLAYER_SPECIAL_ABILITY_BOOST_ACTIVE", "h,b,b->", player(), false, false)
		end
	end
	if Room.doing ~= nil then
		room_doing(dt)
	end
	Room.look += dt
	if Room.look < 1 then
		return
	end
	Room.look = 0
	local ok, x, y = WorldNav.player_coords()
	if not ok or not E.member() then
		return
	end
	for key, p in Room.at do
		local d = WorldNav.dist2d(x, y, p.x, p.y)
		if d < 60 and Room.up[key] == nil then
			room_build(key, p)
		elseif d > 95 then
			room_drop(key)
		end
	end
end

E.Talk.hud(function()
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local u = h / 100
	local d = Room.doing
	if d ~= nil and d.kind == "sleep" and d.dark > 0 then
		ui.draw_rect(0, 0, w, h, 0, 0, 0, math.clamp(d.dark, 0, 1))
		if d.dark >= 1 then
			local hh, mm = clock_now()
			ui.draw_text_px(w / 2, h * 0.47, string.format("%d:%02d", hh, mm), 6 * u, 0.95, 0.72, 0.13, 1, 2, 1)
		end
	elseif Room.boost > 0 then
		ui.draw_text_px(1.4 * u, 7.4 * u, string.format("PUMPED UP  %d:%02d", Room.boost // 60, Room.boost % 60), 1.6 * u, 0.5, 0.86, 0.45, 0.95, 2, 0)
	end
end)

-- Beginner's guide

local GUIDE = {
	{ pic = "table", title = "WELCOME TO THE FINAL CHAPTER", rows = {
		{ "", "This is a career in a biker club: you knock on the door, they vote, and you climb all the way to President." },
		{ "", "Story mode only, offline. Always keep a copy of your saves." },
		{ "", "Two minutes of reading and you know it all. You can also skip it and come back later." },
	} },
	{ pic = "bar", title = "CONTROLS", rows = {
		{ "END", "The club menu. Everything starts there: jobs, bikes, dealing, businesses, settings." },
		{ "F", "Talk, take, drop, knock, sit. Read the word next to the key." },
		{ "AIM", "With no gun in hand, aim at a brother: you can talk to him or ride with him." },
		{ "K / L", "Next to your bike: K to tinker with it, start it and rev it, L to stop the engine." },
	} },
	{ pic = "nuit", title = "JOINING THE CLUB", rows = {
		{ "END", "Pick \"Join the club\", or go knock at The Thirsty Wolf, in Ambrosia." },
		{ "", "Stand at the end of the table and wait for the vote. Then take your vest with F." },
		{ "", "After that, the club's places are home: the bar, the garage, the warehouse and the farm." },
	} },
	{ pic = "route", title = "JOBS", rows = {
		{ "END", "\"Next mission\": there are 218 of them, all over Leonida." },
		{ "", "Each job opens with a card telling the story. The line in bold is the boss's order." },
		{ "", "Then the objective stays in the top left corner. Follow the yellow route on the map, up to the yellow marker." },
		{ "", "In a van, a brother rides with you. Back it up close to the boxes before loading." },
	} },
	{ pic = "depot", title = "THE BAG AND THE BOXES", rows = {
		{ "F", "Pick up drugs or cash: the game puts them in your loot bag by itself." },
		{ "R", "To deliver, drop the bag in front of the contact: weapon wheel > Items > Loot bag > R." },
		{ "F", "Lift a box with F, then load it with F at the back of the van." },
	} },
	{ pic = "cour", title = "RANKS AND BIKES", rows = {
		{ "", "Every job earns reputation. At 15, 45, 90 and 150, you get a new rank and a new vest." },
		{ "", "Your first bike is on the club. The others are for sale in the yard and unlock with reputation." },
		{ "END", "\"My bikes\": call yours, get it fixed, or ask a brother for gas." },
	} },
	{ pic = "rue", title = "MAKING MONEY", rows = {
		{ "", "Dealing: take the club's product on credit, sell it on the street or to gangs, and pay back on time." },
		{ "", "Businesses: buy your share of the bar, the garage, the warehouse and the farm." },
		{ "", "No stock, no money: make a supply run with the van, or order a delivery." },
	} },
	{ pic = "fus", title = "WHEN BULLETS FLY", rows = {
		{ "", "Sometimes a gang hits one of the club's places. You get a warning: go there and use the weapon crate." },
		{ "", "Three waves. A red arrow shows every enemy still standing." },
		{ "END", "In a fight: End, then Enter. Your brothers show up." },
	} },
	{ pic = "salon", title = "YOUR PLACE", rows = {
		{ "", "\"Settings > My crash pad\": set up a camp bed and vending machines to sleep, drink and eat." },
		{ "", "In \"Settings\", you can also set up the bike workshop, move the bikes and type your name." },
		{ "", "This guide stays in \"Settings\"." },
		{ "END", "Your turn: open the club menu." },
	} },
}
local Guide: any = { page = 0, show = 0.0, calm = 0.0, x = 0.0, y = 0.0, wait = false }
Shop.guide = Guide
do
	local done = vise.storage.get("missions")
	if vise.storage.get("guide") ~= true then
		if E.member() or type(done) == "number" and done > 0 then
			vise.storage.set("guide", true)
		else
			Guide.wait = true
		end
	end
end

function Shop.guide_open()
	Shop.main.Menu.close()
	Guide.page, Guide.show, Guide.wait = 1, 0, false
	vise.log("[FC] guide ouvert")
end

local function guide_close()
	Guide.page = 0
	vise.storage.set("guide", true)
	vise.log("[FC] guide fermé")
end

function Shop.guide_tick(dt: number)
	if Guide.page > 0 then
		if Shop.main.Menu.is_open() or E.fighting() or not E.alive(player()) then
			guide_close()
			return
		end
		Guide.show += dt
		local way = Shop.main.Menu.turn(dt)
		if Guide.show < 0.35 then
			return
		end
		if way == "next" then
			Guide.page, Guide.show = Guide.page + 1, 0.2
			if Guide.page > #GUIDE then
				guide_close()
			end
		elseif way == "prev" and Guide.page > 1 then
			Guide.page, Guide.show = Guide.page - 1, 0.2
		elseif way == "skip" then
			guide_close()
			if not E.member() then
				say_now("The guide stays in End > Settings. Press End to join the club.", 6)
			end
		end
		return
	end
	if not Guide.wait or E.clock() < 11 then
		return
	end
	if E.step() ~= "idle" or E.member() then
		Guide.wait = false
		vise.storage.set("guide", true)
		return
	end
	local ok, x, y = WorldNav.player_coords()
	local still = ok and WorldNav.dist2d(x, y, Guide.x, Guide.y) < 0.03
	if ok then
		Guide.x, Guide.y = x, y
	end
	Guide.calm = if still and Runs.on_foot() and not E.fighting() and not Shop.main.Menu.is_open() and E.alive(player()) then Guide.calm + dt else 0
	if Guide.calm > 1.5 then
		Shop.guide_open()
	end
end

E.Talk.hud(function()
	local p = GUIDE[Guide.page]
	if p == nil then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local u = h / 100
	local a = math.min(1, Guide.show * 5)
	local wide = math.min(84 * u, w * 0.94)
	local up = wide * 400 / 1040
	local texts, lines = {}, 0
	for i, row in p.rows do
		texts[i] = Runs.wrap(row[2], math.floor(wide / u * 0.82))
		lines += #texts[i]
	end
	local tall = up + 8.2 * u + lines * 2.9 * u + #p.rows * 1.5 * u + 5 * u
	local x, y = (w - wide) / 2, math.max(2 * u, (h - tall) / 2)
	ui.draw_rect(0, 0, w, h, 0, 0, 0, 0.45 * a)
	ui.draw_rect(x, y, wide, tall, 0.035, 0.035, 0.042, 0.97 * a, 0.9 * u)
	ui.draw_rect(x, y, wide, up, 0.085, 0.07, 0.05, a, 0.9 * u)
	ui.draw_image("fc/m_" .. p.pic .. ".jpg", x, y, wide, up, 1, 1, 1, a)
	ui.draw_rect(x, y + up, wide, 0.3 * u, 0.95, 0.72, 0.13, a)
	local ty = y + up + 2 * u
	ui.draw_text_px(x + 3 * u, ty, p.title, 3 * u, 1, 1, 1, a, 2, 0)
	ui.draw_text_px(x + wide - 3 * u, ty + 1 * u, Guide.page .. " / " .. #GUIDE, 1.8 * u, 0.95, 0.72, 0.13, a, 2, 2)
	ty += 6.2 * u
	for i, row in p.rows do
		if row[1] ~= "" then
			ui.draw_rect(x + 3 * u, ty - 0.3 * u, 7.4 * u, 2.9 * u, 0.93, 0.93, 0.9, a, 0.5 * u)
			ui.draw_text_px(x + 6.7 * u, ty + 0.25 * u, row[1], 1.6 * u, 0.05, 0.05, 0.06, a, 2, 1)
		else
			ui.draw_rect(x + 6.2 * u, ty + 0.7 * u, 1 * u, 1 * u, 0.95, 0.72, 0.13, a, 0.5 * u)
		end
		for _, l in texts[i] do
			ui.draw_text_px(x + 12.4 * u, ty, l, 1.9 * u, 0.93, 0.92, 0.88, a, 1, 0)
			ty += 2.9 * u
		end
		ty += 1.5 * u
	end
	ui.draw_text_px(x + 3 * u, y + tall - 3.4 * u, if Guide.page < #GUIDE then "Enter: next     Left arrow: previous page     Backspace: skip" else "Enter: done     Left arrow: previous page", 1.5 * u, 0.62, 0.6, 0.54, a, 1, 0)
end)

function Shop.setup()
	local m = Shop.main
	local Gang, Ui, Talk = m.Gang, m.Ui, E.Talk
	page({
		{ text = "GPS route to the objective", tag = switch(E.goal.route), run = function()
			Ui.toggle_gps()
			Shop.setup()
		end, note = "The route drawn to the yellow marker during a job. Leave it ON if you're new." },
		{ text = "Brothers never shown red in focus mode", tag = switch(Shop.green), run = function()
			Shop.green = not Shop.green
			vise.storage.set("green", Shop.green)
			Shop.setup()
		end, note = "So you don't mistake them for enemies." },
		{ text = "Club image when the game starts", tag = switch(Talk.show_title), run = function()
			Talk.show_title = not Talk.show_title
			vise.storage.set("title", Talk.show_title)
			Shop.setup()
		end, note = "The Blood & Chrome screen, while the game loads." },
		{ text = "The club has my back everywhere", tag = switch(Gang.everywhere), run = function()
			Gang.everywhere = not Gang.everywhere
			vise.storage.set("everywhere", Gang.everywhere)
			m.quit()
			Shop.setup()
		end, note = "YES: the brothers are with you even on the road. NO: only at clubhouses." },
		{ text = "Brothers talk to me", tag = switch(E.Chat.life.on), run = function()
			E.Chat.life.on = not E.Chat.life.on
			vise.storage.set("chatter", E.Chat.life.on)
			Shop.setup()
		end, note = "What they throw at you when you walk in, leave or hang around, and what they say to each other." },
		{ text = "Move clubhouse items", tag = ">", run = Shop.setup_places, note = "The bikes, the post, the workshop, the van and the bar." },
		{ text = "My crash pad", tag = ">", run = Shop.room_page, note = "A camp bed and two vending machines to set up in the clubhouses: sleep, drink, eat." },
		{ text = "Read the beginner's guide again", run = function()
			Shop.guide_open()
		end, note = "The first-time walkthrough, in nine pages." },
		{ text = "My career", tag = ">", run = Shop.setup_career, note = "Your name, relive your initiation, leave the club or start over." },
	}, "SETTINGS", Ui.quick)
end

function Shop.setup_places()
	local m = Shop.main
	local free, here = E.step() == "idle", m.Gang.place() ~= nil
	local rows = {} :: { any }
	local function add(text: string, good: boolean, run: () -> (), note: string)
		table.insert(rows, { text = text, tag = if good then "HERE" else "NOT HERE", run = if good then run else function()
			say_now(if free then "Go to a clubhouse first." else "Finish your mission first.", 3)
		end, note = note })
	end
	add("The club bikes", free and m.Expo.place ~= nil, m.Expo.put_here, "The row goes three metres in front of you, facing you.")
	add("The club post", m.Post.place ~= nil, m.Post.put_here, "The menu post goes where you stand.")
	add("The bike workshop", free, Shop.put_here, "You need eight metres of flat ground in front of you.")
	add("The van", here, E.Biz.park_here, "It will wait there for supply runs, facing your way.")
	add("A bar", here, m.Bar.here, "Face a counter: someone comes to serve behind it. Do it again to close it.")
	page(rows, "MOVE CLUBHOUSE ITEMS", Shop.setup)
end

Shop.typing = nil :: string?
function Shop.type_name()
	Shop.typing = if type(E.Words.name) == "string" then E.Words.name else ""
	Shop.typing_at = E.clock()
end

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
function Shop.type_tick()
	local name = Shop.typing
	if name == nil then
		return
	end
	Shop.main.Menu.block()
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", player(), true)
	if E.clock() - Shop.typing_at < 0.3 then
		return
	end
	for i = 1, 26 do
		if vise.input.just_pressed(64 + i) and #name < 14 then
			local letter = string.sub(LETTERS, i, i)
			name ..= if name == "" or string.sub(name, -1) == "-" then letter else string.lower(letter)
		end
	end
	if (vise.input.just_pressed(0x36) or vise.input.just_pressed(0x6D) or vise.input.just_pressed(0x20)) and name ~= "" and #name < 13 and string.sub(name, -1) ~= "-" then
		name ..= "-"
	end
	if vise.input.just_pressed(0x08) then
		name = string.sub(name, 1, -2)
	end
	Shop.typing = name
	local done = vise.input.just_pressed(0x0D)
	if done or E.fighting() or not E.alive(player()) then
		Shop.typing = nil
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", player(), false)
		if done then
			name = string.gsub(name, "%-+$", "")
			E.Words.name = name
			vise.storage.set("name", name)
			say_now("Biker : @N. Got it. We won't forget.", 3)
		end
	end
end

E.Talk.hud(function()
	local name = Shop.typing
	if name == nil then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local u = h / 100
	local wide, x, y = 62 * u, w / 2 - 31 * u, h * 0.4
	ui.draw_rect(x, y, wide, 17 * u, 0.03, 0.03, 0.04, 0.93, u)
	ui.draw_rect(x, y, wide, 0.4 * u, 0.95, 0.72, 0.13, 1)
	ui.draw_text_px(w / 2, y + 1.8 * u, "YOUR NAME", 2.3 * u, 0.95, 0.72, 0.13, 1, 2, 1)
	ui.draw_text_px(w / 2, y + 5.6 * u, name .. (if E.clock() % 1 < 0.5 then "_" else " "), 4.4 * u, 1, 1, 1, 1, 2, 1)
	ui.draw_text_px(w / 2, y + 12.8 * u, "Type it. Space: dash. Enter: confirm.", 1.9 * u, 0.72, 0.7, 0.64, 1, 1, 1)
end)

function Shop.setup_career()
	local m = Shop.main
	local rows = {} :: { any }
	table.insert(rows, { text = "My name", tag = E.Words.who(), run = Shop.type_name, note = "What the brothers call you. Leave it empty to use your character's name." })
	if E.step() == "idle" and m.Gang.chapel ~= nil then
		table.insert(rows, { text = "Relive my initiation", run = m.Gang.chapel, note = "The table, the vote, the gavel, the vest. You keep your rank." })
	end
	table.insert(rows, { text = "Leave the club", tag = ">", run = m.Ui.ask_leave, note = "You hand in your vest and your reputation goes back to zero." })
	table.insert(rows, { text = "Erase everything and start over", tag = ">", run = function()
		page({
			{ text = "No, I'm keeping everything", run = Shop.setup_career },
			{ text = "Yes, erase all my progress", run = function()
				vise.storage.set("wipe", true)
				say_now("Got it. Close the game and start it again: you'll begin from scratch.", 8)
			end, note = "Rank, reputation, bikes, shares and vests. Your game save isn't touched." },
		}, "ERASE EVERYTHING?", Shop.setup_career)
	end, note = "Only the mod's progress, not the game's." })
	page(rows, "MY CAREER", Shop.setup)
end

function Shop.target(px: number, py: number): any
	local mine = Shop.room_target(px, py)
	if mine ~= nil then
		return mine
	end
	if Shop.wash ~= nil then
		local _, _, _, z = WorldNav.player_coords()
		return { key = "karcher", text = "PUT THE WASHER DOWN", entity = nil, x = px, y = py, z = z + 0.4, run = Shop.stop_wash }
	end
	local fuel = Shop.fuel_target(px, py)
	if fuel ~= nil then
		return fuel
	end
	if not Shop.open_ or Shop.job ~= nil or Shop.scan ~= nil then
		return nil
	end
	local x, y = place(-1.2, 0.6)
	if WorldNav.dist2d(px, py, x, y) > 2.6 then
		return nil
	end
	return { key = "atelier", text = "THE WORKSHOP", entity = nil, x = x, y = y, z = Shop.at.z + 1.2, run = function()
		if not Shop.told then
			Shop.told = true
			if Shop.man ~= nil then
				E.Talk.cast["Mechanic"] = Shop.man
			end
			say_now(({ "Mechanic : What's wrong with the lady this time?", "Mechanic : Don't tell me you rode through the swamp again.", "Mechanic : Wipe your feet. I'm kidding. Come in." })[math.random(1, 3)], 3)
		end
		Shop.menu()
	end }
end

function Shop.tick(dt: number)
	Shop.type_tick()
	Shop.room_tick(dt)
	Shop.guide_tick(dt)
	Shop.fuel_tick(dt)
	Shop.focus_tick(dt)
	Shop.wash_tick(dt)
	local j = Shop.job
	if j ~= nil then
		j.left -= dt
		if E.fighting() or not E.alive(j.bike) then
			Shop.job, Runs.bar = nil, nil
			Runs.unpose(player())
		elseif j.left <= 0 then
			Shop.job, Runs.bar = nil, nil
			Runs.unpose(player())
			j.done(j.bike)
		else
			Runs.bar = { part = 1 - j.left / j.all, text = j.text }
		end
	end
	if Shop.scan ~= nil then
		Shop.scan_tick()
	end
	Shop.look += dt
	if Shop.look < 0.5 then
		return
	end
	Shop.look = 0
	if not E.member() then
		if Shop.open_ then
			Shop.close()
		end
		return
	end
	if Shop.at == nil then
		if Shop.tries < 2 and E.near("garage", 45) and Runs.on_foot() then
			Shop.search()
		end
		return
	end
	local ok, x, y = WorldNav.player_coords()
	if not ok then
		return
	end
	local d = WorldNav.dist2d(x, y, Shop.at.x, Shop.at.y)
	if not Shop.open_ and d < 85 and d > 4 then
		Shop.build()
	elseif Shop.open_ and d > 130 then
		Shop.close()
	end
	if d > 40 then
		Shop.told = false
	end
end

return Shop
end
