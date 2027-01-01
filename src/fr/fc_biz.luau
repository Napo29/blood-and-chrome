--!strict
-- Club businesses: customers, stock, prices, shares, supply runs.
return function(E: any): any
local call, player, say, say_now, near = E.call, E.player, E.say, E.say_now, E.near
local WorldNav, Runs, Make, Money, SPOTS, vehicle_of, dist_to, goal, blips = E.WorldNav, E.Runs, E.Make, E.Money, E.SPOTS, E.vehicle_of, E.dist_to, E.goal, E.blips

local Biz: any = {
	list = {
		{ key = "bar", name = "Le bar", place = "qg", rep = 15, unit = "verres", carton = 48, cost = 120, price = 8, crowd = 11, wages = 14, busy = { 18, 3 }, quiet = 0.45, from = { "liquor", "grocery" }, box = "prop_am_box_cardboard_sahara_02a_carry", works = 6000 },
		{ key = "garage", name = "Le garage", place = "garage", rep = 45, unit = "pièces", carton = 10, cost = 240, price = 65, crowd = 3.6, wages = 32, busy = { 8, 20 }, quiet = 0.4, from = { "tires" }, box = "prop_am_box_cardboard_sahara_02a_carry", works = 12000 },
		{ key = "depot", name = "L'entrepôt", place = "depot", rep = 90, unit = "caisses", carton = 16, cost = 600, price = 100, crowd = 4.5, wages = 55, busy = { 20, 6 }, quiet = 0.6, from = { "warehouse", "marina" }, box = "prop_am_box_cardboard_sahara_02a_carry", works = 22000 },
		{ key = "farm", name = "La ferme", place = "farm", rep = 150, unit = "sachets", carton = 20, cost = 900, price = 125, crowd = 6, wages = 90, busy = { 10, 23 }, quiet = 0.7, from = { "nuts", "gas" }, box = "prop_am_box_cardboard_sahara_02a_carry", works = 40000 },
	},
	state = {}, wait = 0.0, save_wait = 0.0, count = nil, ui = nil, order = nil, truck = nil,
	PRICES = { { name = "PAS CHER", sell = 0.75, crowd = 1.4, fame = 0.5 }, { name = "NORMAL", sell = 1, crowd = 1, fame = 0.2 }, { name = "CHER", sell = 1.4, crowd = 0.6, fame = -0.35 } },
	BUY = { bar = 2500, garage = 5000, depot = 10000, farm = 20000 },
	SHARES = { { rep = 0, part = 5 }, { rep = 15, part = 7.7 }, { rep = 45, part = 12 }, { rep = 90, part = 15 }, { rep = 150, part = 20 } },
	TRIP = 180,
	chest = 3000,
}

function Biz.share(): (number, number?)
	local mine, after = 5, nil :: number?
	for _, g in Biz.SHARES do
		if E.rep() >= g.rep then
			mine = g.part
		elseif after == nil then
			after = g.part
		end
	end
	return mine, after
end

function Biz.pct(part: number): string
	return (string.gsub(string.format("%.4g", part), "%.", ","))
end

function Biz.mine(b: any): boolean
	return Biz.open(b) and Biz.state[b.key].share == true
end

function Biz.spend(b: any, amount: number): boolean
	local club = math.min(Biz.chest, amount)
	local me = amount - club
	if me > 0 and not Money.take(me) then
		return false
	end
	Biz.chest -= club
	local s = Biz.state[b.key]
	s.day.spent += amount
	if me > 0 then
		s.debt += me
		say(string.format("La caisse commune n'a que %d $ : tu avances %d $. Le club te les rend à la prochaine caisse.", club, me), 5)
	end
	Biz.save()
	return true
end

local function fresh(): any
	return { clients = 0, sold = 0, earned = 0, spent = 0, lost = 0 }
end

function Biz.cap(b: any): number
	return b.carton * (6 + 6 * Biz.state[b.key].level)
end

function Biz.safe_cap(b: any): number
	return b.crowd * b.price * 60 * Biz.state[b.key].level
end

do
	local saved = vise.storage.get("biz") :: any
	for _, b in Biz.list do
		local s = if type(saved) == "table" then saved[b.key] else nil
		local ok = type(s) == "table" and type(s.safe) == "number" and type(s.stock) == "number" and type(s.level) == "number"
		local st: any = { safe = if ok then s.safe else 0, stock = 0, level = if ok then math.clamp(s.level, 1, 3) else 1, fame = 35, price = 2, day = fresh(), share = false, debt = 0 }
		Biz.state[b.key] = st
		if ok then
			st.share = s.share == true or s.v == 2 and s.level > 1
			st.debt = if type(s.debt) == "number" then math.max(0, s.debt) else 0
		end
		if ok and (s.v == 2 or s.v == 3) then
			st.stock, st.fame, st.price = s.stock, if type(s.fame) == "number" then s.fame else 35, if Biz.PRICES[s.price] ~= nil then s.price else 2
			if type(s.day) == "table" then
				for k in st.day do
					st.day[k] = if type(s.day[k]) == "number" then s.day[k] else 0
				end
			end
		else
			st.stock = math.floor(Biz.cap(b) * (if ok then math.clamp(s.stock, 0, 100) / 100 else 0.4))
		end
		st.v = 3
	end
	local chest = vise.storage.get("club_chest")
	if type(chest) == "number" then
		Biz.chest = math.max(0, chest)
	end
	local owed = vise.storage.get("biz_owed") :: any
	if type(owed) == "table" and Biz.state[owed.key] ~= nil and type(owed.units) == "number" then
		local s = Biz.state[owed.key]
		s.stock += owed.units
		vise.storage.set("biz_owed", nil)
	end
	local van = vise.storage.get("biz_truck") :: any
	if type(van) == "table" and type(van.units) == "number" and type(van.left) == "number" then
		for _, b in Biz.list do
			if b.key == van.key then
				Biz.truck = { b = b, units = van.units, left = van.left, kept = van.left }
			end
		end
	end
end

function Biz.eta(): string
	local t = Biz.truck
	if t == nil then
		return ""
	end
	local left = math.max(0, math.ceil(t.left))
	return if left == 0 then "IL ARRIVE" else string.format("%d:%02d", left // 60, left % 60)
end

local function keep_truck()
	local t = Biz.truck
	vise.storage.set("biz_truck", if t ~= nil then { key = t.b.key, units = t.units, left = t.left } else nil)
end

function Biz.save()
	vise.storage.set("biz", Biz.state)
	vise.storage.set("club_chest", math.floor(Biz.chest))
end

function Biz.open(b: any): boolean
	return E.member() and E.rep() >= b.rep
end

function Biz.hour(): number
	local ok, h = pcall(call, "CLOCK::GET_CLOCK_HOURS", "->i32")
	return if ok and type(h) == "number" then h else 12
end

function Biz.busy(b: any): boolean
	local h, a, z = Biz.hour(), b.busy[1], b.busy[2]
	return if a < z then h >= a and h < z else h >= a or h < z
end

function Biz.crowd(b: any): number
	local s = Biz.state[b.key]
	return b.crowd * (0.3 + s.fame / 70) * Biz.PRICES[s.price].crowd * (if Biz.busy(b) then 1.45 else b.quiet) * (1 + 0.35 * (s.level - 1))
end

function Biz.wages(b: any): number
	return b.wages * (1 + 0.4 * (Biz.state[b.key].level - 1))
end

function Biz.sell_price(b: any): number
	return b.price * Biz.PRICES[Biz.state[b.key].price].sell
end

function Biz.per_minute(b: any): number
	local s = Biz.state[b.key]
	return (if s.stock > 0 then Biz.crowd(b) * Biz.sell_price(b) else 0) - Biz.wages(b)
end

function Biz.fame_word(fame: number): string
	return if fame >= 85 then "ça fait la queue dehors" elseif fame >= 60 then "bien rempli" elseif fame >= 35 then "ça tourne" elseif fame >= 15 then "à moitié vide" else "désert"
end

function Biz.cheer(place: string?, amount: number)
	for _, b in Biz.list do
		if b.place == place and Biz.open(b) then
			local s = Biz.state[b.key]
			s.fame = math.clamp(s.fame + amount, 3, 100)
		end
	end
end

function Biz.check(b: any, on_site: boolean): boolean
	if not Biz.open(b) then
		say_now(string.format("%s : il faut %d de réputation (tu en as %d).", b.name, b.rep, E.rep()), 4)
		return false
	end
	if not Biz.mine(b) then
		say_now(string.format("Tu n'as pas de part dans %s. Il faut l'acheter : %d $.", string.lower(b.name), Biz.BUY[b.key]), 4)
		return false
	end
	if on_site and not near(b.place, 70) then
		say_now("Il faut être sur place : " .. SPOTS[b.place].name .. ".", 4)
		return false
	end
	return true
end

function Biz.buy_in(b: any)
	local s, price = Biz.state[b.key], Biz.BUY[b.key]
	if not Biz.open(b) or s.share then
		return
	end
	if not near(b.place, 70) then
		say_now("Il faut être sur place : " .. SPOTS[b.place].name .. ".", 4)
		return
	end
	if not Money.take(price) then
		say_now(string.format("Président : Une part, c'est %d $. Reviens avec l'argent.", price), 4)
		return
	end
	s.share = true
	Biz.chest += price
	Biz.save()
	say_now(string.format("Président : Bienvenue dans l'affaire. %s %% de chaque caisse, c'est pour toi.", Biz.pct((Biz.share()))), 6)
	say("Président : Mais faut la faire tourner. Pas de marchandise, pas d'argent.", 4)
end

function Biz.collect(b: any)
	if not Biz.check(b, true) or Biz.count ~= nil then
		return
	end
	if Biz.state[b.key].safe < 1 then
		say_now("La caisse est vide.", 3)
		return
	end
	if not Runs.on_foot() then
		say_now("Descends de ta moto d'abord.", 3)
		return
	end
	Biz.count = { b = b, left = 4 }
	Runs.pose(player(), Runs.ANIMS.inventaire)
	Runs.bar = { part = 0, text = "COMPTER LA CAISSE" }
end

function Biz.pay_out(b: any)
	local s = Biz.state[b.key]
	local total = math.floor(s.safe)
	local part = (Biz.share())
	local back = math.min(s.debt, total)
	local cut = math.floor((total - back) * part / 100)
	local club = total - back - cut
	if back + cut > 0 and not Money.give(back + cut) then
		say_now("Le jeu a refusé le paiement. La caisse n'a pas bougé.", 4)
		return
	end
	s.safe -= total
	s.debt -= back
	Biz.chest += club
	local d = s.day
	say_now(string.format("%s : %d $ en caisse. Ta part (%s %%) : %d $. Au club : %d $.", b.name, total, Biz.pct(part), cut, club), 6)
	if back > 0 then
		say(string.format("Le club te rend aussi les %d $ que tu avais avancés.", back), 4)
	end
	say(string.format("Depuis la dernière fois : %d clients, %d $ de ventes, %d $ de charges%s.", d.clients, d.earned, d.spent, if d.lost > 0 then string.format(", %d clients repartis sans rien", d.lost) else ""), 6)
	s.day = fresh()
	Biz.save()
end

function Biz.works_price(b: any): number
	return b.works * Biz.state[b.key].level
end

function Biz.upgrade(b: any)
	if not Biz.check(b, true) then
		return
	end
	local s = Biz.state[b.key]
	if s.level >= 3 then
		say_now(b.name .. " est déjà au maximum.", 3)
		return
	end
	local price = Biz.works_price(b)
	if Biz.chest < price then
		say_now(string.format("Les travaux coûtent %d $. La caisse commune n'a que %d $ : fais tourner les affaires.", price, math.floor(Biz.chest)), 5)
		return
	end
	Biz.chest -= price
	s.level += 1
	s.fame = math.min(100, s.fame + 10)
	Biz.save()
	say_now(string.format("%s passe au niveau %d : plus de clients, plus de place en réserve.", b.name, s.level), 5)
end

-- Supply runs

Runs.BAGS.carton = "prop_am_box_cardboard_05a"
Runs.NAMES.carton = "LES CARTONS"
Runs.HEAVY.carton = 0.45

local function rear(v: string): (number, number, number)
	local ok, x, y, z = pcall(call, "ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 0, -3.3, -0.4)
	if ok and type(x) == "number" then
		return x, y, z
	end
	return 0, 0, 0
end

local function there(e: string?): boolean
	if e == nil then
		return false
	end
	local ok, yes = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", e)
	return ok and yes == true
end

local bend = nil :: { left: number, done: () -> () }?
local function stoop(done: () -> (), down: boolean?)
	Runs.grab = nil
	Runs.stoop(down == true)
	bend = { left = 0.7, done = done }
end

local function bending(dt: number): boolean
	local w = bend
	if w == nil then
		return false
	end
	w.left -= dt
	if w.left <= 0 then
		bend = nil
		Runs.unpose(player())
		w.done()
	end
	return true
end

Biz.vans = { qg = { x = -2010.9, y = 3906.82, z = 24.34, h = 1.27 } } :: { [string]: any }
do
	local kept = vise.storage.get("vans") :: any
	if type(kept) == "table" then
		for key, v in kept do
			if type(v) == "table" and type(v.x) == "number" and type(v.y) == "number" and type(v.z) == "number" and type(v.h) == "number" then
				Biz.vans[tostring(key)] = { x = v.x, y = v.y, z = v.z, h = v.h, own = true }
			end
		end
	end
end

function Biz.park_here()
	local ok, x, y, z = WorldNav.player_coords()
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	local place, best = nil :: string?, 100
	for _, b in Biz.list do
		local d = WorldNav.dist2d(x, y, SPOTS[b.place].x, SPOTS[b.place].y)
		if d < best then
			place, best = b.place, d
		end
	end
	if not ok or not ok_h or place == nil then
		say_now("Il faut être près d'une affaire du club.", 3)
		return
	end
	if vehicle_of(player()) ~= nil then
		say_now("Descends d'abord : mets-toi là où tu la veux.", 3)
		return
	end
	Biz.vans[place] = { x = x, y = y, z = z - 1, h = h, own = true }
	local keep = {}
	for key, v in Biz.vans do
		if v.own then
			keep[key] = { x = v.x, y = v.y, z = v.z, h = v.h }
		end
	end
	vise.storage.set("vans", keep)
	Biz.moved = true
	say_now("La camionnette se garera ici, dans ce sens. Écarte-toi.", 4)
end

local function get_van(b: any, load: any): any
	local asked, failed = false, false
	local mark = nil :: number?
	Biz.moved = false
	return {
		hint = "Prends la camionnette du club : " .. SPOTS[b.place].name .. ".",
		enter = function()
			E.gps_to(b.place)
			say("La camionnette du club est à " .. SPOTS[b.place].name .. ".", 4)
		end,
		tick = function(_dt: number): boolean
			local r = Runs.now
			local ok, px, py = WorldNav.player_coords()
			if not ok then
				return false
			end
			if Biz.moved and (not asked or load.van ~= nil) then
				Biz.moved = false
				if load.van ~= nil and vehicle_of(player()) ~= load.van then
					Make.delete(load.van)
					load.van = nil
					if mark ~= nil then
						blips:remove_blip(mark)
					end
					asked = false
				end
			end
			if not asked then
				if not near(b.place, 75) then
					return false
				end
				local x: number?, y, z, h
				local v = Biz.vans[b.place]
				if v ~= nil and Runs.taken(v.x, v.y) == nil then
					x, y, z, h = v.x, v.y, v.z, v.h
					if WorldNav.dist2d(px, py, v.x, v.y) < 4 then
						Runs.hint = "Écarte-toi : la camionnette arrive ici."
						return false
					end
				else
					x, y, z = Runs.park(b.place)
				end
				if x == nil then
					return false
				end
				asked = true
				Make.add("run", "vehicle", "burrito", x, y, z + 0.6, h or WorldNav.heading_between(x, y, px, py), function(v: string?)
					failed = v == nil
					if v == nil then
						return
					end
					if Runs.now ~= r then
						Make.let_go(v)
						return
					end
					load.van = v
					table.insert(r.cast, v)
					Runs.copilot(v, r)
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
					E.gps_off()
					mark = goal.add(x, y, z, true)
				end)
				return false
			end
			if failed then
				Runs.fail("la camionnette est pas là.")
				return false
			end
			Runs.hint = "La camionnette est au point jaune. Grimpe."
			return load.van ~= nil and vehicle_of(player()) == load.van
		end,
	}
end

local function keep(load: any, dt: number)
	load.look = (load.look or 0) + dt
	if load.look < 0.5 then
		return
	end
	load.look = 0
	for i, e in load.boxes do
		local ok, tied = pcall(call, "ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", e, load.van)
		if ok and tied == false and there(e) then
			pcall(call, "PED::DETACH_CARRIABLE_ENTITY", "h,b,b->", e, true, true)
			pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
			pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
			Runs.stow(e, load.van, i - 1)
			vise.log(string.format("[FC] carton %d retombé, remis dans la camionnette", i))
		end
	end
end

local function drive(place: string, load: any, text: string): any
	return {
		hint = text,
		enter = function()
			E.gps_to(place)
			say(text, 5)
			Runs.trunk(load.van, false)
		end,
		tick = function(dt: number): boolean
			if not there(load.van) then
				Runs.fail("t'as perdu la camionnette, et tout ce qu'il y avait dedans.")
				return false
			end
			if load.lifted then
				keep(load, dt)
			end
			local ok, px, py = WorldNav.player_coords()
			local with = ok and dist_to(load.van, px, py) < 60
			Runs.hint = if with then text else "Tu vas où ? Retourne à la camionnette."
			return with and near(place, 45)
		end,
	}
end

local LIFTED = "prop_am_box_cardboard_sahara_02a_carry"
local function on_player(e: string): boolean
	local ok, yes = pcall(call, "ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", e, player())
	return ok and yes == true
end

local function load_up(b: any, place: string, load: any): any
	local pile = nil :: any
	local boxes: { string } = {}
	local held = nil :: string?
	local paid = false
	local lift, idle = b.box == LIFTED, 0.0
	local sliding, open_again = nil :: any, 0.0
	return {
		hint = "Recule la camionnette cul au chargement.",
		enter = function()
			Runs.BAGS.carton = b.box
			pcall(function()
				vise.anim.request_dict(Runs.LIFT[1])
				vise.anim.request_dict(Runs.LIFT[2])
			end)
			paid = load.job ~= nil
			if load.job ~= nil then
				for _, l in load.hello or {} do
					say(l, 4)
				end
				Runs.trunk(load.van, true)
			else
				say("Fournisseur : Recule jusqu'aux cartons, au point jaune. Et coupe le moteur.", 5)
			end
		end,
		tick = function(dt: number): boolean
			local r = Runs.now
			local ok, px, py, pz = WorldNav.player_coords()
			if not ok or bending(dt) then
				return false
			end
			if not there(load.van) then
				Runs.fail("t'as perdu la camionnette.")
				return false
			end
			if pile == nil then
				local x, y, z = Runs.meet_spot(place, nil, 1.6, true)
				if x == nil then
					return false
				end
				pile = { x = x, y = y, z = z }
				E.gps_off()
				goal.add(x, y, z, true)
				for i = 1, load.trips do
					local col, row, up = (i - 1) % 2, (i - 1) // 2 % 2, (i - 1) // 4
					if lift then
						row, up = (i - 1) // 2, 0
					end
					Make.add("run", "object", b.box, x + col * 0.62 - 0.3, y + row * 0.62 - 0.3, z + 0.05 + up * 0.45, 0, function(e: string?)
						if e == nil then
							return
						end
						if Runs.now ~= r then
							Make.delete(e)
							return
						end
						table.insert(r.cast, e)
						table.insert(boxes, e)
						if i <= 4 or lift then
							pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
						end
						pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
					end)
				end
				return false
			end
			local bx, by, bz = rear(load.van)
			local gap = WorldNav.dist2d(bx, by, pile.x, pile.y)
			r.waiting = WorldNav.dist2d(px, py, pile.x, pile.y) < 14
			if held == nil and load.on >= load.trips then
				Runs.grab = nil
				Runs.trunk(load.van, false)
				if load.job ~= nil then
					for _, l in load.bye or {} do
						say(l, 4)
					end
				else
					say_now("Fournisseur : C'est tout. Roule doucement, c'est fragile.", 4)
				end
				r.waiting = false
				return true
			end
			if gap > 16 then
				Runs.grab = nil
				Runs.hint = string.format("Recule encore : le cul de la camionnette est à %d m du chargement.", math.floor(gap))
				return false
			end
			if not Runs.on_foot() then
				Runs.grab = nil
				Runs.hint = "Descends. Ça va pas se charger tout seul."
				return false
			end
			if not paid then
				Runs.hint = string.format("Paie le fournisseur avec l'argent du club, au point jaune : %d $.", load.price)
				if WorldNav.dist2d(px, py, pile.x, pile.y) < 2.6 then
					Runs.grab = { x = pile.x, y = pile.y, z = pile.z + 0.9, text = string.format("PAYER %d $", load.price), run = function()
						if paid then
							return
						end
						if Biz.spend(b, load.price) then
							paid = true
							Runs.grab = nil
							Runs.trunk(load.van, true)
							say_now("Fournisseur : Le compte est bon. Sers-toi.", 3)
						else
							Runs.fail("ni le club ni toi n'avez de quoi payer la marchandise.")
						end
					end }
				else
					Runs.grab = nil
				end
				return false
			end
			if lift then
				Runs.grab = nil
				load.lifted = true
				keep(load, dt)
				if open_again > 0 then
					open_again -= dt
					if open_again <= 0 then
						Runs.trunk(load.van, true)
					end
				end
				local function stowed(e: string)
					Runs.stow(e, load.van, load.on)
					table.insert(load.boxes, e)
					load.on += 1
					if load.job == nil then
						load.owed += load.each
						vise.storage.set("biz_owed", { key = b.key, units = load.owed })
					end
				end
				if sliding ~= nil then
					sliding.t += dt
					if sliding.t > 0.3 then
						local e = sliding.e
						sliding, open_again = nil, 1.2
						if there(e) then
							pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
							stowed(e)
							Runs.unpose(player())
							vise.log(string.format("[FC] carton chargé %d / %d, encore dans les mains : %s", load.on, load.trips, tostring(on_player(e))))
						else
							load.trips -= 1
						end
					end
					return false
				end
				if held ~= nil then
					if on_player(held) then
						Runs.hint = "Porte le carton au cul de la camionnette et F pour charger."
						if WorldNav.dist2d(px, py, bx, by) < 2.2 then
							Runs.grab = { x = bx, y = by, z = pz + 0.2, text = "CHARGER LE CARTON", run = function()
								if held == nil or sliding ~= nil then
									return
								end
								Runs.grab = nil
								sliding = { e = held, t = 0.0 }
								held = nil
								pcall(call, "PED::DETACH_CARRIABLE_ENTITY", "h,b,b->", sliding.e, true, true)
							end }
						end
					else
						local e = held
						held = nil
						if there(e) and dist_to(e, bx, by) < 3.2 then
							pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
							stowed(e)
						elseif there(e) then
							table.insert(boxes, e)
						else
							load.trips -= 1
						end
					end
					return false
				end
				Runs.hint = string.format("Soulève un carton avec F et fous-le dans la camionnette : %d / %d.", load.on, load.trips)
				for i, e in boxes do
					if on_player(e) then
						table.remove(boxes, i)
						held, idle = e, 0
						return false
					end
				end
				if #boxes > 0 and load.on == 0 and WorldNav.dist2d(px, py, pile.x, pile.y) < 1.8 then
					idle += dt
					if idle > 25 then
						lift = false
						vise.log("[FC] cartons : la touche du jeu ne répond pas")
					end
				end
				return false
			end
			if held == nil then
				Runs.hint = string.format("Le chargement est au point jaune. Tout dans la camionnette : %d / %d.", load.on, load.trips)
				local e = boxes[#boxes]
				if e ~= nil and WorldNav.dist2d(px, py, pile.x, pile.y) < 2 then
					Runs.grab = { x = pile.x, y = pile.y, z = pile.z + 0.8, text = "PRENDRE " .. (load.what or "LES CARTONS"), run = function()
						stoop(function()
							table.remove(boxes)
							held = e
							Runs.load_up("carton", e)
						end)
					end }
				else
					Runs.grab = nil
				end
			else
				Runs.hint = "Fous ça au cul de la camionnette."
				if WorldNav.dist2d(px, py, bx, by) < 1.8 then
					Runs.grab = { x = bx, y = by, z = pz + 0.2, text = "CHARGER", run = function()
						Runs.grab = nil
						local e = held :: string
						held = nil
						Runs.load.kind, Runs.load.e, Runs.load.on = nil, nil, ""
						Runs.stow(e, load.van, load.on)
						table.insert(load.boxes, e)
						load.on += 1
						if load.job == nil then
							load.owed += load.each
							vise.storage.set("biz_owed", { key = b.key, units = load.owed })
						end
					end }
				else
					Runs.grab = nil
				end
			end
			return false
		end,
	}
end

local function unload(b: any, load: any): any
	local drop = nil :: any
	local held = nil :: string?
	local lift, out, idle = b.box == LIFTED, nil :: { string }?, 0.0
	local sliding = nil :: any
	return {
		hint = "Gare-toi et vide-moi ça au point jaune.",
		enter = function()
			say("Vide-moi ça au point jaune.", 4)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now
			local ok, px, py, pz = WorldNav.player_coords()
			if not ok or bending(dt) then
				return false
			end
			if held == nil and sliding == nil and #load.boxes == 0 and (out == nil or #out == 0) then
				Runs.grab = nil
				for _, l in if load.done ~= nil and not load.told then load.done else {} do
					say(l, 4)
				end
				load.told = true
				return load.job == nil or not E.talking()
			end
			if not there(load.van) then
				Runs.fail("t'as perdu la camionnette.")
				return false
			end
			if drop == nil then
				local x, y, z = Runs.meet_spot(b.place, nil, 1.4, true)
				if x == nil then
					return false
				end
				drop = { x = x, y = y, z = z, n = 0 }
				E.gps_off()
				goal.add(x, y, z, true)
			end
			local bx, by = rear(load.van)
			if WorldNav.dist2d(bx, by, drop.x, drop.y) > 22 then
				Runs.grab = nil
				Runs.hint = "Plus près, la camionnette. Point jaune."
				return false
			end
			if not Runs.on_foot() then
				Runs.grab = nil
				Runs.hint = "Descends et vide-moi ça."
				Runs.trunk(load.van, true)
				return false
			end
			r.waiting = true
			local function counted()
				drop.n += 1
				if load.job ~= nil then
					say_now(string.format("%d sur %d.", drop.n, load.trips), 2)
					return
				end
				local s = Biz.state[b.key]
				s.stock = math.min(Biz.cap(b), s.stock + load.each)
				load.owed = math.max(0, load.owed - load.each)
				vise.storage.set("biz_owed", if load.owed > 0 then { key = b.key, units = load.owed } else nil)
				Biz.save()
				say_now(string.format("+%d %s. Stock : %d / %d.", load.each, b.unit, math.floor(s.stock), Biz.cap(b)), 3)
			end
			if lift and out == nil then
				Runs.grab = nil
				Runs.hint = "Va au cul de la camionnette."
				if WorldNav.dist2d(px, py, bx, by) < 2.4 then
					Runs.grab = { x = bx, y = by, z = pz + 0.2, text = "SORTIR LES CARTONS", run = function()
						Runs.grab = nil
						local ok_v, vx, vy = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", load.van, true)
						local a = if ok_v and type(vx) == "number" then math.atan2(by - vy, bx - vx) else 0
						out = {}
						for i, e in load.boxes do
							local side, far = (i - 1) % 2 * 0.7 - 0.35, 0.3 + (i - 1) // 2 * 0.6
							pcall(call, "ENTITY::DETACH_ENTITY", "h,b,b->", e, false, false)
							pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, bx + math.cos(a) * far - math.sin(a) * side, by + math.sin(a) * far + math.cos(a) * side, pz - 0.6, false, false, false, 0)
							pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, true, true)
							pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
							table.insert(out :: { string }, e)
						end
						load.boxes = {}
					end }
				end
				return false
			elseif lift and out ~= nil then
				Runs.grab = nil
				if sliding ~= nil then
					sliding.t += dt
					if sliding.t > 0.3 then
						local e, n = sliding.e, drop.n
						sliding = nil
						if there(e) then
							pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, drop.x + n % 2 * 0.62, drop.y + n // 2 * 0.62, drop.z + 0.1, false, false, false, 0)
							pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, true, true)
							pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
							pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
						end
						Runs.unpose(player())
						counted()
					end
					return false
				end
				if held ~= nil then
					if on_player(held) then
						Runs.hint = "Porte le carton au point jaune, et F pour le poser."
						if WorldNav.dist2d(px, py, drop.x, drop.y) < 2.6 then
							Runs.grab = { x = drop.x, y = drop.y, z = drop.z + 0.5, text = "DÉCHARGER LE CARTON", run = function()
								if held == nil or sliding ~= nil then
									return
								end
								Runs.grab = nil
								sliding = { e = held, t = 0.0 }
								held = nil
								pcall(call, "PED::DETACH_CARRIABLE_ENTITY", "h,b,b->", sliding.e, true, true)
							end }
						end
						return false
					end
					local e = held
					held = nil
					if there(e) and dist_to(e, drop.x, drop.y) > 3.5 then
						table.insert(out, e)
					else
						counted()
					end
					return false
				end
				Runs.hint = string.format("Soulève un carton avec F et porte-le au point jaune. Encore %d.", #out)
				for i, e in out do
					if on_player(e) then
						table.remove(out, i)
						held, idle = e, 0
						return false
					end
				end
				if drop.n == 0 and WorldNav.dist2d(px, py, bx, by) < 2.4 then
					idle += dt
					if idle > 25 then
						lift = false
						load.boxes, out = out, nil
					end
				end
				return false
			end
			if held == nil then
				Runs.hint = string.format("Prends le chargement à l'arrière : encore %d.", #load.boxes)
				if WorldNav.dist2d(px, py, bx, by) < 1.8 then
					Runs.grab = { x = bx, y = by, z = pz + 0.2, text = "PRENDRE " .. (load.what or "LES CARTONS"), run = function()
						Runs.grab = nil
						held = table.remove(load.boxes)
						Runs.load_up("carton", held)
					end }
				else
					Runs.grab = nil
				end
			else
				Runs.hint = "Pose ça au point jaune."
				if WorldNav.dist2d(px, py, drop.x, drop.y) < 2 then
					Runs.grab = { x = drop.x, y = drop.y, z = drop.z + 0.5, text = "POSER " .. (load.what or "LES CARTONS"), run = function()
						stoop(function()
							held = nil
							local n = drop.n
							local put = Runs.load_down(drop.x + n % 2 * 0.62, drop.y + n // 2 % 2 * 0.62, drop.z + n // 4 * 0.45)
							if put ~= nil then
								table.insert(r.cast, put)
								pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", put, true)
							end
							counted()
						end, true)
					end }
				else
					Runs.grab = nil
				end
			end
			return false
		end,
	}
end

function Biz.step(st: { any }, s: any, spot: (string) -> string, words: (string) -> string): any
	if s[1] == "van" then
		Biz.trip = { job = true, trips = 0, on = 0, owed = 0, each = 0, price = 0, boxes = {}, van = nil }
		local one = get_van({ place = "qg" }, Biz.trip)
		local load, tick = Biz.trip, one.tick
		one.tick = function(dt: number): boolean
			local done = tick(dt)
			local r = Runs.now
			if r ~= nil then
				r.van = load.van
			end
			return done
		end
		return one
	end
	local load, place = Biz.trip, spot(s[2])
	if s[1] == "fetch" then
		load.trips, load.box, load.what, load.hello, load.bye = s[4], s[3], s[5], s[7], s[8]
		table.insert(st, drive(place, load, words(s[6])))
		return load_up({ box = s[3], key = "job", place = place }, place, load)
	end
	load.done = s[4]
	table.insert(st, drive(place, load, words(s[3])))
	return unload({ box = load.box, key = "job", place = place }, load)
end

function Biz.room(b: any): number
	return math.floor((Biz.cap(b) - Biz.state[b.key].stock) / b.carton + 0.25)
end

function Biz.supply(b: any, cartons: number?)
	if not Biz.check(b, false) then
		return
	end
	if E.step() ~= "idle" then
		say_now("Finis d'abord ce que tu fais.", 3)
		return
	end
	local n = math.min(cartons or 8, 12)
	local from = b.from[math.random(1, #b.from)]
	local load = { van = nil, trips = math.max(1, n // 2), each = b.carton * n / math.max(1, n // 2), on = 0, owed = 0, boxes = {}, price = b.cost * n }
	local st = {
		get_van(b, load),
		drive(from, load, "Le fournisseur t'attend à " .. SPOTS[from].name .. "."),
		load_up(b, from, load),
	}
	if math.random() < 0.25 then
		table.insert(st, Runs.fight(2, 0, "La camionnette, elle est à nous maintenant !", "Deux types veulent ta cargaison. Assomme-les."))
	end
	table.insert(st, drive(b.place, load, "Ramène la marchandise à " .. SPOTS[b.place].name .. "."))
	table.insert(st, unload(b, load))
	Runs.BAGS.carton = b.box
	bend = nil
	Runs.start({
		title = "Ravitaillement", pay = math.floor(b.cost * n * 0.15), rep = 0, stages = st, at = 1, entered = false, key = false,
		foes = {}, cast = {}, left = nil, warned = false, story = false,
		over = function()
			if not Runs.closing then
				vise.storage.set("biz_owed", nil)
			end
		end,
		won = function()
			local s = Biz.state[b.key]
			s.fame = math.min(100, s.fame + 3)
			Biz.chest = math.max(0, Biz.chest - math.floor(b.cost * n * 0.15))
			Biz.save()
			say(string.format("%s : la réserve est à %d / %d %s.", b.name, math.floor(s.stock), Biz.cap(b), b.unit), 4)
		end,
	}, "Ravitaillement : " .. b.name)
end

function Biz.deliver(b: any, n: number)
	if not Biz.check(b, false) then
		return
	end
	if Biz.truck ~= nil then
		say_now("Une livraison est déjà en route : " .. Biz.eta() .. ".", 3)
		return
	end
	local price = math.floor(b.cost * n * 1.6)
	if not Biz.spend(b, price) then
		say_now(string.format("La livraison coûte %d $. Ni le club ni toi ne les avez.", price), 4)
		return
	end
	Biz.truck = { b = b, units = b.carton * n, left = Biz.TRIP, kept = Biz.TRIP }
	keep_truck()
	say_now("Fournisseur : Mon chauffeur part. Compte trois minutes.", 4)
end

function Biz.report()
	local any_share = false
	for _, b in Biz.list do
		if Biz.mine(b) then
			local s = Biz.state[b.key]
			any_share = true
			say(string.format("%s : %d $ en caisse, %d %s, %s.", b.name, math.floor(s.safe), math.floor(s.stock), b.unit, Biz.fame_word(s.fame)), 5)
		end
	end
	say(if any_share then string.format("Ta part : %s %%. Caisse commune : %d $.", Biz.pct((Biz.share())), math.floor(Biz.chest)) else "Tu n'as de part dans aucune affaire. Va sur place et achète-la.", 5)
end

-- Menus

function Biz.page()
	local part, after = Biz.share()
	local rows = {
		{ text = "Ma part", tag = Biz.pct(part) .. " %", run = Biz.page, note = string.format("Tu touches %s %% de chaque caisse où tu as acheté ta part.%s", Biz.pct(part), if after ~= nil then string.format(" Au prochain grade : %s %%.", Biz.pct(after)) else "") },
		{ text = "La caisse commune", tag = math.floor(Biz.chest) .. " $", run = Biz.page, note = "L'argent du club. Il paie la marchandise et les travaux." },
	}
	for _, b in Biz.list do
		local s = Biz.state[b.key]
		if Biz.open(b) and not s.share then
			table.insert(rows, { text = b.name, tag = "PART : " .. Biz.BUY[b.key] .. " $  >", run = function()
				Biz.one(b)
			end, note = string.format("%s. L'affaire est au club. Achète ta part une fois, et touche %s %% de chaque caisse.", SPOTS[b.place].name, Biz.pct(part)) })
		elseif Biz.open(b) then
			table.insert(rows, {
				text = b.name, tag = math.floor(s.safe) .. " $  >", run = function()
					Biz.one(b)
				end,
				note = string.format("%s : %.0f clients par minute, %s. Stock %d / %d %s.", SPOTS[b.place].name, Biz.crowd(b), Biz.fame_word(s.fame), math.floor(s.stock), Biz.cap(b), b.unit),
			})
		else
			table.insert(rows, { text = b.name, tag = "RÉPUTATION " .. b.rep, run = Biz.page, note = "Pas encore pour toi : il faut " .. b.rep .. " de réputation." })
		end
	end
	Biz.ui.list(rows, "LES AFFAIRES DU CLUB")
end

function Biz.one(b: any)
	local s, d = Biz.state[b.key], Biz.state[b.key].day
	local here = near(b.place, 70)
	local rows = {}
	local part, after = Biz.share()
	if here and not s.share then
		table.insert(rows, { text = "Acheter ma part", tag = Biz.BUY[b.key] .. " $", run = function()
			Biz.buy_in(b)
		end, note = string.format("Une seule fois. Ensuite, %s %% de chaque caisse est pour toi, et ça monte avec ton grade.", Biz.pct(part)) })
	elseif here then
		table.insert(rows, { text = "Encaisser ma part", tag = math.floor(s.safe) .. " $", run = function()
			Biz.collect(b)
		end, note = string.format("Ta part : %s %%, soit %d $%s. Le reste va au club. Coffre plein à %d $ : après, l'argent est perdu.", Biz.pct(part), math.floor((s.safe - math.min(s.debt, s.safe)) * part / 100), if after ~= nil then string.format(" (%s %% au prochain grade)", Biz.pct(after)) else "", math.floor(Biz.safe_cap(b))) })
	else
		table.insert(rows, { text = "Y aller", tag = ">", run = function()
			Biz.ui.list({
				{ text = "Téléportation", run = function()
					Biz.ui.warp(b.place)
				end },
				{ text = "Par la route (GPS)", run = function()
					E.gps_to(b.place)
				end },
			}, string.upper(b.name))
		end, note = "Pour acheter ta part, encaisser et faire des travaux, il faut être sur place." })
	end
	if not s.share then
		Biz.ui.list(rows, string.upper(b.name))
		return
	end
	table.insert(rows, { text = "Ravitailler", tag = string.format("%d / %d  >", math.floor(s.stock), Biz.cap(b)), run = function()
		Biz.shop(b)
	end, note = string.format("Un carton fait %d %s et coûte %d $ au club. Sans stock, plus une vente, et les clients s'en vont.", b.carton, b.unit, b.cost) })
	table.insert(rows, { text = "Prix de vente", tag = Biz.PRICES[s.price].name, run = function()
		s.price = s.price % 3 + 1
		Biz.save()
		Biz.one(b)
	end, note = string.format("%.0f $ pièce. Pas cher : plus de monde. Cher : moins de monde, et le lieu perd en réputation.", Biz.sell_price(b)) })
	if s.level < 3 then
		table.insert(rows, { text = "Faire des travaux (niveau " .. s.level + 1 .. ")", tag = Biz.works_price(b) .. " $", run = function()
			Biz.upgrade(b)
		end, note = string.format("Payés par la caisse commune (%d $). Plus de clients, une réserve et un coffre plus grands.", math.floor(Biz.chest)) })
	end
	table.insert(rows, { text = "Fréquentation", tag = math.floor(s.fame) .. " / 100", run = function()
		Biz.one(b)
	end, note = string.format("%s : %.0f clients par minute, %s. Ta présence, une tournée ou une livraison font venir du monde.", Biz.fame_word(s.fame), Biz.crowd(b), if Biz.busy(b) then "heure pleine" else "heure creuse") })
	local net = Biz.per_minute(b)
	table.insert(rows, { text = "Bilan", tag = string.format("%s%d $ / min", if net >= 0 then "+" else "", math.floor(net)), run = function()
		Biz.one(b)
	end, note = string.format("Depuis la dernière caisse : %d clients, %d $ de ventes, %d $ de charges, %d clients perdus.", d.clients, d.earned, d.spent, d.lost) })
	Biz.ui.list(rows, string.upper(b.name))
end

function Biz.shop(b: any)
	local rows = {}
	local room = Biz.room(b)
	if Biz.truck ~= nil then
		table.insert(rows, { text = "Livraison en route", tag = Biz.eta(), run = function()
			Biz.shop(b)
		end, note = string.format("%s, +%d %s. Le livreur se gare devant et rentre les cartons.", Biz.truck.b.name, Biz.truck.units, Biz.truck.b.unit) })
	end
	for _, n in { 4, 8, 12 } do
		if n <= room then
			table.insert(rows, { text = n .. " cartons, en camionnette", tag = b.cost * n .. " $", run = function()
				Biz.supply(b, n)
			end, note = string.format("+%d %s. Le club paie la marchandise, et %d $ pour ton trajet. Tu charges chez le fournisseur, tu décharges ici.", b.carton * n, b.unit, math.floor(b.cost * n * 0.15)) })
		end
	end
	for _, n in { 4, 8 } do
		if n <= room then
			table.insert(rows, { text = n .. " cartons, livrés", tag = math.floor(b.cost * n * 1.6) .. " $", run = function()
				Biz.deliver(b, n)
			end, note = string.format("+%d %s dans trois minutes, sans bouger. Le temps s'affiche à l'écran. Plus cher pour le club, rien pour toi.", b.carton * n, b.unit) })
		end
	end
	if #rows == 0 then
		table.insert(rows, { text = "La réserve est pleine", run = function()
			Biz.one(b)
		end, note = "Reviens quand il restera de la place pour quatre cartons." })
	end
	Biz.ui.list(rows, "RAVITAILLER : " .. string.upper(b.name))
end

-- Per-frame update

function Biz.live(minutes: number)
	for _, b in Biz.list do
		if Biz.mine(b) then
			local s, d = Biz.state[b.key], Biz.state[b.key].day
			local want = Biz.crowd(b) * minutes * (0.7 + math.random() * 0.6)
			local sold = math.min(want, s.stock)
			s.stock -= sold
			d.clients += want
			d.sold += sold
			d.lost += want - sold
			local got = sold * Biz.sell_price(b)
			d.earned += got
			local wages = Biz.wages(b) * minutes
			d.spent += wages
			s.safe = math.clamp(s.safe + got - wages, 0, Biz.safe_cap(b))
			local change = if sold < want * 0.5 then -2.5 else Biz.PRICES[s.price].fame
			if near(b.place, 60) then
				change += 0.8
			end
			s.fame = math.clamp(s.fame + change * minutes, 3, 100)
			if s.stock < 1 and not s.told then
				s.told = true
				say(b.name .. " est à sec : plus rien à vendre. Va ravitailler.", 5)
			elseif s.stock > b.carton then
				s.told = nil
			end
		end
	end
end

function Biz.tick(dt: number)
	if not E.member() then
		return
	end
	local c = Biz.count
	if c ~= nil then
		c.left -= dt
		if E.fighting() then
			Biz.count, Runs.bar = nil, nil
			Runs.unpose(player())
		elseif c.left <= 0 then
			Biz.count, Runs.bar = nil, nil
			Runs.unpose(player())
			Biz.pay_out(c.b)
		else
			Runs.bar = { part = 1 - c.left / 4, text = "COMPTER LA CAISSE" }
		end
	end
	local t = Biz.truck
	if t ~= nil then
		t.left -= dt
		if t.kept - t.left > 5 then
			t.kept = t.left
			keep_truck()
		end
		if Runs.delivered(t) then
			Biz.truck = nil
			keep_truck()
			local s = Biz.state[t.b.key]
			s.stock = math.min(Biz.cap(t.b), s.stock + t.units)
			Biz.save()
			say(string.format("Livraison arrivée : %s, +%d %s.", t.b.name, t.units, t.b.unit), 4)
		end
	end
	Biz.wait += dt
	Biz.save_wait += dt
	if Biz.wait >= 5 then
		Biz.live(Biz.wait / 60)
		Biz.wait = 0
	end
	if Biz.save_wait >= 60 then
		Biz.save_wait = 0
		Biz.save()
	end
end

Runs.van_step = Biz.step
return Biz
end
