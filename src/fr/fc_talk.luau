--!strict
-- Conversations with club members.
return function(E: any): any
local call = E.call
local Chat: any = { names = {} :: { [string]: string }, used = {} :: { [string]: number }, turn = {} :: { [string]: number }, news = nil :: string?, news_at = -1000.0, gave = -1000.0 }

local NICKS = {
	man = { "Tank", "Rooster", "Bones", "Diesel", "Preacher", "Gator", "Smokey", "Hammer", "Whiskey", "Crow", "Shovel", "Lucky", "Moose", "Razor", "Dutch", "Sarge", "Pops", "Spider", "Grizz", "Rusty" },
	woman = { "Roxy", "Viper", "Cherry", "Dixie", "Raven", "Jolene", "Storm", "Trigger" },
}

local LINES: { [string]: { { string } } } = require("fc_voices")
Chat.lines = LINES

local GATE: { { string } } = {
	{ "Biker : Ouvrez, c'est le prospect, @N !", "Biker : C'est que @N. Laisse entrer, et cache la bonne bouteille." },
	{ "Biker : Ouvrez, c'est @N, c'est la famille !", "Biker : C'est @N. Ouvre, avant que ça klaxonne." },
	{ "Biker : Ouvrez, c'est @G, @N !", "Biker : Planquez les dés, c'est @N !" },
	{ "Biker : Ouvrez, c'est @G, @N !", "Biker : Voilà @N. Bouge-toi, on fait pas attendre le numéro deux." },
	{ "Biker : Ouvrez ! C'est @G !", "Biker : @N est là ! Éteignez la musique et rangez-moi ce bordel !" },
}

local Words = E.Words
Words.name = vise.storage.get("name") :: any
function Words.who(): string
	if type(Words.name) == "string" and Words.name ~= "" then
		return Words.name
	end
	return if E.Colors.woman then "Lucia" else "Jason"
end

local TITLES = {
	{ "le prospect", "un frère", "le sergent d'armes", "le vice-président", "le président" },
	{ "la prospect", "une sœur", "la sergente d'armes", "la vice-présidente", "la présidente" },
}
local CALLS = {
	{ "prospect", "frère", "sergent", "chef", "président" },
	{ "prospect", "sœur", "sergente", "cheffe", "présidente" },
}
local INSTEAD = { [3] = "Enforcer", [4] = "Road Captain", [5] = "Vice-président" }

function Words.adapt(text: string): string
	local g = E.Colors.level()
	local sex = if E.Colors.woman then 2 else 1
	if g > 1 then
		local title = E.RANKS[g].name .. " : "
		if INSTEAD[g] ~= nil and string.sub(text, 1, #title) == title then
			E.Talk.cast[INSTEAD[g]] = E.Talk.cast[E.RANKS[g].name]
			text = INSTEAD[g] .. " : " .. string.sub(text, #title + 1)
		end
		text = string.gsub(text, ", prospect", ", @A")
		text = string.gsub(text, "le prospect", "@G")
	end
	if string.find(text, "@", 1, true) == nil then
		return text
	end
	local name = Words.who()
	text = string.gsub(text, "@N", function() return name end)
	text = string.gsub(text, "@A", CALLS[sex][g])
	text = string.gsub(text, "@G", TITLES[sex][g])
	return text
end

function Words.gate(): string
	local list = GATE[E.Colors.level()]
	return list[math.random(1, #list)]
end

function Chat.nick(ped: string, woman: boolean): string
	local n = Chat.names[ped]
	if n == nil then
		local pool = if woman then NICKS.woman else NICKS.man
		local taken: { [string]: boolean } = {}
		for other, name in Chat.names do
			if E.alive(other) then
				taken[name] = true
			else
				Chat.names[other] = nil
			end
		end
		local seed = 0
		for i = 1, #ped do
			seed += string.byte(ped, i) * i
		end
		for i = 0, #pool - 1 do
			local name = pool[(seed + i) % #pool + 1]
			if not taken[name] then
				n = name
				break
			end
		end
		n = n or pool[seed % #pool + 1]
		Chat.names[ped] = n
	end
	return n :: string
end

local PATCH = 2892242074
local PATCHES: { [string]: string } = {
	["0x44E21C90B78C7A5B"] = "prospect", ["0x44E21C904C172372"] = "enforcer", ["0x44E21C90B709688D"] = "sergeant",
	["0x44E21C90DDCEB098"] = "captain", ["0x4733C77004C394C8"] = "secretary", ["0x4733C7705B823180"] = "vice", ["0x44E21C9004C394C8"] = "president",
}
local NONE = "0x0000000000000000"
local roles: { [string]: string } = {}
function Chat.role(ped: string): string
	local known = roles[ped]
	if known ~= nil then
		return known
	end
	local kind = E.kind(ped)
	local role, item = "", NONE
	local look = E.Colors.read(ped)
	for _, one in if look ~= nil then look.items else {} do
		if PATCHES[one] ~= nil then
			role, item = PATCHES[one], one
			break
		end
		local ok, group = pcall(call, "MISC::_GET_KIT_CATEGORY", "u64->u32", one)
		if ok and group == PATCH then
			role, item = if kind == "leader" then "president" else "treasurer", one
			break
		end
	end
	if role == "" and kind == "leader" then
		role = "president"
	end
	roles[ped] = role
	vise.log(string.format("[FC] écusson lu : %s (%s)", if role == "" then "aucun" else role, tostring(item)))
	return role
end

function Chat.who(ped: string): (string, string)
	local kind, role = E.kind(ped), Chat.role(ped)
	if role == "president" then
		return "Président", role
	elseif role == "vice" then
		return "Vice-président", role
	elseif role == "sergeant" then
		return "Sergent d'armes", role
	end
	local woman = kind == "woman"
	local name = Chat.nick(ped, woman)
	E.Talk.tints[name] = E.Talk.tints[if woman then "Bikeuse" else "Biker"]
	return name, if role ~= "" then role else kind
end

local SHOWN = { prospect = "PROSPECT", enforcer = "ENFORCER", captain = "ROAD CAPTAIN", secretary = "SECRÉTAIRE", treasurer = "TRÉSORIER" } :: { [string]: string }
function Chat.label(ped: string): string
	local who, role = Chat.who(ped)
	local loud = E.Talk.caps(who)
	return if SHOWN[role] ~= nil then loud .. ", " .. SHOWN[role] else loud
end

local function draw(pool: string): { string }?
	local list = LINES[pool]
	if list == nil or #list == 0 then
		return nil
	end
	local best, least = 1, math.huge
	for i in list do
		local n = (Chat.used[pool .. i] or 0) + math.random() * 0.5
		if n < least then
			best, least = i, n
		end
	end
	Chat.used[pool .. best] = (Chat.used[pool .. best] or 0) + 1
	return list[best]
end

local function play(ped: string, pool: string)
	local who = Chat.who(ped)
	local lines = draw(pool)
	if lines == nil then
		return
	end
	E.Talk.cast[who] = ped
	E.face(ped)
	for _, l in lines do
		local text = string.gsub(l, "^@", who)
		E.say(text, math.clamp(#text * 0.06 + 1.2, 2.4, 6))
	end
end

local Life = { on = vise.storage.get("chatter") ~= false, tick = 0.0, quiet = 6.0, place = nil :: string?, greeted = false, since = 0.0, still = 0.0,
	x = 0.0, y = 0.0, seat = false, close = {} :: { [string]: number }, last = {} :: { [string]: number }, armed = 0.0, gas = 0.0, pair = 20.0, ride = 40.0, left = {} :: { [string]: number } }
Chat.life = Life

local function ready(key: string, gap: number): boolean
	return E.clock() - (Life.last[key] or -1000) > gap
end

local function bark(ped: string, pool: string, key: string, look: boolean): boolean
	local lines = draw(pool)
	if lines == nil then
		return false
	end
	local who = Chat.who(ped)
	E.Talk.cast[who] = ped
	if look then
		E.face(ped)
	end
	for _, l in lines do
		local text = string.gsub(l, "^@", who)
		E.say(text, math.clamp(#text * 0.055 + 1, 2.2, 5.5))
	end
	Life.last[key], Life.quiet = E.clock(), 14
	return true
end

local function duo(a: string, b: string, pool: string): boolean
	local lines = draw(pool)
	if lines == nil then
		return false
	end
	local one, two = Chat.who(a), Chat.who(b)
	if one == two then
		return false
	end
	E.Talk.cast[one], E.Talk.cast[two] = a, b
	for _, l in lines do
		local text = string.gsub(string.gsub(l, "^@1", one), "^@2", two)
		E.say(text, math.clamp(#text * 0.055 + 1, 2.2, 5.5))
	end
	Life.quiet = 18
	return true
end

local function roll(chance: number): boolean
	return math.random() < chance
end

local function hello(place: string): string
	local g = E.Colors.level()
	local h = E.Biz.hour()
	local me = E.player()
	local ok_h, life = pcall(call, "ENTITY::GET_ENTITY_HEALTH", "h->i32", me)
	local ok_m, full = pcall(call, "ENTITY::GET_ENTITY_MAX_HEALTH", "h->i32", me)
	local ok_w, stars = pcall(call, "PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me)
	if ok_h and ok_m and type(life) == "number" and type(full) == "number" and full > 0 and life < full * 0.45 then
		return "enter_hurt"
	elseif ok_w and type(stars) == "number" and stars > 0 then
		return "enter_hot"
	elseif g == 1 and roll(0.5) then
		return "enter_g1"
	elseif g == 5 and roll(0.4) then
		return "enter_g5"
	elseif (g == 3 or g == 4) and roll(0.3) then
		return "enter_g3"
	elseif (h >= 22 or h < 5) and roll(0.3) then
		return "enter_night"
	end
	return "enter_" .. place
end

local function goodbye(): string
	local h = E.Biz.hour()
	if E.Colors.level() == 1 and roll(0.45) then
		return "leave_g1"
	end
	return if (h >= 22 or h < 5) and roll(0.35) then "leave_night" else "leave"
end

local function gossip(place: string?): string
	local g, h = E.Colors.level(), E.Biz.hour()
	if Chat.news ~= nil and E.clock() - Chat.news_at < 900 and roll(0.45) then
		return "duo_" .. Chat.news
	elseif g == 1 and roll(0.25) then
		return "duo_you1"
	elseif g >= 3 and roll(0.22) then
		return "duo_you3"
	elseif (h >= 22 or h < 5) and roll(0.25) then
		return "duo_night"
	elseif place ~= nil and roll(0.6) then
		return "duo_" .. place
	end
	return "duo_any"
end

function Chat.live(dt: number)
	Life.tick += dt
	if Life.tick < 0.4 then
		return
	end
	dt, Life.tick = Life.tick, 0
	Life.quiet -= dt
	Life.pair -= dt
	Life.ride -= dt
	local menu = E.Deal ~= nil and E.Deal.ui
	if not Life.on or not E.member() or E.fighting() or E.step() == "chapel" or E.raid_on() ~= nil then
		Life.quiet = math.max(Life.quiet, 5)
		table.clear(Life.close)
		return
	end
	local ok, px, py = E.WorldNav.player_coords()
	if not ok then
		return
	end
	local me = E.player()
	local car = E.vehicle_of(me)
	local moved = E.WorldNav.dist2d(px, py, Life.x, Life.y)
	Life.x, Life.y = px, py
	Life.still = if moved < 0.15 then Life.still + dt else 0
	local busy = E.talking() or Life.quiet > 0 or (menu and menu.open())

	local near: { { ped: string, d: number } } = {}
	for ped in E.allies do
		local d = E.dist_to(ped, px, py)
		if d < 26 and E.alive(ped) then
			table.insert(near, { ped = ped, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local first = near[1]

	if car ~= nil and moved / dt > 9 then
		if Life.ride <= 0 and not busy then
			for _, n in near do
				if E.vehicle_of(n.ped) ~= nil and E.vehicle_of(n.ped) ~= car then
					bark(n.ped, "ride", "ride", false)
					Life.ride = 60 + math.random() * 70
					break
				end
			end
		end
		return
	end
	if E.step() ~= "idle" then
		return
	end

	local place = E.place()
	if place ~= Life.place then
		if place ~= nil and E.clock() - (Life.left[place] or -1000) > 75 then
			Life.greeted, Life.since = false, 0
		end
		if Life.place ~= nil then
			Life.left[Life.place] = E.clock()
		end
		Life.place = place
	end
	Life.since += dt

	local up = car ~= nil
	if up and not Life.seat and place ~= nil and first ~= nil and first.d < 15 and ready("leave", 150) and roll(0.7) and not busy then
		bark(first.ped, goodbye(), "leave", false)
		busy = true
	end
	Life.seat = up

	if first == nil then
		return
	end
	if up then
		Life.gas = if Life.still > 0 and place ~= nil and first.d < 11 then Life.gas + dt else 0
		if Life.gas > 7 and not busy and ready("bike", 160) and ready("leave", 12) then
			bark(first.ped, "bike", "bike", false)
		end
		return
	end
	Life.gas = 0
	if busy then
		return
	end

	if place ~= nil and not Life.greeted and Life.since < 120 then
		if first.d < 11 then
			Life.greeted = true
			bark(first.ped, hello(place), "enter", true)
			return
		end
	end
	if first.d < 1.15 and ready("bump", 30) then
		local ok_t, hit = pcall(call, "ENTITY::IS_ENTITY_TOUCHING_ENTITY", "h,h->b", me, first.ped)
		if ok_t and hit == true then
			bark(first.ped, "bump", "bump", true)
			return
		end
	end
	local ok_w, armed = pcall(call, "WEAPON::IS_PED_ARMED", "h,i32->b", me, 7)
	Life.armed = if ok_w and armed == true and place ~= nil and first.d < 9 then Life.armed + dt else 0
	if Life.armed > 4 and ready("gun", 150) then
		bark(first.ped, "gun", "gun", true)
		return
	end
	for ped in Life.close do
		if E.dist_to(ped, px, py) > 3.4 then
			Life.close[ped] = nil
		end
	end
	if first.d < 3.2 then
		local t = (Life.close[first.ped] or 0) + dt
		Life.close[first.ped] = t
		if t > 7 and ready("loiter", 50) and ready("l" .. first.ped, 170) then
			local _, role = Chat.who(first.ped)
			local pool = if role == "president" then "loiter_boss" elseif role == "sergeant" then "loiter_sergeant"
				elseif E.Colors.level() == 1 and roll(0.5) then "loiter_g1" else "loiter"
			Life.last["l" .. first.ped] = E.clock()
			bark(first.ped, pool, "loiter", true)
			return
		end
	end
	if Life.still > 50 and first.d < 9 and ready("idle", 240) then
		bark(first.ped, "idle", "idle", true)
		return
	end
	if Life.pair <= 0 then
		for a = 1, #near do
			for b = a + 1, #near do
				local m, n = near[a], near[b]
				if m.d < 12 and n.d < 13 and m.d > 1.6 then
					local ok_a, ax, ay = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", m.ped, true)
					if ok_a and type(ax) == "number" and E.dist_to(n.ped, ax, ay) < 5 and duo(m.ped, n.ped, gossip(place)) then
						Life.pair = 50 + math.random() * 60
						return
					end
				end
			end
		end
		Life.pair = 6
	end
end

function Chat.one(pool: string, who: string): string?
	local lines = draw(pool)
	return if lines ~= nil then (string.gsub(lines[1], "^@", who)) else nil
end

function Chat.happened(what: string)
	Chat.news, Chat.news_at = what, E.clock()
end

function Chat.topic(ped: string): string
	local _, kind = Chat.who(ped)
	local pools = { "any", "any" }
	local function add(p: string, times: number)
		for _ = 1, times do
			table.insert(pools, p)
		end
	end
	local grade = E.Colors.level()
	if kind == "president" then
		pools = { if grade >= 4 then "equal" else "boss" }
	elseif kind == "vice" then
		pools = { if grade >= 4 then "equal" else "vice", "any" }
	elseif kind == "prospect" then
		pools = { if grade == 1 then "rookie1" else "rookie" }
	elseif kind == "woman" then
		add("woman", 2)
	elseif LINES[kind] ~= nil then
		add(kind, 4)
	end
	if kind ~= "president" and kind ~= "prospect" then
		local h = E.Biz.hour()
		add("g" .. grade, 3)
		add(if h >= 21 or h < 6 then "night" else "day", 1)
		add(E.place() or "road", 3)
		local bar = E.Biz.state.bar
		if bar ~= nil and bar.share and bar.stock < 1 then
			add("dry", 2)
		end
		if E.Deal.heat >= 50 then
			add("hot", 4)
		end
		if E.Deal.count() > 0 then
			add("carry", 1)
		end
	end
	if Chat.news ~= nil and E.clock() - Chat.news_at < 600 then
		local fresh = Chat.news :: string
		Chat.news = nil
		return fresh
	end
	return pools[math.random(1, #pools)]
end

function Chat.talk(ped: string)
	if not E.talking() then
		play(ped, Chat.topic(ped))
	end
end

function Chat.menu(ped: string, back: () -> ())
	local who, kind = Chat.who(ped)
	local function row(text: string, pool: string, note: string): any
		return { text = text, note = note, run = function()
			if not E.talking() and E.alive(ped) then
				play(ped, pool)
			end
		end }
	end
	local rows = {
		{ text = "Quoi de neuf ?", note = "Ce qui se passe au club et autour.", run = function()
			Chat.talk(ped)
		end },
		row("Un conseil ?", "advice", "Les anciens savent des choses."),
		row("Raconte-moi une histoire", "story", "Elles sont presque toutes vraies."),
	} :: { any }
	if kind ~= "president" then
		table.insert(rows, row("Offrir une clope", "smoke", "Ça ne coûte rien, et ça compte."))
		table.insert(rows, row("Le chambrer", "tease", "Il va te répondre."))
	end
	E.list(rows, string.upper(who), back)
end

return Chat
end
