--!strict
-- Drug dealing: stash, street sales, gang buyers.
return function(E: any): any
local call, player, say, say_now, near, alive, dist_to = E.call, E.player, E.say, E.say_now, E.near, E.alive, E.dist_to
local WorldNav, Runs, Make, Money, SPOTS, Talk = E.WorldNav, E.Runs, E.Make, E.Money, E.SPOTS, E.Talk

local Deal: any = {
	GOODS = {
		{ key = "herbe", name = "herbe", tag = "HERBE", cost = 8, street = 20, bulk = 14, rep = 0 },
		{ key = "pilules", name = "cachets", tag = "CACHETS", cost = 12, street = 30, bulk = 21, rep = 9 },
		{ key = "meth", name = "meth", tag = "METH", cost = 20, street = 50, bulk = 35, rep = 24 },
		{ key = "coke", name = "coke", tag = "COKE", cost = 28, street = 70, bulk = 50, rep = 45 },
	},
	bag = {} :: { [string]: number }, debt = 0, heat = 0.0, street = false, trust = {} :: { [string]: number }, sold = 0,
	asked = {} :: { [string]: number }, book = { goods = {}, last = {} } :: any, turn = 0, swap = nil :: any, held = {} :: { [string]: number }, chat = nil :: any, mine = false, wait = 0.0, tired = 0.0, tired_x = 0.0, tired_y = 0.0, down = false, ui = nil :: any, chased = false, last_x = nil :: number?, last_y = 0.0,
}

Deal.CLIENTS = {
	{
		key = "m7", name = "Le M7", who = "Chef du M7", rep = 9, wants = { "coke", "meth", "herbe" }, mult = 1, risk = 0.22, most = 40,
		spot = { name = "le garage McClane, à Hamlet", x = -2349.5, y = -3426.3, z = 9.7 },
		boss = "g_m_m_m7mara_ldr_00", crew = { "g_m_m_m7mara_grd_00", "g_m_m_m7mara_00", "g_m_m_m7mara_01" },
		note = "Ils tiennent tout le sud. Coke, meth, herbe. Durs en affaires, mais ils paient.",
		hello = { "Chef du M7 : Un biker tout seul, à Hamlet. T'es courageux, ou t'es perdu ?", "Toi : Je suis là pour vendre. Pas pour visiter." },
		again = { { "Chef du M7 : Le motard. T'es à l'heure. J'aime bien.", "Toi : Le club est toujours à l'heure." }, { "Chef du M7 : Mes gars commencent à t'aimer. Profites-en, ça dure jamais.", "Toi : Compte, au lieu de parler." } },
		bye = { "Chef du M7 : Dis à ton président qu'on se comprend.", "Toi : Il le sait déjà." },
		bad = "Chef du M7 : T'as cru qu'on allait payer ? Attrapez-le !",
	},
	{
		key = "guardia", name = "Les frères Guardia", who = "Guardia", rep = 45, wants = { "coke" }, mult = 1.2, risk = 0.12, most = 50,
		spot = { name = "Vice Auto Customs", x = -1611.9, y = 390.0, z = 6.8 },
		boss = "g_m_m_guardia_ldr_00", crew = { "g_m_m_guardia_grd_00", "g_m_m_guardia_00" },
		note = "Costume, montre, et rien que de la coke. Ce sont eux qui paient le mieux.",
		hello = { "Guardia : On m'a dit : un homme à moto, un gilet, une odeur d'essence. Je vois.", "Toi : Et moi, on m'a dit que t'avais du fric." },
		again = { { "Guardia : Mon frère voulait qu'on change de fournisseur. Je lui ai dit non.", "Toi : T'as bien fait." }, { "Guardia : Pas de téléphone, pas de témoin. Comme d'habitude.", "Toi : Comme d'habitude." } },
		bye = { "Guardia : Un plaisir. Ne te gare plus devant la vitrine.", "Toi : Je me gare où je veux." },
		bad = "Guardia : Rien de personnel. C'est mon frère qui a choisi. Tuez-le.",
	},
	{
		key = "san4san", name = "Les San4San", who = "San4San", rep = 0, wants = { "pilules", "herbe", "meth" }, mult = 0.95, risk = 0.15, most = 30,
		spot = { name = "le garage de NE 15th Street", x = -343.4, y = 1709.1, z = 3.9 },
		boss = "g_m_m_san4san_ldr_00", crew = { "g_m_m_san4san_grd_00", "g_m_m_san4san_00" },
		note = "Ils fournissent les boîtes de Vice City. Cachets, herbe, un peu de meth.",
		hello = { "San4San : C'est toi, le mec du marais ? Fais voir ce que t'as.", "Toi : Fais voir ton argent d'abord." },
		again = { { "San4San : Les boîtes sont pleines ce week-end. J'espère que t'as rempli ton sac.", "Toi : Jusqu'en haut." }, { "San4San : La dernière fournée, ils en redemandent.", "Toi : Alors paie." } },
		bye = { "San4San : Même endroit. Même heure. On change rien.", "Toi : Si, le prix. Un jour." },
		bad = "San4San : Il est tout seul. Prenez le sac !",
	},
	{
		key = "kingfishers", name = "Les Kingfishers", who = "Kingfisher", rep = 24, wants = { "herbe", "meth", "pilules" }, mult = 0.9, risk = 0.1, most = 60,
		spot = { name = "le Paradise Garage, à Big Pine", x = -3988.6, y = -3005.9, z = 5.2 },
		boss = "g_m_m_kingfishers_ldr_00", crew = { "g_m_m_kingfishers_grd_00", "g_m_m_kingfishers_00" },
		note = "Des pêcheurs qui ne pêchent plus. Ils achètent beaucoup, un peu moins cher.",
		hello = { "Kingfisher : Coupe ton moteur, tu fais peur aux poissons.", "Toi : Y a plus de poissons ici. Y a que vous." },
		again = { { "Kingfisher : Le bateau part ce soir. Charge.", "Toi : L'argent d'abord, le bateau après." }, { "Kingfisher : Les garde-côtes dorment. Mon cousin leur a apporté à boire.", "Toi : J'aime bien ton cousin." } },
		bye = { "Kingfisher : Rentre par la côte. Y a un barrage sur la grande route.", "Toi : Merci du tuyau." },
		bad = "Kingfisher : On va garder le sac. Et on va garder la moto.",
	},
	{
		key = "flic", name = "L'adjoint Cole", who = "Adjoint Cole", rep = 15, wants = { "herbe", "pilules", "meth", "coke" }, mult = 0.7, risk = 0.06, most = 25, cop = true,
		spot = { name = "le prêteur sur gages Kowalski", x = -202.1, y = 4058.3, z = 6.8 },
		boss = "cs_dirtycop_01", crew = {},
		note = "Un flic pourri. Il paie mal, mais après lui, les stups t'oublient.",
		hello = { "Adjoint Cole : Mains sur le guidon... Je déconne. T'as mon colis ?", "Toi : T'as mon argent ?" },
		again = { { "Adjoint Cole : Ton nom est encore sorti au briefing. J'ai renversé mon café dessus.", "Toi : Continue à être maladroit." }, { "Adjoint Cole : La salle des scellés est vide. Il faut bien que je la remplisse.", "Toi : T'es un poète." } },
		bye = { "Adjoint Cole : Je t'ai jamais vu. Et ta plaque, elle est illisible.", "Toi : Prends soin de toi, Cole." },
		bad = "Adjoint Cole : Désolé. Les Affaires internes m'écoutent. Mains en l'air !",
	},
}

for _, c in Deal.CLIENTS do
	SPOTS["deal_" .. c.key] = c.spot
end

-- Saved progress

do
	local kept = vise.storage.get("deal") :: any
	if type(kept) == "table" then
		for _, g in Deal.GOODS do
			local n = if type(kept.bag) == "table" then kept.bag[g.key] else nil
			Deal.bag[g.key] = if type(n) == "number" then math.max(0, math.floor(n)) else 0
		end
		Deal.debt = if type(kept.debt) == "number" then math.max(0, kept.debt) else 0
		Deal.heat = if type(kept.heat) == "number" then math.clamp(kept.heat, 0, 100) else 0
		Deal.sold = if type(kept.sold) == "number" then kept.sold else 0
		Deal.street = kept.street == true and Deal.debt > 0
		if type(kept.book) == "table" and type(kept.book.goods) == "table" and type(kept.book.last) == "table" then
			Deal.book = kept.book
		end
		if type(kept.trust) == "table" then
			for key, v in kept.trust do
				if type(v) == "number" then
					Deal.trust[tostring(key)] = math.clamp(v, 0, 100)
				end
			end
		end
	end
end

function Deal.save()
	vise.storage.set("deal", { bag = Deal.bag, debt = Deal.debt, heat = math.floor(Deal.heat), sold = Deal.sold, trust = Deal.trust, street = Deal.street, book = Deal.book })
end

function Deal.good(key: string): any
	for _, g in Deal.GOODS do
		if g.key == key then
			return g
		end
	end
	return Deal.GOODS[1]
end

function Deal.count(): number
	local n = 0
	for _, v in Deal.bag do
		n += v
	end
	return n
end

function Deal.room(): number
	local r = E.rep()
	return (if r >= 150 then 100 elseif r >= 90 then 80 elseif r >= 45 then 60 elseif r >= 15 then 40 else 20) - Deal.count()
end

function Deal.line(key: string): any
	local t = Deal.book.goods[key]
	if type(t) ~= "table" then
		t = {}
		Deal.book.goods[key] = t
	end
	for _, k in { "took", "sold", "total", "club" } do
		t[k] = if type(t[k]) == "number" then t[k] else 0
	end
	return t
end

function Deal.note(where: string?, what: string, n: number, total: number, club: number)
	table.insert(Deal.book.last, 1, { where = where or "street", what = what, n = n, total = total, club = club })
	while #Deal.book.last > 7 do
		table.remove(Deal.book.last)
	end
end

local function usd(n: number): string
	return (if n < 0 then "-" else "") .. math.abs(n) .. " $"
end

local function each(gain: number, n: number): string
	return usd(if n > 0 then math.floor(gain / n + 0.5) else 0)
end

function Deal.sheet(): any
	local rows, sum = {}, { took = 0, sold = 0, total = 0, club = 0 } :: any
	for _, g in Deal.GOODS do
		local t = Deal.line(g.key)
		if t.took > 0 or t.sold > 0 then
			for k in sum do
				sum[k] += t[k]
			end
			table.insert(rows, { g.tag .. "  " .. t.sold .. " / " .. t.took, usd(t.total), usd(t.club), each(t.total - t.club, t.sold), usd(t.total - t.club) })
		end
	end
	local list = {}
	for _, e in Deal.book.last do
		local good = if e.what == "debt" then nil else Deal.good(e.what)
		if good ~= nil then
			table.insert(list, { e.n .. " " .. good.name .. ", " .. (if e.where == nil or e.where == "street" then "dans la rue" else e.where), usd(e.total), usd(e.club), each(e.total - e.club, e.n), usd(e.total - e.club) })
		else
			table.insert(list, { "Dette payée", "", usd(e.club), "", usd(-e.club) })
		end
	end
	local paid = if type(Deal.book.paid) == "number" then Deal.book.paid else 0
	sum.club += paid
	return {
		title = "MON CARNET",
		cols = { "VENDUS / PRIS", "ENCAISSÉ", "PART DU CLUB", "GAIN / SACHET", "BÉNÉFICE" },
		rows = rows,
		total = { "TOTAL  " .. sum.sold .. " / " .. sum.took, usd(sum.total), usd(sum.club), each(sum.total - sum.club, sum.sold), usd(sum.total - sum.club) },
		second = "DERNIÈRES VENTES", empty = "Aucune vente pour l'instant.", list = list,
		foot = {
			"La part du club, c'est le prix de la marchandise.",
			if Deal.debt >= 1 then string.format("Il te reste %d $ à rendre, pris sur tes prochaines ventes.", math.ceil(Deal.debt)) else "Tu ne dois rien au club.",
		},
	}
end

function Deal.sell(key: string, n: number, price: number, where: string): boolean
	local g = Deal.good(key)
	local have = Deal.bag[key] or 0
	n = math.min(n, have)
	local total = math.floor(n * price)
	if n <= 0 or total <= 0 then
		return false
	end
	local club = math.min(Deal.debt, n * g.cost, total)
	if total - club > 0 and not Money.give(total - club) then
		say_now("Le jeu a refusé le paiement. Tu gardes la marchandise.", 4)
		return false
	end
	Deal.bag[key] = have - n
	Deal.debt -= club
	Deal.sold += n
	local t = Deal.line(key)
	t.took = math.max(t.took, t.sold + n)
	t.sold += n
	t.total += total
	t.club += club
	Deal.note(where, key, n, total, club)
	E.Biz.chest += club
	E.Biz.save()
	Deal.save()
	say_now(string.format("%d %s vendus : %d $. Pour toi : %d $. Au club : %d $.", n, g.name, total, total - club, club), 5)
	return true
end

function Deal.lose(why: string)
	if Deal.count() == 0 then
		return
	end
	for _, g in Deal.GOODS do
		Deal.bag[g.key] = 0
	end
	Deal.street = false
	Deal.strip()
	Deal.save()
	say(why .. (if Deal.debt > 0 then string.format(" Tu dois %d $ au club.", math.floor(Deal.debt)) else ""), 6)
end

function Deal.strip()
	if not Deal.mine then
		return
	end
	Deal.mine = false
	local e = Runs.load.e
	Make.cancel("load")
	Runs.load.kind, Runs.load.e, Runs.load.on, Runs.load.making = nil, nil, "", false
	if e ~= nil then
		Make.delete(e)
	end
end

-- Street sales

local LINES = {
	ask = { "Toi : T'as besoin de quelque chose ? J'ai de quoi passer une bonne soirée.", "Toi : Hé. Tu cherches un truc à fumer, à gober ?", "Toi : Regarde pas les flics, regarde-moi. T'achètes ?", "Toi : J'ai du bon. Pas coupé. Vite, décide-toi.", "Toi : Le Final Chapter te propose une petite douceur." },
	yes = { "Client : Parle moins fort... Ouais. Donne.", "Client : C'est de la bonne, au moins ?", "Client : Enfin ! Ça fait deux jours que je cherche.", "Client : Pour mon pote. C'est pour mon pote.", "Client : Vite, ma femme est dans la voiture.", "Client : Le gilet, c'est un vrai ? ... Ok, ok. Je prends." },
	done = { "Toi : Et tu m'as jamais vu.", "Toi : Reviens quand tu veux. Pas trop vite.", "Toi : Un plaisir. Dégage.", "Toi : Si on te demande, c'est du sucre." },
	no = { "Client : Non merci. Je cours, moi.", "Client : T'es malade ? Je suis prof !", "Client : Laisse-moi tranquille.", "Client : J'ai arrêté. Hier.", "Client : Pas à ce type de gars, désolé.", "Client : Ma mère habite juste là !" },
	haggle = { "Client : Trop cher. Je t'en donne la moitié.", "Client : J'ai pas autant. On s'arrange ?", "Client : Le mec du coin d'à côté est moins cher." },
	rob = { "Client : Montre le sac... Donne-moi tout ça !", "Client : T'es tout seul, le motard ? Mauvaise idée." },
	snitch = { "Client : C'est une blague ? J'appelle la police !", "Client : Oui, allô ? Un biker essaie de me vendre de la drogue !" },
	undercover = { "Client : Ça m'intéresse. Beaucoup. Police, bouge plus !" },
	gang = { "Client : Des couleurs que je connais. Combien pour le lot ?", "Client : Le club vend encore ici ? Montre." },
}

local function any(list: { string }): string
	return list[math.random(1, #list)]
end

function Deal.wanted(): number
	local ok, n = pcall(call, "PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player())
	return if ok and type(n) == "number" then n else 0
end

function Deal.stars(n: number)
	if Deal.wanted() < n then
		pcall(call, "PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", player(), n)
	end
end

function Deal.warm(n: number)
	local before = Deal.heat
	Deal.heat = math.clamp(Deal.heat + n, 0, 100)
	if before < 60 and Deal.heat >= 60 then
		say("Les stups commencent à parler de toi. Va voir l'adjoint Cole, ou fais-toi oublier.", 6)
	end
end

local function first_good(): any
	local best = nil :: any
	for _, g in Deal.GOODS do
		local n = Deal.bag[g.key] or 0
		if n > 0 and (best == nil or n * (0.5 + math.random()) > (Deal.bag[best.key] or 0) * (0.5 + math.random())) then
			best = g
		end
	end
	return best
end

function Deal.passer(px: number, py: number): string?
	if not Deal.street or Deal.count() == 0 or Deal.chat ~= nil then
		return nil
	end
	local best, best_d = nil :: string?, 2.3
	for ped, gang in E.known do
		if not gang and Deal.asked[ped] == nil then
			local d = dist_to(ped, px, py)
			if d < best_d and alive(ped) and E.vehicle_of(ped) == nil then
				local ok, human = pcall(call, "PED::IS_PED_HUMAN", "h->b", ped)
				if ok and human == true then
					best, best_d = ped, d
				end
			end
		end
	end
	return best
end

function Deal.target(px: number, py: number): any
	local ped = Deal.passer(px, py)
	if ped == nil then
		return nil
	end
	if Deal.held[ped] == nil then
		Deal.hold(ped, true)
	end
	return { key = "client" .. ped, text = "PROPOSER DE LA CAME", entity = ped, x = 0, y = 0, z = 0, run = function()
		Deal.offer(ped)
	end }
end

function Deal.offer(ped: string)
	local ok, px, py = WorldNav.player_coords()
	if not ok or Deal.chat ~= nil or not alive(ped) then
		return
	end
	if Deal.wanted() > 0 then
		say_now("Pas maintenant : les flics te cherchent.", 3)
		return
	end
	Deal.asked[ped] = E.clock()
	if WorldNav.dist2d(px, py, Deal.tired_x, Deal.tired_y) > 220 then
		Deal.tired, Deal.tired_x, Deal.tired_y = 0, px, py
	end
	Deal.tired += 1
	local h = E.Biz.hour()
	local night = h >= 20 or h < 5
	local r = math.random()
	local bad = 0.03 + Deal.heat * 0.0015 + math.max(0, Deal.tired - 8) * 0.01
	local kind: string
	if r < bad then
		kind = if Deal.heat > 50 and math.random() < 0.5 then "undercover" else "snitch"
	elseif r < bad + 0.05 then
		kind = "rob"
	elseif r < bad + 0.05 + (if night then 0.6 else 0.46) - math.min(0.25, Deal.tired * 0.012) then
		kind = "yes"
	elseif r < bad + 0.8 then
		kind = if math.random() < 0.35 then "haggle" else "no"
	else
		kind = "no"
	end
	Talk.cast["Client"] = ped
	Deal.hold(ped, true)
	pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", ped, true, false)
	pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", ped, player(), 8000)
	pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", player(), ped, 1200)
	local step = false
	local ok_c, cx, cy, cz = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if ok_c and kind ~= "snitch" and kind ~= "no" then
		local d = WorldNav.dist2d(px, py, cx, cy)
		if d > 1.15 then
			step = true
			pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", ped, px + (cx - px) / d * 0.85, py + (cy - py) / d * 0.85, cz, 1, E.NO_ONE, false, 0, -1)
		end
	end
	Deal.warm_hands(ped)
	say_now(any(LINES.ask), 3)
	say(any((LINES :: any)[kind]), 3)
	Deal.chat = { ped = ped, kind = kind, left = 3, near = step }
end

function Deal.hold(ped: string, on: boolean)
	pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, on)
	Deal.held[ped] = if on then 0 else nil
end

function Deal.leave(ped: string)
	if alive(ped) then
		pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", ped, true, false)
		pcall(call, "TASK::TASK_WANDER_STANDARD", "h,f32,i32->", ped, 10, 10)
	end
end

function Deal.free(dt: number)
	local ok, x, y = WorldNav.player_coords()
	for ped, since in Deal.held do
		Deal.held[ped] = since + dt
		if not alive(ped) then
			Deal.held[ped] = nil
		elseif E.fighting() or since > 45 or (ok and (Deal.chat == nil or Deal.chat.ped ~= ped) and dist_to(ped, x, y) > 15) then
			Deal.hold(ped, false)
		end
	end
end

local G = "gameplay@gestures@amb@"
Deal.HANDS = {
	jason = { dict = G .. "jason@standing", "j_pos_punct_frontmid_r_001", "j_pos_appease_frontmid_r_001", "j_pos_greet_fronthigh_r_001" },
	lucia = { dict = G .. "lucia@standing", "lu_ann_greet_frontmid_r_001", "lu_neutr_greet_frontmid_r_002", "lu_neutr_comehere_frontlow_r_001" },
	man = { dict = G .. "male@common@standing", "m_pos_greet_frontmid_r_001", "m_pos_greet_frontmid_r_003", "m_neu_greet_frontmid_r_001" },
	woman = { dict = G .. "female@common@standing", "f_pos_greet_frontmid_r_001", "f_pos_greet_frontmid_r_007", "f_pos_greet_frontmid_r_012" },
} :: any

local function male(ped: string): boolean
	local ok, man = pcall(call, "PED::IS_PED_MALE", "h->b", ped)
	return not (ok and man == false)
end

local function hands_of(ped: string, mine: boolean): any
	return if mine then (if male(ped) then Deal.HANDS.jason else Deal.HANDS.lucia) else (if male(ped) then Deal.HANDS.man else Deal.HANDS.woman)
end

function Deal.warm_hands(ped: string)
	pcall(function()
		vise.anim.request_dict(hands_of(player(), true).dict)
		vise.anim.request_dict(hands_of(ped, false).dict)
	end)
end

function Deal.gesture(ped: string): boolean
	Deal.turn = Deal.turn % 3 + 1
	local mine, his = hands_of(player(), true), hands_of(ped, false)
	return (pcall(function()
		local opts = { upper_body = true, secondary = true, blend_in = 0.2, blend_out = 0.3, timeout = 1 }
		vise.anim.play(player(), mine.dict, mine[Deal.turn], opts)
		vise.anim.play(ped, his.dict, his[Deal.turn], opts)
	end))
end

function Deal.shake(ped: string, goods: string?)
	Deal.gesture(ped)
	vise.log(string.format("[FC] serrage de main %d", Deal.turn))
	local _, px, py, pz = WorldNav.player_coords()
	local swap: any = { from = ped, left = 1.0, props = {} }
	Deal.swap = swap
	for i, model in { goods or "", Runs.GOODS.argent } do
		if model ~= "" then
			Make.add("deal", "object", model, px, py, pz - 0.6, 0, function(o: string?)
				if o == nil then
					return
				end
				if Deal.swap ~= swap then
					Make.delete(o)
					return
				end
				swap.props[i] = o
				Runs.hold(o, if (i == 1) == (swap.left > 0) then player() else ped, 0)
			end)
		end
	end
end

function Deal.pass(dt: number)
	local w = Deal.swap
	if w ~= nil and w.left > 0 then
		w.left -= dt
		if w.left <= 0 and alive(w.from) then
			for i, o in w.props do
				Runs.hold(o, if i == 1 then w.from else player(), 0)
			end
		end
	end
end

function Deal.part()
	local w = Deal.swap
	Deal.swap = nil
	if w ~= nil then
		for _, o in w.props do
			Make.delete(o)
		end
	end
end

local function pay_small(ped: string, cut: number)
	local g = first_good()
	if g == nil then
		return
	end
	local n = math.min(Deal.bag[g.key], math.random(1, 3))
	if Deal.sell(g.key, n, g.street * cut * (0.9 + math.random() * 0.25), "street") then
		Deal.shake(ped, Runs.GOODS[g.key])
		Deal.chat = { ped = ped, kind = "after", left = 2.3 }
		say(any(LINES.done), 2.5)
		Deal.warm(2)
	end
end

function Deal.settle(c: any)
	local ped = c.ped
	Deal.chat = nil
	if c.kind == "after" then
		Deal.part()
		Deal.leave(ped)
		return
	end
	if not alive(ped) or dist_to(ped, select(2, WorldNav.player_coords())) > 7 then
		Deal.leave(ped)
		return
	end
	if c.kind == "yes" then
		pay_small(ped, 1)
	elseif c.kind == "haggle" then
		local g = first_good()
		if g ~= nil then
			Deal.ui.list({
				{ text = "D'accord, moitié prix", tag = string.format("%d $ LE SACHET", math.floor(g.street * 0.55)), run = function()
					if alive(ped) then
						pay_small(ped, 0.55)
					end
				end, note = "Tu gagnes peu, mais c'est vendu." },
				{ text = "Le prix, c'est le prix", run = function()
					if math.random() < 0.4 and alive(ped) then
						say_now("Client : Ok, ok... Donne.", 2.5)
						pay_small(ped, 1)
					else
						say_now("Client : Alors garde-le.", 2.5)
						Deal.leave(ped)
					end
				end, note = "Il peut céder, ou partir." },
			}, "IL NÉGOCIE")
		end
	elseif c.kind == "no" then
		Deal.leave(ped)
	elseif c.kind == "rob" then
		Deal.hold(ped, false)
		say_now("Il veut ton sac. Défends-toi, ou tire-toi.", 3)
		E.attack(ped)
		Deal.warm(3)
	elseif c.kind == "snitch" then
		Deal.warm(8)
		Deal.hold(ped, false)
		E.flee(ped)
		Deal.stars(1)
	elseif c.kind == "undercover" then
		Deal.warm(12)
		Deal.stars(2)
	end
end

-- Gang buyers

function Deal.trusted(c: any): number
	return Deal.trust[c.key] or 0
end

function Deal.trust_word(v: number): string
	return if v >= 75 then "comme la famille" elseif v >= 45 then "ils te respectent" elseif v >= 20 then "ils te connaissent" else "ils se méfient"
end

function Deal.meet(c: any)
	if E.step() ~= "idle" then
		say_now("Finis d'abord ce que tu fais.", 3)
		return
	end
	local has = false
	for _, k in c.wants do
		has = has or (Deal.bag[k] or 0) > 0
	end
	if not has then
		say_now("Tu n'as rien qui les intéresse dans ton sac.", 4)
		return
	end
	local place = "deal_" .. c.key
	local boss, crew, spot = nil :: string?, {} :: { string }, nil :: any
	local phase, raised, wait, pending, sold = "far", false, 0.0, 0, false
	local mult = c.mult * (1 + Deal.trusted(c) * 0.0025)
	local trap = math.random() < c.risk * (1 - Deal.trusted(c) / 125)
	local stage: any
	local function price(g: any): number
		return g.bulk * mult
	end
	local function close_deal(key: string, n: number)
		if trap then
			phase = "trap"
			say_now(c.bad, 3.5)
			return
		end
		local g = Deal.good(key)
		if Deal.sell(key, n, price(g), c.name) then
			sold = true
			Deal.trust[c.key] = math.min(100, Deal.trusted(c) + 3 + n * 0.12)
			Deal.warm(if c.cop then 0 else 3)
			Deal.save()
			if Deal.count() == 0 then
				phase = "drop"
			else
				stage.offer()
			end
		end
	end
	stage = {
		hint = "Va au rendez-vous : " .. c.spot.name .. ".",
		enter = function()
			E.gps_to(place)
			say("Le rendez-vous : " .. c.spot.name .. ". Garde la moto pas loin.", 5)
		end,
	}
	function stage.offer()
		local rows = {}
		for _, k in c.wants do
			local g = Deal.good(k)
			local n = math.min(Deal.bag[k] or 0, c.most)
			if n > 0 then
				table.insert(rows, { text = "Vendre " .. n .. " " .. g.name, tag = math.floor(price(g) * n) .. " $", run = function()
					close_deal(k, n)
				end, note = string.format("%.0f $ le sachet. Le club en récupère %d.", price(g), g.cost) })
			end
		end
		if not raised and #rows > 0 then
			table.insert(rows, { text = "Demander plus", run = function()
				raised = true
				if math.random() < 0.45 + Deal.trusted(c) * 0.004 then
					mult *= 1.15
					say_now(c.who .. " : ... Quinze pour cent de plus. Pas un dollar de mieux.", 3.5)
				else
					mult *= 0.93
					say_now(c.who .. " : Tu te fous de moi ? Le prix vient de baisser.", 3.5)
				end
				stage.offer()
			end, note = "S'ils te font confiance, ça passe. Sinon, le prix baisse." })
		end
		table.insert(rows, { text = if sold then "On a fini" else "Je garde ma marchandise", run = function()
			phase = if sold then "drop" else "leave"
		end })
		Deal.ui.list(rows, string.upper(c.name))
		phase = "talk"
	end
	stage.tick = function(dt: number): boolean
		local r = Runs.now
		local ok, px, py = WorldNav.player_coords()
		if not ok then
			return false
		end
		if phase == "far" then
			if not near(place, 60) then
				return false
			end
			local x, y, z = Runs.meet_spot(place, nil, 1.6)
			if x == nil then
				return false
			end
			spot = { x = x, y = y, z = z }
			phase = "wait"
			local h = WorldNav.heading_between(x, y, px, py)
			local function add(model: string, ax: number, ay: number, lead: boolean)
				pending += 1
				Make.add("run", "ped", model, ax, ay, z + 1, h, function(p: string?)
					pending -= 1
					if p == nil then
						return
					end
					if Runs.now ~= r then
						Make.let_go(p)
						return
					end
					table.insert(r.cast, p)
					pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
					Runs.pose(p, Runs.POSES[if lead then 2 else 4])
					if lead then
						boss = p
						Talk.contact = p
						Talk.cast[c.who] = p
					else
						pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", p, E.GUNS[#crew % #E.GUNS + 1], 1)
						table.insert(crew, p)
					end
				end)
			end
			add(c.boss, x, y, true)
			for i, model in c.crew do
				if i <= 2 then
					local a = h + math.pi / 2 * (if i == 1 then 1 else -1)
					add(model, x - math.sin(a) * 1.9 + math.sin(h) * 0.8, y + math.cos(a) * 1.9 - math.cos(h) * 0.8, false)
				end
			end
			E.gps_off()
			E.goal.add(x, y, z, true)
			return false
		end
		if boss == nil then
			if phase == "wait" and pending == 0 then
				Runs.fail("personne n'est venu au rendez-vous.")
			end
			return false
		end
		if phase ~= "trap" and phase ~= "fight" and not alive(boss) then
			Deal.trust[c.key] = 0
			Deal.save()
			Runs.fail("leur chef est mort. Ils s'en souviendront.")
			return false
		end
		local d = WorldNav.dist2d(px, py, spot.x, spot.y)
		if phase == "wait" then
			Runs.hint = "Va parler à " .. c.who .. ", au point jaune."
			r.waiting = d < 8
			if d < 2.8 and Runs.on_foot() then
				Runs.grab = { x = spot.x, y = spot.y, z = spot.z + 1.1, text = "PARLER AFFAIRES", run = function()
					Runs.grab = nil
					phase = "hello"
					local lines = if Deal.trusted(c) < 5 then c.hello else c.again[math.random(1, #c.again)]
					for _, l in lines do
						say(l, 3.6)
					end
				end }
			else
				Runs.grab = nil
			end
		elseif phase == "hello" then
			Runs.hint = nil
			if not E.talking() then
				stage.offer()
			end
		elseif phase == "talk" then
			Runs.hint = "Fais ton choix, ou reviens lui parler."
			if d > 9 and not Deal.ui.open() then
				phase = if sold then "drop" else "leave"
			elseif not Deal.ui.open() and d < 2.8 and Runs.on_foot() then
				Runs.grab = { x = spot.x, y = spot.y, z = spot.z + 1.1, text = "REPRENDRE LA DISCUSSION", run = stage.offer }
			end
		elseif phase == "drop" then
			Runs.grab = nil
			if Deal.count() == 0 then
				Runs.load_down(0, 0, 0)
				Deal.mine = false
				if boss ~= nil and alive(boss) then
					Runs.Hand.give(boss)
				end
			end
			for _, l in c.bye do
				say(l, 3.4)
			end
			if c.cop then
				Deal.heat = 0
				pcall(call, "PLAYER::CLEAR_PLAYER_WANTED_LEVEL", "h->", player())
				say("Les stups t'ont oublié. Pour cette fois.", 4)
				Deal.save()
			end
			phase = "end"
		elseif phase == "leave" then
			Runs.grab = nil
			say_now(c.who .. " : Tu m'as fait venir pour rien.", 3)
			Deal.trust[c.key] = math.max(0, Deal.trusted(c) - 4)
			Deal.save()
			phase = "end"
		elseif phase == "end" then
			return not E.talking()
		elseif phase == "trap" then
			Runs.grab = nil
			Runs.hint = if c.cop then "Fuis ! C'était un piège." else "C'était un piège ! Couche-les et garde ta marchandise."
			phase = "fight"
			if c.cop then
				Deal.stars(3)
				return true
			end
			table.insert(crew, boss)
			for _, p in crew do
				table.insert(r.foes, p)
				Runs.unpose(p)
				E.attack(p)
			end
		elseif phase == "fight" then
			E.hold_fight()
			wait += dt
			local up = 0
			for _, p in crew do
				if not Runs.beaten(p) and dist_to(p, px, py) < 120 then
					up += 1
					if wait > 5 then
						E.attack(p)
					end
				end
			end
			if wait > 5 then
				wait = 0
			end
			if up == 0 then
				Deal.trust[c.key] = 0
				Deal.save()
				local loot = 120 + 20 * math.random(1, 12)
				say_now("Ils voulaient te voler. C'est toi qui fouilles leurs poches.", 4)
				Money.give(loot)
				return true
			end
		end
		return false
	end
	Runs.start({
		title = c.name, pay = 0, rep = 0, stages = { stage }, at = 1, entered = false, key = false, foes = {}, cast = {}, left = nil, warned = false, story = false,
		over = function()
			Deal.save()
		end,
	}, "Rendez-vous : " .. c.name)
end

-- Menus

function Deal.take(g: any, n: number)
	local place = E.place()
	if place == nil then
		say_now("La came est dans les QG du club. Va dans l'un d'eux.", 4)
		return
	end
	if E.rep() < g.rep then
		say_now(string.format("Sergent d'armes : La %s, c'est à partir de %d de réputation.", g.name, g.rep), 4)
		return
	end
	n = math.min(n, Deal.room())
	if n <= 0 then
		say_now("Ton sac est plein.", 3)
		return
	end
	if Deal.count() == 0 and Deal.debt > 0 then
		say_now(string.format("Sergent d'armes : Tu dois encore %d $. Paie d'abord.", math.floor(Deal.debt)), 4)
		return
	end
	Deal.bag[g.key] = (Deal.bag[g.key] or 0) + n
	Deal.debt += n * g.cost
	Deal.line(g.key).took += n
	Deal.save()
	say_now(string.format("%d %s dans ta bandoulière. Vends-la : Fin > Le deal. Le club prendra %d $ sur tes ventes.", n, g.name, math.floor(Deal.debt)), 7)
	say(({ "Sergent d'armes : Tu goûtes pas. Tu perds rien. Tu reviens avec l'argent.", "Sergent d'armes : Si tu te fais prendre, elle est à toi, pas à nous.", "Sergent d'armes : Compte tes sachets. Moi, je les ai comptés." })[math.random(1, 3)], 4)
end

function Deal.give_back()
	local n, value = Deal.count(), 0
	for _, g in Deal.GOODS do
		value += (Deal.bag[g.key] or 0) * g.cost
		local t = Deal.line(g.key)
		t.took = math.max(t.sold, t.took - (Deal.bag[g.key] or 0))
		Deal.bag[g.key] = 0
	end
	Deal.debt = math.max(0, Deal.debt - value)
	Deal.street = false
	Deal.strip()
	Deal.save()
	say_now(string.format("%d sachets rendus au club.", n), 3)
end

function Deal.pay_debt()
	local due = math.ceil(Deal.debt)
	if not Money.take(due) then
		say_now(string.format("Il te faut %d $.", due), 3)
		return
	end
	E.Biz.chest += due
	E.Biz.save()
	Deal.book.paid = (if type(Deal.book.paid) == "number" then Deal.book.paid else 0) + due
	Deal.note("", "debt", 0, 0, due)
	Deal.debt = 0
	Deal.save()
	say_now("Sergent d'armes : On est quittes. Pour l'instant.", 3)
end

function Deal.shelf()
	local rows = {}
	for _, g in Deal.GOODS do
		if E.rep() < g.rep then
			table.insert(rows, { text = g.tag, tag = "RÉPUTATION " .. g.rep, run = Deal.shelf, note = "Le club ne te confie pas encore ça." })
		else
			local n = math.min(10, math.max(1, Deal.room()))
			table.insert(rows, { text = g.tag, tag = "+" .. n, run = function()
				Deal.take(g, n)
				Deal.shelf()
			end, note = string.format("Tu en as %d. Rue : %d $ le sachet. En gros : %d $. Le club veut %d $.", Deal.bag[g.key] or 0, g.street, g.bulk, g.cost) })
		end
	end
	Deal.ui.list(rows, string.format("LA RÉSERVE (PLACE : %d)", math.max(0, Deal.room())))
end

function Deal.contacts()
	local rows = {}
	for _, c in Deal.CLIENTS do
		if E.rep() < c.rep then
			table.insert(rows, { text = c.name, tag = "RÉPUTATION " .. c.rep, run = Deal.contacts, note = "Ils ne te connaissent pas encore." })
		else
			table.insert(rows, { text = c.name, tag = math.floor(Deal.trusted(c)) .. " %  >", run = function()
				Deal.meet(c)
			end, note = c.note .. " Confiance : " .. Deal.trust_word(Deal.trusted(c)) .. "." })
		end
	end
	Deal.ui.list(rows, "LES CONTACTS")
end

function Deal.page()
	local parts = {}
	for _, g in Deal.GOODS do
		local n = Deal.bag[g.key] or 0
		if n > 0 then
			table.insert(parts, n .. " " .. g.name)
		end
	end
	local rows = {
		{ text = "Dans mon sac", tag = tostring(Deal.count()), run = Deal.page, note = if #parts > 0 then table.concat(parts, ", ") .. "." else "Rien. La came se prend dans un QG, à crédit." },
	} :: { any }
	if E.place() ~= nil then
		table.insert(rows, { text = "Prendre de la came", tag = ">", run = Deal.shelf, note = "À crédit : le club récupère sa part à chaque vente." })
		if Deal.count() > 0 then
			table.insert(rows, { text = "Rendre ce qui reste", run = Deal.give_back, note = "Ta dette baisse d'autant." })
		end
	end
	if Deal.count() > 0 then
		table.insert(rows, { text = "Vendre aux passants", tag = if Deal.street then "OUI" else "NON", run = function()
			Deal.street = not Deal.street
			if Deal.street then
				say_now("Va voir un passant en ville, à pied, et appuie sur F. La nuit, ça marche mieux.", 5)
			end
			Deal.save()
			Deal.page()
		end, note = "Le prix de la rue est le meilleur. Mais un passant peut appeler les flics, ou en être un." })
	end
	table.insert(rows, { text = "Les contacts", tag = ">", run = Deal.contacts, note = "Le M7, les Guardia, les San4San, les Kingfishers, et un flic pourri. Ils achètent en gros." })
	local due = Deal.debt >= 1
	table.insert(rows, { text = "Payer ce que je dois", tag = math.ceil(Deal.debt) .. " $", run = if due then Deal.pay_debt else Deal.page,
		note = if due then "Le club se sert déjà sur chaque vente. Utile si tu as perdu la marchandise." else "Tu es à jour. Le club a pris sa part sur tes ventes." })
	table.insert(rows, { text = "Les stups", tag = math.floor(Deal.heat) .. " / 100", run = Deal.page, note = "Plus c'est haut, plus tu tombes sur des balances. Ça baisse avec le temps, ou grâce à l'adjoint Cole." })
	Deal.ui.list(rows, "LE DEAL")
	Deal.ui.side(Deal.sheet())
end

-- Per-frame update

function Deal.tick(dt: number)
	if not E.member() then
		if Deal.mine then
			Deal.strip()
		end
		return
	end
	local c = Deal.chat
	if c ~= nil then
		c.left -= dt
		Deal.pass(dt)
		if c.near and c.left < 1.4 then
			c.near = false
			pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", c.ped, player(), 8000)
			pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", player(), c.ped, 1200)
		end
		if E.fighting() then
			Deal.chat = nil
			Deal.part()
		elseif c.left <= 0 then
			Deal.settle(c)
		end
	end
	Deal.wait += dt
	if Deal.wait < 0.5 then
		return
	end
	Deal.heat = math.max(0, Deal.heat - Deal.wait / 45)
	Deal.free(Deal.wait)
	Deal.wait = 0
	local up = alive(player())
	local ok_p, x, y = WorldNav.player_coords()
	if not up and not Deal.down then
		Deal.lose("Tu es tombé, et ton sac a disparu.")
	elseif ok_p and Deal.chased and Deal.last_x ~= nil and WorldNav.dist2d(x, y, Deal.last_x, Deal.last_y) > 250 and Deal.wanted() == 0 then
		Deal.lose("Les flics ont saisi ton sac.")
	end
	Deal.down, Deal.chased = not up, Deal.wanted() > 0
	if ok_p then
		Deal.last_x, Deal.last_y = x, y
	end
	for ped, at in Deal.asked do
		if E.clock() - at > 240 then
			Deal.asked[ped] = nil
		end
	end
	local r = Runs.now
	local own_run = r ~= nil and r.story == false and r.title ~= "Ravitaillement" and r.title ~= "Défense"
	if Deal.mine and (Runs.load.kind == nil or Deal.count() == 0 or r ~= nil and not own_run or E.step() == "chapel") then
		Deal.strip()
	elseif not Deal.mine and Deal.count() > 0 and Runs.load.kind == nil and up and (E.step() == "idle" or own_run) and E.step() ~= "chapel" then
		Deal.mine = true
		Runs.load_up("coke", nil)
	end
end

return Deal
end
