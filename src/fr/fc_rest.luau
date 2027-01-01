--!strict
-- Seats, bike tinkering, shoulder bag, suspense music.
return function(E: any): any
local call, player, say, say_now, alive, dist_to = E.call, E.player, E.say, E.say_now, E.alive, E.dist_to
local WorldNav, Runs, Chapel, Bar, Bikes, allies, NO_ONE = E.WorldNav, E.Runs, E.Chapel, E.Bar, E.Bikes, E.allies, E.NO_ONE

-- Seats and bike tinkering

local Rest = {
	on = nil :: string?, t = 0.0, try = 0, seat = nil :: any, from = nil :: any, held = false, lost = 0.0, wait = 0.0, bike = nil :: string?,
	seats = {} :: { any }, SITS = {} :: { [number]: boolean },
}
for _, h in {
	0x1EDC8D07, 0x1E0970E9, 0x00F53088, 0x3F7716AD, 0xF7E1DF3B, 0x84BD61F5, 0x1A751DE6, 0x900DBE8E, 0x016476CC, 0x92D987A4, 0x4A729802, 0xAE384ECD,
	0x7140C83A, 0x65287E0A, 0x57C84545, 0xE82C6C29, 0xA1E6D488, 0xBEA3A7FB, 0x1CDC344C, 0x757E6B1D, 0xA145FEF1, 0xC66DB5BB, 0x70BFC1BB, 0x3A9258BF,
	0x924E8263, 0x89271C8D, 0xEB212A8A, 0x4867E9C3, 0xA6268CB2, 0xF8E3AE4C, 0xB8C21A33, 0x9C97D974, 0x974D2A56, 0x328D429D, 0x2149B141, 0x7CFBB958,
	0xFA6446E1, 0xBE8F8536, 0x9A6ED19F, 0xEF21B7ED, 0xCE2530B4, 0x3E5C6B0D, 0x168CA99E, 0x15EA3162, 0x1D47D2B5, 0x81495A48, 0x7ABC10C3, 0x1FE6514D,
	0x60CA0367, 0xE7B42FE6, 0x81769ACA, 0x8EBFF16B, 0xCAB26CE5, 0x8E11908E, 0xCA681FE7, 0x136EB74D, 0xA8D07DD7, 0x037D369F, 0x96AD9101, 0x3780F770,
	0xAA9A1B77, 0x66C55B51, 0x293DB535, 0x7DBC70E5, 0x39BD2F54, 0x27CE4DE8, 0xBC8ECB21, 0xFB2EBD32, 0x48C37295, 0x53646925, 0xAB48B0A6, 0x74D507F6,
	0x669B3160, 0x77D283F2, 0xF4DD2DA1, 0x6E4D81EE, 0x7AAB3F3A, 0x7F189239, 0xDCB81ADD, 0x7E3A8C0F, 0xBB15628B, 0xA16BAC02, 0xE401DEB2, 0x6B7E5292,
	0x8A3FD5BC, 0x2ED39A75,
} do
	Rest.SITS[h] = true
end
for _, s in Chapel.SEATS do
	table.insert(Rest.seats, { x = s.x, y = s.y, z = Chapel.Z + 0.47, h = s.h, pose = if s.h == 0 then 0x3E5C6B0D else 0x1D47D2B5, own = true })
end
do
	local kept = vise.storage.get("chairs") :: any
	if type(kept) == "table" then
		for _, s in kept do
			if type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" and type(s.z) == "number" and type(s.h) == "number" and type(s.pose) == "number" and math.abs(s.x) + math.abs(s.y) > 60 then
				table.insert(Rest.seats, { x = s.x, y = s.y, z = s.z, h = s.h, pose = s.pose, own = false })
			end
		end
	end
end

Rest.models, Rest.turn, Rest.look, Rest.near, Rest.near_at = {} :: { any }, 0, 0.0, nil :: any, -100.0
local function family(name: string, last_: number, letters: { string }, high: boolean)
	for n = 1, last_ do
		for _, l in letters do
			local hash = E.hash(string.format("prop_am_chair_%s%02d%s", name, n, l))
			if hash ~= nil then
				table.insert(Rest.models, { hash = hash, high = high })
			end
		end
	end
end
family("stool_", 53, { "a", "b" }, true)
family("wood_", 21, { "a", "b" }, false)
family("metal_", 18, { "a", "b", "c" }, false)
family("arm_", 20, { "a", "b" }, false)
for _, kind in { "fold_", "leather_", "club_", "dated_", "plastic_", "canvas_", "camping_" } do
	family(kind, 3, { "a", "b" }, false)
end

function Rest.scan(dt: number, px: number, py: number, pz: number)
	Rest.look += dt
	if Rest.look < 0.1 or Rest.on ~= nil then
		return
	end
	Rest.look = 0
	if Rest.near ~= nil and (E.clock() - Rest.near_at > 4 or WorldNav.dist2d(px, py, Rest.near.x, Rest.near.y) > 1.5) then
		Rest.near = nil
	end
	for _ = 1, 14 do
		Rest.turn = Rest.turn % #Rest.models + 1
		local m = Rest.models[Rest.turn]
		local ok, e = pcall(call, "OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,b,b->h", px, py, pz - 0.7, 1.4, m.hash, false, false)
		if ok and type(e) == "string" and e ~= NO_ONE then
			local ok_c, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
			local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", e)
			if ok_c and ok_h and type(x) == "number" and type(h) == "number" and (Rest.near == nil or WorldNav.dist2d(px, py, x, y) < WorldNav.dist2d(px, py, Rest.near.x, Rest.near.y) + 0.05) then
				local bar = Bar.spot
				local at_bar = m.high and bar ~= nil and WorldNav.dist2d(x, y, bar.x, bar.y) < 5
				Rest.near_at = E.clock()
				Rest.near = {
					x = x, y = y, z = z + (if m.high then 0.75 else 0.47), h = if at_bar then bar.h + math.pi else h,
					pose = if at_bar then 0x016476CC elseif m.high then 0x1A751DE6 else 0xCE2530B4, own = true,
				}
				if not Rest.seen then
					Rest.seen = true
					vise.log(string.format("[FC] siège reconnu : modèle %s en %.2f, %.2f, %.2f", tostring(m.hash), x, y, z))
				end
			end
		end
	end
end

function Rest.learn(ped: string)
	local kind = Bar.doing(ped)
	if not Rest.SITS[kind] then
		return
	end
	local ok, point = pcall(call, "TASK::_GET_SCENARIO_POINT_PED_IS_USING", "h,b->h", ped, false)
	local ok_c, x, y, z = pcall(call, "TASK::_SCENARIO_POINT_GET_COORDS", "h,b->v3", point, true)
	local ok_d, h = pcall(call, "TASK::_GET_SCENARIO_POINT_DIRECTION", "h,b->f32", point, false)
	if not (ok and ok_c and ok_d) or type(x) ~= "number" or type(h) ~= "number" or dist_to(ped, x, y) > 1.6 then
		return
	end
	local ok_h, facing = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
	if ok_h and type(facing) == "number" then
		h = facing
	end
	local keep = {}
	for _, s in Rest.seats do
		if WorldNav.dist2d(s.x, s.y, x, y) < 0.5 and math.abs(s.z - z) < 1 then
			return
		end
		if not s.own then
			table.insert(keep, { x = s.x, y = s.y, z = s.z, h = s.h, pose = s.pose })
		end
	end
	if #keep >= 80 then
		return
	end
	local seat = { x = x, y = y, z = z, h = h, pose = kind }
	table.insert(keep, seat)
	table.insert(Rest.seats, { x = x, y = y, z = z, h = h, pose = kind, own = false })
	vise.storage.set("chairs", keep)
	vise.log(string.format("[FC] chaise retenue : %.2f, %.2f, %.2f, pose 0x%08X (%d en tout)", x, y, z, kind, #Rest.seats))
end

function Rest.taken(s: any): boolean
	for ped in allies do
		if dist_to(ped, s.x, s.y) < 0.7 then
			return true
		end
	end
	for _, men in { Chapel.men, Bar.party.men } do
		for _, m in men do
			if dist_to(m.ped, s.x, s.y) < 0.7 then
				return true
			end
		end
	end
	return false
end

function Rest.begin(kind: string)
	local ok, x, y, z = WorldNav.player_coords()
	Rest.on, Rest.t, Rest.try, Rest.lost, Rest.held = kind, 0, 0, 0, false
	Rest.from = if ok then { x = x, y = y, z = z } else nil
end

function Rest.attempt()
	local s, me = Rest.seat, player()
	Rest.try += 1
	Rest.t = 0
	if Rest.try == 1 then
		pcall(call, "TASK::TASK_USE_NEAREST_SCENARIO_TO_COORD_WARP", "h,v3,f32,i32,b,b,b,b->", me, s.x, s.y, s.z, s.reach or 0.5, -1, true, true, false, false)
	elseif s.pose ~= nil then
		Rest.held = true
		pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", me, false, false)
		pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", me, false, false)
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", me, true)
		pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", me, s.h)
		pcall(call, "TASK::TASK_START_SCENARIO_AT_POSITION", "h,u32,v3,f32,i32,b,b,i32,f32,b->", me, s.pose, s.x, s.y, s.z, s.h, -1, true, true, 0, 0, false)
	end
end

function Rest.sit(s: any)
	Rest.begin("assis")
	Rest.seat = s
	Rest.attempt()
end

function Rest.stop()
	if Rest.on == nil then
		return
	end
	local me, f = player(), Rest.from
	local kind = Rest.on
	Rest.on = nil
	if Rest.held then
		pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", me, false, false)
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", me, false)
		pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", me, true, true)
		if f ~= nil then
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", me, f.x, f.y, f.z, false, false, false, 0)
		end
	else
		Runs.unpose(me)
	end
	Rest.held = false
	local was = Rest.running
	Rest.let_bike_go()
	if kind == "moto" and Rest.bike ~= nil and alive(Rest.bike) then
		pcall(call, "VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", Rest.bike, was, false, not was)
		say_now(if was then "Toi : Voilà. Elle tourne rond." else "Toi : Voilà. Nickel.", 3)
	end
	Rest.bike = nil
end

function Rest.here()
	local ok, x, y, z = WorldNav.player_coords()
	if not ok or not Runs.on_foot() then
		return
	end
	Rest.sit({ x = x, y = y, z = z - 0.4, h = 0, pose = nil, reach = 2.2 })
end

Rest.mine, Rest.offer, Rest.offer_wait, Rest.offer_a = nil :: string?, false, 0.0, 0.0
function Rest.two_seats(v: string): boolean
	local ok, seats = pcall(call, "VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", v)
	return ok and type(seats) == "number" and seats <= 1
end

function Rest.watch_bike(dt: number)
	Rest.offer_wait += dt
	if Rest.offer_wait > 0.25 then
		Rest.offer_wait = 0
		local v = E.vehicle_of(player())
		if v ~= nil then
			if v ~= Rest.mine and Rest.two_seats(v) then
				Rest.mine = v
			end
			Rest.offer = false
		else
			local ok, px, py = WorldNav.player_coords()
			local bike = nil :: string?
			for _, b in { Rest.mine or NO_ONE, Bikes.entity or NO_ONE } do
				if ok and b ~= NO_ONE and dist_to(b, px, py) < 2.3 and alive(b) then
					bike = b
				end
			end
			Rest.bike_near = bike
			Rest.offer = bike ~= nil and Rest.on == nil and E.shop.wash == nil and not E.busy() and not E.fighting()
		end
	end
	if Rest.offer and Rest.on == nil and E.shop.wash == nil and E.shop.typing == nil and vise.input.just_pressed("K") then
		Rest.offer = false
		Rest.tinker()
	end
end

Rest.gas, Rest.running, Rest.gas_on, Rest.gas_t = 0.0, false, false, 0.0
Rest.THROTTLE, Rest.BRAKE = "0x00000000EA0151DC", "0x00000000281E61A5" -- vise-validate: model-hash
Rest.ghost, Rest.ghost_at = nil :: string?, -100.0
function Rest.no_ghost()
	E.Make.cancel("ghost")
	if Rest.ghost ~= nil then
		E.Make.delete(Rest.ghost)
		Rest.ghost = nil
	end
end

function Rest.call_ghost(bike: string)
	Rest.no_ghost()
	local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
	if not ok then
		return
	end
	E.Make.add("ghost", "ped", E.MODEL, x, y, z + 1.2, 0, function(ped: string?)
		if ped == nil then
			vise.log("[FC] gaz : pas de pilote")
			return
		end
		if Rest.bike ~= bike or not Rest.running then
			E.Make.delete(ped)
			return
		end
		Rest.ghost = ped
		pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, false)
		pcall(call, "ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", ped, true)
		pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, true)
		pcall(call, "AUDIO::STOP_PED_SPEAKING", "h,b->", ped, true)
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", bike, true)
		pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, bike, -1)
		pcall(call, "VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", bike, true, true, false)
	end)
end

function Rest.engine(on: boolean)
	local bike = Rest.bike
	if bike == nil then
		return
	end
	Rest.running, Rest.gas = on, 0
	pcall(call, "VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", bike, on, false, not on)
	pcall(call, "VEHICLE::SET_VEHICLE_KEEP_ENGINE_ON_WHEN_ABANDONED", "h,b->", bike, on)
	pcall(call, "VEHICLE::_SET_VEHICLE_OVERRIDE_CONTROL_INPUTS", "h,b->", bike, on)
	Rest.gas_on = on
	if on then
		Rest.call_ghost(bike)
	end
end

function Rest.let_bike_go()
	local bike = Rest.bike
	Rest.no_ghost()
	if bike ~= nil and Rest.gas_on and alive(bike) then
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", bike, false)
	end
	if bike ~= nil and Rest.gas_on and alive(bike) then
		pcall(call, "VEHICLE::_SET_VEHICLE_CONTROL_INPUT_FLOAT", "h,u64,f32,i32->", bike, Rest.THROTTLE, 0, 0)
		pcall(call, "VEHICLE::_SET_VEHICLE_CONTROL_INPUT_FLOAT", "h,u64,f32,i32->", bike, Rest.BRAKE, 0, 0)
		pcall(call, "VEHICLE::_SET_VEHICLE_OVERRIDE_CONTROL_INPUTS", "h,b->", bike, false)
	end
	Rest.gas_on, Rest.gas, Rest.running = false, 0, false
end

function Rest.rev(dt: number)
	local bike = Rest.bike
	if Rest.on ~= "moto" or bike == nil or Rest.t < 1 or E.busy() then
		return
	end
	if vise.input.just_pressed("K") and not Rest.running then
		Rest.engine(true)
		Rest.gas_t = 0
		return
	end
	if not Rest.running then
		if vise.input.just_pressed("L") then
			Rest.stop()
			E.shop.start_wash(bike)
		end
		return
	end
	if vise.input.just_pressed("L") then
		Rest.let_bike_go()
		Rest.engine(false)
		return
	end
	local press = vise.input.is_down("K")
	Rest.gas = math.clamp(Rest.gas + dt * (if press then 3.5 else -4), 0, 1)
	pcall(call, "VEHICLE::_SET_VEHICLE_CONTROL_INPUT_FLOAT", "h,u64,f32,i32->", bike, Rest.THROTTLE, Rest.gas, 0)
	pcall(call, "VEHICLE::_SET_VEHICLE_CONTROL_INPUT_FLOAT", "h,u64,f32,i32->", bike, Rest.BRAKE, 1, 0)
	if press and Rest.ghost ~= nil and E.clock() - Rest.ghost_at > 0.9 then
		Rest.ghost_at = E.clock()
		pcall(call, "TASK::TASK_VEHICLE_TEMP_ACTION", "h,h,i32,i32->", Rest.ghost, bike, 31, 1100)
	elseif not press and Rest.ghost ~= nil and Rest.ghost_at > 0 then
		Rest.ghost_at = -100
		pcall(call, "TASK::TASK_VEHICLE_TEMP_ACTION", "h,h,i32,i32->", Rest.ghost, bike, 1, 300)
	end
	if press and Rest.gas_t >= 0 then
		Rest.gas_t += dt
		if Rest.gas_t > (if Rest.ghost ~= nil then 1.2 else 3) then
			Rest.gas_t = -1
			local ok, rpm = pcall(call, "VEHICLE::GET_VEHICLE_ENVEFF_SCALE", "h->f32", bike)
			local ok_v, speed = pcall(call, "ENTITY::GET_ENTITY_SPEED", "h->f32", bike)
			vise.log(string.format("[FC] coups de gaz : pilote %s, %s tours, vitesse %s", if Rest.ghost ~= nil then "oui" else "non", if ok then tostring(rpm) else "?", if ok_v then tostring(speed) else "?"))
		end
	end
end

E.hud(function()
	Rest.offer_a = math.clamp(Rest.offer_a + (if Rest.offer or Rest.on == "moto" and Rest.t > 1 then 0.12 else -0.2), 0, 1)
	local a = Rest.offer_a
	if a <= 0 then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local u = h / 100
	local function pill(x: number, wide: number, letter: string, words: string)
		local y = h * 0.84
		ui.draw_rect(x, y, wide * u, 5 * u, 0.035, 0.035, 0.042, 0.8 * a, 0.7 * u)
		ui.draw_rect(x + 1 * u, y + 0.8 * u, 3.4 * u, 3.4 * u, 1, 1, 1, a, 0.6 * u)
		ui.draw_text_px(x + 2.7 * u, y + 1.35 * u, letter, 2.2 * u, 0.05, 0.05, 0.05, a, 2, 1)
		ui.draw_text_px(x + 5.6 * u, y + 1.35 * u, words, 2.2 * u, 1, 1, 1, a, 2, 0)
	end
	if Rest.on ~= "moto" then
		pill(w / 2 - 14 * u, 28, "K", "BRICOLER MA MOTO")
	elseif not Rest.running then
		pill(w / 2 - 33 * u, 32, "K", "DÉMARRER LE MOTEUR")
		pill(w / 2 + 1 * u, 32, "L", "LAVER AU KARCHER")
	else
		pill(w / 2 - 33 * u, 38, "K", "METTRE LES GAZ (MAINTENIR)")
		pill(w / 2 + 7 * u, 26, "L", "COUPER LE MOTEUR")
	end
end)

function Rest.tinker()
	local ok, px, py, pz = WorldNav.player_coords()
	if not ok or not Runs.on_foot() then
		say_now("Descends de ta moto d'abord.", 3)
		return
	end
	local bike = Rest.bike_near or Bikes.entity
	if bike == nil or not alive(bike) or dist_to(bike, px, py) > 5 then
		local ok_f, v = pcall(call, "VISE::_POOL_FIND_NEAREST", "i32,f32,f32,f32,f32,h->h", 1, px, py, pz, 5, NO_ONE)
		bike = if ok_f and type(v) == "string" and v ~= NO_ONE then v else nil
		if bike ~= nil then
			local ok_s, seats = pcall(call, "VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", bike)
			if not ok_s or type(seats) ~= "number" or seats > 1 then
				bike = nil
			end
		end
	end
	if bike == nil then
		say_now("Mets-toi à côté d'une moto.", 3)
		return
	end
	local ok_c, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", bike)
	if not ok_c or not ok_h then
		return
	end
	Rest.begin("moto")
	Rest.bike = bike
	local sx, sy = x - math.cos(h) * 0.95, y - math.sin(h) * 0.95
	local me = player()
	pcall(call, "VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", bike, false, false, true)
	pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", me, sx, sy, pz, false, false, false, 0)
	pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", me, WorldNav.heading_between(sx, sy, x, y))
	Runs.pose(me, Runs.ANIMS.moto)
end

function Rest.tick(dt: number)
	Runs.Hand.tick(dt)
	Rest.hush.tick(dt)
	Rest.watch_bike(dt)
	Rest.rev(dt)
	E.shop.tinker(dt, if Rest.on == "moto" and Rest.t > 1 then Rest.bike else nil, Rest.running)
	if Runs.on_foot() then
		local ok, px, py, pz = WorldNav.player_coords()
		if ok then
			Rest.scan(dt, px, py, pz)
		end
	else
		Rest.near = nil
	end
	Rest.wait += dt
	if Rest.wait > 1.5 then
		Rest.wait = 0
		local ok, px, py = WorldNav.player_coords()
		if ok then
			for ped in allies do
				if dist_to(ped, px, py) < 25 and alive(ped) then
					Rest.learn(ped)
				end
			end
		end
	end
	if Rest.on == nil then
		return
	end
	if E.fighting() or not alive(player()) or E.step() == "chapel" then
		Rest.stop()
		return
	end
	Rest.t += dt
	if Rest.t < 2.5 then
		return
	end
	local ok, using = pcall(call, "PED::IS_PED_USING_ANY_SCENARIO", "h,b->b", player(), true)
	if ok and using == true then
		if Rest.lost >= 0 then
			Rest.lost = -1
			vise.log(string.format("[FC] %s : installé, essai %d", Rest.on :: string, Rest.try))
			if Rest.on == "assis" then
				Rest.learn(player())
			end
		end
	elseif Rest.on == "assis" and Rest.lost >= 0 and Rest.try < 2 and Rest.seat.pose ~= nil then
		Rest.attempt()
	else
		if Rest.lost >= 0 and Rest.on == "assis" then
			vise.log("[FC] assis : aucune place acceptée ici")
			say_now("Pas de place libre à cet endroit. Colle-toi à la chaise et réessaie.", 4)
		end
		Rest.stop()
	end
end

function Rest.target(px: number, py: number, pz: number): any
	if Rest.on ~= nil then
		return { key = "debout" .. Rest.on, text = if Rest.on == "moto" then "RANGER LA CLÉ" else "SE LEVER", entity = nil, x = px, y = py, z = pz + 0.4, run = Rest.stop }
	end
	local best, best_d = nil :: any, 1.2
	for _, s in Rest.seats do
		local d = WorldNav.dist2d(px, py, s.x, s.y)
		if d < best_d and math.abs(pz - s.z) < 1.6 and not Rest.taken(s) then
			best, best_d = s, d
		end
	end
	if best == nil and Rest.near ~= nil and not Rest.taken(Rest.near) then
		best = Rest.near
	end
	if best == nil then
		return nil
	end
	local s = best
	return { key = "chaise" .. s.x .. s.y, text = "S'ASSEOIR", entity = nil, x = s.x, y = s.y, z = s.z + 0.4, run = function()
		Rest.sit(s)
	end }
end

function Chapel.praise(name: string)
	if name == "Membre" then
		say_now("Président : Regardez-moi ce prospect. Il est arrivé ici avec rien.", 4)
		say("Vice-président : Il a fait le sale boulot, et il a jamais pleuré.", 4)
		say("Bikeuse : Il a ramassé des coups pour nous. Il en a rendu le double.", 4)
		say("Biker : Je roule avec lui quand tu veux.", 3)
		say("Sergent d'armes : Je voulais lui creuser un trou. Je me suis trompé. Une fois.", 5)
		say("Président : Alors on vote. Est-ce qu'il devient un frère ?", 4)
	elseif name == "Sergent d'armes" then
		say_now("Président : Il me faut un gars qui fait peur. Dehors, et dedans.", 4)
		say("Biker : Ceux d'en face changent de trottoir quand il passe.", 4)
		say("Bikeuse : Même moi, je lui dois plus d'argent.", 3)
		say("Vice-président : S'il cogne, c'est qu'il fallait cogner.", 4)
		say("Président : On vote. Sergent d'armes ?", 3)
	elseif name == "Vice-président" then
		say_now("Président : Si je tombe demain, il me faut quelqu'un qui tienne le club.", 5)
		say("Sergent d'armes : Il a rempli les caisses et vidé celles des autres.", 4)
		say("Biker : Les gars le suivent sans poser de questions.", 4)
		say("Président : Vice-président. On vote.", 3)
	else
		say_now("Président : J'ai fait ma route. Ce marteau, faut savoir quand le lâcher.", 5)
		say("Sergent d'armes : Y en a qu'un ici qui mérite ta chaise.", 4)
		say("Bikeuse : Il a saigné pour ce club plus que nous tous.", 4)
		say("Vice-président : Je le suivrai jusqu'en taule.", 3)
		say("Président : Alors votez. Et votez bien.", 3)
	end
	say("Vice-président : Oui.", 2)
	say("Biker : Oui !", 1.8)
	say("Bikeuse : Oui.", 1.8)
	say("Sergent d'armes : Oui. Sans hésiter.", 3)
	say("Président : Unanime.", 2.5)
	say("* Coup de marteau *", 2)
end

Runs.WORN = {}
for _, kind in { "sac", "argent", "herbe", "coke", "pilules", "meth", "cigarettes", "armes", "munitions", "outils", "dossier", "disque", "enveloppe", "telephone", "soins", "courses", "alcool", "bijoux", "collier", "ecsta", "champis", "steroides" } do
	Runs.WORN[kind] = true
end
Runs.GOODS = {
	argent = "prop_am_com_cash_strap_bagged_01a", herbe = "prop_am_com_drugs_weed_bagged_01a",
	coke = "prop_am_com_drugs_coke_bagged_01a", meth = "prop_am_com_drugs_meth_bagged_01a", pilules = "prop_am_com_drugs_pharma_bagged_01a",
} :: { [string]: string }

local BAG = E.hash("prop_am_con_bag_player_duffle_01a")
local bag_seen, bag_at = nil :: string?, -10.0
function Runs.bag(): string?
	if E.clock() - bag_at < 0.5 then
		return bag_seen
	end
	bag_at, bag_seen, Runs.bag_entity = E.clock(), nil, nil
	local ok, x, y, z = WorldNav.player_coords()
	if not ok or BAG == nil then
		return nil
	end
	local found, e = pcall(call, "OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", x, y, z, 6, BAG, 0, false)
	if not found or type(e) ~= "string" or e == NO_ONE then
		return nil
	end
	Runs.bag_entity = e
	local ok_s, state = pcall(call, "ENTITY::GET_CARRIABLE_ENTITY_STATE", "h->u32", e)
	local ok_a, held = pcall(call, "ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", e, player())
	if ok_a and held == true then
		bag_seen = "worn"
	elseif ok_s and state == 3 then
		bag_seen = "ground"
	end
	return bag_seen
end

function Runs.measure(model: any): any
	local low, high = buffer.create(16), buffer.create(16)
	if model == nil or not pcall(call, "MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", model, low, high) then
		return nil
	end
	local f = buffer.readf32
	local s = { wide = f(high, 0) - f(low, 0), long = f(high, 4) - f(low, 4), high = f(high, 8) - f(low, 8), top = f(high, 8) }
	return if s.wide > 0.001 and s.wide < 20 then s else nil
end

local function frame_of(e: string): { number }?
	local f = {}
	local ok, x, y, z = pcall(call, "ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", e, 0, 0, 0)
	if not ok or type(x) ~= "number" then
		return nil
	end
	f[1], f[2], f[3] = x, y, z
	for i = 0, 2 do
		local ok_a, ax, ay, az = pcall(call, "ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", e, if i == 0 then 1 else 0, if i == 1 then 1 else 0, if i == 2 then 1 else 0)
		if not ok_a or type(ax) ~= "number" then
			return nil
		end
		f[4 + i * 3], f[5 + i * 3], f[6 + i * 3] = ax - x, ay - y, az - z
	end
	return f
end

local function seen_from(base: { number }, f: { number }): { number }
	local out = {}
	local dx, dy, dz = f[1] - base[1], f[2] - base[2], f[3] - base[3]
	for i = 0, 2 do
		local ax, ay, az = base[4 + i * 3], base[5 + i * 3], base[6 + i * 3]
		out[1 + i] = dx * ax + dy * ay + dz * az
		for j = 0, 2 do
			out[4 + j * 3 + i] = f[4 + j * 3] * ax + f[5 + j * 3] * ay + f[6 + j * 3] * az
		end
	end
	return out
end

local function put_in(base: { number }, f: { number }): { number }
	local out = {}
	for k = 0, 3 do
		for i = 1, 3 do
			local v = if k == 0 then base[i] else 0
			for j = 0, 2 do
				v += f[1 + k * 3 + j] * base[4 + j * 3 + i - 1]
			end
			out[k * 3 + i] = v
		end
	end
	return out
end

local function angles(f: { number }): (number, number, number)
	local x = math.asin(math.clamp(f[9], -1, 1))
	return x, math.atan2(-f[6], f[12]), math.atan2(-f[7], f[8])
end

local function exists(e: string?): boolean
	if e == nil then
		return false
	end
	local ok, yes = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", e)
	return ok and yes == true
end

local Hand: any = { list = {} :: { [string]: any }, wait = 0.0 }
Runs.Hand = Hand
local HANDS = { R = "PH_R_HAND", L = "PH_L_HAND" }

local function glue(e: string, ped: string, name: string, f: { number }?)
	local rx, ry, rz = 0, 0, 0
	if f ~= nil then
		rx, ry, rz = angles(f)
	end
	local ok, bone = pcall(call, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", ped, vise.joaat(name))
	pcall(call, "ENTITY::DETACH_ENTITY", "h,b,b->", e, false, false)
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
	pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
	pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", e, ped, if ok and type(bone) == "number" then bone else -1,
		if f ~= nil then f[1] else 0, if f ~= nil then f[2] else 0, if f ~= nil then f[3] else 0, rx, ry, rz, false, false, false, false, 2)
end

function Hand.size(e: string): (number, boolean)
	local ok, model = pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", e)
	local s = if ok then Runs.measure(model) else nil
	if s == nil then
		return 0.1, false
	end
	return math.clamp(s.top, 0.02, 0.8), s.wide > s.long
end

function Hand.take(e: string, ped: string, side: string)
	Hand.list[e] = { ped = ped, bone = HANDS[side], stage = 0, on = nil }
	glue(e, ped, HANDS[side], nil)
end

function Hand.drop(e: string)
	Hand.list[e] = nil
end

function Hand.give(ped: string): boolean
	if E.gesture == nil then
		return false
	end
	pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", ped, player(), 1500)
	return E.gesture(ped)
end

function Hand.step(e: string, h: any)
	local me = h.ped
	if h.stage == 0 then
		h.stage = 1
	elseif h.stage == 1 then
		local bone, body = frame_of(e), frame_of(me)
		if bone == nil or body == nil then
			return
		end
		local top, across = Hand.size(e)
		local at = seen_from(body, bone)
		local goal = if across then { at[1], at[2], at[3] - top, 0, 1, 0, -1, 0, 0, 0, 0, 1 } else { at[1], at[2], at[3] - top, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
		glue(e, me, h.bone, seen_from(bone, put_in(body, goal)))
		h.stage = 2
	elseif me == player() then
		local v = E.vehicle_of(me)
		if v ~= h.on then
			h.on = v
			if v == nil then
				pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, true)
				h.stage = 0
				glue(e, me, h.bone, nil)
			else
				local ok, seats = pcall(call, "VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", v)
				local bike = ok and type(seats) == "number" and seats <= 1
				pcall(call, "ENTITY::DETACH_ENTITY", "h,b,b->", e, false, false)
				pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
				pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, bike)
				pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", e, v, -1, 0, -0.72, if h.bone == HANDS.L then 0.62 else 0.42, 0, 0, 0, false, false, false, false, 2)
			end
		end
	end
end

function Hand.tick(dt: number)
	Hand.wait += dt
	if Hand.wait < 0.12 then
		return
	end
	Hand.wait = 0
	for e, h in Hand.list do
		if not exists(e) or not exists(h.ped) then
			Hand.list[e] = nil
		else
			Hand.step(e, h)
		end
	end
end

function Hand.close()
	table.clear(Hand.list)
end

Runs.ROOMS = { depot_in = { place = "depot", x = -3023.2, y = 3967.2, z = 21.19, list = nil :: any } } :: { [string]: any }
function Runs.corners(key: string): { any }
	local room = Runs.ROOMS[key]
	if room.list ~= nil then
		return room.list
	end
	local nodes, found = { { x = room.x, y = room.y, z = room.z } } :: { any }, {} :: { any }
	for ring = 2, 16, 2 do
		local steps = 6 + ring
		for i = 0, steps - 1 do
			local a = i / steps * 2 * math.pi
			local x, y = room.x + math.cos(a) * ring, room.y + math.sin(a) * ring
			local z, exact = WorldNav.resolve_ground_z(x, y, room.z, room.z, { request_collision = false, probe_offsets = { 1.5 }, fallback_heights = {}, use_approx_fallback = false })
			if exact and math.abs(z - room.z) < 0.35 and not Runs.outside(x, y, z) then
				for _, n in nodes do
					local d = WorldNav.dist2d(x, y, n.x, n.y)
					if d < 5 and Runs.wall(n.x, n.y, room.z + 0.9, math.atan2(y - n.y, x - n.x), d + 0.4) == nil then
						local node = { x = x, y = y, z = z } :: any
						table.insert(nodes, node)
						for k = 0, 7 do
							local wx, wy = Runs.wall(x, y, z + 1, k * math.pi / 4, 1.7)
							if wx ~= nil and ring > 3 then
								local gap = WorldNav.dist2d(x, y, wx, wy)
								if gap > 0.5 then
									node.h = WorldNav.normalize_heading(k * math.pi / 4 - math.pi / 2)
									local move = math.max(0, gap - 0.75)
									node.x += math.cos(k * math.pi / 4) * move
									node.y += math.sin(k * math.pi / 4) * move
									table.insert(found, node)
									break
								end
							end
						end
						break
					end
				end
			end
		end
	end
	vise.log(string.format("[FC] intérieur %s : %d coins sur %d points", key, #found, #nodes - 1))
	if #found == 0 then
		for i = 2, #nodes do
			table.insert(found, nodes[i])
		end
	end
	if #found > 0 then
		room.list = found
	end
	return found
end

function Runs.corner(key: string, taken: { any }): any
	local best, best_d = nil :: any, -1
	for _, c in Runs.corners(key) do
		local d = math.random() * 2
		if #taken > 0 then
			local near_one = math.huge
			for _, o in taken do
				near_one = math.min(near_one, WorldNav.dist2d(c.x, c.y, o.x, o.y))
			end
			d += math.min(near_one, 7)
			if near_one < 1.5 then
				d = -2
			end
		end
		if d > best_d then
			best, best_d = c, d
		end
	end
	return best
end

-- Suspense music

local Hush = {
	tries = {} :: { any }, at = 1, on = nil :: any, wait = 0.0, playing = 0.0, quiet = 0.0, key = nil :: any, home = false, told = false, rounds = 0, settle = 0.0,
}
for _, name in { "GLOBAL_KILL_MUSIC", "KILL_MUSIC", "STOP_MUSIC", "MUSIC_STOP", "GENERIC_MUSIC_STOP", "FREEROAM_STOP_MUSIC", "GLOBAL_STOP_MUSIC", "SCORE_STOP" } do
	local h = vise.joaat(name) :: any
	if type(h) == "number" then
		table.insert(Hush.tries, { kind = "event", n = h, name = name })
	end
end
table.insert(Hush.tries, { kind = "flag", n = 60 })
for n = 0, 84 do
	if n ~= 60 then
		table.insert(Hush.tries, { kind = "flag", n = n })
	end
end
for n = 1, 96 do
	table.insert(Hush.tries, { kind = "switch", n = n })
end
do
	local kept = vise.storage.get("hush_key") :: any
	if type(kept) == "table" and type(kept.kind) == "string" and type(kept.n) == "number" then
		Hush.key = { kind = kept.kind, n = kept.n }
	end
	local at = vise.storage.get("hush_at") :: any
	if type(at) == "number" then
		Hush.at = math.clamp(at, 1, #Hush.tries + 1)
	end
end

function Hush.music(): boolean
	local ok, yes = pcall(call, "AUDIO::AUDIO_IS_MUSIC_PLAYING", "->b")
	return ok and yes == true
end

function Hush.set(t: any, on: boolean)
	if t.kind == "event" then
		if on then
			pcall(call, "AUDIO::TRIGGER_MUSIC_EVENT", "u32->b", t.n)
		end
	elseif t.kind == "flag" then
		pcall(call, "AUDIO::SET_AUDIO_FLAG", "i32,b->", t.n, on)
	elseif on then
		pcall(call, "AUDIO::_SPEECH_EVENT_ADD_SCRIPT_OVERRIDE", "i32,i32,b->", t.n, 3, true)
	else
		pcall(call, "AUDIO::_SPEECH_EVENT_REMOVE_SCRIPT_OVERRIDE", "i32->", t.n)
	end
end

function Hush.off()
	if Hush.on ~= nil then
		Hush.set(Hush.on, false)
		Hush.on = nil
	end
end

function Hush.tick(dt: number)
	local home = E.home() and not E.fighting()
	if home ~= Hush.home then
		Hush.home, Hush.playing, Hush.quiet, Hush.settle, Hush.told = home, 0, 0, 0, false
		if not home then
			Hush.off()
			vise.storage.set("hush_at", Hush.at)
			return
		end
		if Hush.key ~= nil then
			Hush.on = Hush.key
			Hush.set(Hush.key, true)
		end
	end
	if not home then
		return
	end
	Hush.wait += dt
	if Hush.wait < 0.25 then
		return
	end
	local step = Hush.wait
	Hush.wait = 0
	local playing = Hush.music()
	if playing then
		Hush.playing += step
		Hush.quiet = 0
	else
		Hush.quiet += step
		if Hush.on ~= nil and Hush.key == nil and Hush.playing > 0 and Hush.quiet > 1 then
			Hush.key = Hush.on
			vise.storage.set("hush_key", { kind = Hush.key.kind, n = Hush.key.n })
			vise.log(string.format("[FC] musique coupée par %s %s", Hush.key.kind, tostring(Hush.key.name or Hush.key.n)))
			Hush.playing = 0
		end
		return
	end
	if not Hush.told then
		Hush.told = true
		vise.log("[FC] musique du jeu en cours chez les tiens" .. (if Hush.key ~= nil then ", interrupteur gardé : " .. Hush.key.kind .. " " .. Hush.key.n else ""))
	end
	if Hush.key ~= nil then
		if Hush.playing > 8 then
			vise.log("[FC] musique : ce n'était pas " .. Hush.key.kind .. " " .. Hush.key.n .. ", je cherche encore")
			Hush.off()
			Hush.key, Hush.playing = nil, 0
			vise.storage.set("hush_key", nil)
		end
		return
	end
	if Hush.playing < 1.6 then
		return
	end
	Hush.off()
	Hush.playing = 0.01
	local t = Hush.tries[Hush.at]
	if t == nil then
		if Hush.rounds == 0 then
			Hush.rounds = 1
			vise.log("[FC] musique : tous les interrupteurs essayés, aucun ne la coupe")
		end
		return
	end
	if (Hush.at - 1) % 20 == 0 then
		vise.log(string.format("[FC] musique : essai %d sur %d (%s %s)", Hush.at, #Hush.tries, t.kind, tostring(t.name or t.n)))
	end
	Hush.at += 1
	Hush.on = t
	Hush.set(t, true)
end
Hush.search = Hush.tick
function Hush.tick(dt: number)
	if vise.storage.get("hush_try") == true then
		Hush.search(dt)
	end
end
Rest.hush = Hush

return Rest
end
