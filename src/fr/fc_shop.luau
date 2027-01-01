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
		{ "Noir charbon", 12, 12, 14 }, { "Gris acier", 110, 114, 120 }, { "Blanc cassé", 228, 226, 218 }, { "Rouge sang", 130, 10, 14 }, { "Rouge vif", 205, 24, 26 },
		{ "Orange brûlé", 200, 84, 14 }, { "Jaune du club", 240, 180, 24 }, { "Vert bouteille", 14, 62, 36 }, { "Kaki", 84, 86, 52 }, { "Bleu nuit", 14, 24, 66 },
		{ "Bleu électrique", 24, 84, 200 }, { "Violet", 82, 26, 116 }, { "Rose Vice", 236, 84, 160 }, { "Sable", 186, 160, 116 }, { "Cuivre", 150, 82, 46 },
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
		say_now("Pas ici : il faut huit mètres de sol plat et dégagé devant toi.", 4)
		return
	end
	Shop.set(cx, cy, gz, h)
	say_now("Mécano : D'accord. On déménage l'atelier ici.", 3)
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
	say_now("Mécano : Deux secondes, je sors les pots.", 2.5)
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
			table.insert(rows, { text = c[1], tag = "350 $", run = function()
				Shop.work("peinture", 350, "PEINDRE LA MOTO", 7, function(bike: string)
					pcall(call, "VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", bike, b.hash, false)
					local model = Bikes.current
					if model ~= nil then
						local two = Shop.paints[model] or { 0, 0 }
						two[s.slot] = b.hash
						Shop.paints[model] = two
						vise.storage.set("bike_paint", Shop.paints)
					end
					say_now("Mécano : " .. c[1] .. ". Touche pas, ça sèche.", 3)
				end)
			end })
		end
	end
	vise.log(string.format("[FC] peintures lues : %d, proposées : %d", #s.hashes, #rows))
	if #rows == 0 then
		say_now("Mécano : J'ai pas de peinture qui tient sur ce modèle.", 3)
		return
	end
	Shop.ui.list(rows, if s.slot == 1 then "LA CARROSSERIE" else "LE CADRE ET LES DÉTAILS", Shop.menu)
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
		say_now("Mécano : Amène ta moto sous l'abri d'abord.", 3)
		return
	end
	if price > 0 and not Money.take(price) then
		say_now(string.format("Mécano : C'est %d $. Je fais pas crédit.", price), 3)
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
		table.insert(rows, { text = "Faire venir ma moto", run = function()
			Bikes.bring()
		end, note = "Elle arrive à côté de toi. Pousse-la ensuite sous l'abri." })
		Shop.ui.list(rows, "L'ATELIER")
		return
	end
	table.insert(rows, { text = "Installer la moto sous l'abri", run = Shop.park, note = "Le mécano la pousse à sa place." })
	table.insert(rows, { text = "Remise à neuf", tag = "GRATUIT", run = function()
		Shop.work("soudure", 0, "REDRESSER LA TÔLE", 6, function(b: string)
			pcall(call, "VEHICLE::SET_VEHICLE_FIXED", "h->", b)
			say_now("Mécano : Comme neuve. Enfin, comme avant.", 3)
		end)
	end, note = "Carrosserie, pneus, moteur." })
	table.insert(rows, { text = "Laver", tag = "15 $", run = function()
		if not Money.take(15) then
			say_now("Mécano : C'est 15 $. Je fais pas crédit.", 3)
			return
		end
		Shop.start_wash(bike)
	end, note = "Le mécano te passe le karcher. Vise la moto et tourne autour." })
	table.insert(rows, { text = "Peindre la carrosserie", tag = ">", run = function()
		Shop.scan_paints(bike, 1)
	end, note = "350 $. La moto garde sa couleur, même quand tu la rappelles." })
	table.insert(rows, { text = "Peindre le cadre et les détails", tag = ">", run = function()
		Shop.scan_paints(bike, 2)
	end, note = "350 $. Selon le modèle : cadre, jantes ou filets." })
	Shop.ui.list(rows, "L'ATELIER", Shop.menu)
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
			say_now("Toi : Voilà. Comme neuve.", 3)
		end
	end
	if b.model ~= nil then
		local before = Shop.tuned[b.model] or 0
		local after = math.min(Shop.MOST / Shop.GAIN * Shop.STEP, before + dt)
		Shop.tuned[b.model] = after
		if before // Shop.STEP ~= after // Shop.STEP then
			Shop.boost(bike, b.model)
			E.noise("fc/marteau.wav", 0.5)
			say_now(string.format("Moteur réglé : +%.1f %% de puissance au total.", Shop.gain(b.model) * 100), 4)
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
	say_now(if dirt < 0.02 then "Elle est déjà propre. Mais bon, un petit coup de jet." else "Vise la moto : ça lave tout seul. Tu peux tourner autour.", 4)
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
		say_now("Toi : Voilà. On voit enfin la couleur.", 3)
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
		say_now("Biker : J'arrive, j'arrive. J'ai pas des ailes.", 3)
		return
	end
	local ok, x, y, z = WorldNav.player_coords()
	if bike == nil or not ok or not E.alive(bike) or E.dist_to(bike, x, y) > 25 then
		say_now("Reste à côté de ta moto pour l'appeler.", 3)
		return
	end
	if E.step() == "job" or E.raid_on() ~= nil or E.fighting() then
		say_now("Biker : C'est pas le moment, @N !", 3)
		return
	end
	local level_ = Shop.tank(bike)
	if level_ ~= nil and level_ > 0.97 then
		say_now("Le réservoir est déjà plein.", 3)
		return
	end
	local n = Runs.road_around(x, y, z, 70, 130)
	if n == nil then
		say_now("Biker : Je te trouve pas. Rapproche-toi d'une route.", 4)
		return
	end
	local f = { bike = bike, phase = "coming", t = 0, order = 0, done = 0 } :: any
	Shop.fuel = f
	say_now("Toi : Je suis à sec. T'aurais pas un jerrican ?", 3)
	say("Biker : Bouge pas, @N. J'arrive. Et l'essence, c'est toi qui la paies.", 4)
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
			say_now("Biker : Livraison à domicile. Ça fait 55 dollars, et je t'ai fait un prix.", 4)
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
		Runs.bar = { part = f.from + (1 - f.from) * part, text = "FAIRE LE PLEIN" }
		pcall(call, "VEHICLE::_SET_PETROL_LEVEL_FRACTION", "h,f32->", f.bike, f.from + (1 - f.from) * part)
		if part >= 1 then
			Shop.end_fuel()
			say_now("Biker : Plein à ras bord. Roule doucement, @N. Non, je déconne.", 4)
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
		return { key = "jerrican", text = string.format("PRENDRE LE JERRICAN (%d $)", Shop.FUEL_PRICE), entity = f.man, x = 0, y = 0, z = 0, run = function()
			if not Money.take(Shop.FUEL_PRICE) then
				say_now("Biker : T'as pas 55 dollars ? Sérieusement ? Pousse-la, alors.", 4)
				Shop.end_fuel()
				return
			end
			f.paid, f.phase = true, "carry"
			Runs.Hand.give(f.man)
			hold_can(f, player())
			say_now("Verse-le dans ta moto.", 3)
		end }
	elseif f.phase == "carry" and E.dist_to(f.bike, px, py) < 2.6 then
		return { key = "plein", text = "FAIRE LE PLEIN", entity = nil, x = px, y = py, z = z + 0.4, run = function()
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
		rows[1] = { "Propreté", 1 - w.dirt, string.format("%d %%", (1 - w.dirt) * 100), if w.on then "Ça décrasse." else "Tourne-toi vers la moto.", 0.35, 0.72, 0.95 }
	else
		rows[1] = { "État de la moto", b.state, string.format("%.1f %%", b.state * 100), if b.fixed then "Rien à réparer." elseif b.real <= 0.01 and b.state < 0.02 then "Elle est morte. Ça va prendre du temps." elseif b.running then "Coupe le moteur pour réparer." else "Réparation : 10 % toutes les 30 secondes.", if b.state < 0.35 then 0.9 else 0.45, if b.state < 0.35 then 0.3 else 0.82, 0.3 }
		if b.model ~= nil then
			local secs = Shop.tuned[b.model] or 0
			local full = Shop.gain(b.model) >= Shop.MOST
			local left = math.ceil(Shop.STEP - secs % Shop.STEP)
			rows[2] = { "Réglage du moteur", if full then 1 else secs % Shop.STEP / Shop.STEP, string.format("+%.2f %%", Shop.gain(b.model) * 100),
				if full then "Réglage au maximum." elseif b.running then "Coupe le moteur pour régler." else string.format("Prochain palier dans %d:%02d. Vitesse et puissance : +0,3 %% par palier.", left // 60, left % 60), 0.95, 0.72, 0.13 }
		end
		local tank = b.tank
		if tank ~= nil then
			rows[#rows + 1] = { "Essence", tank, string.format("%d %%", tank * 100), "À sec ? Menu Mes motos : appelle un frère.", 0.95, 0.5, 0.2 }
		end
		rows[#rows + 1] = { "Propreté", 1 - b.dirt, string.format("%d %%", (1 - b.dirt) * 100), "L : laver au karcher.", 0.35, 0.72, 0.95 }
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
	return if on then "OUI" else "NON"
end

local function page(rows: { any }, title: string, back: () -> ())
	Shop.main.Ui.list(rows, title)
	Shop.main.Ui.root = back
end

-- Crash pad

local ROOM = {
	bed = { model = "prop_am_bed_fold_01a", name = "Mon lit de camp", price = 250, near = 1.9 },
	soda = { model = "prop_am_vending_soda_01a", name = "Distributeur de boissons", price = 800, near = 1.5 },
	snack = { model = "prop_am_vending_snacks_01a", name = "Distributeur de bouffe", price = 800, near = 1.5 },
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
		say_now("Va à pied dans un QG du club, là où tu veux l'installer.", 4)
		return
	end
	local far = if kind == "bed" then 1.25 else 1.15
	local ox, oy = x - math.sin(h) * far, y + math.cos(h) * far
	local gz, exact = ground(ox, oy, z - 1, 1.2)
	if not exact or math.abs(gz - (z - 1)) > 0.5 then
		gz = z - 1
	end
	if E.wall(x, y, z, h + math.pi / 2, if kind == "bed" then 1.5 else 1.3) ~= nil then
		say_now("Trop près du mur. Recule d'un pas.", 3)
		return
	end
	local o = ROOM[kind]
	if not Room.own[kind] then
		if not Money.take(o.price) then
			say_now(string.format("Il te faut %d $.", o.price), 3)
			return
		end
		Room.own[kind] = true
	end
	local key = kind .. "_" .. place
	room_drop(key)
	Room.at[key] = { x = ox, y = oy, z = gz, h = if kind == "bed" then h + math.pi / 2 else h, place = place, turn = false }
	keep_room()
	room_build(key, Room.at[key])
	say_now(if kind == "bed" then "Biker : Ronfle pas trop fort, @N." else "Biker : Enfin un truc utile, ici.", 3)
end

function Shop.room_page()
	local rows = {} :: { any }
	local place = Shop.main.Gang.place()
	for _, kind in { "bed", "soda", "snack" } do
		local o = ROOM[kind]
		local here = place ~= nil and Room.at[kind .. "_" .. place] ~= nil
		table.insert(rows, { text = (if here then "Déplacer : " else "Installer : ") .. o.name, tag = if Room.own[kind] then (if place ~= nil then "ICI" else "PAS ICI") else o.price .. " $", run = function()
			room_put(kind)
		end, note = "Mets-toi face à l'endroit, à un pas : il se pose devant toi. Tu l'achètes une fois, ensuite tu peux en mettre un dans chaque QG." })
		if here then
			table.insert(rows, { text = "Ranger : " .. o.name, run = function()
				local key = kind .. "_" .. place
				room_drop(key)
				Room.at[key] = nil
				keep_room()
				Shop.room_page()
			end })
			table.insert(rows, { text = if kind == "bed" then "Dormir la tête de l'autre côté" else "Retourner : " .. o.name, run = function()
				local key = kind .. "_" .. place
				local p = Room.at[key]
				p.turn = not p.turn
				keep_room()
				room_drop(key)
				Shop.room_page()
			end, note = if kind == "bed" then "Si ton personnage dort la tête aux pieds du lit." else "Si la machine te montre son dos." })
		end
	end
	page(rows, "MA PIAULE", Shop.setup)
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
	for _, o in { { "Jusqu'au matin", 7 }, { "Jusqu'à midi", 12 }, { "Jusqu'au soir", 19 }, { "Jusqu'à minuit", 0 } } do
		local left = (o[2] * 60 - h * 60 - m) % 1440
		if left > 30 then
			table.insert(rows, { text = o[1], tag = string.format("%d:00", o[2]), run = function()
				sleep(p, left)
			end, note = string.format("%d h %02d de sommeil. Vie, énergie et concentration au maximum.", left // 60, left % 60) })
		end
	end
	table.insert(rows, { text = "Une sieste", tag = "2 h", run = function()
		sleep(p, 120)
	end, note = "Deux heures. Tu récupères la moitié." })
	page(rows, string.format("DORMIR : IL EST %d:%02d", h, m))
end

local function serve(key: string, p: any, kind: string)
	local price = if kind == "soda" then 4 else 6
	if not Money.take(price) then
		say_now("T'as même pas de quoi payer la machine.", 3)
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
	return { key = key_of, text = if kind == "bed" then "DORMIR" elseif kind == "soda" then "BOISSON ÉNERGISANTE (4 $)" else "UN TRUC À MANGER (6 $)", entity = nil, x = best.x, y = best.y, z = best.z + 1, run = function()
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
			say_now(({ "Toi : J'ai rêvé que j'étais honnête. Un cauchemar.", "Toi : Mon dos. Mon pauvre dos.", "Toi : Qui a touché à mes bottes ?" })[math.random(1, 3)], 3)
		end
	elseif d.kind == "soda" then
		if d.t > 7 then
			refill(0.05, 1, 0.35)
			boost(180)
			stop()
			say_now(({ "Toi : Ça pique. C'est bon signe.", "Toi : J'entends mes cheveux pousser." })[math.random(1, 2)], 3)
		end
	elseif d.t > 7 and not d.done then
		d.done = true
		Runs.unpose(me)
		Runs.pose(me, EAT)
	elseif d.t > 14 then
		refill(0.45, 0.35, 0)
		stop()
		say_now(({ "Toi : Périmé depuis mars. Délicieux.", "Toi : Ça tient au corps. Ça tient surtout aux dents." })[math.random(1, 2)], 3)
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
		ui.draw_text_px(1.4 * u, 7.4 * u, string.format("EN FORME  %d:%02d", Room.boost // 60, Room.boost % 60), 1.6 * u, 0.5, 0.86, 0.45, 0.95, 2, 0)
	end
end)

-- Beginner's guide

local GUIDE = {
	{ pic = "table", title = "BIENVENUE AU FINAL CHAPTER", rows = {
		{ "", "Ici, tu fais carrière dans un club de bikers : tu frappes à la porte, on vote, et tu montes jusqu'à Président." },
		{ "", "Ça se joue en mode histoire, hors ligne. Garde toujours une copie de tes sauvegardes." },
		{ "", "Deux minutes de lecture, et tu sais tout. Tu peux aussi passer et revenir plus tard." },
	} },
	{ pic = "bar", title = "LES TOUCHES", rows = {
		{ "FIN", "Le menu du club. Tout part de là : missions, motos, deal, business, réglages." },
		{ "F", "Parler, prendre, poser, frapper, s'asseoir. Lis le mot à côté de la touche." },
		{ "VISER", "Sans arme en main, vise un frère : tu peux lui parler ou rouler avec lui." },
		{ "K / L", "Près de ta moto : K pour la bricoler, la démarrer et mettre les gaz, L pour couper le moteur." },
	} },
	{ pic = "nuit", title = "ENTRER AU CLUB", rows = {
		{ "FIN", "Choisis « Rejoindre le club », ou va frapper au Thirsty Wolf, à Ambrosia." },
		{ "", "Mets-toi au bout de la table et attends le vote. Ensuite, prends ton gilet avec F." },
		{ "", "Après ça, les QG du club sont chez toi : le bar, le garage, l'entrepôt et la ferme." },
	} },
	{ pic = "route", title = "LES MISSIONS", rows = {
		{ "FIN", "« Mission suivante » : il y en a 218, partout dans Leonida." },
		{ "", "Au début, une carte raconte l'histoire. La phrase en gras, c'est l'ordre du chef." },
		{ "", "Après, l'objectif reste en haut à gauche. Suis le trajet jaune sur la carte, jusqu'au point jaune." },
		{ "", "Dans une camionnette, un frère monte avec toi. Recule-la près des cartons avant de charger." },
	} },
	{ pic = "depot", title = "LE SAC ET LES CARTONS", rows = {
		{ "F", "Ramasse la came ou les billets : le jeu les met tout seul dans ton sac à butin." },
		{ "R", "Pour livrer, pose le sac devant le contact : roue des armes > Objets > Sac à butin > R." },
		{ "F", "Un carton se soulève avec F, et se charge avec F à l'arrière de la camionnette." },
	} },
	{ pic = "cour", title = "LES GRADES ET LES MOTOS", rows = {
		{ "", "Chaque mission donne de la réputation. À 15, 45, 90 et 150, tu changes de grade et de gilet." },
		{ "", "Ta première moto est offerte. Les autres s'achètent dans la cour, et se débloquent avec la réputation." },
		{ "FIN", "« Mes motos » : appelle la tienne, fais-la réparer, ou demande de l'essence à un frère." },
	} },
	{ pic = "rue", title = "GAGNER DE L'ARGENT", rows = {
		{ "", "Le deal : prends la came du club à crédit, revends-la dans la rue ou aux gangs, et rembourse à temps." },
		{ "", "Les affaires : achète ta part du bar, du garage, de l'entrepôt et de la ferme." },
		{ "", "Sans stock, une affaire ne rapporte rien : ravitaille en camionnette, ou fais-toi livrer." },
	} },
	{ pic = "fus", title = "QUAND ÇA TIRE", rows = {
		{ "", "Parfois, un gang attaque un QG. Tu es prévenu : va sur place, sers-toi dans la caisse d'armes." },
		{ "", "Trois vagues. Une flèche rouge montre chaque ennemi encore debout." },
		{ "FIN", "En plein combat : Fin, puis Entrée. Tes frères débarquent." },
	} },
	{ pic = "salon", title = "CHEZ TOI", rows = {
		{ "", "« Réglages > Ma piaule » : pose un lit de camp et des distributeurs pour dormir, boire et manger." },
		{ "", "Dans « Réglages », tu peux aussi monter l'atelier moto, déplacer les motos et écrire ton prénom." },
		{ "", "Ce guide reste dans « Réglages »." },
		{ "FIN", "C'est à toi de jouer : ouvre le menu du club." },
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
				say_now("Le guide reste dans Fin > Réglages. Appuie sur Fin pour rejoindre le club.", 6)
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
	ui.draw_text_px(x + 3 * u, y + tall - 3.4 * u, if Guide.page < #GUIDE then "Entrée : suite     Flèche gauche : page d'avant     Retour arrière : passer" else "Entrée : terminer     Flèche gauche : page d'avant", 1.5 * u, 0.62, 0.6, 0.54, a, 1, 0)
end)

function Shop.setup()
	local m = Shop.main
	local Gang, Ui, Talk = m.Gang, m.Ui, E.Talk
	page({
		{ text = "Chemin GPS vers l'objectif", tag = switch(E.goal.route), run = function()
			Ui.toggle_gps()
			Shop.setup()
		end, note = "Le trajet tracé jusqu'au point jaune pendant une mission. Laisse OUI si tu débutes." },
		{ text = "Frères jamais en rouge en concentration", tag = switch(Shop.green), run = function()
			Shop.green = not Shop.green
			vise.storage.set("green", Shop.green)
			Shop.setup()
		end, note = "Pour ne pas les confondre avec les ennemis." },
		{ text = "Image du club au lancement du jeu", tag = switch(Talk.show_title), run = function()
			Talk.show_title = not Talk.show_title
			vise.storage.set("title", Talk.show_title)
			Shop.setup()
		end, note = "L'écran Blood & Chrome, quand la partie se charge." },
		{ text = "Le gang me protège partout", tag = switch(Gang.everywhere), run = function()
			Gang.everywhere = not Gang.everywhere
			vise.storage.set("everywhere", Gang.everywhere)
			m.quit()
			Shop.setup()
		end, note = "OUI : les frères sont avec toi même sur la route. NON : seulement dans les QG." },
		{ text = "Les frères me parlent", tag = switch(E.Chat.life.on), run = function()
			E.Chat.life.on = not E.Chat.life.on
			vise.storage.set("chatter", E.Chat.life.on)
			Shop.setup()
		end, note = "Ce qu'ils lancent quand tu entres, quand tu pars, quand tu traînes, et ce qu'ils se disent entre eux." },
		{ text = "Déplacer les éléments du QG", tag = ">", run = Shop.setup_places, note = "Les motos, le poteau, l'atelier, la camionnette et le bar." },
		{ text = "Ma piaule", tag = ">", run = Shop.room_page, note = "Un lit de camp et deux distributeurs à installer dans les QG : dormir, boire, manger." },
		{ text = "Revoir le guide du débutant", run = function()
			Shop.guide_open()
		end, note = "Les explications de la première fois, en neuf pages." },
		{ text = "Ma carrière", tag = ">", run = Shop.setup_career, note = "Ton prénom, revivre ton entrée, quitter le club ou repartir de zéro." },
	}, "RÉGLAGES", Ui.quick)
end

function Shop.setup_places()
	local m = Shop.main
	local free, here = E.step() == "idle", m.Gang.place() ~= nil
	local rows = {} :: { any }
	local function add(text: string, good: boolean, run: () -> (), note: string)
		table.insert(rows, { text = text, tag = if good then "ICI" else "PAS ICI", run = if good then run else function()
			say_now(if free then "Va d'abord dans un QG du club." else "Finis d'abord ta mission.", 3)
		end, note = note })
	end
	add("Les motos du club", free and m.Expo.place ~= nil, m.Expo.put_here, "La rangée se met trois mètres devant toi, tournée vers toi.")
	add("Le poteau du club", m.Post.place ~= nil, m.Post.put_here, "Le poteau du menu se plante là où tu es.")
	add("L'atelier moto", free, Shop.put_here, "Il faut huit mètres de sol plat devant toi.")
	add("La camionnette", here, E.Biz.park_here, "Elle t'attendra là pour les ravitaillements, dans ton sens.")
	add("Un bar", here, m.Bar.here, "Mets-toi face à un comptoir : quelqu'un vient servir derrière. Recommence pour le fermer.")
	page(rows, "DÉPLACER LES ÉLÉMENTS DU QG", Shop.setup)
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
			say_now("Biker : @N. C'est noté. On l'oubliera pas.", 3)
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
	ui.draw_text_px(w / 2, y + 1.8 * u, "TON PRÉNOM", 2.3 * u, 0.95, 0.72, 0.13, 1, 2, 1)
	ui.draw_text_px(w / 2, y + 5.6 * u, name .. (if E.clock() % 1 < 0.5 then "_" else " "), 4.4 * u, 1, 1, 1, 1, 2, 1)
	ui.draw_text_px(w / 2, y + 12.8 * u, "Écris au clavier. Espace : tiret. Entrée : valider.", 1.9 * u, 0.72, 0.7, 0.64, 1, 1, 1)
end)

function Shop.setup_career()
	local m = Shop.main
	local rows = {} :: { any }
	table.insert(rows, { text = "Mon prénom", tag = E.Words.who(), run = Shop.type_name, note = "Les frères t'appelleront comme ça. Sans rien, c'est le prénom de ton personnage." })
	if E.step() == "idle" and m.Gang.chapel ~= nil then
		table.insert(rows, { text = "Revivre mon entrée au club", run = m.Gang.chapel, note = "La table, le vote, le coup de marteau, le gilet. Tu gardes ton grade." })
	end
	table.insert(rows, { text = "Quitter le club", tag = ">", run = m.Ui.ask_leave, note = "Tu rends ton gilet et ta réputation repart à zéro." })
	table.insert(rows, { text = "Tout effacer et recommencer", tag = ">", run = function()
		page({
			{ text = "Non, je garde tout", run = Shop.setup_career },
			{ text = "Oui, j'efface toute ma progression", run = function()
				vise.storage.set("wipe", true)
				say_now("C'est noté. Ferme le jeu et relance-le : tu repartiras de zéro.", 8)
			end, note = "Grade, réputation, motos, parts et gilets. Ta sauvegarde du jeu n'est pas touchée." },
		}, "TOUT EFFACER ?", Shop.setup_career)
	end, note = "La progression du mod seulement, pas celle du jeu." })
	page(rows, "MA CARRIÈRE", Shop.setup)
end

function Shop.target(px: number, py: number): any
	local mine = Shop.room_target(px, py)
	if mine ~= nil then
		return mine
	end
	if Shop.wash ~= nil then
		local _, _, _, z = WorldNav.player_coords()
		return { key = "karcher", text = "POSER LE KARCHER", entity = nil, x = px, y = py, z = z + 0.4, run = Shop.stop_wash }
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
	return { key = "atelier", text = "L'ATELIER", entity = nil, x = x, y = y, z = Shop.at.z + 1.2, run = function()
		if not Shop.told then
			Shop.told = true
			if Shop.man ~= nil then
				E.Talk.cast["Mécano"] = Shop.man
			end
			say_now(({ "Mécano : Qu'est-ce qu'elle a encore, la demoiselle ?", "Mécano : Me dis pas que t'as encore roulé dans le marais.", "Mécano : Essuie tes pieds. Non, je déconne. Entre." })[math.random(1, 3)], 3)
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
