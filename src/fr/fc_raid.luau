--!strict
-- Attacks on club locations.
return function(E: any): any
local call, player, say, say_now, near, alive, dist_to = E.call, E.player, E.say, E.say_now, E.near, E.alive, E.dist_to
local WorldNav, Runs, Make, SPOTS, Biz = E.WorldNav, E.Runs, E.Make, E.SPOTS, E.Biz

local Raid: any = {
	now = nil :: any, next_in = 0.0, ui = nil :: any, wait = 0.0, last = nil :: string?,
	GANGS = {
		{ key = "san4san", name = "Les San4San", shout = { "Cramez-moi ce trou à motards !", "La ville vient à la campagne, les ploucs !", "Personne ne sort de là vivant !" } },
		{ key = "m7", name = "Le M7", shout = { "Le sud vous salue ! Feu !", "Vos couleurs, on va les brûler !", "Aujourd'hui, on prend tout !" } },
		{ key = "kingfishers", name = "Les Kingfishers", shout = { "On va vous donner à manger aux crabes !", "La marée monte, les motards !", "Tirez dans le tas !" } },
		{ key = "guardia", name = "Les Guardia", shout = { "Rien de personnel, messieurs. Feu !", "Mon frère vous envoie ses amitiés !", "Nettoyez-moi ça." } },
	},
	PREP = 120,
}

function Raid.plan()
	Raid.next_in = math.random(35, 65) * 60
end
do
	local kept = vise.storage.get("raid_in")
	if type(kept) == "number" and kept > 300 then
		Raid.next_in = kept
	else
		Raid.plan()
	end
end

local function clock_text(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

function Raid.travel(place: string): number
	local ok, x, y = WorldNav.player_coords()
	if not ok then
		return 240
	end
	return math.clamp(WorldNav.dist2d(x, y, SPOTS[place].x, SPOTS[place].y) * 1.4 / 22, 0, 900)
end

function Raid.enemy(): any
	local pool, sum = {}, 0
	for _, g in Raid.GANGS do
		local trust = E.Deal.trust[g.key] or 0
		if trust < 60 then
			local weight = 100 - trust
			table.insert(pool, { g = g, w = weight })
			sum += weight
		end
	end
	local pick = math.random() * sum
	for _, p in pool do
		pick -= p.w
		if pick <= 0 then
			return p.g
		end
	end
	return if #pool > 0 then pool[1].g else nil
end

function Raid.start(b: any?): boolean
	if Raid.now ~= nil then
		return false
	end
	if b == nil then
		local open = {}
		for _, one in Biz.list do
			if Biz.open(one) and (one.key ~= Raid.last or Biz.open(Biz.list[2]) == false) then
				table.insert(open, one)
			end
		end
		b = if #open > 0 then open[math.random(1, #open)] else Biz.list[1]
	end
	local gang = Raid.enemy()
	if gang == nil then
		return false
	end
	Raid.last = b.key
	local here = near(b.place, 150)
	Raid.now = { b = b, gang = gang, phase = "alert", left = (if here then 0 else Raid.travel(b.place)) + Raid.PREP, shown = E.clock(), wave = 0, foes = {}, cars = {}, props = {}, crew = {}, away = 0.0, order = 0.0, arrived = here }
	E.noise("fc/marteau.wav", 0.8)
	say_now(string.format("Sergent d'armes : %s arrivent sur %s ! On les a vus partir !", gang.name, SPOTS[b.place].name), 5)
	say(if here then "Sergent d'armes : T'es déjà là, parfait. Deux minutes, et ça pète." else "Sergent d'armes : Ramène-toi ! On t'attend pour les recevoir.", 4)
	E.gps_to(b.place)
	vise.log(string.format("[FC] attaque : %s contre %s, dans %d s", gang.key, b.key, Raid.now.left))
	return true
end

function Raid.menu()
	local r = Raid.now
	if r == nil then
		return
	end
	Raid.ui.list({
		{ text = "Y aller par la route", tag = clock_text(r.left), run = function()
			E.gps_to(r.b.place)
			r.answered = true
			say_now("Toi : J'arrive.", 2)
		end, note = "Le GPS est en place. Ils arrivent quand le compte à rebours est fini." },
		{ text = "Téléportation", tag = clock_text(Raid.PREP), run = function()
			r.answered = true
			r.left = Raid.PREP
			E.warp(r.b.place)
		end, note = "Tu es sur place tout de suite, et ils arrivent deux minutes après." },
		{ text = "Laisser les frères se débrouiller", run = function()
			r.answered, r.phase = true, "alone"
			E.gps_off()
			say_now("Sergent d'armes : Compris. On fera sans toi. On s'en souviendra.", 4)
		end, note = "Ils peuvent tenir. Ou pas. S'ils perdent, le lieu est pillé." },
	}, string.upper(r.gang.name) .. " ATTAQUENT")
end

function Raid.gates(r: any, dt: number)
	local g = r.gates
	local s = SPOTS[r.b.place]
	if g == nil then
		g = { at = 0, wait = 0, hold = 0, held = {} :: { [string]: boolean }, was = {} :: { [string]: boolean }, models = {} :: { string } }
		r.gates = g
		E.Gang.held = g.held
		for model in E.Gang.GATES do
			table.insert(g.models, (string.gsub(model, "^0X", "0x")))
		end
		for id, d in E.Gang.seen do
			if WorldNav.dist2d(d.x, d.y, s.x, s.y) < 75 then
				g.held[id], g.was[id] = true, d.was
			end
		end
	end
	g.wait -= dt
	if g.wait <= 0 and g.at < #g.models * 5 then
		g.wait = 0.1
		local model, turn = g.models[g.at % #g.models + 1], g.at // #g.models
		g.at += 1
		local cx = s.x + (if turn == 1 then 35 elseif turn == 2 then -35 else 0)
		local cy = s.y + (if turn == 3 then 35 elseif turn == 4 then -35 else 0)
		local ok, e = pcall(call, "OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", cx, cy, s.z, 45, model, 0, false)
		if ok and type(e) == "string" and e ~= E.NO_ONE then
			local ok_d, door = pcall(call, "OBJECT::_IS_PROP_A_DOOR", "h->b", e)
			local ok_i, id = false, nil :: any
			if ok_d and door == true then
				ok_i, id = pcall(call, "OBJECT::_GET_DOOR_FROM_ENTITY", "h->u64", e)
			end
			if ok_i and type(id) == "string" and id ~= "0x0000000000000000" and not g.held[id] then
				local ok_l, locked = pcall(call, "OBJECT::_IS_LOCKED_DOOR", "u64->b", id)
				g.held[id], g.was[id], g.hold = true, ok_l and locked == true, 0
				vise.log("[FC] attaque : portail ouvert " .. id)
			end
		end
	end
	g.hold -= dt
	if g.hold <= 0 then
		g.hold = 2
		for id in g.held do
			local ok, ratio = pcall(call, "OBJECT::_GET_DOOR_OPEN_RATIO", "u64->f32", id)
			if ok and type(ratio) == "number" and math.abs(ratio) < 0.85 then
				E.Gang.unlock(id)
				E.Gang.swing(id, 1)
			end
		end
	end
end

function Raid.clear_street(r: any)
	if r.cleared or r.b.place == "qg" then
		return
	end
	r.cleared = true
	local s, n = SPOTS[r.b.place], 0
	local men, women = vise.joaat("CIVMALE"), vise.joaat("CIVFEMALE")
	for _, p in E.all_peds() do
		if E.allies[p] == nil and p ~= player() and alive(p) and dist_to(p, s.x, s.y) < 90 and E.vehicle_of(p) == nil then
			local ok, group = pcall(call, "PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", p)
			if ok and (group == men or group == women) then
				n += 1
				E.flee(p)
			end
		end
	end
	vise.log(string.format("[FC] attaque : %d passants s'éloignent", n))
end

function Raid.shut(r: any)
	local g = r.gates
	E.Gang.held = nil
	if g == nil then
		return
	end
	for id in g.held do
		E.Gang.swing(id, 0)
		if g.was[id] then
			pcall(call, "OBJECT::_REQUEST_SET_DOOR_FLAGS", "u64,b,i32,i32,i32->", id, true, 1, 1, 0)
		end
	end
end

-- Preparation

local function add_guard(r: any, i: number, x: number, y: number, z: number)
	Make.add("raid", "ped", if i % 3 == 0 then E.MODELS.guard else E.MODELS.member, x, y, z, 0, function(p: string?)
		if p == nil then
			return
		end
		if Raid.now ~= r then
			Make.let_go(p)
			return
		end
		table.insert(r.crew, p)
		E.friend(p, i)
	end)
end

function Raid.prepare(r: any)
	r.phase = "prep"
	r.arrived = true
	r.left = math.max(r.left, Raid.PREP)
	E.gps_off()
	local ok, px, py, pz = WorldNav.player_coords()
	if not ok then
		return
	end
	local x, y, z
	if r.b.place == "depot" then
		local room, best = Runs.ROOMS.depot_in, math.huge
		x, y, z = room.x + 1.4, room.y + 1.2, room.z
		for _, c in Runs.corners("depot_in") do
			local d = WorldNav.dist2d(c.x, c.y, room.x, room.y)
			if d > 1.5 and d < best then
				x, y, z, best = c.x, c.y, c.z, d
			end
		end
	else
		x, y, z = Runs.meet_spot(r.b.place, nil, 1.4, true)
	end
	if x ~= nil then
		r.crate = { x = x, y = y, z = z }
		Make.add("raid", "object", "prop_am_ammo_crate_01a", x, y, z + 0.05, 0, function(e: string?)
			if e == nil then
				return
			end
			if Raid.now ~= r then
				Make.delete(e)
				return
			end
			table.insert(r.props, e)
			pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
			pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
		end)
		E.goal.add(x, y, z, false)
	end
	for i = 1, 6 do
		local gx, gy, gz = Make.around(6 + i, i * 1.57)
		add_guard(r, i, gx, gy, gz)
	end
	say_now("Sergent d'armes : Prends une arme dans la caisse, et mets-toi à couvert !", 4)
	say("Sergent d'armes : Il reste des barrières. Bloque-leur le passage.", 4)
end

function Raid.equip(r: any)
	r.armed, r.again = true, E.clock() + 10
	Runs.arm()
	say_now("Sergent d'armes : Fusil d'assaut, pistolet, et des balles. Fais-en bon usage.", 3)
end

function Raid.block(r: any)
	r.blocks = (r.blocks or 0) + 1
	local ok, x, y, z = WorldNav.player_coords()
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if not ok or not ok_h then
		return
	end
	local bx, by = x - math.sin(h) * 2, y + math.cos(h) * 2
	Make.add("raid", "object", "prop_am_barrier_concrete_01a", bx, by, z - 0.9, h, function(e: string?)
		if e == nil then
			return
		end
		if Raid.now ~= r then
			Make.delete(e)
			return
		end
		table.insert(r.props, e)
		pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
	end)
	say_now(string.format("Barrière posée. Il en reste %d.", 4 - r.blocks), 2)
end

function Raid.target(px: number, py: number): any
	local r = Raid.now
	if r == nil or r.crate == nil or WorldNav.dist2d(px, py, r.crate.x, r.crate.y) > 2.6 then
		return nil
	end
	if r.phase == "fight" or r.phase == "rest" then
		if (r.again or 0) > E.clock() then
			return nil
		end
		return { key = "recharge", text = "RECHARGER ET SE SOIGNER", entity = nil, x = r.crate.x, y = r.crate.y, z = r.crate.z + 0.9, run = function()
			Raid.equip(r)
		end }
	elseif r.phase ~= "prep" then
		return nil
	end
	return { key = "caisse" .. tostring(r.armed) .. (r.blocks or 0), text = if not r.armed then "S'ÉQUIPER" else "LA CAISSE D'ARMES", entity = nil, x = r.crate.x, y = r.crate.y, z = r.crate.z + 0.9, run = function()
		if not r.armed then
			Raid.equip(r)
			return
		end
		local rows = {} :: { any }
		if (r.blocks or 0) < 4 then
			table.insert(rows, { text = "Prendre une barrière", tag = 4 - (r.blocks or 0), run = function()
				r.carry = true
				say_now("Va où tu veux la poser, puis touche Fin.", 4)
			end, note = "Du béton. Ça arrête les balles et les voitures." })
		end
		table.insert(rows, { text = "Je suis prêt", tag = "MAINTENANT", run = function()
			r.left = math.min(r.left, 5)
		end, note = "Ils arrivent tout de suite." })
		Raid.ui.list(rows, "PRÉPARATION")
	end }
end

function Raid.key(): boolean
	local r = Raid.now
	if r == nil then
		return false
	end
	if r.carry then
		r.carry = nil
		Raid.block(r)
		return true
	end
	if r.phase == "alert" and not r.answered then
		Raid.menu()
		return true
	end
	return false
end

-- Combat

function Raid.waves(): (number, number)
	return 3, 10
end

local WASH_HOUSE = { x = -2052.3, y = 3802.3 }

function Raid.send(r: any)
	r.wave += 1
	r.phase = "fight"
	r.order = 0
	r.foes = {}
	local _, size = Raid.waves()
	local set = Runs.GANGS[r.gang.key]
	say_now("Rival : " .. r.gang.shout[(r.wave - 1) % #r.gang.shout + 1], 3)
	r.horde = Runs.horde({ at = if r.b.place == "depot" then SPOTS.depot else r.crate or SPOTS[r.b.place], total = size, most = 12, from = if r.b.place == "qg" then WASH_HOUSE else nil, owner = "raid", live = function(): boolean
		return Raid.now == r
	end, cast = r.cars, men = r.foes, crew = function(i: number): string
		return set[(i - 1) % #set + 1]
	end, mark = false })
end

function Raid.finish(won: boolean, alone: boolean?)
	local r = Raid.now
	if r == nil then
		return
	end
	Raid.now = nil
	Raid.plan()
	Make.cancel("raid")
	for _, e in r.props do
		Make.delete(e)
	end
	Raid.shut(r)
	Runs.stand_down(r.foes)
	for _, list in { r.foes, r.cars, r.old or {} } do
		for _, p in list do
			Make.let_go(p)
		end
	end
	for _, p in r.crew do
		E.unfriend(p)
		Make.let_go(p)
	end
	E.gps_off()
	E.calm()
	local s = Biz.state[r.b.key]
	local name = SPOTS[r.b.place].name
	if won then
		s.fame = math.min(100, s.fame + 8)
		if alone then
			say("Sergent d'armes : On a tenu. Sans toi. T'offres la prochaine tournée.", 4)
		else
			local pay = 200 + 100 * r.wave
			E.reward(pay, 3)
			say_now(name .. " tient toujours debout !", 4)
			say("Sergent d'armes : Regarde-les courir. Ce soir, tu paies rien.", 4)
			say(string.format("Le club te donne %d $. Réputation : +1.5.", pay), 4)
			E.happened("raid")
		end
	else
		local cash = math.floor(s.safe * 0.4)
		s.safe -= cash
		s.stock *= 0.65
		s.fame = math.max(3, s.fame - 15)
		say_now(string.format("%s s'est fait piller : %d $ en moins, et un tiers du stock.", name, cash), 6)
		say("Sergent d'armes : On va reconstruire. Et après, on ira les voir.", 4)
	end
	Biz.save()
end

function Raid.hud()
	local r = Raid.now
	if r == nil or r.phase == "alone" then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local s = h * 0.02
	local wide = h * 0.62
	local x, y = (w - wide) / 2, h * 0.035
	local beat = 0.75 + 0.25 * math.sin(E.clock() * 5)
	local title, sub = "", ""
	if r.phase == "fight" or r.phase == "rest" then
		local waves = Raid.waves()
		title = string.upper(r.gang.name) .. string.format("  -  VAGUE %d / %d", r.wave, waves)
		sub = if r.phase == "rest" then "Recharge. Ils ont des cousins." else string.format("Encore %d debout.", r.up or #r.foes)
	else
		title = string.format("ATTAQUE : %s DANS %s", string.upper(SPOTS[r.b.place].name), clock_text(r.left))
		sub = if r.carry then "Fin : poser la barrière ici" elseif r.phase == "prep" then "Prépare-toi : la caisse d'armes est au point jaune." elseif not r.answered then "Fin : répondre (route, téléportation)" else r.gang.name .. " sont en route."
	end
	ui.draw_rect(x, y, wide, s * 3.5, 0.05, 0.02, 0.02, 0.82, h * 0.006)
	ui.draw_rect(x, y, h * 0.005, s * 3.5, 0.9, 0.12, 0.1, beat)
	ui.draw_text_px(w / 2, y + s * 0.45, title, s * 1.15, 1, 0.4, 0.34, 1, 2, 1)
	ui.draw_text_px(w / 2, y + s * 2, sub, s * 0.9, 0.95, 0.93, 0.88, 1, 1, 1)
end

function Raid.tick(dt: number)
	local r = Raid.now
	if r == nil then
		if E.member() and E.rep() >= 9 and E.step() == "idle" and not E.fighting() then
			Raid.next_in -= dt
			Raid.wait += dt
			if Raid.wait > 60 then
				Raid.wait = 0
				vise.storage.set("raid_in", math.floor(Raid.next_in))
			end
			if Raid.next_in <= 0 and not Raid.start(nil) then
				Raid.plan()
			end
		end
		return
	end
	if not E.member() then
		Raid.finish(false, true)
		return
	end
	local ok, px, py = WorldNav.player_coords()
	if not ok then
		return
	end
	local on_site = near(r.b.place, 75)
	if r.phase == "alert" or r.phase == "alone" then
		r.left -= dt
		if r.phase == "alert" and on_site and E.step() == "idle" and E.settled() then
			Raid.prepare(r)
		elseif r.left <= 0 then
			Raid.finish(math.random() < 0.35, true)
		end
		return
	end
	if not alive(player()) then
		Raid.finish(false)
		return
	end
	if near(r.b.place, 170) then
		r.away = 0
	else
		r.away += dt
		if r.away > 25 then
			say_now("T'as abandonné tes frères.", 3)
			Raid.finish(false)
			return
		end
	end
	if r.old ~= nil then
		r.sweep = (r.sweep or 0) + dt
		if r.sweep > 3 then
			r.sweep = 0
			r.old = Runs.sweep(r.old)
		end
	end
	if r.phase ~= "prep" or r.left < 20 then
		Raid.gates(r, dt)
		Raid.clear_street(r)
	end
	if r.phase == "prep" then
		r.left -= dt
		if r.left < 30 and not r.warned then
			r.warned = true
			say_now("Sergent d'armes : Trente secondes ! Tout le monde à couvert !", 3)
		end
		if r.left <= 0 then
			Raid.send(r)
		end
		return
	end
	if r.phase == "rest" then
		r.left -= dt
		if r.left <= 0 then
			Raid.send(r)
		end
		return
	end
	E.hold_fight()
	r.order += dt
	local h = r.horde
	h.tick(dt)
	r.up = h.left
	local first = nil :: string?
	for _, p in r.foes do
		if first == nil and not Runs.beaten(p) then
			first = p
		end
	end
	if r.order > 5 then
		r.order = 0
		if first ~= nil then
			for i, p in r.crew do
				if alive(p) then
					E.shoot(p, if i % 2 == 0 then r.foes[(i - 1) % #r.foes + 1] else first :: string)
				end
			end
		end
	end
	if h.done then
		local waves = Raid.waves()
		if r.wave >= waves then
			Raid.finish(true)
		else
			r.old = r.old or {}
			for _, list in { r.foes, r.cars } do
				for _, p in list do
					table.insert(r.old, p)
				end
			end
			r.foes, r.cars = {}, {}
			r.phase, r.left = "rest", 12
			say_now(({ "Sergent d'armes : Ils reviennent ! Rechargez !", "Biker : C'est pas fini ! J'entends des moteurs !", "Sergent d'armes : Restez à couvert ! Y en a d'autres !" })[(r.wave - 1) % 3 + 1], 3)
		end
	end
end

function Raid.stop()
	local r = Raid.now
	if r == nil then
		return
	end
	Raid.now = nil
	Raid.shut(r)
	Make.cancel("raid")
	for _, e in r.props do
		Make.delete(e)
	end
	for _, list in { r.foes, r.cars, r.old or {} } do
		for _, p in list do
			Make.let_go(p)
		end
	end
	for _, p in r.crew do
		Make.let_go(p)
	end
	E.calm()
	vise.storage.set("raid_in", 420)
end

Runs.hold_gates, Runs.shut_gates = Raid.gates, Raid.shut

return Raid
end
