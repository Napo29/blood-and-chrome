--!strict
-- Blood & Chrome
-- Biker club career for GTA VI story mode. Offline single player only.
-- Requires VISE 1.2.2 or later with vise-luau.asi.

local WorldNav = require("world_nav")
local NpcDirector = require("npc_director")
local MenuBridge = require("menu_bridge")
local Prompt = require("prompt_helpers")
local ListMenu = require("fc_menu")
local GameUI = require("game_ui")
local Missions = require("fc_missions")

if vise.storage.get("wipe") == true then
	for _, key in {
		"vans", "bars", "bars2", "bike", "bike_paint", "bikes", "biz", "biz_owed", "biz_truck", "chairs", "club_chest", "deal", "door", "doors", "everywhere", "expo", "expo_v", "bike_tune", "green", "faction", "farm_moved", "group", "hush", "hush_at",
		"hush_key", "irons_bar", "meet_back", "meets", "missions", "name", "old_link", "own_faction", "own_group", "posts2", "raid_in", "rank", "rep", "guide", "gps", "rep_v", "resume", "ride_way", "title",
		"room", "seen", "shop", "vest", "vest_rank", "vests", "vests_v", "voices", "wipe",
	} do
		vise.storage.set(key, nil)
	end
	vise.log("[FC] progression effacée")
end

-- Settings

type Spot = { name: string, x: number, y: number, z: number }

local SPOTS: { [string]: Spot } = {
	qg = { name = "The Thirsty Wolf", x = -2022.72, y = 3899.54, z = 26.20 },
	garage = { name = "Hog Stars Garage", x = -2762.40, y = 4070.20, z = 23.60 },
	depot = { name = "Irons Building Supply", x = -3033.53, y = 3945.25, z = 22.20 },
	liquor = { name = "Ambrosia Liquors", x = -3224.30, y = 4261.90, z = 29.90 },
	raceway = { name = "Ambrosia Raceway Park Bar", x = -2966.00, y = 4635.80, z = 25.40 },
	farm = { name = "Farm Fix", x = -1200.60, y = 3728.30, z = 35.40 },
	food = { name = "Cody's Road Grill", x = -2320.30, y = 3796.90, z = 26.00 },
	marina = { name = "la marina O'Malley", x = -2300.50, y = 3911.40, z = 23.50 },
	wine = { name = "Mamma B's Homemade Wine", x = -2314.10, y = 3808.70, z = 25.60 },
	nuts = { name = "The Salty Nut Shack", x = -2330.80, y = 3789.10, z = 28.10 },
	tires = { name = "Rickie's Tires", x = -2722.10, y = 4376.50, z = 24.00 },
	grocery = { name = "Cane Grocery", x = -2796.60, y = 4371.70, z = 23.20 },
	gas = { name = "la station Xero", x = -2661.80, y = 4155.50, z = 23.70 },
	warehouse = { name = "l'entrepôt A. C. Warehouse", x = -2892.50, y = 3722.20, z = 18.00 },
}

for key, w in Missions.fixed do
	SPOTS[key] = { name = w[1], x = w[2], y = w[3], z = w[4] }
end
for i, w in Missions.world do
	SPOTS["w" .. i] = { name = w[1], x = w[2], y = w[3], z = w[4] }
end

local RANKS = {
	{ rep = 0, name = "Prospect" },
	{ rep = 15, name = "Membre" },
	{ rep = 45, name = "Sergent d'armes" },
	{ rep = 90, name = "Vice-président" },
	{ rep = 150, name = "Président" },
}

local MODEL_LEADER = "g_m_m_finalchapter_ldr_00"
local MODEL_GUARD = "g_m_m_finalchapter_grd_00"
local MODEL_MEMBER_M = "g_m_m_finalchapter_00"
local MODEL_MEMBER_F = "g_f_m_finalchapter_00"

local NEAR_QG_M = 70
local NEAR_JOB_M = 35
local ALLY_SCAN_M = 250
local ALLY_HELP_M = 70
local DOOR_WAIT_S = 4
local WASH_S = 6
local WALLET = 0x96F2DE61

local BODY_TAGS = { "head", "heads", "hair", "hairstyles", "eyes", "skin", "teeth", "stubble" }
local CLOTHES_TAGS = {
	"tops", "tshirts", "bras", "bikini", "bottoms", "shorts", "skirts", "shoes", "footwear",
}

-- Saved progress

local rank = "none"
local rep = 0
local gang_group = 0
local old_link = 0
local saved_door: Spot? = nil
do
	local g = vise.storage.get("group")
	if type(g) == "number" then
		gang_group = g
	end
	local o = vise.storage.get("old_link")
	if type(o) == "number" then
		old_link = o
	end
	local d = vise.storage.get("door") :: any
	if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and type(d.z) == "number" then
		saved_door = { name = "Porte du QG", x = d.x, y = d.y, z = d.z }
	end
	local r = vise.storage.get("rank")
	if r == "prospect" then
		rank = "prospect"
	end
	local p = vise.storage.get("rep")
	if type(p) == "number" then
		rep = p
		if vise.storage.get("rep_v") ~= 2 then
			rep *= 3
			vise.storage.set("rep", rep)
		end
	end
	vise.storage.set("rep_v", 2)
end

local function save()
	vise.storage.set("rank", rank)
	vise.storage.set("rep", rep)
	vise.storage.set("group", gang_group)
	vise.storage.set("old_link", old_link)
end

local function rank_name(points: number): string
	local name = RANKS[1].name
	for _, r in RANKS do
		if points >= r.rep then
			name = r.name
		end
	end
	return name
end

-- Helpers

local function call(name: string, sig: string, ...: any): any
	return (vise.native.call :: any)(name, sig, ...)
end

local function player(): string
	return call("PLAYER::PLAYER_PED_ID", "->h")
end

type Line = { text: string, secs: number }
local lines: { Line } = {}
local line_left = 0.0

local Words: any = {}
local function say(text: string, secs: number?)
	if Words.adapt ~= nil then
		text = Words.adapt(text)
	end
	table.insert(lines, { text = text, secs = secs or 4 })
end

local function say_now(text: string, secs: number?)
	table.clear(lines)
	line_left = 0
	say(text, secs)
end

local function talking(): boolean
	return #lines > 0 or line_left > 0
end

local Talk = {
	now = nil :: any, tints = {} :: { [string]: { number } }, cast = {} :: { [string]: string }, contact = nil :: string?,
	voice = nil :: any, heard = {} :: { [number]: boolean }, mute = {} :: { [string]: boolean },
}

Talk.huds, Talk.hud_error = {} :: { () -> () }, nil :: any
Talk.frames, Talk.paused = 0, false
function Talk.hud(draw: () -> ())
	table.insert(Talk.huds, draw)
	if #Talk.huds == 1 then
		vise.ui.on_hud(function()
			Talk.frames += 1
			if Talk.frames > 5 or Talk.paused then
				return
			end
			for _, one in Talk.huds do
				local ok, why = pcall(one)
				if not ok and Talk.hud_error == nil then
					Talk.hud_error = why
					vise.log("[FC] dessin : " .. tostring(why))
				end
			end
		end)
	end
end
do
	local club, enemy, other = { 1, 0.9, 0.68 }, { 1, 0.52, 0.46 }, { 0.74, 0.95, 0.76 }
	Talk.tints["Toi"] = { 0.56, 0.85, 1 }
	for _, who in { "Biker", "Bikeuse", "Président", "Vice-président", "Sergent d'armes", "Mécano", "Enforcer", "Road Captain", "Barmaid", "Serveuse", "Tout le club", "L'ancien", "Barman" } do
		Talk.tints[who] = club
	end
	for _, who in { "Rival", "Faux flic", "Fils du chef", "Chef du M7", "Homme du M7" } do
		Talk.tints[who] = enemy
	end
	for _, who in { "Fermier", "Dealer", "Client", "Trafiquant", "Rickie", "Pompiste", "Marin", "Mamma B", "Docker", "Vétérinaire", "Veuve", "Patron",
		"Chimiste", "Adjoint", "Juge", "Comptable", "Gérante", "Imprimeur", "Fournisseur", "Braqueur", "Vendeur", "Guardia", "San4San", "Kingfisher", "Adjoint Cole", "Voisine", "Prêteur", "Voyageuse", "Infirmier" } do
		Talk.tints[who] = other
	end
end

function Talk.count(text: string): number
	local plain = string.gsub(text, "[\128-\191]", "")
	return #plain
end

function Talk.caps(text: string): string
	local up = string.upper(text)
	for low, high in { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["ç"] = "Ç", ["î"] = "Î", ["ô"] = "Ô" } do
		up = string.gsub(up, low, high)
	end
	return up
end

function Talk.show(text: string, secs: number): boolean
	local clean = string.gsub(text, "^%(À l'intérieur%) ", "")
	local at = string.find(clean, " : ", 1, true)
	if at == nil then
		return false
	end
	local who = string.sub(clean, 1, at - 1)
	local tint = Talk.tints[who]
	if tint == nil then
		return false
	end
	Talk.now = { who = who, text = string.sub(clean, at + 3), tint = tint, secs = secs }
	Talk.voice = nil
	if who ~= "Toi" and string.sub(text, 1, 1) ~= "(" and Talk.pick ~= nil then
		Talk.voice = { who = who, list = Talk.pick(who, Talk.now.text), at = 0, wait = 0, left = math.max(secs, 6), ped = nil, trace = "" }
	end
	return true
end

local function tick_lines(dt: number)
	line_left = math.max(0, line_left - dt)
	if line_left == 0 and #lines > 0 then
		local l = table.remove(lines, 1) :: Line
		line_left = l.secs
		vise.log("[FC] " .. l.text)
		if not Talk.show(l.text, l.secs) then
			Talk.now = nil
			if string.find(l.text, "Coup de marteau", 1, true) and Talk.noise ~= nil then
				Talk.noise("fc/marteau.wav", 1)
			end
			pcall(vise.subtitle.show, l.text, math.floor(l.secs * 1000))
		end
	elseif line_left == 0 then
		Talk.now = nil
	end
end

-- GPS

local blips = WorldNav.BlipTracker.new()
local gps_target: string? = nil

local goal = { style = nil :: number?, foe = nil :: number?, aim = nil :: string?, tried = false, warped = -100.0, route = vise.storage.get("gps") ~= false, last = nil :: any }
function goal.look(foe: boolean): any
	if not goal.tried then
		goal.tried = true
		local sprite, why = GameUI.map.sprite("final_chapter_goal", { image = "fc/but.png", frame = "none" })
		if sprite ~= nil then
			goal.style, why = GameUI.map.style("final_chapter_goal", { parent = 0x1857A152, sprite = sprite, size = 1.2 })
		end
		sprite = GameUI.map.sprite("final_chapter_foe", { image = "fc/ennemi.png", frame = "none" })
		if sprite ~= nil then
			goal.foe = GameUI.map.style("final_chapter_foe", { parent = 0x1857A152, sprite = sprite, size = 0.9 })
		end
		vise.log("[FC] point rouge : " .. tostring(goal.foe ~= nil))
		vise.log("[FC] point jaune : " .. (if goal.style ~= nil then "prêt" else "refusé (" .. tostring(why) .. ")"))
	end
	if foe then
		return { style = goal.foe or 0x1857A152, color = if goal.foe == nil then WorldNav.COLORS.RED else nil }
	end
	return { style = goal.style, color = if goal.style == nil then WorldNav.COLORS.YELLOW else nil }
end

function goal.add(x: number, y: number, z: number, route: boolean): number?
	if route then
		goal.last = { x = x, y = y, z = z }
	end
	local look = goal.look(false)
	return blips:add_coord_blip(x, y, z, {
		style = look.style, color = look.color,
		gps_slot = if route and goal.route then 3 else nil, gps_color = WorldNav.COLORS.YELLOW,
	})
end

local function gps_off()
	blips:cleanup()
end

local function gps_to(key: string)
	gps_off()
	gps_target = key
	local s = SPOTS[key]
	goal.add(s.x, s.y, s.z, true)
end

local function near(key: string, radius: number): boolean
	local ok, x, y = WorldNav.player_coords()
	local s = SPOTS[key]
	return ok and WorldNav.dist2d(x, y, s.x, s.y) <= radius
end

-- Outfits

local own_look: number? = nil
if vise.hot ~= nil then
	local old = vise.hot.take() :: any
	Talk.again = old ~= nil
	if type(old) == "table" and type(old.own_look) == "number" then
		own_look = old.own_look
	end
	vise.hot.keep(function()
		return { own_look = own_look }
	end)
end
local dressing: { coll: number, req: string?, waited: number, keep: boolean }? = nil

local function release(coll: number?)
	if coll ~= nil then
		pcall(call, "MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", coll)
	end
end

local function copy_look(ped: string): number?
	local coll = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	local ok, copied = pcall(call, "MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, coll)
	if ok and copied then
		return coll
	end
	release(coll)
	return nil
end

local function strip(coll: number, tags: { string })
	for _, tag in tags do
		local hash = vise.joaat(tag)
		for _ = 1, 64 do
			if not call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", coll, hash) then
				break
			end
		end
	end
end

local function start_dressing(coll: number, keep: boolean): boolean
	if dressing ~= nil then
		return false
	end
	local ok, taken = pcall(call, "VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", coll)
	if ok and taken then
		dressing = { coll = coll, waited = 0, keep = keep }
		return true
	end
	return false
end

type Vest = { model: string, outfit: number, items: { string } }
local TOP_TAGS = { "tops", "tshirts", "shirts", "vests", "vest", "jackets", "jacket", "outerwear", "coats" }
local vest: Vest? = nil
do
	local v = vise.storage.get("vest") :: any
	if type(v) == "table" and type(v.model) == "string" and type(v.outfit) == "number" and type(v.items) == "table" then
		vest = { model = v.model, outfit = v.outfit, items = v.items }
	end
end
local vest_load: { req: string, waited: number, done: boolean? }? = nil

local function clothes_of(ped: string): { string }
	local items = {}
	local coll = copy_look(ped)
	if coll == nil then
		return items
	end
	pcall(function()
		strip(coll, BODY_TAGS)
		for i = 0, 1023 do
			local item = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", coll, i)
			if item == "0x0000000000000000" then
				break
			end
			table.insert(items, item)
		end
	end)
	release(coll)
	return items
end

local function wear_items(items: { string }, tags: { string }?): boolean
	if #items == 0 or dressing ~= nil then
		return false
	end
	if own_look == nil then
		own_look = copy_look(player())
	end
	local mine = copy_look(player())
	if own_look == nil or mine == nil then
		release(mine)
		return false
	end
	local ok, started = pcall(function(): boolean
		strip(mine, tags or CLOTHES_TAGS)
		local added = 0
		for _, item in items do
			if call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", mine, item) then
				added += 1
			end
		end
		vise.log(string.format("[FC] tenue : %d pièces sur %d", added, #items))
		return added > 0 and start_dressing(mine, false)
	end)
	if not (ok and started) then
		release(mine)
		return false
	end
	return true
end

local function has_any_tag(item: string, tags: { string }): boolean
	local coll = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	local ok, yes = pcall(function(): boolean
		if not call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", coll, item) then
			return false
		end
		for _, tag in tags do
			if call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", coll, vise.joaat(tag)) then
				return true
			end
		end
		return false
	end)
	release(coll)
	return ok and yes
end

local function wear_top_only(items: { string }): boolean
	local tops = {}
	for _, item in items do
		if has_any_tag(item, TOP_TAGS) then
			table.insert(tops, item)
		end
	end
	vise.log(string.format("[FC] gilet seul : %d pièces de haut sur %d", #tops, #items))
	return wear_items(tops, TOP_TAGS)
end

local vest_only = false

local function wear_colors(biker: string): boolean
	return wear_top_only(clothes_of(biker))
end

local function drop_vest_load()
	if vest_load ~= nil then
		pcall(call, "MISC::_RELEASE_OUTFIT_REQUEST", "h->", vest_load.req)
		vest_load = nil
	end
end

local function wear_vest(_top_only: boolean?): boolean
	if vest == nil or vest_load ~= nil or dressing ~= nil then
		return false
	end
	local ok, req = pcall(call, "VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", vest.model, vest.outfit)
	if not ok or type(req) ~= "string" or req == string.rep("\0", 16) then
		return false
	end
	vest_only = true
	vest_load = { req = req, waited = 0 }
	return true
end

local function tick_vest(dt: number)
	local l = vest_load
	if l == nil or vest == nil then
		return
	end
	if dressing ~= nil then
		return
	end
	l.waited += dt
	if l.done then
		drop_vest_load()
		return
	end
	local ok, loaded = pcall(call, "MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", l.req)
	if ok and loaded then
		l.done = true
		local worn = if vest_only then wear_top_only(vest.items) else wear_items(vest.items)
		if not worn then
			say("Le gilet n'a pas pu être mis.", 3)
		end
	elseif l.waited > 15 then
		say("Le gilet n'a pas chargé.", 3)
		drop_vest_load()
	end
end

local Colors = { all = {} :: { [string]: Vest }, ship = {} :: { [string]: Vest } }
function Colors.grade(name: string): string
	local base, rest = string.match(name, "^(.-)( ?%(?F?%)?)$")
	for i, two in {
		{ "Pr\111spect", "Pr\111spect" }, { "M\101mbre", "M\101mber" }, { "S\101rgent d'armes", "S\101rgeant-at-Arms" },
		{ "V\105ce-président", "V\105ce President" }, { "Pr\195\169sident", "Pr\101sident" },
	} do
		if base == two[1] or base == two[2] then
			return RANKS[i].name .. rest
		end
	end
	return name
end
do
	local kept = vise.storage.get("vests") :: any
	if type(kept) == "table" then
		for name, v in kept do
			if type(v) == "table" and type(v.model) == "string" and type(v.outfit) == "number" and type(v.items) == "table" then
				Colors.all[Colors.grade(tostring(name))] = { model = v.model, outfit = v.outfit, items = v.items }
			end
		end
	end
end
Colors.rank = vise.storage.get("vest_rank") :: any
Colors.rank = if type(Colors.rank) == "string" then Colors.grade(Colors.rank) else RANKS[1].name
if vest ~= nil and Colors.all[RANKS[1].name] == nil and Colors.rank == RANKS[1].name then
	Colors.all[RANKS[1].name] = vest
end

function Colors.read(ped: string): Vest?
	local ok_m, model = pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
	local ok_o, outfit = pcall(call, "PED::_GET_EQUIPPED_OUTFIT_FOR_PED", "h->u32", ped)
	local items = clothes_of(ped)
	if not (ok_m and ok_o) or type(model) ~= "string" or type(outfit) ~= "number" or #items == 0 then
		return nil
	end
	return { model = model, outfit = outfit, items = items }
end

Colors.woman = false
Colors.body_wait = 0.0
function Colors.slot(name: string): string
	return if Colors.woman then name .. " (F)" else name
end

function Colors.body_tick(dt: number)
	Colors.body_wait -= dt
	if Colors.body_wait > 0 or dressing ~= nil or vest_load ~= nil then
		return
	end
	Colors.body_wait = 1
	local ok, man = pcall(call, "PED::IS_PED_MALE", "h->b", player())
	if not ok or type(man) ~= "boolean" or man == not Colors.woman then
		return
	end
	Colors.woman = not man
	vest = Colors.all[Colors.slot(Colors.rank)]
	if own_look ~= nil then
		release(own_look)
		own_look = nil
	end
	vise.log("[FC] tu joues " .. (if Colors.woman then "Lucia" else "Jason"))
end

function Colors.keep(v: Vest)
	vest = v
	Colors.all[Colors.slot(Colors.rank)] = v
	vise.storage.set("vest", v)
	vise.storage.set("vests", Colors.all)
	vise.log(string.format("[FC] gilet %s : modèle %s, tenue 0x%08X, %d pièces", Colors.rank, v.model, v.outfit, #v.items))
end

function Colors.top(items: { string }): string
	local t = {}
	for _, item in items do
		if has_any_tag(item, TOP_TAGS) then
			table.insert(t, item)
		end
	end
	table.sort(t)
	return table.concat(t, " ")
end

function Colors.true_one(name: string): boolean
	local v = if Colors.woman then nil else Colors.ship[name]
	if v == nil then
		return false
	end
	Colors.rank = name
	vise.storage.set("vest_rank", name)
	Colors.keep(v)
	return true
end

function Colors.level(): number
	for i, r in RANKS do
		if r.name == Colors.rank then
			return i
		end
	end
	return 1
end

function Colors.due(): string?
	local now = rank_name(rep)
	return if rank ~= "none" and now ~= Colors.rank and now ~= RANKS[1].name then now else nil
end

local function take_vest(): boolean
	local ok, x, y, z = WorldNav.player_coords()
	if not ok then
		return false
	end
	local ok_f, ped = pcall(call, "VISE::_POOL_FIND_NEAREST", "i32,f32,f32,f32,f32,h->h", 0, x, y, z, 4, player())
	if not ok_f or type(ped) ~= "string" or ped == string.rep("\0", 16) or ped == player() then
		say_now("Approche-toi à moins de 4 m du biker au gilet PROSPECT.", 4)
		return false
	end
	local v = Colors.read(ped)
	if v == nil then
		say_now("Impossible de lire sa tenue.", 3)
		return false
	end
	Colors.keep(v)
	return true
end

local function own_clothes(): boolean
	return own_look ~= nil and start_dressing(own_look, true)
end

local function tick_dressing(dt: number)
	local d = dressing
	if d == nil then
		return
	end
	d.waited += dt
	local ok, done = pcall(function(): boolean
		local req = d.req or call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", d.coll)
		d.req = req
		if not call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", req) then
			return false
		end
		call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", player(), req, false)
		return true
	end)
	if ok and not done and d.waited < 6 then
		return
	end
	if not (ok and done) then
		vise.log("[FC] tenue non appliquee : " .. tostring(done))
		say("La tenue n'a pas pu être mise.", 3)
	end
	if not d.keep then
		release(d.coll)
	end
	dressing = nil
end

-- Characters

local cast = NpcDirector.Director.new({ default_cleanup_mode = "delete" })
local bikers: { string } = {}
local spawn_queue: { () -> () } = {}
local spawn_wait = 0.0
local model_biker: string? = nil
local door: Spot? = nil

local on_biker: (string) -> () = function() end

local function clear_cast()
	cast:cleanup("delete")
	table.clear(spawn_queue)
	table.clear(bikers)
	model_biker = nil
end

local function spawn_club()
	clear_cast()
	local ok, x, y, z = WorldNav.player_coords()
	if not ok then
		return
	end
	door = { name = "Porte", x = x, y = y, z = z }
	saved_door = door
	vise.storage.set("door", { x = x, y = y, z = z })
	local heading = 0
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if ok_h and type(h) == "number" then
		heading = h
	end
	local member = if Colors.woman then MODEL_MEMBER_F else MODEL_MEMBER_M
	local plan = {
		{ model = MODEL_LEADER, ahead = 3.5, side = 0 },
		{ model = MODEL_GUARD, ahead = 4.5, side = 3 },
		{ model = member, ahead = 4.5, side = -3 },
	}
	for i, p in plan do
		table.insert(spawn_queue, function()
		local bx, by, bz = WorldNav.offset_from_heading(x, y, z, heading, p.ahead, p.side, 0)
		cast:spawn_async({
			model = p.model,
			x = bx,
			y = by,
			z = bz,
			heading = WorldNav.heading_between(bx, by, x, y),
			search_radius = 3,
			timeout_ms = 8000,
			block_non_temp_events = true,
			behavior = "none",
		}, function(ped: string?, err: string?)
			if ped ~= nil then
				table.insert(bikers, ped)
				on_biker(ped)
				vise.log("[FC] biker " .. i .. " arrivé")
				if i == 3 then
					model_biker = ped
				end
			else
				vise.log("[FC] biker " .. i .. " absent : " .. tostring(err))
			end
		end)
		end)
	end
end

local function tick_spawns(dt: number)
	spawn_wait += dt
	if #spawn_queue > 0 and cast:pending_count() == 0 and spawn_wait >= 1 then
		spawn_wait = 0
		local nxt = table.remove(spawn_queue, 1) :: () -> ()
		nxt()
	end
end

local Gang = { wait = 0.0, known = false, peace_at = -100.0, doors = {} :: { [string]: { x: number, y: number, z: number, was: boolean, since: number, push: number, tries: number, shut: number? } }, noted = {} :: { [string]: boolean }, gate_wait = 0.0, turn = 0, told = -100.0, grumble = -100.0, guest = false, chapel = nil :: (() -> ())?, promotion = nil :: (() -> ())?, rest = nil :: any, shop = nil :: any, raid = nil :: any, test = nil :: any, rivals = {} :: { [string]: boolean }, pardon = false, angry = {} :: { number }, deaf = false, allies = nil :: any, holstered = false, ease = 0.0, trial = 0, trial_at = 0.0, last_mood = "", free_ear = false, off = false, slow = 0, ran = false, everywhere = vise.storage.get("everywhere") ~= false }

-- Relationships

local function set_link(value: number)
	if gang_group == 0 then
		return
	end
	local ok, mine = pcall(call, "PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", player())
	if ok and mine == gang_group then
		local own = vise.storage.get("own_group")
		mine = if type(own) == "number" then own else 0x6F0783F5
	end
	if ok and type(mine) == "number" and mine ~= 0 and mine ~= gang_group then
		pcall(call, "PED::SET_RELATIONSHIP_BETWEEN_GROUPS", "i32,u32,u32->", value, mine, gang_group)
		pcall(call, "PED::SET_RELATIONSHIP_BETWEEN_GROUPS", "i32,u32,u32->", value, gang_group, mine)
	end
end

local function learn_group(ped: string)
	if gang_group ~= 0 then
		return
	end
	local ok, group = pcall(call, "PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", ped)
	if not ok or type(group) ~= "number" or group == 0 then
		return
	end
	local ok_l, link = pcall(call, "PED::GET_RELATIONSHIP_BETWEEN_PEDS", "h,h->i32", ped, player())
	gang_group = group
	old_link = if ok_l and type(link) == "number" and link >= 0 and link <= 5 then link else 0
	save()
	vise.log(string.format("[FC] groupe du gang 0x%08X, relation d'origine %d", gang_group, old_link))
end

on_biker = learn_group

local function hit_by_player(ped: string): boolean
	local ok, exists = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", ped)
	if not ok or not exists then
		return false
	end
	local ok_d, hit = pcall(call, "ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b,b->b", ped, player(), true, true)
	return ok_d and hit == true
end

-- Club members

local NO_ONE = string.rep("\0", 16)
local BLIP_FRIEND = 0xFAAB68A9
local BLIP_FOE, BLIP_AIM = 1, 2

type Ally = { blip: number?, order_at: number, group: number, loyal: boolean, calm_at: number, held: boolean, sorry_at: number, relaxed: boolean, eased_at: number }

local GANG_MODELS: { [string]: boolean } = {}
for _, name in { MODEL_LEADER, MODEL_GUARD, MODEL_MEMBER_M, MODEL_MEMBER_F } do
	local hash = NpcDirector.resolve_model_hash(name)
	if hash ~= nil then
		GANG_MODELS[string.upper(hash)] = true
	end
end

local function group_of(ped: string): number
	local ok, group = pcall(call, "PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", ped)
	return if ok and type(group) == "number" then group else 0
end

local function in_gang(ped: string): boolean
	if Gang.rivals[ped] then
		return false
	end
	if group_of(ped) == gang_group then
		return true
	end
	local ok, model = pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
	return ok and type(model) == "string" and GANG_MODELS[string.upper(model)] == true
end
local ally_blips = WorldNav.BlipTracker.new()
local foe_blips = WorldNav.BlipTracker.new()
local allies: { [string]: Ally } = {}
Gang.allies = allies
local foes: { [string]: number } = {}
local known: { [string]: boolean } = {}
local fight_until = 0.0
local step_idle: () -> boolean = function()
	return true
end
local clock = 0.0
local ally_logged: { string } = {}
local ally_wait = 0.0
local warned_at = -100.0

local function dist_to(ped: string, x: number, y: number): number
	local ok, ex, ey = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	return if ok and type(ex) == "number" and type(ey) == "number" then WorldNav.dist2d(ex, ey, x, y) else math.huge
end

local followed = {} :: { { ped: string, id: number } }
local function follow_blip(tracker: any, ped: string, style: number): number?
	local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if not ok or type(x) ~= "number" then
		return nil
	end
	local id = tracker:add_coord_blip(x, y, z, if style == BLIP_FRIEND then { style = style } else goal.look(style == BLIP_FOE))
	if id ~= nil and tracker == blips then
		table.insert(followed, { ped = ped, id = id })
	end
	return id
end

local move_wait = 0.0
local function move_blips(dt: number)
	move_wait += dt
	if move_wait < 0.1 then
		return
	end
	move_wait = 0
	local function move(tracker: any, ped: string, blip: number?)
		if blip == nil or blip == 0 then
			return
		end
		local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
		if ok and type(x) == "number" and (x ~= 0 or y ~= 0) then
			tracker:set_blip_coords(blip, x, y, z)
		end
	end
	for ped, a in allies do
		move(ally_blips, ped, a.blip)
	end
	for ped, blip in foes do
		move(foe_blips, ped, blip)
	end
	for i = #followed, 1, -1 do
		local w = followed[i]
		if (blips :: any)._blips[w.id] == nil then
			table.remove(followed, i)
		else
			move(blips, w.ped, w.id)
		end
	end
end

local function alive(ped: string): boolean
	local ok, exists = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", ped)
	if not ok or not exists then
		return false
	end
	local ok_d, dead = pcall(call, "ENTITY::IS_ENTITY_DEAD", "h->b", ped)
	return ok_d and not dead
end

local function fighting(ped: string, target: string): boolean
	local ok, yes = pcall(call, "PED::IS_PED_IN_COMBAT", "h,h->b", ped, target)
	return ok and yes == true
end

local function make_loyal(ped: string, a: Ally, strict: boolean?)
	if a.group ~= gang_group then
		pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH", "h,u32->", ped, gang_group)
		pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", ped, gang_group)
		vise.log(string.format("[FC] biker d'un autre groupe (0x%08X) passé allié", a.group))
	end
	pcall(call, "PED::SET_PED_CONFIG_FLAG", "h,i32,b->", ped, 33, false)
	a.held = strict == true or Gang.deaf
	pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, a.held)
	pcall(call, "PED::_SHUN_PLAYER_FOR_TIME", "h,i32,i32->", ped, 0, 600000)
	a.loyal = true
end

local greet_at = -100.0
local greet_index = 0
local loyal_wait = 0.0

local function tick_loyalty(dt: number)
	loyal_wait += dt
	if loyal_wait < 0.25 then
		return
	end
	loyal_wait = 0
	local ok, px, py = WorldNav.player_coords()
	if not ok then
		return
	end
	local me = player()
	for ped, a in allies do
		local d = dist_to(ped, px, py)
		if d < 90 and alive(ped) then
			if not a.loyal then
				make_loyal(ped, a)
			end
			if fighting(ped, me) and clock - a.calm_at > 0.9 then
				a.calm_at = clock
				pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
				make_loyal(ped, a, true)
				vise.log("[FC] un frère menaçait le joueur : calmé " .. tostring(select(2, pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", ped))))
				Gang.trouble()
			elseif a.order_at > 0 and clock > fight_until and not fighting(ped, NO_ONE) then
				a.order_at = -100
			elseif a.held and not Gang.deaf and clock - a.calm_at > 10 then
				make_loyal(ped, a)
			end
			local calm = Gang.deaf and clock > fight_until and not fighting(ped, NO_ONE)
			if calm ~= a.relaxed or calm and clock - a.eased_at > 2 then
				a.eased_at = clock
				pcall(call, "PED::_SET_ENEMY_ALERT_LEVEL", "h,i32->", ped, if calm then 1 else 0)
				if calm then
					local ok_a, armed = pcall(call, "WEAPON::IS_PED_ARMED", "h,i32->b", ped, 7)
					if ok_a and armed == true then
						local ok_u, fists = pcall(call, "WEAPON::_GET_DEFAULT_UNARMED_WEAPON_HASH", "h->u32", ped)
						if ok_u and type(fists) == "number" and fists ~= 0 then
							pcall(call, "WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", ped, fists, false, 0, false, false, 0)
							if not Gang.holstered then
								Gang.holstered = true
								vise.log("[FC] les frères rangent leurs armes")
							end
						end
					end
				end
				a.relaxed = calm
			end
			if d < 40 and clock > fight_until and clock - a.sorry_at > 0.4 then
				local ok_n, cross = pcall(call, "PED::_GET_IS_PED_IN_DISPUTE_WITH_PED", "h,h->b", ped, me)
				if ok_n and cross == true then
					a.sorry_at = clock
					a.calm_at = clock
					pcall(call, "PED::_SHUTDOWN_PED_BEHAVIOUR", "h->", ped)
					make_loyal(ped, a, true)
					Gang.trouble()
					if clock - Gang.grumble > 8 then
						Gang.grumble = clock
						local ok_l, link = pcall(call, "PED::GET_RELATIONSHIP_BETWEEN_PEDS", "h,h->i32", ped, me)
						vise.log(string.format("[FC] un frère râlait : relation %s, son groupe 0x%08X, le mien 0x%08X, distance %.0f", tostring(ok_l and link), group_of(ped), group_of(me), d))
					end
				end
			end
		end
	end
end

local function forget_allies()
	for ped, a in allies do
		if a.loyal and alive(ped) then
			if a.group ~= gang_group and a.group ~= 0 then
				pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH", "h,u32->", ped, a.group)
				pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", ped, a.group)
			end
			pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, false)
		end
	end
	ally_blips:cleanup()
	foe_blips:cleanup()
	table.clear(allies)
	table.clear(foes)
	table.clear(known)
end

local function all_peds(): { string }
	local out = {}
	local ok, count = pcall(call, "VISE::_POOL_SNAPSHOT", "i32->i32", 0)
	if not ok or type(count) ~= "number" then
		return out
	end
	for i = 0, math.min(count, 400) - 1 do
		local ok_at, ped = pcall(call, "VISE::_POOL_SNAPSHOT_AT", "i32,i32->h", 0, i)
		if ok_at and type(ped) == "string" and ped ~= NO_ONE then
			table.insert(out, ped)
		end
	end
	return out
end

function Gang.disown(ped: string)
	Gang.rivals[ped] = true
	known[ped] = false
	local a = allies[ped]
	if a ~= nil then
		if a.blip ~= nil then
			ally_blips:remove_blip(a.blip)
		end
		allies[ped] = nil
	end
end

local function tick_allies(dt: number): boolean
	clock += dt
	ally_wait += dt
	if ally_wait < 1 or gang_group == 0 then
		return false
	end
	ally_wait = 0
	local ok, px, py = WorldNav.player_coords()
	if not ok then
		return false
	end
	local me = player()

	local seen: { [string]: boolean } = {}
	local others = {}
	for _, ped in all_peds() do
		if ped ~= me then
			local gang = known[ped]
			if gang == nil then
				gang = in_gang(ped)
				known[ped] = gang
			end
			seen[ped] = true
			local d = dist_to(ped, px, py)
			if gang and d < ALLY_SCAN_M and alive(ped) then
				if allies[ped] == nil then
					allies[ped] = {
						blip = follow_blip(ally_blips, ped, BLIP_FRIEND),
						order_at = -100,
						group = group_of(ped),
						loyal = false,
						calm_at = -100,
						held = false,
						sorry_at = -100,
						relaxed = false,
						eased_at = -100,
					}
					pcall(call, "ENTITY::CLEAR_ENTITY_LAST_DAMAGE_ENTITY", "h->", ped)
					if #ally_logged < 1 then
						table.insert(ally_logged, "ok")
						vise.log("[FC] premier frère repéré, point " .. tostring(allies[ped].blip))
					end
				end
			elseif not gang and d < ALLY_HELP_M + 30 then
				table.insert(others, ped)
			end
		end
	end
	for ped in known do
		if not seen[ped] then
			known[ped] = nil
			Gang.rivals[ped] = nil
		end
	end
	local close = {}
	local betrayed = false
	for ped, a in allies do
		local d = if seen[ped] then dist_to(ped, px, py) else math.huge
		local hit = seen[ped] and hit_by_player(ped)
		if hit then
			if clock < fight_until then
				pcall(call, "ENTITY::CLEAR_ENTITY_LAST_DAMAGE_ENTITY", "h->", ped)
			else
				betrayed = true
			end
		end
		if d > ALLY_SCAN_M + 30 or not alive(ped) then
			if a.blip ~= nil then
				ally_blips:remove_blip(a.blip)
			end
			allies[ped] = nil
		elseif d < ALLY_HELP_M then
			table.insert(close, ped)
		end
	end
	if betrayed then
		return true
	end

	local busy = {}
	for _, ped in close do
		if fighting(ped, NO_ONE) then
			table.insert(busy, ped)
		end
	end
	local on_me: { string } = {}
	local now_foes: { [string]: boolean } = {}
	for _, ped in others do
		if fighting(ped, NO_ONE) and alive(ped) and not Gang.down(ped) then
			local attacks = fighting(ped, me)
			if attacks then
				table.insert(on_me, ped)
			else
				for _, brother in busy do
					if fighting(ped, brother) then
						attacks = true
						break
					end
				end
			end
			if attacks then
				now_foes[ped] = true
				if foes[ped] == nil then
					foes[ped] = if ped == goal.aim then 0 else follow_blip(foe_blips, ped, BLIP_FOE) or 0
				end
			end
		end
	end
	for ped, blip in foes do
		if not now_foes[ped] then
			foe_blips:remove_blip(blip)
			foes[ped] = nil
		end
	end
	if next(now_foes) ~= nil then
		fight_until = clock + 10
		if clock - warned_at > 45 then
			warned_at = clock
			say(if #on_me > 0 then "Tes frères arrivent !" else "Un frère se fait attaquer ! Va l'aider.", 4)
		end
	end

	if #on_me > 0 then
		local sent = 0
		for _, ped in close do
			local a = allies[ped]
			if a ~= nil and sent < 6 and clock - a.order_at > 5 and not fighting(ped, NO_ONE) then
				sent += 1
				a.order_at = clock
				pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, false)
				NpcDirector.set_combat_target(ped, on_me[(sent - 1) % #on_me + 1])
			end
		end
	end
	return false
end

-- Clubhouse

local HOME_M = 45
local home = {
	on = false, wait = 0.0, staff = {} :: { [string]: boolean },
	faction = 0, my_faction = 0, my_group = 0, quiet = 0.0, threat_off = false,
}

local function gang_faction(): number
	if home.faction == 0 then
		local kept = vise.storage.get("faction")
		if type(kept) == "number" then
			home.faction = kept
			return kept
		end
		for ped in allies do
			local ok, f = pcall(call, "ENTITY::_GET_ENTITY_FACTION", "h->i32", ped)
			if ok and type(f) == "number" and f ~= 0 then
				home.faction = f
				vise.storage.set("faction", f)
				break
			end
		end
	end
	return home.faction
end

local function join_faction()
	local f, me = gang_faction(), player()
	if f ~= 0 and home.my_faction == 0 then
		local ok, mine = pcall(call, "ENTITY::_GET_ENTITY_FACTION", "h->i32", me)
		local ok_s, done = pcall(call, "ENTITY::_SET_ENTITY_FACTION", "h,i32->b", me, f)
		if ok and type(mine) == "number" then
			if mine == f then
				local own = vise.storage.get("own_faction")
				mine = if type(own) == "number" then own else 0
			else
				vise.storage.set("own_faction", mine)
			end
			home.my_faction = if mine ~= 0 then mine else -1
		end
		pcall(call, "MISC::_CLEAR_RETALIATION_FOR_FACTION", "u32->", f % 4294967296)
		pcall(call, "LAW::_ABSOLVE_PED_CRIMES", "h,i32,h->", me, f, NO_ONE)
		vise.log(string.format("[FC] faction du gang 0x%08X, inscrit : %s", f % 4294967296, tostring(ok_s and done)))
	end
end

local function quit_faction()
	local me = player()
	if home.my_faction ~= 0 then
		pcall(call, "ENTITY::_SET_ENTITY_FACTION", "h,i32->b", me, if home.my_faction == -1 then 0 else home.my_faction)
		home.my_faction = 0
	end
	if home.my_group ~= 0 then
		pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", me, home.my_group)
		home.my_group = 0
	end
end

local function threat_back()
	if home.threat_off then
		home.threat_off = false
		pcall(call, "PLAYER::_SET_THREAT_SYSTEM_ENABLED", "b->", true)
	end
end

-- Gang membership

Gang.LAND = { qg = 60, garage = 70, depot = 100, farm = 120 }

function Gang.place(): string?
	for key, m in Gang.LAND do
		if near(key, m) then
			return key
		end
	end
	return nil
end

Gang.GUARDS = 0x434F5D4F
Gang.word, Gang.word_at, Gang.enlisted = 0, -100.0, nil :: string?
function Gang.enlist(on: boolean)
	local me = player()
	if on and Gang.enlisted ~= me then
		Gang.enlisted = me
		local ok = pcall(call, "PED::_PED_ADD_TO_RELATIONSHIP_GROUP", "h,u32,b->", me, Gang.GUARDS, true)
		vise.log("[FC] inscrit chez les gardes du club : " .. tostring(ok))
	elseif not on and Gang.enlisted ~= nil then
		pcall(call, "PED::_PED_ADD_TO_RELATIONSHIP_GROUP", "h,u32,b->", Gang.enlisted, Gang.GUARDS, false)
		Gang.enlisted = nil
	end
end

function Gang.tell_plugin(stop: boolean)
	local level = 0
	if not stop and (rank ~= "none" or Gang.guest) then
		if Gang.place() ~= nil then
			level = 2
		else
			for key, m in Gang.LAND do
				if near(key, m + 150) then
					level = 1
				end
			end
		end
	end
	if level == Gang.word and clock - Gang.word_at < 2 then
		return
	end
	Gang.word, Gang.word_at = level, clock
	Gang.enlist(level > 0)
	if vise.events ~= nil then
		pcall(vise.events.emit, "fc_zone", level)
	end
end

function Gang.belong(on: boolean)
	local me = player()
	if on and gang_group ~= 0 then
		local mine = group_of(me)
		if mine == gang_group and home.my_group ~= 0 then
			return
		end
		if home.my_group == 0 then
			if mine == gang_group or mine == 0 then
				local own = vise.storage.get("own_group")
				mine = if type(own) == "number" then own else 0x6F0783F5
			else
				vise.storage.set("own_group", mine)
				set_link(1)
			end
			home.my_group = mine
			vise.log("[FC] dans le groupe du gang")
		end
		pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", me, gang_group)
	elseif not on and home.my_group ~= 0 then
		pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", me, home.my_group)
		home.my_group = 0
		vise.log("[FC] sorti du groupe du gang")
	end
end

function Gang.among(): boolean
	for key, m in Gang.LAND do
		if near(key, m + 90) then
			return true
		end
	end
	if not Gang.everywhere then
		return false
	end
	local ok, px, py = WorldNav.player_coords()
	if ok then
		for ped in allies do
			if dist_to(ped, px, py) < (if home.my_group ~= 0 then 60 else 45) then
				return true
			end
		end
	end
	return false
end

function Gang.pardon_all(on: boolean)
	local f = home.faction
	if f == 0 or Gang.pardon == on then
		return
	end
	Gang.pardon = on
	local ok = pcall(call, "LAW::_BLOCK_ENTITY_CRIMES_FOR_FACTION", "h,u32,b->", player(), f % 4294967296, on)
	vise.log(string.format("[FC] le gang ne retient aucun délit : %s (%s)", tostring(on), tostring(ok)))
end

function Gang.hush(on: boolean)
	if Gang.deaf == on then
		return
	end
	Gang.deaf = on
	for _, a in Gang.allies or {} do
		a.loyal = false
	end
	pcall(call, "PLAYER::SET_EVERYONE_IGNORE_PLAYER", "h,b->", player(), on and not Gang.free_ear)
	vise.log("[FC] présence ignorée chez eux : " .. tostring(on))
end

function Gang.trouble()
	table.insert(Gang.angry, clock)
	while #Gang.angry > 0 and clock - Gang.angry[1] > 15 do
		table.remove(Gang.angry, 1)
	end
	if #Gang.angry >= 3 and home.on and vise.storage.get("hush") ~= true then
		vise.log("[FC] le pardon ne suffit pas ici")
		vise.storage.set("hush", true)
	end
end

function Gang.tick(dt: number)
	Gang.wait += dt
	if Gang.wait < 0.4 then
		return
	end
	Gang.wait = 0
	if rank == "none" and not Gang.guest then
		quit_faction()
		Gang.pardon_all(false)
		Gang.hush(false)
		return
	end
	Gang.belong(Gang.among())
	local f, me = gang_faction(), player()
	if f == 0 then
		return
	end
	local u = f % 4294967296
	Gang.pardon_all(true)
	Gang.hush(home.on and clock >= fight_until and vise.storage.get("hush") == true)
	if Gang.everywhere then
		join_faction()
		local ok_m, now = pcall(call, "ENTITY::_GET_ENTITY_FACTION", "h->i32", me)
		if ok_m and type(now) == "number" and now % 4294967296 ~= u then
			pcall(call, "ENTITY::_SET_ENTITY_FACTION", "h,i32->b", me, f)
			vise.log("[FC] réinscrit dans le gang")
		end
	end
	if not Gang.known then
		Gang.known = true
		pcall(call, "LAW::_SET_FOUND_FACTION", "u32->", u)
		local ok, yes = pcall(call, "MISC::_IS_KNOWN_FACTION", "u32->b", u)
		vise.log(string.format("[FC] gang 0x%08X connu du joueur : %s", u, tostring(ok and yes)))
	end
	local ok_h, who = pcall(call, "MISC::_GET_ESCALATION_CHARACTERS", "u32->i32", u)
	local ok_c, grudge = pcall(call, "LAW::_HAS_ENTITY_CRIMES_FOR_FACTION", "h,i32,b->b", me, f, false)
	local hostile = ok_h and type(who) == "number" and who > 0
	if hostile or (ok_c and grudge == true) then
		pcall(call, "MISC::_CLEAR_RETALIATION_FOR_FACTION", "u32->", u)
		pcall(call, "LAW::_CLEAR_PED_CRIMES_FOR_FACTION", "h,i32,h->", me, f, NO_ONE)
		if clock - Gang.peace_at > 20 then
			Gang.peace_at = clock
			vise.log(string.format("[FC] le gang t'en voulait (hostile %s, rancune %s) : effacé", tostring(hostile), tostring(grudge)))
		end
	end
end

local function leave_home()
	if not home.on then
		return
	end
	home.on = false
	threat_back()
	Gang.robber_back()
	if Gang.trial >= 2 then
		pcall(call, "PLAYER::_SET_TENSION_OVERRIDE", "h,f32,b->", player(), 0, false)
	end
	Gang.trial = 0
	if not Gang.everywhere then
		quit_faction()
	end
	pcall(call, "PLAYER::SET_EVERYONE_IGNORE_PLAYER", "h,b->", player(), false)
	for ped in home.staff do
		if alive(ped) then
			pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, false)
		end
	end
	table.clear(home.staff)
end

function Gang.mood(me: string): (string, boolean)
	local function ask(name: string, sig: string, ...: any): any
		local ok, v = pcall(call, name, sig, ...)
		return if ok then v else nil
	end
	local threat, threatened = ask("LAW::_GET_THREAT_STATE_OF_PED", "h->i32", me), ask("LAW::_IS_THREATENED", "h->b", me)
	local alerted, alerted2 = ask("PED::_IS_ALERTED", "h->b", me), ask("PED::_IS_PED_ALERTED", "h->b", me)
	local stance, wants = ask("PED::IS_PED_USING_ACTION_MODE", "h->b", me), ask("PED::IS_PED_WANTING_TO_USE_ACTION_MODE", "h->b", me)
	local text = string.format("menace %s/%s, alerte %s/%s, posture %s/%s, recherché %s, base %s",
		tostring(threat), tostring(threatened), tostring(alerted), tostring(alerted2), tostring(stance), tostring(wants),
		tostring(ask("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player())), tostring(ask("MISC::_IS_LOCAL_PLAYER_IN_ANY_COMPOUND", "->b")))
	return text, threatened == true or stance == true or wants == true or alerted == true
end

Gang.rob = { ped = nil :: string?, since = 0.0, at = 0.0, stopped = 0.0, told = nil :: string? }
function Gang.no_robber(me: string)
	local r = Gang.rob
	if r.ped ~= me then
		Gang.robber_back()
		r.ped, r.since, r.at = me, clock, 0
	end
	if clock - r.at < 1 then
		return
	end
	r.at = clock
	pcall(call, "PED::_SET_ROBBERY_IGNORES_PED", "h,b->", me, false)
	local ok, threatened = pcall(call, "LAW::_IS_THREATENED", "h->b", me)
	local ok_s, spot = pcall(call, "SCRIPT::_GET_SCRIPT_AREA_PED_IS_IN", "h,b->u32", me, true)
	local text = string.format("sous menace %s, lieu à braquer 0x%08X", tostring(ok and threatened), if ok_s and type(spot) == "number" then spot else 0)
	if text ~= r.told then
		r.told = text
		vise.log("[FC] statut de braqueur retiré : " .. text)
	end
	if ok and threatened == true and ok_s and type(spot) == "number" and spot ~= 0 and clock - r.since > 3 and r.stopped < r.since then
		r.stopped = clock
		pcall(call, "SCRIPT::_TRIGGER_ROBBERY_CALM_PEDS", "u32->", spot)
		vise.log("[FC] braquage annulé dans la base")
	end
end

function Gang.robber_back()
	local r = Gang.rob
	if r.ped ~= nil then
		pcall(call, "PED::_SET_ROBBERY_IGNORES_PED", "h,b->", r.ped, true)
		r.ped, r.told = nil, nil
	end
end

Gang.steps = { "rien", "jauge remise", "tension à zéro", "présence rendue", "jauge coupée puis remise" }
function Gang.ease_up(me: string)
	if Gang.trial == 0 then
		pcall(call, "PLAYER::_SET_THREAT_SYSTEM_ENABLED", "b->", true)
		home.threat_off = false
		pcall(call, "PLAYER::_SET_TENSION_OVERRIDE", "h,f32,b->", me, 0, true)
		Gang.trial, Gang.trial_at = 2, clock
		return
	end
	if clock - Gang.trial_at < 5 then
		return
	end
	Gang.trial_at = clock
	local text, tense = Gang.mood(me)
	if text .. Gang.trial ~= Gang.last_mood then
		Gang.last_mood = text .. Gang.trial
		vise.log(string.format("[FC] ton état (essai %d, %s) : %s", Gang.trial, Gang.steps[Gang.trial + 1] or "fini", text))
	end
end

local function tick_home(dt: number)
	home.wait += dt
	if home.wait < 0.5 then
		return
	end
	home.wait = 0
	local place = Gang.place()
	if rank == "none" and not Gang.guest or place == nil or clock < fight_until then
		leave_home()
		return
	end
	if not home.on then
		home.on = true
		vise.log("[FC] chez toi : " .. SPOTS[place].name)
	end
	join_faction()
	local ok_s, wary = pcall(call, "PLAYER::_ARE_ANY_PEDS_SUSPICIOUS_OF_PLAYER", "i32->b", 0)
	local ok_t, trespass = pcall(call, "LAW::_IS_TRESPASSING_IN_ANY_AREA", "h,i32->b", player(), 0)
	if clock - Gang.ease > 1.5 then
		Gang.ease = clock
		pcall(call, "PLAYER::_SET_IS_ACTION_MODE_FORCED_FOR_PLAYER", "b->", false)
		pcall(call, "PED::SET_PED_USING_ACTION_MODE", "h,b,i32->", player(), false, -1)
	end
	Gang.no_robber(player())
	Gang.ease_up(player())
	local s = SPOTS[place]
	for ped, gang in known do
		if not gang and not home.staff[ped] and foes[ped] == nil and dist_to(ped, s.x, s.y) < HOME_M and alive(ped) then
			local ok_n, cross = pcall(call, "PED::_GET_IS_PED_IN_DISPUTE_WITH_PED", "h,h->b", ped, player())
			if ok_n and cross == true then
				home.staff[ped] = true
				pcall(call, "PED::_SHUTDOWN_PED_BEHAVIOUR", "h->", ped)
				pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, true)
			end
		end
	end
end

-- Bar door

local INSIDE_X, INSIDE_Y = -1, 0
local bar_door: string? = nil
local bar_locked = false

local function find_bar_door(): string?
	local q = SPOTS.qg
	local ok, id = pcall(call, "VISE::_DOOR_FIND_NEAREST", "f32,f32,f32,f32->u64", q.x, q.y, q.z, 4)
	if ok and type(id) == "string" and id ~= "0x0000000000000000" then
		return id
	end
	return nil
end

local function lock_bar(on: boolean)
	if on then
		bar_door = find_bar_door()
		if bar_door == nil then
			vise.log("[FC] porte du bar introuvable")
			return
		end
		pcall(call, "OBJECT::_SET_DOOR_OPEN_RATIO", "u64,f32,b,i32->", bar_door, 0, false, 2)
		local ok = pcall(call, "OBJECT::_REQUEST_SET_DOOR_FLAGS", "u64,b,i32,i32,i32->", bar_door, true, 1, 1, 0)
		bar_locked = ok
		vise.log("[FC] porte fermée à clef : " .. tostring(ok) .. " " .. bar_door)
	elseif bar_locked and bar_door ~= nil then
		pcall(call, "OBJECT::_REQUEST_SET_DOOR_FLAGS", "u64,b,i32,i32,i32->", bar_door, true, 1, 0, 0)
		bar_locked = false
		vise.log("[FC] porte ouverte")
	end
end

local function is_inside(ped: string): boolean
	local ok, x, y = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	return ok and type(x) == "number" and (x - SPOTS.qg.x) * INSIDE_X + (y - SPOTS.qg.y) * INSIDE_Y > 1.5
end

local function inside_spot(i: number): (number, number, number)
	local q = SPOTS.qg
	local depth, side = 4 + i * 0.8, (i - 2) * 1.2
	return q.x + INSIDE_X * depth - INSIDE_Y * side, q.y + INSIDE_Y * depth + INSIDE_X * side, q.z
end

local function send_inside(i: number, ped: string)
	local x, y, z = inside_spot(i)
	pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", ped, x, y, z, 1, NO_ONE, false, 0, -1)
end

-- Teleport

type Warp = { name: string, tx: number, ty: number, x: number, y: number, z: number, exact: boolean, ped: string, waited: number, ready: number, settle: number? }
local warp: Warp? = nil

local function end_warp()
	if warp ~= nil then
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", warp.ped, false)
	end
	pcall(call, "STREAMING::CLEAR_FOCUS", "->")
	warp = nil
end

local function spot_near(x: number, y: number, z: number, high: boolean?, from: number?): (number?, number?, number?)
	local bx: number?, by: number?, bz: number? = nil, nil, nil
	for radius = from or 35, if from ~= nil then 135 else 85, if from ~= nil then 6 else 10 do
		for i = 0, 15 do
			local a = i / 16 * 2 * math.pi
			local cx, cy = x + math.cos(a) * radius, y + math.sin(a) * radius
			local cz, exact = WorldNav.resolve_ground_z(cx, cy, z, z, {
				request_collision = false,
				probe_offsets = { if high then 40 else 3 },
				fallback_heights = {},
				use_approx_fallback = false,
			})
			if exact and math.abs(cz - z) < (if high then 30 else 5) then
				local ok, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", cx, cy, cz)
				if ok and road and from ~= nil then
					local top, open = WorldNav.resolve_ground_z(cx, cy, cz, cz, {
						request_collision = false, probe_offsets = { 30 }, fallback_heights = {}, use_approx_fallback = false,
					})
					road = open and math.abs(top - cz) < 1
				end
				if ok and road then
					return cx, cy, cz
				end
				if bx == nil then
					bx, by, bz = cx, cy, cz
				end
			end
		end
	end
	return bx, by, bz
end

local function start_warp(to: Spot?, exact: boolean?, out: boolean?)
	if warp ~= nil then
		return
	end
	local ped = player()
	local ok_v, driving = pcall(call, "PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false)
	local s = to or saved_door or SPOTS.qg
	local with_ride = false
	if ok_v and driving then
		local ok_r, ride = pcall(call, "PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
		local ok_d, driver = pcall(call, "VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", if ok_r then ride else NO_ONE, -1)
		if not ok_r or not ok_d or driver ~= ped then
			say_now("Prends le volant ou descends pour te téléporter.", 3)
			return
		end
		ped = ride
		with_ride = true
		if to == nil then
			s = SPOTS.qg
		end
	end
	warp = { name = if to ~= nil then to.name else SPOTS.qg.name, tx = if to ~= nil then to.x else SPOTS.qg.x, ty = if to ~= nil then to.y else SPOTS.qg.y,
		x = s.x, y = s.y, z = s.z, exact = if to ~= nil then exact == true else saved_door ~= nil and not with_ride, ped = ped, waited = 0, ready = 0, out = out == true }
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
	pcall(call, "STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", s.x, s.y, s.z, 0, 0, 0)
end

local function tick_warp(dt: number)
	local w = warp
	if w == nil then
		return
	end
	w.waited += dt
	if w.settle ~= nil then
		if w.waited - w.settle > 1 then
			end_warp()
		end
		return
	end
	pcall(call, "STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", w.x, w.y, w.z)
	local ok, loaded = pcall(call, "ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION", "v3->b", w.x, w.y, w.z)
	w.ready = if ok and loaded then w.ready + 1 else 0
	if w.waited > 12 then
		end_warp()
		say_now(w.name .. " n'a pas chargé. Vas-y par la route.", 4)
		return
	end
	if w.ready < 5 or w.waited < 1 then
		return
	end
	local x: number?, y: number?, z: number? = w.x, w.y, w.z
	if not w.exact then
		x, y, z = spot_near(w.x, w.y, w.z, nil, if w.out then 90 else nil)
		if x == nil then
			x, y, z = spot_near(w.x, w.y, w.z, true)
		end
	end
	if x == nil or y == nil or z == nil then
		if w.waited < 6 then
			return
		end
		end_warp()
		say_now("Téléportation ratée. Vas-y par la route : " .. w.name .. ".", 4)
		return
	end
	pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", w.ped, x, y, z + 0.6, false, false, false, 0)
	pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", w.ped, WorldNav.heading_between(x, y, w.tx, w.ty))
	pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", w.ped, false)
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", w.ped, false)
	w.settle = w.waited
	goal.warped = clock
end

-- Story steps

local step = "idle"
local step_time = 0.0

local wash: { x: number, y: number, z: number, spot: number, done: number, px: number, py: number }? = nil

local function go(next_step: string)
	step = next_step
	vise.log("[FC] étape : " .. next_step)
	step_time = 0
end

local action: () -> ()

local function start_join()
	if step == "travel" then
		action()
		return
	end
	if step ~= "idle" then
		say_now("Tu as déjà un objectif en cours.")
		return
	end
	if rank ~= "none" then
		say_now("Tu es déjà prospect du Final Chapter.")
		return
	end
	if Gang.chapel ~= nil and vise.storage.get("old_join") ~= true then
		Gang.chapel()
		return
	end
	gps_to("qg")
	go("travel")
	say_now("Va au Thirsty Wolf, le QG du Final Chapter.", 5)
end

local abort_run: () -> () = function() end

local function stop_current(text: string)
	abort_run()
	gps_off()
	gps_target = nil
	lock_bar(false)
	clear_cast()
	door = nil
	wash = nil
	go("idle")
	say_now(text, 5)
end

local function expel()
	leave_home()
	set_link(old_link)
	forget_allies()
	rank = "none"
	rep = 0
	save()
	local undressed = own_clothes()
	stop_current("Tu as attaqué un frère. Tu n'es plus du club, rends les couleurs.")
	if not undressed and own_look == nil then
		vise.log("[FC] pas de copie des vêtements : change-toi dans une armoire")
	end
end

local function accept()
	rank = "prospect"
	rep = 0
	save()
	set_link(1)
	Colors.true_one(RANKS[1].name)
	if not wear_vest() and (model_biker == nil or not wear_colors(model_biker)) then
		say("(La tenue n'est pas disponible, mais tu es bien prospect.)", 4)
	end
	say("Président : Te voilà prospect. Tu fais ce qu'on te dit, quand on te le dit.", 5)
	if Gang.first_bike ~= nil then
		Gang.first_bike()
	end
	say("Ta première course : ouvre le menu Final Chapter.", 5)
	gps_off()
	gps_target = nil
	door = nil
	go("idle")
	Talk.title = clock
end

type MakeJob = {
	kind: string, model: string, x: number, y: number, z: number, h: number,
	done: (string?) -> (), phase: string, waited: number, req: number, cancel: boolean, owner: string,
}
local Make = { jobs = {} :: { MakeJob } }

function Make.add(owner: string, kind: string, model: string, x: number, y: number, z: number, h: number, done: (string?) -> ())
	local base, grade = string.match(model, "^(.-)#(%d)$")
	local hash = NpcDirector.resolve_model_hash(base or model)
	if hash == nil then
		done(nil)
		return
	end
	table.insert(Make.jobs, {
		grade = tonumber(grade), tries = 0, kind = kind, model = hash, x = x, y = y, z = z, h = h, done = done,
		phase = "start", waited = 0, req = 0, cancel = false, owner = owner,
	})
end

function Make.look(grade: number): number?
	local v = Colors.ship[RANKS[grade].name]
	return if v ~= nil then v.outfit else nil
end

function Make.chief(who: string): string
	local g = Colors.level()
	if who == "president" then
		return MODEL_LEADER .. (if g == 5 then "#4" else "#5")
	elseif who == "vice" then
		return if g == 4 then MODEL_GUARD else MODEL_LEADER .. "#4"
	end
	return MODEL_GUARD .. (if g == 3 then "#2" else "#3")
end

function Make.cancel(owner: string)
	for _, j in Make.jobs do
		if j.owner == owner then
			j.cancel = true
		end
	end
end

function Make.there(entity: string): boolean
	local ok, yes = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", entity)
	return not ok or yes == true
end

function Make.delete(entity: string)
	local ok, exists = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", entity)
	if ok and exists then
		pcall(call, "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", entity, true, true)
		pcall(call, "ENTITY::DELETE_ENTITY", "buf->", buffer.fromstring(entity))
	end
end

function Make.let_go(entity: string)
	local ok, exists = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", entity)
	if ok and exists then
		pcall(call, "ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(entity))
	end
end

Make.papers = {} :: { [string]: boolean }
Make.papers_at = 0.0
function Make.legal(v: string)
	if not Make.papers[v] then
		Make.papers[v] = true
		local ok, stolen = pcall(call, "VEHICLE::IS_VEHICLE_STOLEN", "h->b", v)
		if ok and stolen == true then
			vise.log("[FC] véhicule du mod vu comme volé à son arrivée")
		end
	end
	pcall(call, "VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER", "h,b->", v, true)
	pcall(call, "VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", v, false)
	pcall(call, "VEHICLE::SET_VEHICLE_IS_STOLEN", "h,b->", v, false)
	pcall(call, "VEHICLE::SET_VEHICLE_IS_WANTED", "h,b->", v, false)
end

function Make.check_papers(dt: number)
	Make.papers_at += dt
	if Make.papers_at < 1 then
		return
	end
	Make.papers_at = 0
	local ok, v = pcall(call, "PED::GET_VEHICLE_PED_IS_USING", "h,b->h", player(), false)
	if ok and type(v) == "string" and Make.papers[v] then
		local ok_s, stolen = pcall(call, "VEHICLE::IS_VEHICLE_STOLEN", "h->b", v)
		if ok_s and stolen == true then
			vise.log("[FC] ta moto passait pour volée : papiers remis en règle")
			Make.legal(v)
		end
	end
end

function Make.tick(dt: number)
	Make.check_papers(dt)
	local j = Make.jobs[1]
	if j == nil then
		return
	end
	j.waited += dt
	local finished, entity = false, nil :: string?
	if j.phase == "start" then
		if j.cancel then
			table.remove(Make.jobs, 1)
			return
		end
		pcall(call, "STREAMING::REQUEST_MODEL", "u64->", j.model)
		j.phase = "load"
	elseif j.phase == "load" then
		local ok, loaded = pcall(call, "STREAMING::HAS_MODEL_LOADED", "u64->b", j.model)
		if ok and loaded then
			local name = if j.kind == "ped" then "VISE::_CREATE_PED_TRACKED" else "VISE::_CREATE_VEHICLE_TRACKED"
			local ok_r, req = false, nil :: any
			if j.kind == "object" then
				ok_r, req = pcall(call, "VISE::_CREATE_OBJECT_TRACKED", "u64,v3->u32", j.model, j.x, j.y, j.z)
			else
				ok_r, req = pcall(call, name, "u64,v3,f32->u32", j.model, j.x, j.y, j.z, j.h)
			end
			if ok_r and type(req) == "number" and req ~= 0 then
				j.req = req
				j.phase = "wait"
			end
		end
	else
		local ok, state, handle = pcall(call, "VISE::_CREATE_RESULT", "u32->i32,h", j.req)
		if ok and (state == 2 or state == 3) then
			finished = true
			entity = if state == 2 then handle else nil
			pcall(call, "VISE::_CREATE_RELEASE", "u32->", j.req)
		end
	end
	if not finished and j.waited > 10 then
		finished = true
		if j.req ~= 0 then
			pcall(call, "VISE::_CREATE_RELEASE", "u32->", j.req)
		end
		vise.log("[FC] apparition ratée : " .. j.kind .. " " .. j.model)
	end
	if not finished then
		return
	end
	if entity ~= nil and not j.cancel and j.grade ~= nil and j.tries < 10 then
		local want = Make.look(j.grade)
		local ok, has = pcall(call, "PED::_GET_EQUIPPED_OUTFIT_FOR_PED", "h->u32", entity)
		if want ~= nil and ok and has ~= 0 and has ~= want then
			Make.delete(entity)
			j.tries += 1
			j.phase, j.waited, j.req = "load", 0, 0
			return
		end
		vise.log(string.format("[FC] chef demandé : grade %d, tenue %s, essai %d", j.grade, tostring(has), j.tries + 1))
	end
	table.remove(Make.jobs, 1)
	pcall(call, "STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", j.model)
	if entity ~= nil then
		if j.cancel then
			Make.delete(entity)
			return
		end
		pcall(call, "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", entity, true, true)
		pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", entity, true)
		if j.kind == "vehicle" then
			Make.legal(entity)
		elseif j.kind == "object" and j.h ~= 0 then
			pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", entity, WorldNav.normalize_heading(j.h))
		end
	end
	if not j.cancel then
		j.done(entity)
	end
end

local function vehicle_of(ped: string): string?
	local ok, v = pcall(call, "PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
	if not ok or type(v) ~= "string" or v == NO_ONE then
		return nil
	end
	local ok_e, there = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", v)
	return if ok_e and there then v else nil
end

Gang.GATES = {} :: { [string]: boolean }
Gang.seen = vise.storage.get("doors") :: any
if type(Gang.seen) ~= "table" then
	Gang.seen = {}
end
for _, name in {
	"prop_am_gate_tw2_pi_01a_nc", "prop_am_gate_tw2_pi_01a", "prop_am_gate_heavy_tw10_01a", "prop_am_gate_compound_02a",
	"prop_am_gate_compound_02b_l", "prop_am_gate_compound_02b_r", "prop_am_gate_chainlink_03a_l", "prop_am_gate_chainlink_03a_r",
	"prop_am_gate_chainlink_05a_l", "prop_am_gate_chainlink_05a_r", "prop_am_gate_chainlink_06a_l", "prop_am_gate_chainlink_06a_r",
	"prop_am_gate_fencechainlink_01a", "prop_am_gate_fencechainlink_01b", "prop_am_gate_fencechainlink_01d",
	"prop_am_door_roller_02a_5mx4mxm5", "prop_am_door_roller_02a_4m5x4mxm5", "prop_am_door_roller_02a_3m5x3mxm5",
} do
	local hash = NpcDirector.resolve_model_hash(name)
	if hash ~= nil then
		Gang.GATES[string.upper(hash)] = true
	end
end

Gang.PROBES = { 0, 0.3, -0.3, 0.7, -0.7 }

function Gang.unlock(id: string)
	pcall(call, "OBJECT::_REQUEST_SET_DOOR_FLAGS", "u64,b,i32,i32,i32->", id, true, 1, 0, 0)
end

function Gang.swing(id: string, ratio: number)
	pcall(call, "OBJECT::_SET_DOOR_OPEN_RATIO", "u64,f32,b,i32->", id, ratio, false, 2)
end

function Gang.touches(x: number, y: number, z: number, a: number, reach: number): boolean
	return Gang.ray(x, y, z, x + math.cos(a) * reach, y + math.sin(a) * reach, z)
end

function Gang.ray(x: number, y: number, z: number, x2: number, y2: number, z2: number): boolean
	local ok, id = pcall(call, "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32",
		x, y, z, x2, y2, z2, 17, player(), 4)
	if not ok or type(id) ~= "number" or id == 0 then
		return false
	end
	local hit, at, normal, what = buffer.create(16), buffer.create(16), buffer.create(16), buffer.create(16)
	local ok_r, state = pcall(call, "SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, at, normal, what, false)
	return ok_r and state == 2 and buffer.readi32(hit, 0) ~= 0
end

function Gang.look(x: number, y: number, z: number, a: number, reach: number): string?
	local ok, id = pcall(call, "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32",
		x, y, z, x + math.cos(a) * reach, y + math.sin(a) * reach, z, 17, vehicle_of(player()) or player(), 4)
	if not ok or type(id) ~= "number" or id == 0 then
		return nil
	end
	local hit, at, normal, what = buffer.create(16), buffer.create(16), buffer.create(16), buffer.create(16)
	local ok_r, state = pcall(call, "SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, at, normal, what, false)
	if not ok_r or state ~= 2 or buffer.readi32(hit, 0) == 0 then
		return nil
	end
	local e = buffer.tostring(what)
	if e == NO_ONE then
		return nil
	end
	local ok_e, there = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", e)
	return if ok_e and there == true then e else nil
end

function Gang.tick_gates(dt: number)
	if Gang.off then
		return
	end
	if Gang.ran then
		Gang.ran = false
		Gang.slow = if dt > 0.15 then Gang.slow + 1 else 0
		if Gang.slow >= 4 then
			Gang.off = true
			vise.log(string.format("[FC] portails coupés : trop lents (%.0f ms)", dt * 1000))
			return
		end
	end
	Gang.gate_wait += dt
	if Gang.gate_wait < 0.2 then
		return
	end
	Gang.gate_wait = 0
	Gang.ran = true
	Gang.gates()
end

function Gang.gates()
	local ok, px, py, pz = WorldNav.player_coords()
	if not ok then
		return
	end
	for id, g in Gang.doors do
		if Gang.held ~= nil and Gang.held[id] then
			Gang.doors[id] = nil
			continue
		end
		local d = WorldNav.dist2d(px, py, g.x, g.y)
		if g.shut ~= nil then
			if clock - g.shut > 5 then
				if g.was then
					pcall(call, "OBJECT::_REQUEST_SET_DOOR_FLAGS", "u64,b,i32,i32,i32->", id, true, 1, 1, 0)
				end
				Gang.doors[id] = nil
			elseif d < 14 then
				g.shut = nil
				g.push = -100
			end
		elseif d > 24 or rank == "none" and not Gang.guest then
			g.shut = clock
			Gang.swing(id, 0)
		elseif clock - g.push > 1.5 and g.tries < 8 then
			local ok_r, ratio = pcall(call, "OBJECT::_GET_DOOR_OPEN_RATIO", "u64->f32", id)
			if ok_r and type(ratio) == "number" and math.abs(ratio) < 0.9 then
				g.push = clock
				g.tries += 1
				Gang.unlock(id)
				if g.tries == 4 then
					pcall(call, "OBJECT::_SET_DOOR_LOCK_STATE", "u64,i32->", id, 0)
				end
				Gang.swing(id, 1)
				if g.tries == 3 or g.tries == 8 then
					vise.log(string.format("[FC] portail %s : essai %d, ouverture %.2f", id, g.tries, ratio))
				end
			end
		end
	end
	if rank == "none" and not Gang.guest or bar_locked or clock < fight_until or Gang.place() == nil then
		return
	end
	Gang.turn = Gang.turn % #Gang.PROBES + 1
	local riding = vehicle_of(player())
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", riding or player())
	if not ok_h or type(h) ~= "number" then
		return
	end
	local e = Gang.look(px, py, pz + 0.3, h + math.pi / 2 + Gang.PROBES[Gang.turn], 13)
	if e == nil then
		return
	end
	local ok_d, door = pcall(call, "OBJECT::_IS_PROP_A_DOOR", "h->b", e)
	local is_door = ok_d and door == true
	if not Gang.noted[e] then
		Gang.noted[e] = true
		local ok_m, model = pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", e)
		if is_door == true then vise.log(string.format("[FC] devant toi : %s, porte %s", tostring(ok_m and model), tostring(is_door))) end
	end
	if not is_door then
		return
	end
	local ok_i, id = pcall(call, "OBJECT::_GET_DOOR_FROM_ENTITY", "h->u64", e)
	if not ok_i or type(id) ~= "string" or id == "0x0000000000000000" or Gang.doors[id] ~= nil then
		return
	end
	local ok_l, locked = pcall(call, "OBJECT::_IS_LOCKED_DOOR", "u64->b", id)
	local ok_r, ratio = pcall(call, "OBJECT::_GET_DOOR_OPEN_RATIO", "u64->f32", id)
	local was = ok_l and locked == true
	local ok_g, kind = pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", e)
	local gate = ok_g and type(kind) == "string" and Gang.GATES[string.upper(kind)] == true
	if Gang.held ~= nil and Gang.held[id] then
		return
	end
	if ok_r and type(ratio) == "number" and math.abs(ratio) > 0.5 or not (was or gate or riding ~= nil) then
		return
	end
	local ok_p, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
	if not ok_p or type(x) ~= "number" then
		return
	end
	if Gang.seen[id] == nil then
		Gang.seen[id] = { x = x, y = y, was = was }
		vise.storage.set("doors", Gang.seen)
	end
	Gang.doors[id] = { x = x, y = y, z = z, was = was, since = clock, push = clock, tries = 0, shut = nil }
	Gang.unlock(id)
	Gang.swing(id, 1)
	vise.log(string.format("[FC] on t'ouvre : %s (fermée à clé : %s)", id, tostring(was)))
	if clock - Gang.told > 60 then
		Gang.told = clock
		say(Words.gate(), 3)
	end
end

function Gang.close()
	for id in Gang.doors do
		Gang.swing(id, 0)
	end
	table.clear(Gang.doors)
end

function Make.roof(x: number, y: number, z: number): boolean
	local low, exact = WorldNav.resolve_ground_z(x, y, z, z, {
		request_collision = false, probe_offsets = { -0.6 }, fallback_heights = {}, use_approx_fallback = false,
	})
	return exact and z - low > 1.6
end

function Make.covered(x: number, y: number, z: number): boolean
	return Gang.ray(x, y, z + 1.2, x, y, z + 14)
end

function Make.shut_in(ped: string): boolean
	local ok, x, y, z = WorldNav.player_coords()
	local ok_p, px, py, pz = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	return ok and ok_p and type(pz) == "number" and Make.covered(px, py, pz) and not Make.covered(x, y, z)
		and Gang.ray(x, y, z + 0.6, px, py, pz + 0.6)
end

function Make.around(distance: number, angle: number): (number, number, number)
	local ok, x, y, z = WorldNav.player_coords()
	if not ok then
		return 0, 0, 0
	end
	local inside = Make.covered(x, y, z)
	for turn = 0, 15 do
		if turn == 8 then
			distance *= 0.6
		end
		local a = angle + turn * math.pi / 4
		local px, py = x + math.cos(a) * distance, y + math.sin(a) * distance
		local gz, exact = WorldNav.resolve_ground_z(px, py, z, z, {
			request_collision = false, probe_offsets = { 2 }, fallback_heights = {}, use_approx_fallback = false,
		})
		if exact and gz - z < 0.6 and z - gz < 4 and not Make.roof(px, py, gz) and (inside or not Make.covered(px, py, gz)) then
			return px, py, gz
		end
	end
	return x + math.cos(angle) * distance, y + math.sin(angle) * distance, z
end

-- Money

local Money = { BANK = 0x545AA73A, flash = nil :: { text: string, sub: string, till: number }? }

function Money.read(bucket: number): number?
	local ok, balance = pcall(call, "VISE::_ADD_CASH", "u32,i64->i64", bucket, 0)
	return if ok and type(balance) == "number" and balance >= 0 then balance else nil
end

function Money.show(amount: number)
	if amount > 0 then
		local ok, x, y, z = WorldNav.player_coords()
		if ok then
			pcall(vise.audio.listener, x, y, z, 0)
			pcall(vise.audio.play_at, "fc/cash.wav", x, y, z, { volume = 0.9, near = 5, far = 40 })
		end
	end
	local cash = Money.read(WALLET)
	Money.flash = {
		text = (if amount >= 0 then "+" else "-") .. math.abs(amount) .. " $",
		sub = if cash ~= nil then string.format("Liquide : %d $", cash) else "",
		till = clock + 7,
	}
end

function Money.give(amount: number): boolean
	local before = Money.read(WALLET)
	pcall(call, "VISE::_ADD_CASH", "u32,i64->i64", WALLET, amount)
	local after = Money.read(WALLET)
	local got = if before ~= nil and after ~= nil then after - before else 0
	vise.log(string.format("[FC] paie de %d $ : liquide %s -> %s", amount, tostring(before), tostring(after)))
	if got < amount then
		local ok, sent = pcall(call, "VISE::_BANK_CREDIT", "i64->i64", amount - math.max(0, got))
		vise.log("[FC] le reste par virement : " .. tostring(sent))
		if ok and type(sent) == "number" and sent > 0 then
			got += sent
		end
	end
	pcall(call, "VISE::_GET_BANK_BALANCE", "u32->i64", 1)
	if got > 0 then
		Money.show(got)
	end
	return got > 0
end

function Money.take(amount: number): boolean
	for _, bucket in { WALLET, Money.BANK } do
		local ok, balance = pcall(call, "VISE::_ADD_CASH", "u32,i64->i64", bucket, 0)
		if ok and type(balance) == "number" and balance >= amount then
			local ok_t, left = pcall(call, "VISE::_ADD_CASH", "u32,i64->i64", bucket, -amount)
			pcall(call, "VISE::_GET_BANK_BALANCE", "u32->i64", 1)
			if amount > 0 then
				Money.show(-amount)
			end
			return ok_t and type(left) == "number" and left >= 0
		end
	end
	return false
end

-- Bikes

type BikeInfo = { model: string, name: string, price: number, rep: number }
local Bikes = {
	list = {
		{ model = "enduro", name = "Dinka Enduro 72", price = 3000, rep = 0 },
		{ model = "avarus", name = "LCC Avarus", price = 6000, rep = 10 },
		{ model = "nightblade2", name = "Western Nightblade", price = 12000, rep = 25 },
		{ model = "zombieb", name = "Western Zombie Bobber", price = 20000, rep = 45 },
		{ model = "sovereign107", name = "Western Sovereign 107", price = 30000, rep = 75 },
		{ model = "esskey", name = "Principe Esskey", price = 42000, rep = 110 },
		{ model = "cliffhanger", name = "Western Cliffhanger 72", price = 55000, rep = 150 },
	} :: { BikeInfo },
	owned = {} :: { [string]: number },
	current = nil :: string?,
	entity = nil :: string?,
	busy = false,
}
do
	local swap = { blade500 = "nightblade2", fcr = "nightblade2" } :: { [string]: string }
	local o = vise.storage.get("bikes") :: any
	if type(o) == "table" then
		for model, level in o do
			if type(level) == "number" then
				Bikes.owned[swap[tostring(model)] or tostring(model)] = level
			end
		end
	end
	local c = vise.storage.get("bike")
	c = swap[tostring(c)] or c
	if type(c) == "string" and Bikes.owned[c] ~= nil then
		Bikes.current = c
	end
end

function Bikes.info(model: string): BikeInfo
	for _, b in Bikes.list do
		if b.model == model then
			return b
		end
	end
	return Bikes.list[1]
end

function Bikes.save()
	vise.storage.set("bikes", Bikes.owned)
	if Bikes.current ~= nil then
		vise.storage.set("bike", Bikes.current)
	end
end

function Bikes.tune(entity: string, level: number)
	if level <= 0 then
		return
	end
	local done = {}
	for field, value in { [0x69D41173] = 1 + 0.08 * level, [0x8BF3CD78] = 1 + 0.2 * level } do
		local ok, applied = pcall(call, "VISE::_SET_VEHICLE_HANDLING_F32", "h,u32,f32->b", entity, field, value)
		table.insert(done, tostring(ok and applied))
	end
	vise.log("[FC] moteur niveau " .. level .. " : " .. table.concat(done, " "))
end

function Bikes.bring()
	local model = Bikes.current
	if model == nil then
		say_now("Tu n'as pas encore de moto. Il y en a dans chaque QG.", 4)
		return
	end
	if Bikes.busy then
		return
	end
	local ok_v, riding = pcall(call, "PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", player(), false, false, false)
	if ok_v and riding then
		say_now("Descends d'abord de ton véhicule.", 3)
		return
	end
	if Bikes.entity ~= nil then
		Make.delete(Bikes.entity)
		Bikes.entity = nil
	end
	local heading = 0
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if ok_h and type(h) == "number" then
		heading = h
	end
	local x, y, z = Make.around(4, heading + math.pi / 2)
	Bikes.busy = true
	Make.add("bike", "vehicle", model, x, y, z + 0.5, heading, function(entity: string?)
		Bikes.busy = false
		if entity == nil then
			say_now("La moto n'a pas pu être livrée ici. Essaie dans un endroit dégagé.", 4)
			return
		end
		Bikes.entity = entity
		pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", entity, true, 0, true)
		Gang.shop.dress(entity, model)
		say_now(Bikes.info(model).name .. " : elle est devant toi.", 3)
	end)
end

function Bikes.at_shop(): boolean
	if rank == "none" then
		say_now("Réservé aux gars du club.", 3)
		return false
	end
	for _, key in { "qg", "garage", "depot", "farm" } do
		if near(key, 90) then
			return true
		end
	end
	say_now("Il faut être dans un QG du club.", 3)
	return false
end

function Bikes.pay(b: BikeInfo): boolean
	if not Bikes.at_shop() then
		return false
	end
	if rep < b.rep then
		say_now(string.format("Mécano : Celle-là, c'est à partir de %d de réputation.", b.rep), 4)
		return false
	end
	if not Money.take(b.price) then
		say_now(string.format("Mécano : Reviens avec %d $.", b.price), 4)
		return false
	end
	Bikes.owned[b.model] = 0
	Bikes.current = b.model
	Bikes.save()
	Bikes.labels()
	return true
end

function Bikes.choose(b: BikeInfo)
	if Bikes.owned[b.model] ~= nil then
		Bikes.current = b.model
		Bikes.save()
		Bikes.bring()
	elseif Bikes.pay(b) then
		say_now("Mécano : Bon choix. Prends-en soin.", 3)
		Bikes.bring()
	end
end

function Bikes.label(b: BikeInfo): string
	return if Bikes.owned[b.model] == nil then string.format("Acheter : %s - %d $", b.name, b.price) else "Appeler : " .. b.name
end

function Bikes.labels()
end

function Gang.first_bike()
	if next(Bikes.owned) == nil then
		Bikes.owned.enduro, Bikes.current = 0, "enduro"
		Bikes.save()
		Bikes.labels()
		say("Mécano : Une vieille Enduro traîne au garage. Elle est à toi. Les Western, ça se mérite.", 5)
	end
end

function Bikes.fix()
	if Bikes.entity ~= nil and alive(Bikes.entity) then
		pcall(call, "VEHICLE::SET_VEHICLE_FIXED", "h->", Bikes.entity)
		say_now("Moto réparée.", 3)
	else
		say_now("Appelle d'abord ta moto.", 3)
	end
end

-- Missions

local Chat: any = nil
local Deals: any = nil
type Stage = { enter: (() -> ())?, tick: (number) -> boolean, hint: string? }
type Run = {
	title: string, pay: number, rep: number, stages: { Stage }, at: number, entered: boolean,
	key: boolean, foes: { string }, cast: { string }, left: number?, warned: boolean, won: (() -> ())?, story: boolean,
	waiting: boolean?, pic: string?, crew: string?, car: string?, id: string?, seed: number?, brief: string?, kind_text: string?,
}
local Runs = { now = nil :: Run?, done = 0, dead_wait = 0.0, grab = nil :: any, BAGS = {} :: { [string]: string }, NAMES = {} :: { [string]: string }, ANIMS = {} :: { [string]: number }, POSES = {} :: { number }, busy = nil :: ((number, number) -> boolean)?, resume = nil :: any, hint = nil :: string?, bar = nil :: { part: number, text: string }?, since = -100.0, out = {} :: { [string]: number }, lying = {} :: { [string]: number }, last = nil :: string?, closing = false }
do
	local n = vise.storage.get("missions")
	Runs.done = if type(n) == "number" then n else rep
end

local RIVALS = { "g_m_m_kingfishers_00", "g_m_m_polillanegra_00", "g_m_m_san4san_00", "g_m_m_koltandassoc_00" }
Runs.CREWS = {
	{ "g_m_m_kingfishers_00", "g_m_m_kingfishers_grd_00", "g_m_m_kingfishers_ldr_00" },
	{ "g_m_m_polillanegra_00", "g_m_m_polillanegra_01", "g_m_m_polillanegra_02", "g_m_m_polillanegra_grd_00" },
	{ "g_m_m_san4san_00", "g_m_m_san4san_grd_00", "g_m_m_san4san_cooks_00", "g_m_m_san4san_ldr_00" },
	{ "g_m_m_koltandassoc_00", "g_m_m_koltandassoc_grd_00", "g_m_m_koltandassoc_ldr_00" },
	{ "g_m_m_coa_cartel_00" },
	{ "g_m_m_m7mara_00", "g_m_m_m7mara_01", "g_m_m_m7mara_grd_00" },
	{ "a_m_x_aa_criminalcitycrime_casual_mixed_mid_00", "a_m_x_aa_townersstreet_casual_mixed_low_00" },
	{ "a_m_x_aa_partyredneck_mixed_mixed_mid_00", "a_m_x_aa_urbanredneck_mixed_mixed_mid_00" },
}
Runs.recent = {} :: { number }
Runs.extra = {} :: { [string]: any }
Runs.GANGS = {
	m7 = { "g_m_m_m7mara_grd_00", "g_m_m_m7mara_00", "g_m_m_m7mara_01", "g_m_m_m7mara_ldr_00" },
	guardia = { "g_m_m_guardia_grd_00", "g_m_m_guardia_00", "g_m_m_guardia_ldr_00" },
	san4san = { "g_m_m_san4san_grd_00", "g_m_m_san4san_00", "g_m_m_san4san_ldr_00" },
	koltan = { "g_m_m_koltandassoc_grd_00", "g_m_m_koltandassoc_00", "g_m_m_koltandassoc_00", "g_m_m_koltandassoc_ldr_00" },
	kingfishers = { "g_m_m_kingfishers_grd_00", "g_m_m_kingfishers_00", "g_m_m_kingfishers_grd_00", "g_m_m_kingfishers_ldr_00" },
}
function Runs.crew(): (number) -> string
	local r = Runs.now :: any
	local set = if r ~= nil then Runs.GANGS[r.crew] else nil
	if set ~= nil then
		return function(i: number): string
			return set[(i - 1) % #set + 1]
		end
	end
	local pick_
	repeat
		pick_ = math.random(1, #Runs.CREWS)
	until table.find(Runs.recent, pick_) == nil
	table.insert(Runs.recent, pick_)
	if #Runs.recent > 3 then
		table.remove(Runs.recent, 1)
	end
	local c, shift = Runs.CREWS[pick_], math.random(0, 3)
	return function(i: number): string
		return c[(i + shift) % #c + 1]
	end
end
local GUNS = { 0x5875B5DC, 0xA0F6D6A7, 0xB0942FB7 }
local BATS = { 0xA856495A, 0x29E48687, 0x4969611C }

local keep_with_crew: (string) -> boolean = function()
	return false
end

Runs.body = nil :: { x: number, y: number, z: number }?
function Runs.mark_body(ped: string)
	local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if ok and type(x) == "number" then
		local gz = WorldNav.resolve_ground_z(x, y, z, z, { request_collision = false, probe_offsets = { 1 }, fallback_heights = {}, use_approx_fallback = false })
		Runs.body = { x = x, y = y, z = if math.abs(gz - z) < 2.5 then gz else z }
	end
end

function Runs.beaten(ped: string): boolean
	if Runs.out[ped] ~= nil or not alive(ped) then
		return true
	end
	for _, name in { "PED::WAS_PED_KNOCKED_OUT", "PED::IS_PED_INCAPACITATED", "PED::_IS_PED_DYING", "PED::_IN_DOWNED_MOTION_STATE", "PED::IS_PED_FATALLY_INJURED" } do
		local ok, yes = pcall(call, name, "h->b", ped)
		if ok and yes == true then
			Runs.out[ped] = clock
			vise.log("[FC] hors de combat : " .. name)
			return true
		end
	end
	local ok_h, life = pcall(call, "ENTITY::GET_ENTITY_HEALTH", "h->i32", ped)
	if ok_h and type(life) == "number" and life > 0 and life <= 10 then
		Runs.out[ped] = clock
		return true
	end
	local ok, lying = pcall(call, "PED::IS_PED_RAGDOLL", "h->b", ped)
	if ok and lying == true then
		local since = Runs.lying[ped] or clock
		Runs.lying[ped] = since
		if clock - since > 6 then
			Runs.out[ped] = clock
			vise.log("[FC] hors de combat : au sol depuis 6 s")
			return true
		end
	else
		Runs.lying[ped] = nil
	end
	return false
end

function Gang.down(ped: string): boolean
	return Runs.beaten(ped)
end

function Runs.release(r: Run)
	table.clear(Runs.out)
	table.clear(Runs.lying)
	Make.cancel("run")
	for _, e in r.foes do
		Make.let_go(e)
	end
	Runs.load_end()
	if (r :: any).over ~= nil then
		(r :: any).over()
	end
	for _, e in r.cast do
		if not keep_with_crew(e) then
			Make.let_go(e)
		end
	end
	blips:cleanup()
	gps_target = nil
	wash = nil
	Runs.grab, Runs.hint = nil, nil
	if Runs.bar ~= nil then
		Runs.bar = nil
		Runs.unpose(player())
	end
end

function Runs.fail(text: string)
	local r = Runs.now
	if r == nil then
		return
	end
	Runs.now = nil
	Runs.release(r)
	vise.storage.set("resume", nil)
	go("idle")
	if r.story then
		Chat.happened("lost")
	end
	say_now("Mission ratée : " .. text, 5)
end

function Runs.win()
	local r = Runs.now
	if r == nil then
		return
	end
	Runs.now = nil
	Runs.release(r)
	vise.storage.set("resume", nil)
	go("idle")
	local before = rank_name(rep)
	local paid = r.pay == 0 or Money.give(r.pay)
	rep += r.rep * 0.5
	if r.story then
		Chat.happened("won")
		Runs.done += 1
		if r.id ~= nil then
			Runs.mark_seen(r.id)
		end
		vise.storage.set("missions", Runs.done)
	end
	save()
	if r.pay > 0 or r.rep > 0 then
	say(
		if paid
			then string.format("Mission réussie : +%d $. Réputation : %g.", r.pay, rep)
			else string.format("Mission réussie. Réputation : %g. (Paiement refusé par le jeu.)", rep),
		5
	)	end

	if rank_name(rep) ~= before then
		say("Président : Tu montes en grade. Te voilà " .. rank_name(rep) .. ".", 6)
		say("Le club t'attend à la table : touche Fin, puis NOUVELLE TENUE.", 6)
		say("De nouveaux business peuvent s'ouvrir aussi.", 4)
	end
	if r.won ~= nil then
		r.won()
	end
end

function Runs.travel(place: string, need_key: boolean, text: string?, outside: boolean?): Stage
	local reach = if place == "qg" then NEAR_QG_M else NEAR_JOB_M
	local told, still = false, 0.0
	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text or ("Va à " .. SPOTS[place].name .. "."), 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local here = near(place, reach)
			r.waiting = here and need_key
			if here and not need_key then
				return true
			end
			if here then
				local on_foot = vehicle_of(player()) == nil
				local ready = on_foot and (not outside or Runs.under_sky())
				still = if ready then still + dt else 0
				if not ready and not told then
					told = true
					say(if on_foot then "Sors sur le parking." else "Descends de ton véhicule.", 3)
				end
				if still > 1.5 or (r.key and ready) then
					r.waiting = false
					return true
				end
			elseif r.key then
				say_now("Va à " .. SPOTS[place].name .. ".", 3)
			end
			return false
		end,
	}
end

function Runs.under_sky(): boolean
	local ok, x, y, z = WorldNav.player_coords()
	if not ok then
		return false
	end
	local top, exact = WorldNav.resolve_ground_z(x, y, z, z, {
		request_collision = false, probe_offsets = { 30 }, fallback_heights = {}, use_approx_fallback = false,
	})
	return exact and top < z + 1.5
end

function Runs.talk(lines_: { string }): Stage
	return {
		enter = function()
			for _, l in lines_ do
				say(l, 4)
			end
		end,
		tick = function(_dt: number): boolean
			return not talking()
		end,
	}
end

function Runs.fight(count: number, armed: number, text: string, goal_text: string?): Stage
	local task = goal_text or "Plus un debout. Morts ou dans les pommes, c'est pareil."
	local spawned, order_wait = 0, 0.0
	local home_x, home_y = 0, 0
	local mine: { string } = {}
	local last_up = nil :: string?
	return {
		hint = task,
		enter = function()
			local r = Runs.now :: Run
			local first = string.match(text, "^%S+") or ""
			local told = first == "Ils" or first == "Leurs" or first == "Embuscade" or first == "On"
			say_now(if told then text else "Rival : " .. text, 3)
			say(task, 5)
			gps_off()
			local _, x, y = WorldNav.player_coords()
			home_x, home_y = x, y
			fight_until = clock + 20
			leave_home()
			local crew = Runs.crew()
			for i = 1, count do
				local px, py, pz = Make.around(20 + i * 2, i * 2.1 + Runs.done)
				Make.add("run", "ped", crew(i), px, py, pz, WorldNav.heading_between(px, py, x, y), function(ped: string?)
					spawned += 1
					if ped ~= nil then
						table.insert(r.foes, ped)
						table.insert(mine, ped)
						local gun = armed == 2 or (armed == 1 and i % 2 == 0)
						local pool = if gun then GUNS else BATS
						pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", ped, pool[i % #pool + 1], 1)
						Runs.hostile(ped)
					end
				end)
			end
		end,
		tick = function(dt: number): boolean
			fight_until = clock + 10
			order_wait += dt
			local up = 0
			local _, fx, fy = WorldNav.player_coords()
			for _, ped in mine do
				if not Runs.beaten(ped) and dist_to(ped, fx, fy) < 110 then
					up += 1
					last_up = ped
					if order_wait > 5 and not fighting(ped, NO_ONE) then
						Runs.hostile(ped)
					end
				end
			end
			if order_wait > 5 then
				order_wait = 0
			end
			Runs.hint = task .. (if up > 1 then string.format(" Encore %d debout.", up) elseif up == 1 then " Encore un debout." else "")
			local ok, x, y = WorldNav.player_coords()
			if ok and WorldNav.dist2d(x, y, home_x, home_y) > 220 then
				Runs.fail("tu as fui.")
				return false
			end
			if spawned == count and #mine == 0 then
				vise.log("[FC] aucun ennemi n'est apparu, on passe")
				return true
			end
			if spawned == count and up == 0 and last_up ~= nil then
				Runs.mark_body(last_up)
			end
			return spawned == count and up == 0
		end,
	}
end

local Wash = {
	machine = nil :: string?, wand = nil :: string?, taken = false, asked = false, spraying = false, sound = nil :: number?,
	points = {} :: { { x: number, y: number, z: number, nx: number?, ny: number? } }, ray = -1, h0 = 0.0,
	dirt = {} :: { [number]: { string } }, fade = 0.0,
	stain = nil :: { x: number, y: number, w: number, h: number, a: number, text: string }?,
	jet = {} :: { number }, dict = "ambient@scenarios@prop@pressurewasher@wall@male_a@average@base",
}

function Wash.project(x: number, y: number, z: number): (number?, number?)
	local bx, by = buffer.create(8), buffer.create(8)
	local ok, on = pcall(call, "GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", x, y, z, bx, by)
	if not ok or not on then
		return nil, nil
	end
	return buffer.readf32(bx, 0), buffer.readf32(by, 0)
end

function Wash.wall(x: number, y: number, z: number, a: number, reach: number): (number?, number, number, number)
	local ok, id = pcall(call, "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32",
		x, y, z, x + math.cos(a) * reach, y + math.sin(a) * reach, z, 1, player(), 7)
	if not ok or type(id) ~= "number" or id == 0 then
		return nil, 0, 0, 0
	end
	local hit, at, normal, what = buffer.create(16), buffer.create(16), buffer.create(16), buffer.create(16)
	local ok_r, state = pcall(call, "SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, at, normal, what, false)
	if not ok_r or state ~= 2 or buffer.readi32(hit, 0) == 0 or math.abs(buffer.readf32(normal, 8)) > 0.3 then
		return nil, 0, 0, 0
	end
	return buffer.readf32(at, 0), buffer.readf32(at, 4), buffer.readf32(normal, 0), buffer.readf32(normal, 4)
end

function Wash.look()
	local w = wash :: any
	local n = Wash.ray
	Wash.ray += 1
	if n < 24 and #Wash.points < 4 then
		local x, y, nx, ny = Wash.wall(w.px, w.py, w.z + 0.35, Wash.h0 + (n * 5 % 24) / 24 * 2 * math.pi, 15)
		if x ~= nil and WorldNav.dist2d(x, y, w.px, w.py) > 2.5 then
			local free = true
			for _, p in Wash.points do
				free = free and WorldNav.dist2d(x, y, p.x, p.y) > 2.6
			end
			local gz, exact = WorldNav.resolve_ground_z(x + nx * 1.8, y + ny * 1.8, w.z, w.z - 1, {
				request_collision = false, probe_offsets = { 0.6 }, fallback_heights = {}, use_approx_fallback = false,
			})
			local top, open = WorldNav.resolve_ground_z(x + nx * 2.2, y + ny * 2.2, w.z, w.z - 1, {
				request_collision = false, probe_offsets = { 30 }, fallback_heights = {}, use_approx_fallback = false,
			})
			if free and exact and math.abs(gz - (w.z - 1)) < 1.2 and (not open or top < gz + 0.6) then
				table.insert(Wash.points, { x = x, y = y, z = gz + 1.35, nx = nx, ny = ny })
			end
		end
		return
	end
	vise.log("[FC] karcher : " .. #Wash.points .. " taches sur les murs")
	for ring = 5, 8, 3 do
		for i = 0, 7 do
			local a = (i * 3 % 8) / 8 * 2 * math.pi
			local px, py = w.px + math.cos(a) * ring, w.py + math.sin(a) * ring
			local pz, exact = WorldNav.resolve_ground_z(px, py, w.z, w.z - 1, {
				request_collision = false, probe_offsets = { 1.5 }, fallback_heights = {}, use_approx_fallback = false,
			})
			if #Wash.points < 4 and exact and math.abs(pz - (w.z - 1)) < 1 then
				table.insert(Wash.points, { x = px, y = py, z = pz })
			end
		end
	end
	if #Wash.points == 0 then
		table.insert(Wash.points, { x = w.px + 3, y = w.py, z = w.z - 1 })
	end
	Wash.ray = -1
	Wash.soil()
	if Wash.taken then
		Wash.mark()
	end
end

Wash.LAYERS = {
	{ "mint_decal_graffiti_01a", "mint_decal_grunge_01a", "mint_decal_waterleak_02a" },
	{ "mint_decal_grunge_01c", "mint_decal_moss_01d", "mint_decal_waterleak_04a" },
	{ "mint_decal_graffiti_02a", "mint_decal_grunge_01d", "mint_decal_waterleak_03a" },
	{ "mint_decal_grunge_01b", "mint_decal_grunge_01f", "mint_decal_waterleak_05a" },
}
function Wash.soil()
	for i, p in Wash.points do
		local nx, ny = p.nx, p.ny
		Wash.dirt[i] = {}
		if nx ~= nil and ny ~= nil then
			for k, model in Wash.LAYERS[(i - 1) % #Wash.LAYERS + 1] do
				for side = 0, 1 do
					local gap = 0.02 + k * 0.008
					local x, y = p.x + nx * gap, p.y + ny * gap
					local h = WorldNav.normalize_heading(math.atan2(-nx, ny) + side * math.pi)
					Make.add("wash", "object", model, x, y, p.z, h, function(entity: string?)
						if entity == nil then
							return
						end
						pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", entity, false, false)
						pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, true)
						pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", entity, x, y, p.z, false, false, false, 0)
						pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", entity, h)
						if Wash.dirt[i] ~= nil then
							table.insert(Wash.dirt[i], entity)
						else
							Make.delete(entity)
						end
					end)
				end
			end
		end
	end
end

function Wash.wear(i: number, part: number)
	local list = Wash.dirt[i]
	if list == nil then
		return
	end
	for _, e in list do
		if part >= 1 then
			Make.delete(e)
		else
			pcall(call, "ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", e, math.floor(255 * (1 - part)), false)
		end
	end
	if part >= 1 then
		Wash.dirt[i] = nil
	end
end

function Wash.begin(x: number, y: number, z: number)
	Wash.points = {}
	wash = { x = x, y = y, z = z, spot = 0, done = 0, px = x, py = y }
	Wash.ray = 0
	Wash.taken, Wash.asked = false, false
	local h = 0
	local ok_h, got = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if ok_h and type(got) == "number" then
		h = got
	end
	Wash.h0 = h
	local mx, my = WorldNav.offset_from_heading(x, y, z, h, 2.2, 0, 0)
	wash.x, wash.y = mx, my
	Make.add("wash", "object", "prop_am_pressurewasher_industrial_01a", mx, my, z - 1, h, function(entity: string?)
		Wash.machine = entity
		if entity ~= nil then
			pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", entity, false)
			pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, true)
		end
	end)
	say("Le karcher est devant toi : touche F pour le prendre. Les murs sont dégueulasses.", 6)
end

function Wash.take()
	local w = wash
	if w == nil or Wash.taken then
		return
	end
	Wash.taken = true
	w.spot = 1
	pcall(function()
		vise.anim.request_dict(Wash.dict)
	end)
	local _, x, y, z = WorldNav.player_coords()
	Make.add("wash", "object", "prop_am_ped_pressurewasher_wand_anim_01a", x, y, z + 1, 0, function(entity: string?)
		Wash.wand = entity
		if entity == nil then
			return
		end
		local me = player()
		local ok, bone = pcall(call, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", me, vise.joaat("PH_R_HAND"))
		if not ok or type(bone) ~= "number" or bone < 0 then
			ok, bone = pcall(call, "PED::GET_PED_BONE_INDEX", "h,i32->i32", me, 28422)
		end
		vise.log("[FC] karcher en main, os " .. tostring(bone))
		pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", entity, false, false)
		pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", entity, me,
			if ok and type(bone) == "number" then bone else -1, 0, 0, 0, 0, 0, 0, false, false, false, false, 2)
	end)
	say_now("Approche-toi de la tache et tourne-toi vers elle : ça lave tout seul.", 6)
	Wash.mark()
end

function Wash.mark()
	blips:cleanup()
	local p = if wash ~= nil then Wash.points[wash.spot] else nil
	if p ~= nil then
		goal.add(p.x, p.y, p.z, false)
	end
end

function Wash.spray(on: boolean)
	if on == Wash.spraying then
		return
	end
	Wash.spraying = on
	pcall(function()
		if on then
			vise.anim.play(player(), Wash.dict, "base", { loop = true, upper_body = true, secondary = true, blend_in = 0.25, blend_out = 0.25, timeout = 5 })
		else
			vise.anim.stop(player(), Wash.dict, "base", 4)
		end
	end)
	if not on then
		Wash.hush()
		table.clear(Wash.jet)
	end
end

function Wash.hush()
	if Wash.sound ~= nil then
		pcall(vise.audio.stop, Wash.sound)
		Wash.sound = nil
	end
end

function Wash.put_away()
	Wash.spray(false)
	Make.cancel("wash")
	for _, e in { Wash.wand or "", Wash.machine or "" } do
		if e ~= "" then
			Make.delete(e)
		end
	end
	Wash.wand, Wash.machine, Wash.stain, Wash.taken = nil, nil, nil, false
	for i = 1, #Wash.points do
		Wash.wear(i, 1)
	end
	table.clear(Wash.dirt)
	table.clear(Wash.points)
end

function Wash.tick(dt: number)
	local w = wash
	if w == nil then
		if #Wash.points > 0 or Wash.machine ~= nil then
			Wash.put_away()
		end
		return
	end
	local ok, x, y, z = WorldNav.player_coords()
	if not ok then
		return
	end
	if Wash.ray >= 0 then
		Wash.look()
		return
	end
	if not Wash.taken then
		Wash.stain = nil
		return
	end
	local p = Wash.points[w.spot]
	if p == nil then
		wash = nil
		return
	end
	local d = WorldNav.dist2d(x, y, p.x, p.y)
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	local off = if ok_h and type(h) == "number" then math.abs(WorldNav.angle_delta(h, WorldNav.heading_between(x, y, p.x, p.y))) else 0
	local on = d < 4.5 and (off < 0.9 or d < 1) and vehicle_of(player()) == nil and clock > fight_until
	Wash.spray(on)
	if on then
		w.done += dt
		Wash.fade += dt
		if Wash.fade > 0.15 then
			Wash.fade = 0
			Wash.wear(w.spot, math.min(0.99, w.done / WASH_S))
		end
		if w.done >= WASH_S then
			Wash.wear(w.spot, 1)
			w.spot += 1
			w.done = 0
			Wash.spray(false)
			say_now(string.format("Tache %d sur %d nettoyée.", w.spot - 1, #Wash.points), 3)
			Wash.mark()
			return
		end
		table.clear(Wash.jet)
		local dir = WorldNav.heading_between(x, y, p.x, p.y)
		local fx, fy = -math.sin(dir), math.cos(dir)
		local sx, sy = Wash.project(x + fx * 1.1 + fy * 0.15, y + fy * 1.1 - fx * 0.15, z - 0.05)
		if sx ~= nil and sy ~= nil then
			table.insert(Wash.jet, sx)
			table.insert(Wash.jet, sy)
			for _ = 1, 14 do
				local side, other = (math.random() - 0.5) * 1.5, (math.random() - 0.5) * 1.5
				local ex, ey
				if p.nx ~= nil and p.ny ~= nil then
					ex, ey = Wash.project(p.x - p.ny * side + p.nx * 0.05, p.y + p.nx * side + p.ny * 0.05, p.z + other)
				else
					ex, ey = Wash.project(p.x + side, p.y + other, p.z + 0.05)
				end
				if ex ~= nil and ey ~= nil then
					table.insert(Wash.jet, ex)
					table.insert(Wash.jet, ey)
				end
			end
		end
		pcall(function()
			vise.audio.listener(x, y, z, if type(h) == "number" then h else 0)
			if Wash.sound == nil or not vise.audio.playing(Wash.sound) then
				Wash.sound = vise.audio.play_at("fc/jet.wav", p.x, p.y, p.z, { volume = 0.5, near = 5, far = 30 })
			end
		end)
	end
	Wash.stain = nil
	local cx, cy = Wash.project(p.x, p.y, p.z)
	local real = Wash.dirt[w.spot] ~= nil and #Wash.dirt[w.spot] > 0
	if d < (if real then 12 else 40) and cx ~= nil and cy ~= nil then
		local toward = WorldNav.heading_between(x, y, p.x, p.y)
		local fx, fy = -math.sin(toward), math.cos(toward)
		local rx, ny, _ = nil :: number?, nil :: number?, nil :: number?
		if p.nx ~= nil and p.ny ~= nil then
			rx = Wash.project(p.x - p.ny * 1.1, p.y + p.nx * 1.1, p.z)
			_, ny = Wash.project(p.x, p.y, p.z - 0.95)
		else
			rx = Wash.project(p.x + fy * 1.1, p.y - fx * 1.1, p.z)
			_, ny = Wash.project(p.x - fx * 1.1, p.y - fy * 1.1, p.z)
		end
		local wide = if rx ~= nil then math.abs(rx - cx) * 2 else 0.1
		local tall = if ny ~= nil then math.abs(ny - cy) * 2 else 0.04
		local part = w.done / WASH_S
		Wash.stain = { x = cx, y = cy, w = wide, h = tall, a = if real then 0 else 0.9 * (1 - part), text = if part > 0 then string.format("%d %%", part * 100) else "À LAVER" }
	end
end

Talk.hud(function()
	local s = Wash.stain
	if s == nil then
		return
	end
	local w, h = vise.ui.viewport_size()
	if s.a > 0 then
		vise.ui.draw_image("fc/tache.png", (s.x - s.w / 2) * w, (s.y - s.h / 2) * h, s.w * w, s.h * h, 1, 1, 1, s.a)
	end
	local size = h * 0.02
	vise.ui.draw_text_px(s.x * w + 1, (s.y - s.h / 2) * h - size * 1.6 + 1, s.text, size, 0, 0, 0, 1, 2, 1)
	vise.ui.draw_text_px(s.x * w, (s.y - s.h / 2) * h - size * 1.6, s.text, size, 1, 0.85, 0.3, 1, 2, 1)
	local j = Wash.jet
	for i = 3, #j - 1, 2 do
		vise.ui.draw_line(j[1] * w, j[2] * h, j[i] * w, j[i + 1] * h, 0.88, 0.95, 1, 0.34, h * 0.0022)
		vise.ui.draw_rect(j[i] * w - h * 0.006, j[i + 1] * h - h * 0.004, h * 0.012, h * 0.008, 0.95, 0.98, 1, 0.3, h * 0.004)
	end
end)

type Grab = { x: number, y: number, z: number, text: string, run: () -> (), fight: boolean? }
Runs.BAGS = {
	sac = "prop_am_box_cardboard_sahara_02a_carry",
	argent = "prop_am_com_cash_bundle_bagged_01a",
	armes = "prop_am_guncase_03a",
	munitions = "prop_am_ammo_box_01a",
	coke = "prop_am_com_drugs_coke_bagged_01a",
	pilules = "prop_am_com_drugs_pharma_bagged_01a",
	herbe = "prop_am_com_drugs_weed_bagged_01a",
	meth = "prop_am_com_drugs_meth_bagged_01a",
	dossier = "prop_am_cs_filefolder_01a",
	disque = "prop_am_harddrive_01a",
	cigarettes = "prop_am_box_cardboard_sahara_02a_carry",
	fut = "prop_am_keg_01a",
	moteur = "prop_am_car_engine_block_new_01a",
	pneu = "prop_am_motorbike_tyre_rear_01a",
	batterie = "prop_am_com_car_battery_carry_01a",
	outils = "prop_am_excon_toolbox_01a",
	gator = "prop_am_alligator_stuffed_01a",
	essence = "prop_am_jerrycan_01a",
	poules = "prop_am_cage_chicken_01a",
	courses = "prop_am_con_bag_player_grocery_01a",
	enveloppe = "prop_am_cs_envelope_01a",
	alcool = "prop_am_crate_beer_patriot_01a",
	telephone = "prop_am_cell_phone_burner_01a",
	soins = "prop_am_com_bag_traumakit_01a",
}
Runs.NAMES = {
	sac = "LE PAQUET",
	argent = "LE FRIC",
	armes = "LES ARMES",
	munitions = "LES MUNITIONS",
	coke = "LA COKE",
	pilules = "LES CACHETS",
	herbe = "L'HERBE",
	meth = "LA METH",
	dossier = "LE DOSSIER",
	disque = "LE DISQUE DUR",
	cigarettes = "LES CIGARETTES",
	fut = "LE FÛT",
	moteur = "LE MOTEUR",
	pneu = "LE PNEU",
	batterie = "LA BATTERIE",
	outils = "LES OUTILS",
	gator = "L'ALLIGATOR EMPAILLÉ",
	essence = "LE JERRICAN",
	poules = "LES POULES",
	courses = "LES COURSES",
	enveloppe = "L'ENVELOPPE",
	alcool = "LES BOUTEILLES",
	telephone = "LE TÉLÉPHONE",
	soins = "LA TROUSSE DE SOINS",
	collier = "LE COLLIER",
} :: { [string]: string }

function Runs.said(kind: string): string
	local t = string.lower(Runs.NAMES[kind] or "LE PAQUET")
	for big, small in { ["À"] = "à", ["É"] = "é", ["È"] = "è", ["Û"] = "û", ["Ê"] = "ê" } do
		t = string.gsub(t, big, small)
	end
	return t
end

function Runs.label(verb: string, kind: string): string
	return verb .. (Runs.NAMES[kind] or "LE PAQUET")
end

function Runs.outside(x: number, y: number, z: number): boolean
	local top, open = WorldNav.resolve_ground_z(x, y, z, z, {
		request_collision = false, probe_offsets = { 30 }, fallback_heights = {}, use_approx_fallback = false,
	})
	return open and math.abs(top - z) < 0.6
end

Runs.lot = { place = "", ring = 0, round = 0 }
function Runs.park(place: string): (number?, number, number)
	local lot, s = Runs.lot, SPOTS[place]
	local ok, _, _, pz = WorldNav.player_coords()
	if not ok then
		return nil, 0, 0
	end
	if lot.place ~= place then
		lot.place, lot.ring, lot.round = place, 0, 0
	end
	lot.ring += 1
	if lot.ring > 12 then
		lot.ring, lot.round = 1, lot.round + 1
	end
	if lot.round > 3 then
		lot.place = ""
		vise.log("[FC] parking : aucune place dehors, " .. place)
		return Runs.meet_spot(place, nil, 2.8, true)
	end
	local far = 3 + lot.ring * 3
	local steps = math.min(16, 6 + lot.ring * 2)
	local down = { request_collision = false, probe_offsets = { 2 }, fallback_heights = {}, use_approx_fallback = false }
	for i = 0, steps - 1 do
		local a = i / steps * 2 * math.pi + lot.ring + lot.round * 0.3
		local x, y = s.x + math.cos(a) * far, s.y + math.sin(a) * far
		local z, exact = WorldNav.resolve_ground_z(x, y, pz, pz - 1, down)
		local good = exact and z - pz < 1 and not Make.roof(x, y, z) and pz - z < 6 and
			 Runs.outside(x, y, z) and not (Runs.busy ~= nil and Runs.busy(x, y))
		for k = 0, 3 do
			if good then
				local cx, cy = x + math.cos(k * math.pi / 2 + 0.8) * 2.6, y + math.sin(k * math.pi / 2 + 0.8) * 2.6
				local cz, flat = WorldNav.resolve_ground_z(cx, cy, z, z, down)
				good = flat and math.abs(cz - z) < 0.6 and Runs.outside(cx, cy, cz)
			end
		end
		for k = 0, 7 do
			good = good and Wash.wall(x, y, z + 0.8, k * math.pi / 4, 3.6) == nil
		end
		if good and lot.round < 2 then
			local ok_r, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", x, y, z)
			good = not (ok_r and road)
		end
		if good and Runs.cars_near ~= nil and Runs.cars_near(x, y) then
			good = false
		end
		if good then
			lot.place = ""
			return x, y, z
		end
	end
	return nil, 0, 0
end

function Runs.meet_spot(place: string, avoid: { { x: number, y: number, z: number, prop: string? } }?, clear: number?, sky: boolean?): (number?, number, number)
	local s = SPOTS[place]
	local ok, px, py, pz = WorldNav.player_coords()
	if not ok then
		return nil, 0, 0
	end
	local foot = pz - 1
	for ring = 3, 30, 3 do
		for i = 0, 9 do
			local a = (i * 3 % 10) / 10 * 2 * math.pi + ring
			local x, y = s.x + math.cos(a) * ring, s.y + math.sin(a) * ring
			local z, exact = WorldNav.resolve_ground_z(x, y, foot, foot, {
				request_collision = false, probe_offsets = { 2.5 }, fallback_heights = {}, use_approx_fallback = false,
			})
			if exact and z - foot < 1.6 and foot - z < 4 and not Make.roof(x, y, z) and WorldNav.dist2d(x, y, px, py) > 3 and not (Runs.busy ~= nil and Runs.busy(x, y)) then
				local tight = false
				for _, o in avoid or {} do
					tight = tight or WorldNav.dist2d(x, y, o.x, o.y) < 3.2
				end
				for k = 0, 3 do
					tight = tight or Wash.wall(x, y, z + 1, k * math.pi / 2, clear or 1.3) ~= nil
				end
				local ok_r, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", x, y, z)
				if not tight and not (ok_r and road) and (sky == false or Runs.outside(x, y, z)) then
					return x, y, z
				end
			end
		end
	end
	local x, y, z = Make.around(5 + #(avoid or {}) * 1.5, #(avoid or {}) * 1.9 + Runs.done)
	for i = 1, 7 do
		if Runs.outside(x, y, z) and Wash.wall(px, py, pz, math.atan2(y - py, x - px), WorldNav.dist2d(x, y, px, py)) == nil then
			break
		end
		x, y, z = Make.around(4 + i % 3 * 2, i * 0.9 + Runs.done)
	end
	return x, y, z
end

function Runs.handover(take: boolean, place: string, kind: string, model: string?, text: string, prompt: string, words: { string }, at: { x: number, y: number, z: number }?): Stage
	local bare = kind == "rien"
	local sack = Runs.WORN[kind] == true
	local deep = false
	local placed, pressed, done = false, false, false
	local ped, bag, spare = nil :: string?, nil :: string?, 2
	local function pack()
		Runs.load_up(kind, bag)
		say_now("Tu as " .. Runs.said(kind) .. (if sack and Runs.bag() == "worn" then ". C'est dans ton sac." else "."), 2.5)
	end
	local faced, bend = 0.0, 0.0
	local hx, hy, hz = 0.0, 0.0, 0.0
	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text, 5)
			if not take and not bare and Runs.load.kind ~= kind then
				if Runs.load.e ~= nil then
					Make.delete(Runs.load.e)
				end
				Runs.load.kind, Runs.load.e = kind, nil
			end
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local ok, px, py, pz = WorldNav.player_coords()
			if not ok then
				return false
			end
			if not placed then
				if at == nil and not near(place, 65) then
					if r.key then
						say_now("Va à " .. SPOTS[place].name .. ".", 3)
					end
					return false
				end
				placed = true
				local x: number?, y, z
				local b = Runs.body
				if at ~= nil then
					x, y, z = at.x, at.y, at.z
				elseif b ~= nil and take and model == nil and WorldNav.dist2d(b.x, b.y, SPOTS[place].x, SPOTS[place].y) < 110 then
					if (b :: any).inside then
						x, y, z, deep = b.x, b.y, b.z, true
					else
						x, y, z = b.x + 0.55, b.y + 0.35, b.z
					end
					Runs.body = nil
				else
					x, y, z = Runs.meet_spot(place)
				end
				if x == nil then
					placed = false
					return false
				end
				local h = WorldNav.heading_between(x, y, px, py)
				if model ~= nil then
					hx, hy, hz = x - math.sin(h) * 0.75, y + math.cos(h) * 0.75, z
				else
					hx, hy, hz = x, y, z
				end
				if model ~= nil then
					Make.add("run", "ped", model, x, y, z + 1, h, function(p: string?)
						ped = p
						Talk.contact = p
						if p ~= nil then
							if Runs.now == r then
								table.insert(r.cast, p)
							end
							pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
							Runs.pose(p, Runs.POSES[math.random(1, #Runs.POSES)])
						end
					end)
				end
				if take and not bare then
					Make.add("run", "object", Runs.BAGS[kind], hx, hy, hz + 0.05, h, function(o: string?)
						bag = o
						if o ~= nil then
							if Runs.now == r then
								table.insert(r.cast, o)
							end
							if deep then
								pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", o, false, false)
							else
								pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", o, false)
							end
							pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", o, true)
							if sack and ped ~= nil then
								Runs.Hand.take(o, ped, "R")
							end
						end
					end)
				end
				gps_off()
				goal.add(hx, hy, hz, true)
				return false
			end
			if bend > 0 then
				bend -= dt
				if bend <= 0 then
					Runs.unpose(player())
					if take then
						pack()
					end
					done = true
				end
				return false
			end
			if pressed then
				return done and not talking()
			end
			local d = WorldNav.dist2d(px, py, hx, hy)
			Runs.hint = if bare then "Le gars est au point jaune. Va lui causer : F."
				elseif take and model ~= nil then "Le gars t'attend au point jaune. F pour prendre " .. Runs.said(kind) .. "."
				elseif take then "C'est au point jaune. F pour prendre " .. Runs.said(kind) .. "."
				else "Le gars t'attend au point jaune. F pour lui filer " .. Runs.said(kind) .. "."
			if d < 12 and not Runs.on_foot() then
				Runs.hint = "Lève ton cul de la selle. " .. Runs.hint
			end
			faced += dt
			if ped ~= nil and d < 12 and d < 5 and faced > 3 then
				faced = -1000
				Runs.unpose(ped)
				pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", ped, player(), 2500)
			end
			if ped ~= nil and not alive(ped) then
				if #r.foes > 0 and bag == nil and spare > 0 then
					spare -= 1
					ped, placed = nil, false
					Runs.grab = nil
					blips:cleanup()
					return false
				end
				Runs.fail("ton contact s'est fait buter.")
				return false
			end
			r.waiting = d < 8
			if sack and d < 8 and Runs.bag() == "ground" then
				Runs.hint = "T'as laissé le sac par terre, andouille. Ramasse-le."
				Runs.grab = nil
				return false
			end
			local function go_on()
				if pressed then
					return
				end
				pressed = true
				Runs.grab = nil
				r.waiting = false
				for _, l in words do
					say(l, 4)
				end
				if take then
					if not (sack and ped ~= nil and Runs.Hand.give(ped)) then
						Runs.stoop(false)
					end
					bend = 0.8
				elseif bare then
					done = true
				else
					local hands = sack and ped ~= nil and Runs.Hand.give(ped)
					if not hands then
						Runs.stoop(true)
					end
					bend = 0.8
					local put = Runs.load_down(hx, hy, hz)
					if put ~= nil then
						table.insert(r.cast, put)
						if hands then
							Runs.Hand.take(put, ped :: string, "R")
						end
						return
					end
					Make.add("run", "object", Runs.BAGS[kind], hx, hy, hz + 0.05, 0, function(o: string?)
						if o ~= nil then
							pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", o, false)
							if Runs.now ~= r then
								Make.let_go(o)
								return
							end
							table.insert(r.cast, o)
							if hands and alive(ped :: string) then
								Runs.Hand.take(o, ped :: string, "R")
							end
						end
					end)
				end
			end
			if d < 2.6 and vehicle_of(player()) == nil then
				Runs.grab = { x = hx, y = hy, z = hz + 0.5, text = prompt, run = go_on }
				if r.key then
					go_on()
				end
			else
				Runs.grab = nil
			end
			return false
		end,
	}
end

function Runs.wash_yard(): Stage
	return {
		hint = "Prends le karcher et lave les murs.",
		enter = function()
			local ok, x, y, z = WorldNav.player_coords()
			if ok then
				Wash.begin(x, y, z)
			end
		end,
		tick = function(_dt: number): boolean
			if not Wash.taken and (Runs.now :: Run).key then
				Wash.take()
			end
			return wash == nil
		end,
	}
end

local Escort = {
	riders = {} :: { { ped: string, bike: string, order: number } },
	STYLE = 0x18433C,
	ready = {} :: { [string]: boolean },
	jumped = {} :: { [string]: number },
	trail = {} :: { { x: number, y: number, z: number, h: number } }, wait = 0.0,
	way = 1, slow = {} :: { [string]: number }, asked = {} :: { [string]: number },
}
do
	local kept = vise.storage.get("ride_way")
	if type(kept) == "number" and kept >= 1 and kept <= 3 then
		Escort.way = kept
	end
end

function Escort.order(ped: string, bike: string, vehicle: string)
	if not Escort.ready[bike] then
		Escort.ready[bike] = true
		Bikes.tune(bike, 3)
		pcall(call, "PED::SET_DRIVER_ABILITY", "h,f32->", ped, 1)
		pcall(call, "PED::SET_DRIVER_AGGRESSIVENESS", "h,f32->", ped, 1)
		pcall(call, "PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", ped, 1)
	end
	Escort.asked[bike] = clock
	if Escort.way == 1 then
		pcall(call, "TASK::TASK_VEHICLE_ESCORT", "h,h,h,i32,f32,u32,f32->", ped, bike, vehicle, -1, 90, Escort.STYLE, 4)
	elseif Escort.way == 2 then
		pcall(call, "TASK::TASK_VEHICLE_FOLLOW", "h,h,h,f32,u32,i32,b->", ped, bike, vehicle, 60, Escort.STYLE, 6, false)
	else
		local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", vehicle, true)
		if ok and type(x) == "number" then
			pcall(call, "TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", ped, bike, x, y, z, 60, 0, 0, Escort.STYLE, 5, -1)
		end
	end
end

function Escort.note_trail(x: number, y: number, z: number, vehicle: string)
	local last = Escort.trail[#Escort.trail]
	if last ~= nil and WorldNav.dist2d(x, y, last.x, last.y) > 60 then
		table.clear(Escort.trail)
		last = nil
	end
	if last ~= nil and WorldNav.dist2d(x, y, last.x, last.y) < 6 then
		return
	end
	local ok, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", vehicle)
	local ok_w, wheels = pcall(call, "VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", "h->b", vehicle)
	if ok and type(h) == "number" and ok_w and wheels then
		table.insert(Escort.trail, { x = x, y = y, z = z, h = h })
		if #Escort.trail > 16 then
			table.remove(Escort.trail, 1)
		end
	end
end

function Escort.keep_up(bike: string, vehicle: string, px: number, py: number): boolean
	local d = dist_to(bike, px, py)
	if d < 12 then
		return false
	end
	local ok_p, mine = pcall(call, "ENTITY::GET_ENTITY_SPEED", "h->f32", vehicle)
	local ok_b, his = pcall(call, "ENTITY::GET_ENTITY_SPEED", "h->f32", bike)
	if not ok_p or not ok_b or type(mine) ~= "number" or type(his) ~= "number" then
		return false
	end
	if d > 65 and clock - (Escort.jumped[bike] or -100) > 5 then
		local ok_s, seen = pcall(call, "ENTITY::IS_ENTITY_ON_SCREEN", "h->b", bike)
		if ok_s and not seen then
			for i = #Escort.trail, 1, -1 do
				local t = Escort.trail[i]
				local back = WorldNav.dist2d(t.x, t.y, px, py)
				if back > 22 and back < 60 then
					local bx, by = buffer.create(8), buffer.create(8)
					local ok_v, visible = pcall(call, "GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", t.x, t.y, t.z + 0.5, bx, by)
					if ok_v and not visible then
						Escort.jumped[bike] = clock
						pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", bike, t.x, t.y, t.z + 0.2, false, false, false, 0)
						pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", bike, t.h)
						pcall(call, "VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", bike, math.min(mine, 45), false)
						vise.log("[FC] un frère distancé a été ramené derrière toi")
						return true
					end
				end
			end
		end
	end
	if d > 18 and mine > 7 and his < mine * 0.6 then
		Escort.slow[bike] = (Escort.slow[bike] or 0) + 0.25
		if (Escort.slow[bike] or 0) > 3 then
			Escort.slow[bike] = 0
			vise.log(string.format("[FC] un frère traîne : %d km/h contre %d, à %d m, façon %d", his * 3.6, mine * 3.6, d, Escort.way))
			Escort.way = Escort.way % 3 + 1
			return true
		end
	elseif mine > 12 and his > mine * 0.85 then
		Escort.slow[bike] = (Escort.slow[bike] or 0) - 0.25
		if (Escort.slow[bike] or 0) < -4 then
			Escort.slow[bike] = 0
			if vise.storage.get("ride_way") ~= Escort.way then
				vise.storage.set("ride_way", Escort.way)
				vise.log("[FC] les frères suivent bien, façon " .. Escort.way)
			end
		end
	end
	if Escort.way == 3 and clock - (Escort.asked[bike] or -100) > 2 then
		return true
	end
	local want = math.min(70, mine + math.min(14, (d - 10) * 0.4))
	if his > 1.5 and his < want then
		local ok_c, bx, by = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
		local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", bike)
		local ok_w, wheels = pcall(call, "VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", "h->b", bike)
		if ok_c and ok_h and ok_w and wheels and type(h) == "number" then
			local off = math.abs(WorldNav.angle_delta(h, WorldNav.heading_between(bx, by, px, py)))
			if off < 0.4 then
				pcall(call, "VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", bike, math.min(want, his + (if his < 12 then 3 else 1.8)), false)
			end
		end
	end
	return false
end

function Runs.escort(count: number): Stage
	local pending = count
	return {
		enter = function()
			local r = Runs.now :: Run
			say_now("Deux frères roulent avec toi. Prends ta moto.", 5)
			table.clear(Escort.riders)
			for i = 1, count do
				local x, y, z = Make.around(9 + i * 3, i * 2.4)
				Make.add("run", "vehicle", if i % 2 == 0 then "nightblade2" else "zombieb", x, y, z + 0.5, 0, function(bike: string?)
					if bike == nil then
						pending -= 1
						return
					end
					table.insert(r.cast, bike)
					Make.add("run", "ped", MODEL_MEMBER_M, x + 1.5, y, z, 0, function(ped: string?)
						pending -= 1
						if ped ~= nil then
							table.insert(r.cast, ped)
							pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, bike, -1)
							table.insert(Escort.riders, { ped = ped, bike = bike, order = -100 })
						end
					end)
				end)
			end
		end,
		tick = function(_dt: number): boolean
			return pending <= 0
		end,
	}
end

function Escort.tick()
	if #Escort.riders == 0 then
		return
	end
	local me = player()
	local ok, vehicle = pcall(call, "PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
	if not ok or type(vehicle) ~= "string" or vehicle == NO_ONE then
		return
	end
	for _, e in Escort.riders do
		if clock - e.order > 20 and alive(e.ped) and not fighting(e.ped, NO_ONE) then
			e.order = clock
			Escort.order(e.ped, e.bike, vehicle)
		end
	end
end

function Runs.countdown(seconds: number): Stage
	return {
		enter = function()
			local r = Runs.now :: Run
			r.left = seconds
			r.warned = false
			say(string.format("T'as %d minutes. Mets du gaz.", math.floor(seconds / 60 + 0.5)), 4)
		end,
		tick = function(_dt: number): boolean
			return true
		end,
	}
end

local TOWN = { "liquor", "raceway", "food", "marina", "wine", "nuts", "tires", "grocery", "gas", "warehouse" }
local PEOPLE = {
	"a_m_x_aa_criminalrural_casual_mixed_mid_00", "a_m_x_aa_genpopredneckrural_00", "a_m_x_aa_genpoprural_casual_xxl_mid_00",
	"a_m_x_aa_criminalcity_casual_mixed_mid_00", "a_m_x_aa_genpoprural_mixed_mixed_mid_00",
}

local function pick(n: number, salt: number, size: number): number
	local v = (n * 7919 + salt * 104729 + n * n * 31) % 100003
	return v % size + 1
end

Runs.ANIMS = {
	mop = 0x2BAB131E, balai = 0xD12777CE, table = 0xC1B4D5A9, comptoir = 0xBAE80858, ramasser = 0x779AF551, poubelle = 0x37C8450D,
	moto = 0xC1FF2052, garde = 0xAD5C9085, marteau = 0x27E63611, souder = 0xE4166A86, generateur = 0x821E9167, debroussailler = 0x44A13EDA,
	fouiller = 0x173F7AA1, servir = 0x08DA83F6, creuser = 0xDB4724A2, jumelles = 0x9DFF1839, disqueuse = 0x0A7E6674, forcer = 0x0B61331A,
	recueillir = 0x1A9338C9, boire = 0x68AA60CB, photo = 0x7A36875A, bricoler = 0x0E726ECF, inventaire = 0xD5BA327D, perceuse = 0x4EDF0519,
	marteaupiqueur = 0x74ED5907, ratisser = 0x37B14947, plants = 0xDD702D76, trier = 0x5AD7D015, taguer = 0x435A0DA1,
} :: { [string]: number }
Runs.POSES = { 0x53C5566F, 0x240964F6, 0x68AA60CB, 0xAD5C9085, 0x219B88D6 }

function Runs.pose(ped: string, hash: number)
	local ok, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
	pcall(call, "TASK::TASK_START_SCENARIO_IN_PLACE_HASH", "h,u32,i32,b,u32,f32,b->", ped, hash, -1, true, 0, if ok and type(h) == "number" then h else 0, false)
end

Runs.LIFT = { "ambient@scenarios@carry@pickup@box@1@male_a@average@base", "ambient@scenarios@carry@putdown@box@1@male_a@average@base" }
function Runs.stoop(down: boolean)
	pcall(function()
		vise.anim.play(player(), Runs.LIFT[if down then 2 else 1], "base", { rate = 1.7, blend_in = 0.12, blend_out = 0.15, timeout = 0.5 })
	end)
end

function Runs.unpose(ped: string)
	pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", ped, true, false)
end

function Runs.on_foot(): boolean
	return vehicle_of(player()) == nil
end

function Runs.act(place: string, n: number, anim: string, secs: number, prompt: string, text: string, words: { string }, opt: any): Stage
	local spots = nil :: { { x: number, y: number, z: number, prop: string?, h: number? } }?
	local at, left = 1, nil :: number?
	local lucky = if opt.find then math.random(1, n) else n
	local inside = place == "in"
	local room = Runs.ROOMS[place]
	local where = if inside then "qg" elseif room ~= nil then room.place else place
	return {
		hint = text,
		enter = function()
			gps_to(where)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local ok, px, py = WorldNav.player_coords()
			if not ok then
				return false
			end
			if spots == nil then
				if not near(where, 45) then
					return false
				end
				local list = {}
				for i = 1, n do
					local x: number?, y, z
					local corner = if room ~= nil then Runs.corner(place, list) else nil
					if corner ~= nil then
						x, y, z = corner.x, corner.y, corner.z
					elseif inside then
						x, y, z = inside_spot(i)
						z = WorldNav.resolve_ground_z(x :: number, y, z, z - 1, { request_collision = false, probe_offsets = { 0.5 }, fallback_heights = {}, use_approx_fallback = false })
					else
						x, y, z = Runs.meet_spot(where, list, if opt.car ~= nil then 2.8 else nil, opt.car ~= nil)
					end
					if x == nil then
						return false
					end
					local spot = { x = x :: number, y = y, z = z, prop = nil :: string?, h = if corner ~= nil then corner.h else nil }
					table.insert(list, spot)
					local function made(e: string?)
						spot.prop = e
						if e ~= nil then
							if Runs.now ~= r then
								Make.let_go(e)
								return
							end
							table.insert(r.cast, e)
							pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
							pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
							if opt.car ~= nil then
								pcall(call, "VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", e, 2)
							end
						end
					end
					if opt.car ~= nil then
						Make.add("run", "vehicle", opt.car, x :: number, y, z + 0.4, i, made)
					elseif opt.prop ~= nil then
						Make.add("run", "object", opt.prop, x :: number, y, z + 0.05, i, made)
					end
				end
				spots = list
				gps_off()
				goal.add(list[1].x, list[1].y, list[1].z, true)
				return false
			end
			local s = spots[at]
			if s == nil then
				return not talking()
			end
			if left ~= nil then
				left -= dt
				Runs.bar = { part = 1 - math.max(0, left) / secs, text = prompt }
				if left > 0 and alive(player()) then
					return false
				end
				left = nil
				Runs.bar = nil
				Runs.unpose(player())
				if s.prop ~= nil and opt.prop ~= nil then
					Make.delete(s.prop)
				end
				blips:cleanup()
				at += 1
				if at > lucky then
					at = n + 1
					Runs.body = { x = s.x, y = s.y, z = s.z }
					for _, l in words do
						say(l, 4)
					end
				else
					local nx = spots[at]
					goal.add(nx.x, nx.y, nx.z, false)
					say_now(if opt.find then "Que dalle ici. Cherche ailleurs." else string.format("%d sur %d.", at - 1, n), 2.5)
				end
				return false
			end
			local d = WorldNav.dist2d(px, py, s.x, s.y)
			Runs.hint = text .. (if d < 12 and not Runs.on_foot() then " Et lève ton cul de la selle." else " Point jaune, et F.")
				.. (if n > 1 and not opt.find then string.format(" (%d sur %d)", at, n) else "")
			r.waiting = d < 6
			if d < (if opt.car ~= nil then 2.6 else 2.2) and Runs.on_foot() and clock > fight_until then
				local function begin()
					if left == nil then
						Runs.grab = nil
						left = secs
						local h = WorldNav.heading_between(px, py, s.x, s.y)
						if s.h ~= nil or d > 0.4 then
							pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", player(), s.h or h)
						end
						Runs.pose(player(), Runs.ANIMS[anim])
					end
				end
				Runs.grab = { x = s.x, y = s.y, z = s.z + 0.8, text = prompt, run = begin }
				if r.key then
					begin()
				end
			else
				Runs.grab = nil
			end
			return false
		end,
	}
end

function Runs.aim(p: string)
	goal.aim = p
	follow_blip(blips, p, BLIP_AIM)
end

function Runs.kill(place: string, guards: number, flee: boolean, text: string, words: { string }): Stage
	local target = nil :: string?
	local placed, failed, alert, said_it = false, false, false, false
	local gang: { string } = {}
	local wait, far = 0.0, 0.0
	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local ok, px, py = WorldNav.player_coords()
			if not ok then
				return false
			end
			if not placed then
				if not near(place, 65) then
					return false
				end
				local x, y, z = Runs.meet_spot(place)
				if x == nil then
					return false
				end
				placed = true
				local crew = Runs.crew()
				for i = 0, guards do
					local a = i * 2.1
					local gx, gy = x + math.cos(a) * (if i == 0 then 0 else 2.2), y + math.sin(a) * (if i == 0 then 0 else 2.2)
					Make.add("run", "ped", crew(i), gx, gy, z + 1, a, function(p: string?)
						if i == 0 then
							target = p
							failed = p == nil
						end
						if p == nil then
							return
						end
						if Runs.now ~= r then
							Make.let_go(p)
							return
						end
						table.insert(r.foes, p)
						if i == 0 then
							gps_off()
							Runs.aim(p)
						else
							table.insert(gang, p)
							pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", p, GUNS[i % #GUNS + 1], 1)
						end
						Runs.pose(p, Runs.POSES[i % #Runs.POSES + 1])
					end)
				end
				return false
			end
			if failed then
				return true
			end
			local t = target
			if t == nil then
				return false
			end
			if Runs.beaten(t) then
				if not said_it then
					said_it = true
					Runs.mark_body(t)
					for _, l in words do
						say(l, 4)
					end
				end
				return not talking()
			end
			local d = dist_to(t, px, py)
			Runs.hint = if not alert then "Ta cible, c'est le point jaune. Va le voir, et qu'il se relève pas."
				elseif flee then string.format("Il se tire ! Point jaune, à %d m. Chope-le et finis-le !", math.floor(d))
				else "Ta cible, c'est le point jaune. Les rouges, c'est ses gardes."
			if not alert then
				if d > 9 and not hit_by_player(t) then
					return false
				end
				alert = true
				say_now(if flee then "Il t'a vu, il se tire ! Le lâche pas !" else "Il t'a vu !", 3)
				fight_until = clock + 20
				leave_home()
				if flee then
					Runs.unpose(t)
					NpcDirector.set_flee_from_player(t)
				else
					Runs.hostile(t)
				end
				for _, p in gang do
					Runs.hostile(p)
				end
			end
			fight_until = clock + 6
			wait += dt
			if wait > 6 then
				wait = 0
				for _, p in gang do
					if not Runs.beaten(p) and not fighting(p, NO_ONE) then
						Runs.hostile(p)
					end
				end
			end
			far = if d > 300 then far + dt else 0
			if far > 20 or d > 900 then
				Runs.fail("il t'a semé.")
			end
			return false
		end,
	}
end

function Runs.shake(place: string, mood: number, prompt: string, opening: string, text: string, what: string, model: string): Stage
	local ped = nil :: string?
	local placed, failed, started, done = false, false, false, false
	local close = 0.0
	local pickup = nil :: Stage?
	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local ok, px, py = WorldNav.player_coords()
			if not ok then
				return false
			end
			if pickup ~= nil then
				Runs.hint = "Ramasse " .. Runs.said(what) .. " à ses pieds : F."
				return pickup.tick(dt)
			end
			if not placed then
				if not near(place, 65) then
					return false
				end
				local x, y, z = Runs.meet_spot(place)
				if x == nil then
					return false
				end
				placed = true
				Make.add("run", "ped", model, x, y, z + 1, WorldNav.heading_between(x, y, px, py), function(p: string?)
					ped = p
					failed = p == nil
					if p ~= nil then
						if Runs.now ~= r then
							Make.let_go(p)
							return
						end
						table.insert(r.cast, p)
						pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
						Runs.pose(p, Runs.POSES[math.random(1, #Runs.POSES)])
						gps_off()
						goal.add(x, y, z, true)
					end
				end)
				return false
			end
			if failed then
				return true
			end
			local p = ped
			if p == nil then
				return false
			end
			local d = dist_to(p, px, py)
			local function give_up()
				done = true
				Runs.grab = nil
				fight_until = math.min(fight_until, clock)
				local cold = Runs.beaten(p)
				if not cold then
					pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", p, false, false)
					pcall(call, "TASK::TASK_HANDS_UP", "h,i32,h,i32,i32->", p, 12000, player(), -1, 0)
				end
				say_now(if cold then "Toi : Il dort. Je me sers." elseif mood == 1 then "Lui : Ok, ok ! Tiens, prends tout." else "Lui : Stop, stop ! Prends tout !", 3.5)
				local ok_c, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
				local a = WorldNav.heading_between(if ok_c then x else px, if ok_c then y else py, px, py)
				blips:cleanup()
				pickup = Runs.handover(true, place, what, nil, "Ramasse ce qu'il a lâché.", Runs.label("PRENDRE ", what), {},
					{ x = (if ok_c then x else px) - math.sin(a) * 0.9, y = (if ok_c then y else py) + math.cos(a) * 0.9, z = (if ok_c then z else 0) - 1 })
			end
			Runs.hint = if not started then "Il est au point jaune. Vas-y à pied et colle-lui la trouille : F."
				elseif mood == 2 then "Rattrape-le et reste collé à lui 2 secondes, ou frappe-le, pour qu'il lâche " .. Runs.said(what) .. "."
				else "Assomme-le à coups de poing pour qu'il lâche " .. Runs.said(what) .. "."
			local knocked = Runs.beaten(p)
			if (knocked or hit_by_player(p)) and not done then
				give_up()
				return false
			end
			if not started then
				r.waiting = d < 6
				if d < 3 and Runs.on_foot() then
					local function begin()
						started = true
						Runs.grab = nil
						r.waiting = false
						say_now(opening, 3)
						if mood == 1 then
							give_up()
						elseif mood == 2 then
							say("Il détale ! Colle-lui au cul, ou colle-lui une droite.", 4)
							blips:cleanup()
							Runs.aim(p)
							Runs.unpose(p)
							NpcDirector.set_flee_from_player(p)
						else
							say("Il veut jouer les durs. Cogne, mais le tue pas.", 4)
							fight_until = clock + 20
							leave_home()
							Runs.hostile(p)
						end
					end
					local ok_c, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
					Runs.grab = { x = if ok_c then x else px, y = if ok_c then y else py, z = (if ok_c then z else 0) + 0.3, text = prompt, run = begin }
					if r.key then
						begin()
					end
				else
					Runs.grab = nil
				end
				return false
			end
			if mood == 3 then
				fight_until = clock + 5
			end
			close = if mood == 2 and d < 3.5 then close + dt else 0
			if close > 1.2 then
				give_up()
			elseif d > 220 then
				Runs.fail("il t'a semé.")
			end
			return false
		end,
	}
end

function Runs.car(place: string, model: string, guards: number, text: string): Stage
	local placed, failed, alert = false, false, false
	local gang: { string } = {}
	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text, 5)
		end,
		tick = function(_dt: number): boolean
			local r = Runs.now :: Run
			local ok, px, py = WorldNav.player_coords()
			if not ok then
				return false
			end
			if not placed then
				if not near(place, 75) then
					return false
				end
				local x, y, z = Runs.park(place)
				if x == nil then
					return false
				end
				placed = true
				Make.add("run", "vehicle", model, x, y, z + 0.6, WorldNav.heading_between(x, y, px, py), function(v: string?)
					failed = v == nil
					if v == nil then
						return
					end
					if Runs.now ~= r then
						Make.let_go(v)
						return
					end
					r.car = v
					table.insert(r.cast, v)
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", v, true, 0, true)
					gps_off()
					goal.add(x, y, z, true)
					say("Il est là. Monte dedans.", 4)
				end)
				local crew = Runs.crew()
				for i = 1, guards do
					Make.add("run", "ped", crew(i), x + math.cos(i * 1.7) * 4, y + math.sin(i * 1.7) * 4, z + 1, i, function(p: string?)
						if p ~= nil then
							table.insert(r.foes, p)
							table.insert(gang, p)
							pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", p, if i % 2 == 0 then GUNS[1] else BATS[1], 1)
							Runs.pose(p, Runs.POSES[i % #Runs.POSES + 1])
						end
					end)
				end
				return false
			end
			if failed then
				Runs.fail("le véhicule n'est plus là.")
				return false
			end
			local v = r.car
			if v == nil then
				return false
			end
			local mine = vehicle_of(player())
			Runs.hint = if #gang > 0 then "Elle est au point jaune. Étale les gardes ou roule-leur dessus, mais monte dedans." else "Elle est au point jaune et elle est à toi. Monte dedans."
			if not alert and #gang > 0 and (dist_to(v, px, py) < 11 or mine == v) then
				alert = true
				say_now("Les gardes t'ont vu ! Cogne, ou monte dedans et écrase.", 4)
				fight_until = clock + 25
				leave_home()
				for _, p in gang do
					Runs.hostile(p)
				end
			end
			if mine == v then
				pcall(call, "VEHICLE::SET_VEHICLE_ALARM", "h,b->", v, true)
				pcall(call, "VEHICLE::START_VEHICLE_ALARM", "h->", v)
				return true
			end
			return false
		end,
	}
end

function Runs.bring(place: string, text: string, words: { string }): Stage
	local there = false
	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text, 5)
		end,
		tick = function(_dt: number): boolean
			local r = Runs.now :: Run
			local v = r.car
			local ok, px, py = WorldNav.player_coords()
			if v == nil or not ok then
				return v == nil
			end
			local ok_d, works = pcall(call, "VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", v, false, false)
			if ok_d and works == false then
				Runs.fail("t'as foutu la caisse en l'air.")
				return false
			end
			if dist_to(v, px, py) > 180 then
				Runs.fail("t'as planté la caisse en pleine route.")
				return false
			end
			local s = SPOTS[place]
			if dist_to(v, s.x, s.y) < 28 then
				if vehicle_of(player()) == v then
					Runs.hint = "Coupe le moteur ici et descends."
					if not there then
						there = true
						say_now("Là, c'est bien. Descends.", 4)
					end
				else
					r.car = nil
					for _, l in words do
						say(l, 4)
					end
					return true
				end
			end
			return false
		end,
	}
end

function Runs.tag(place: string, n: number, text: string): Stage
	local walls: { { x: number, y: number, z: number, nx: number, ny: number } } = {}
	local ray, at, left = 0, 1, nil :: number?
	local ox, oy, oz = 0.0, 0.0, 0.0
	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local ok, px, py, pz = WorldNav.player_coords()
			if not ok then
				return false
			end
			if ray < 24 then
				if not near(place, 25) then
					return false
				end
				if ray == 0 then
					ox, oy, oz = px, py, pz
				end
				local x, y, nx, ny = Wash.wall(ox, oy, oz + 0.35, (ray * 5 % 24) / 24 * 2 * math.pi, 22)
				ray += 1
				if x ~= nil and #walls < n and WorldNav.dist2d(x, y, ox, oy) > 2 then
					local gz, exact = WorldNav.resolve_ground_z(x + nx * 1.2, y + ny * 1.2, oz, oz - 1, {
						request_collision = false, probe_offsets = { 1.5 }, fallback_heights = {}, use_approx_fallback = false,
					})
					local free = exact and math.abs(gz - (oz - 1)) < 2.5
					for _, w in walls do
						free = free and WorldNav.dist2d(x, y, w.x, w.y) > 3
					end
					if free then
						table.insert(walls, { x = x, y = y, z = gz + 1.4, nx = nx, ny = ny })
					end
				end
				if ray == 24 then
					vise.log("[FC] murs à taguer : " .. #walls)
					gps_off()
					if #walls == 0 then
						say_now("Pas un mur potable ici. Laisse tomber.", 4)
					else
						goal.add(walls[1].x + walls[1].nx, walls[1].y + walls[1].ny, walls[1].z - 1, true)
					end
				end
				return false
			end
			local w = walls[at]
			if w == nil then
				return not talking()
			end
			Runs.hint = string.format("Le mur est au point jaune. F, et signe en gros. (%d sur %d)", at, #walls)
			if left ~= nil then
				left -= dt
				Runs.bar = { part = 1 - math.max(0, left) / 6, text = "TAGUER LE MUR" }
				if left > 0 then
					return false
				end
				left = nil
				Runs.bar = nil
				Runs.unpose(player())
				local model = "mint_decal_graffiti_0" .. (at - 1) % 3 + 1 .. "a"
				for side = 0, 1 do
					local h = WorldNav.normalize_heading(math.atan2(-w.nx, w.ny) + side * math.pi)
					local x, y = w.x + w.nx * 0.03, w.y + w.ny * 0.03
					Make.add("run", "object", model, x, y, w.z, h, function(e: string?)
						if e ~= nil then
							pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
							pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
							pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, x, y, w.z, false, false, false, 0)
							pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", e, h)
							if Runs.now == r then
								table.insert(r.cast, e)
							else
								Make.let_go(e)
							end
						end
					end)
				end
				at += 1
				blips:cleanup()
				if walls[at] ~= nil then
					say_now(string.format("%d sur %d. Au suivant.", at - 1, #walls), 2.5)
					goal.add(walls[at].x + walls[at].nx, walls[at].y + walls[at].ny, walls[at].z - 1, false)
				end
				return false
			end
			local d = WorldNav.dist2d(px, py, w.x + w.nx, w.y + w.ny)
			r.waiting = d < 6
			if d < 2 and Runs.on_foot() then
				local function begin()
					if left == nil then
						left = 6
						Runs.grab = nil
						pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", player(), WorldNav.heading_between(px, py, w.x, w.y))
						Runs.pose(player(), Runs.ANIMS.taguer)
					end
				end
				Runs.grab = { x = w.x + w.nx * 0.3, y = w.y + w.ny * 0.3, z = w.z, text = "TAGUER LE MUR", run = begin }
				if r.key then
					begin()
				end
			else
				Runs.grab = nil
			end
			return false
		end,
	}
end

Runs.RIDES = { "granger", "dubsta" }

function Runs.hold(bag: string, ped: string, down: number?)
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", bag, false)
	pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", bag, false, false)
	local ok, bone = pcall(call, "ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", ped, vise.joaat("PH_R_HAND"))
	if not ok or type(bone) ~= "number" or bone < 0 then
		ok, bone = pcall(call, "PED::GET_PED_BONE_INDEX", "h,i32->i32", ped, 28422)
	end
	pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", bag, ped,
		if ok and type(bone) == "number" then bone else -1, 0, 0, down or -0.25, 0, 0, 0, false, false, false, false, 2)
end

function Runs.stow(bag: string, v: string, n: number)
	pcall(call, "ENTITY::DETACH_ENTITY", "h,b,b->", bag, false, false)
	pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", bag, v, -1,
		if n % 2 == 0 then 0.35 else -0.35, -1.9 + math.floor(n / 2) * 0.55, 0.15, 0, 0, 0, false, false, false, false, 2)
end

Runs.load = { kind = nil :: string?, e = nil :: string?, on = "", wait = 0.0, making = false }
Runs.HEAVY = { munitions = 0.42, fut = 0.45, moteur = 0.5, gator = 0.4, poules = 0.45, alcool = 0.42, meth = 0.42, pneu = 0.4, cigarettes = 0.4, coke = 0.35 } :: { [string]: number }
Runs.SMALL = { dossier = true, disque = true, enveloppe = true, telephone = true } :: { [string]: boolean }

function Runs.load_place()
	local c = Runs.load
	local e, kind = c.e, c.kind
	if e == nil or kind == nil then
		return
	end
	local me = player()
	local v = vehicle_of(me)
	local on = v or me
	if c.on == on then
		return
	end
	c.on = on
	pcall(call, "ENTITY::DETACH_ENTITY", "h,b,b->", e, false, false)
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
	pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
	if v ~= nil then
		local ok, seats = pcall(call, "VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", v)
		local bike = ok and type(seats) == "number" and seats <= 1
		pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, bike)
		pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", e, v, -1, 0, -0.72, 0.42, 0, 0, 0, false, false, false, false, 2)
		return
	end
	pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, true)
	local far = Runs.HEAVY[kind]
	if far ~= nil then
		pcall(call, "ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", e, me, -1, 0, far, 0, 0, 0, 0, false, false, false, false, 2)
	else
		Runs.hold(e, me, if Runs.SMALL[kind] then -0.04 else -0.25)
	end
end

function Runs.load_up(kind: string, e: string?)
	local c = Runs.load
	if Runs.WORN[kind] then
		if e ~= nil then
			Make.delete(e)
		end
		if c.e ~= nil then
			Make.delete(c.e)
		end
		c.kind, c.e, c.on, c.wait, c.making = kind, nil, "", 1, false
		vise.log("[FC] dans le sac : " .. kind)
		return
	end
	if c.e ~= nil and c.e ~= e then
		Make.delete(c.e)
	end
	local r = Runs.now
	if r ~= nil and e ~= nil then
		local i = table.find(r.cast, e)
		if i ~= nil then
			table.remove(r.cast, i)
		end
	end
	c.kind, c.e, c.on, c.wait = kind, e, "", 0
	Runs.load_place()
	vise.log("[FC] tu portes : " .. kind)
end

function Runs.load_down(x: number, y: number, z: number): string?
	local c = Runs.load
	local e = c.e
	c.kind, c.e, c.on = nil, nil, ""
	if e ~= nil then
		Runs.Hand.drop(e)
	end
	Make.cancel("load")
	c.making = false
	if e == nil then
		return nil
	end
	local ok, there = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", e)
	if not ok or there ~= true then
		return nil
	end
	pcall(call, "ENTITY::DETACH_ENTITY", "h,b,b->", e, false, false)
	pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, true)
	pcall(call, "ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", e, 0, 0, 0, 2, true)
	pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, x, y, z + 0.3, false, false, false, 0)
	pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, true, true)
	pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
	vise.log("[FC] posé au sol")
	return e
end

function Runs.load_end()
	local e = Runs.load.e
	local ok, x, y, z = WorldNav.player_coords()
	if Runs.closing or not ok or vehicle_of(player()) ~= nil then
		Runs.load_down(0, 0, 0)
		if e ~= nil then
			Make.delete(e)
		end
	else
		local put = Runs.load_down(x + 0.6, y, z - 1)
		if put ~= nil then
			Make.let_go(put)
		end
	end
end

function Runs.load_tick(dt: number)
	local c = Runs.load
	if c.kind == nil or Runs.WORN[c.kind] then
		return
	end
	c.wait += dt
	if c.wait < 0.3 then
		return
	end
	c.wait = 0
	if c.e ~= nil then
		local ok, there = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", c.e)
		if ok and there ~= true then
			c.e = nil
		else
			Runs.load_place()
			return
		end
	end
	local ok, x, y, z = WorldNav.player_coords()
	if c.making or not ok then
		return
	end
	c.making = true
	local kind = c.kind
	Make.add("load", "object", Runs.BAGS[kind], x, y, z + 1, 0, function(e: string?)
		c.making = false
		if e == nil then
			c.wait = -5
		elseif c.kind ~= kind or c.e ~= nil then
			Make.delete(e)
		else
			Runs.load_up(kind, e)
		end
	end)
end

function Runs.trunk(v: string?, open: boolean)
	if v == nil then
		return
	end
	for door = 2, 5 do
		if door ~= 4 then
			if open then
				pcall(call, "VEHICLE::SET_VEHICLE_DOOR_OPEN", "h,i32,b,b->", v, door, false, false)
			else
				pcall(call, "VEHICLE::SET_VEHICLE_DOOR_SHUT", "h,i32,b->", v, door, false)
			end
		end
	end
end

function Runs.deal(place: string, buying: boolean, kind: string, count: number, risk: number, text: string, opening: { string }, good: { string }, bad: string, bad_goal: string): Stage
	local phase = "far"
	local van, ride = nil :: string?, nil :: string?
	local ours: { string } = {}
	local theirs: { string } = {}
	local bags: { [number]: string } = {}
	local P: any = nil
	local pending, wait, away, order = 0, 0.0, 0.0, 0.0
	local trip, leg, leg_time = 1, "go", 0.0
	local trips: { { who: string?, from: any, to: any, into: string?, bag: number, cash: boolean } } = {}
	local spoiled = if math.random() < risk then math.random(2, count + 1) else 0
	local loaded = 0

	local function walk(ped: string, to: any)
		pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", ped, to.x, to.y, to.z, 1, NO_ONE, false, 0, -1)
	end

	local function shoot(why: string, r: Run)
		phase = "fight"
		order = 0
		vise.log("[FC] transaction : ça tourne mal")
		say_now(why, 3)
		say(bad_goal, 5)
		fight_until = clock + 20
		leave_home()
		blips:cleanup()
		for _, bag in bags do
			pcall(call, "ENTITY::DETACH_ENTITY", "h,b,b->", bag, true, true)
		end
		for i, p in theirs do
			Runs.unpose(p)
			table.insert(r.foes, p)
			follow_blip(blips, p, BLIP_FOE)
			Runs.hostile(p, if i % 2 == 0 and #ours > 0 then ours[(i - 1) % #ours + 1] else nil)
		end
		for i, p in ours do
			Runs.unpose(p)
			pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, false)
			if #theirs > 0 then
				NpcDirector.set_combat_target(p, theirs[(i - 1) % #theirs + 1])
			end
		end
	end

	return {
		hint = text,
		enter = function()
			gps_to(place)
			say(text, 5)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local ok, px, py = WorldNav.player_coords()
			if not ok then
				return false
			end
			if phase == "far" then
				if not near(place, 70) then
					return false
				end
				local x, y, z = Runs.park(place)
				if x == nil then
					return false
				end
				local best, room = 0.0, -1.0
				for k = 0, 11 do
					local a = k * math.pi / 6
					local hx, hy = Wash.wall(x, y, z + 1, a, 18)
					local free = if hx == nil then 18 else WorldNav.dist2d(x, y, hx, hy)
					if free > room then
						best, room = a, free
					end
				end
				local gap = math.clamp(room - 6, 6, 9)
				local ux, uy = math.cos(best), math.sin(best)
				local function at(along: number, side: number): any
					local ax, ay = (x :: number) + ux * along - uy * side, y + uy * along + ux * side
					local gz = WorldNav.resolve_ground_z(ax, ay, z, z, { request_collision = false, probe_offsets = { 2 }, fallback_heights = {}, use_approx_fallback = false })
					return { x = ax, y = ay, z = if math.abs(gz - z) < 3 then gz else z }
				end
				P = { van = at(0, 0), back = at(3.4, 0), pile = at(3.4 + gap - 2, 0.6), them = at(3.4 + gap + 3.6, 0), rear = at(3.4 + gap, 0), mine = at(4.5, 3.6) }
				phase = "setup"
				table.clear(Talk.cast)
				local h_van = WorldNav.heading_between(P.back.x, P.back.y, P.van.x, P.van.y)
				local h_them = WorldNav.heading_between(P.rear.x, P.rear.y, P.them.x, P.them.y)
				local function spawn(what: string, model: string, p: any, h: number, done: (string) -> ())
					pending += 1
					Make.add("run", what, model, p.x, p.y, p.z + (if what == "ped" then 1 elseif what == "vehicle" then 0.6 else 0.05), h, function(e: string?)
						pending -= 1
						if e == nil then
							return
						end
						if Runs.now ~= r then
							Make.let_go(e)
							return
						end
						table.insert(r.cast, e)
						done(e)
					end)
				end
				spawn("vehicle", "burrito", P.van, h_van, function(e: string)
					van = e
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", e, true, 0, true)
					Runs.trunk(e, true)
				end)
				spawn("vehicle", Runs.RIDES[math.random(1, #Runs.RIDES)], P.them, h_them, function(e: string)
					ride = e
					pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", e, true, 0, true)
					Runs.trunk(e, true)
				end)
				for i = 1, 2 do
					spawn("ped", if i == 1 then MODEL_GUARD else MODEL_MEMBER_M, at(3.2, if i == 1 then -2 else 1.8), WorldNav.heading_between(P.back.x, P.back.y, P.rear.x, P.rear.y), function(e: string)
						table.insert(ours, e)
						Talk.cast[if i == 1 then "Sergent d'armes" else "Biker"] = e
						pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
						pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", e, GUNS[1], 1)
						Runs.pose(e, Runs.POSES[4])
					end)
				end
				local crew = Runs.crew()
				for i = 1, 4 do
					spawn("ped", crew(i), at(3.4 + gap - 0.6 + (i % 2) * 1.4, ({ -1.6, 2.6, -3.2, 4.2 })[i]), WorldNav.heading_between(P.rear.x, P.rear.y, P.back.x, P.back.y), function(e: string)
						table.insert(theirs, e)
						Runs.rival(e)
						Talk.cast["Rival"] = Talk.cast["Rival"] or e
						pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
						pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", e, GUNS[i % #GUNS + 1], 1)
						Runs.pose(e, Runs.POSES[i % #Runs.POSES + 1])
					end)
				end
				for i = 1, count + 1 do
					local cash = i == count + 1
					local from_them = buying ~= cash
					local p = if from_them then at(3.4 + gap - 2.2, 0.3 + (i % 3) * 0.8) else at(4.6, -0.6 - (i % 3) * 0.8)
					trips[i] = { who = nil, from = p, to = if from_them then P.back else P.rear, into = nil, bag = i, cash = cash }
					spawn("object", Runs.BAGS[if cash then "argent" else kind], p, 0, function(e: string)
						bags[i] = e
						pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
						pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
					end)
				end
				gps_off()
				goal.add(P.mine.x, P.mine.y, P.mine.z, true)
				return false
			end
			if phase == "setup" then
				if pending > 0 then
					return false
				end
				if van == nil or #theirs == 0 or #ours == 0 then
					vise.log("[FC] transaction : il manque du monde, on passe")
					say_now("Ils se sont dégonflés. On rentre.", 4)
					return true
				end
				vise.log(string.format("[FC] transaction en place : %d frères, %d en face", #ours, #theirs))
				phase = "post"
				return false
			end

			local d = WorldNav.dist2d(px, py, P.mine.x, P.mine.y)
			if phase == "fight" then
				fight_until = clock + 10
				order += dt
				local up = 0
				for i, p in theirs do
					if not Runs.beaten(p) and dist_to(p, px, py) < 130 then
						up += 1
						if order > 5 and not fighting(p, NO_ONE) then
							Runs.hostile(p)
						end
					end
				end
				if order > 5 then
					order = 0
					for _, p in ours do
						if alive(p) and not fighting(p, NO_ONE) then
							for _, foe in theirs do
								if not Runs.beaten(foe) then
									NpcDirector.set_combat_target(p, foe)
									break
								end
							end
						end
					end
				end
				Runs.hint = bad_goal .. (if up > 1 then string.format(" Encore %d debout.", up) elseif up == 1 then " Encore un debout." else "")
				if d > 220 then
					Runs.fail("tu t'es barré pendant que tes frères se faisaient tirer dessus.")
					return false
				end
				if up > 0 then
					return false
				end
				blips:cleanup()
				fight_until = clock
				say_now("Biker : C'est réglé. On embarque tout, la came et le fric. On se casse !", 4)
				for _, bag in bags do
					loaded += 1
					Runs.stow(bag, van :: string, loaded)
				end
				phase = "leave"
				wait = 0
				return false
			end

			if phase == "leave" then
				wait += dt
				Runs.hint = "C'est plié. Laisse le van ouvrir la route."
				local driver, mate = nil :: string?, nil :: string?
				for _, p in ours do
					if not Runs.beaten(p) then
						if driver == nil then
							driver = p
						else
							mate = p
						end
					end
				end
				local v = van :: string
				if wait - dt <= 0 then
					for i, p in { driver, mate } do
						Runs.unpose(p)
						pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", p, v, 9000, i - 2, 2, 1)
					end
					for i, p in theirs do
						if ride ~= nil and not Runs.beaten(p) then
							Runs.unpose(p)
							pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", p, ride, 9000, i - 2, 2, 1)
						end
					end
				end
				if driver == nil then
					Runs.trunk(v, false)
					r.car = v
					say("Tes frères sont à terre. Prends le volant, bordel !", 4)
					table.insert(r.stages, r.at + 1, Runs.bring("qg", "Monte dans le van et ramène-le au Thirsty Wolf.", { "Biker : T'as ramené la marchandise. Les frères seraient fiers." }))
					return true
				end
				if wait < 9 then
					return false
				end
				Runs.trunk(v, false)
				Runs.trunk(ride, false)
				for i, p in { driver, mate } do
					if vehicle_of(p) ~= v then
						pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", p, v, i - 2)
					end
				end
				local q = SPOTS.qg
				pcall(call, "TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", driver, v, q.x, q.y, q.z, 20, 0, 0, 0x104087, 12, -1)
				if ride ~= nil then
					for i, p in theirs do
						if not Runs.beaten(p) then
							if vehicle_of(p) ~= ride then
								pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", p, ride, i - 2)
							end
							if i == 1 then
								pcall(call, "TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", p, ride, 18, 0x104087, false)
							end
						end
					end
				end
				vise.log("[FC] transaction finie : le van repart")
				return true
			end

			for _, p in theirs do
				if hit_by_player(p) or not alive(p) then
					shoot("Rival : Il nous attaque ! Butez-les !", r)
					return false
				end
			end

			if phase == "post" then
				Runs.hint = if Runs.on_foot() then "Plante-toi au point jaune, à côté du van. Tes frères comptent sur ton flingue." else "Pose la bécane et va au point jaune, à côté du van."
				if d < 2.8 and Runs.on_foot() then
					phase = "deal"
					for _, l in opening do
						say(l, 3.5)
					end
				end
				return false
			end

			if d > 6 then
				away += dt
				Runs.hint = "Où tu vas ? Point jaune, tout de suite ! Ils s'énervent."
				if away - dt < 2 and away >= 2 then
					say_now("Rival : Il va où, ton gars ? Qu'il bouge pas !", 3)
				elseif away > 12 then
					shoot("Rival : C'est un piège ! Tirez !", r)
					return false
				end
			else
				away = math.max(0, away - dt)
				Runs.hint = string.format("Bouge plus et regarde leurs mains. %d sac%s sur %d.", loaded, if loaded > 1 then "s" else "", count + 1)
			end
			local t = trips[trip]
			if t == nil then
				if talking() then
					return false
				end
				blips:cleanup()
				for _, l in good do
					say(l, 3.5)
				end
				phase = "leave"
				wait = 0
				return false
			end
			if trip == 1 and leg == "go" and leg_time == 0 and talking() then
				return false
			end
			local bag = bags[t.bag]
			local crew = if buying ~= t.cash then theirs else ours
			local who = crew[#crew]
			if bag == nil or who == nil then
				trip += 1
				leg, leg_time = "go", 0
				return false
			end
			local function there(p: any): boolean
				return dist_to(who, p.x, p.y) < 1.7
			end
			if leg == "go" then
				if leg_time == 0 then
					Runs.unpose(who)
					walk(who, t.from)
				end
				leg_time += dt
				if there(t.from) and leg_time > 1 or leg_time > 9 then
					Runs.hold(bag, who)
					walk(who, t.to)
					leg, leg_time = "carry", 0
					if trip == spoiled then
						shoot(bad, r)
					end
				end
			else
				leg_time += dt
				if there(t.to) and leg_time > 1 or leg_time > 14 then
					loaded += 1
					local into = if buying ~= t.cash then van else ride
					if into ~= nil then
						Runs.stow(bag, into, trip)
					end
					if t.cash then
						say("Biker : Le compte y est.", 2.5)
					end
					trip += 1
					leg, leg_time = "go", 0
				end
			end
			return false
		end,
	}
end

function Runs.assemble(m: any, seed: number): Run
	local a = pick(seed, 2, #TOWN)
	local b = (a - 1 + pick(seed, 3, #TOWN - 1)) % #TOWN + 1
	local c = a
	while c == a or c == b do
		c = c % #TOWN + 1
	end
	local draw: { [string]: string } = { A = TOWN[a], B = TOWN[b], C = TOWN[c] }
	local moved: { [string]: string } = {}
	local far = 0.0
	if not m.stay then
		local reach = ({ 0, 2600, 3600, 4800, 6200, 8200 })[pick(seed, 41, 6)]
		local base = nil :: Spot?
		local taken: { [string]: boolean } = {}
		local function move(key: string, salt: number)
			if moved[key] ~= nil or reach == 0 or (table.find(TOWN, key) == nil) or (Missions.said[key] == nil and draw.A ~= key and draw.B ~= key and draw.C ~= key) then
				return
			end
			local list = {}
			for i in Missions.world do
				local w = SPOTS["w" .. i]
				local home_d = WorldNav.dist2d(w.x, w.y, SPOTS.garage.x, SPOTS.garage.y)
				if not taken["w" .. i] and (if base == nil then home_d <= reach and home_d > reach * 0.3 else WorldNav.dist2d(w.x, w.y, base.x, base.y) < 2600) then
					table.insert(list, "w" .. i)
				end
			end
			if #list == 0 then
				return
			end
			local to = list[pick(seed, salt, #list)]
			moved[key], taken[to] = to, true
			base = base or SPOTS[to]
			far = math.max(far, WorldNav.dist2d(SPOTS[to].x, SPOTS[to].y, SPOTS.garage.x, SPOTS.garage.y))
		end
		for i, s in m.steps do
			local key = s[2]
			if type(key) == "string" then
				move(draw[key] or key, 50 + i)
			end
		end
		for k, key in draw do
			draw[k] = moved[key] or key
		end
	end
	local function spot(p: string): string
		return moved[p] or draw[p] or p
	end
	local function words(t: string): string
		for key, to in moved do
			for _, pair in Missions.said[key] or {} do
				local at, stop = string.find(t, pair[1], 1, true)
				while at ~= nil and stop ~= nil do
					t = string.sub(t, 1, at - 1) .. pair[2] .. " " .. SPOTS[to].name .. string.sub(t, stop + 1)
					at, stop = string.find(t, pair[1], stop + 1, true)
				end
			end
		end
		return (string.gsub(t, "%%([ABC])", function(k: string)
			return SPOTS[draw[k]].name
		end))
	end
	local st: { Stage } = {}
	for i, s in m.steps do
		local who = PEOPLE[pick(seed, 10 + i, #PEOPLE)]
		local models: { [string]: string } = {
			frere = MODEL_MEMBER_M, sergent = Make.chief("sergent"), president = Make.chief("president"), vice = Make.chief("vice"), barmaid = MODEL_MEMBER_F, civil = who, rival = RIVALS[pick(seed, 9, #RIVALS)],
			m7 = "g_m_m_m7mara_ldr_00", guardia = "g_m_m_guardia_ldr_00", san4san = "g_m_m_san4san_ldr_00", kingfisher = "g_m_m_kingfishers_ldr_00", flic = "cs_dirtycop_02",
		}
		local k = s[1]
		local one: Stage
		if k == "take" then
			one = Runs.handover(true, spot(s[2]), s[3], models[s[4]], words(s[5]), Runs.label("PRENDRE ", s[3]), s[6])
		elseif k == "give" then
			one = Runs.handover(false, spot(s[2]), s[3], models[s[4]], words(s[5]), if s[3] == "rien" then "PARLER" else Runs.label(if Runs.WORN[s[3]] then "DONNER " else "POSER ", s[3]), s[6])
		elseif k == "act" then
			one = Runs.act(spot(s[2]), s[3], s[4], s[5], s[6], words(s[7]), s[8], s[9])
		elseif k == "go" then
			one = Runs.travel(spot(s[2]), false, words(s[3]))
		elseif k == "fight" then
			one = Runs.fight(s[2], s[3], words(s[4]), s[5])
		elseif k == "shake" then
			one = Runs.shake(spot(s[2]), s[3], s[4], s[5], words(s[6]), s[7], who)
		elseif k == "kill" then
			one = Runs.kill(spot(s[2]), s[3], s[4], words(s[5]), s[6])
		elseif k == "car" then
			one = Runs.car(spot(s[2]), s[3], s[4], words(s[5]))
		elseif k == "bring" then
			one = Runs.bring(spot(s[2]), words(s[3]), s[4])
		elseif k == "escort" then
			one = Runs.escort(s[2])
		elseif k == "timer" then
			one = Runs.countdown(s[2])
		elseif k == "deal" then
			one = Runs.deal(spot(s[2]), s[3], s[4], s[5], s[6], words(s[7]), s[8], s[9], s[10], s[11])
		elseif k == "van" or k == "fetch" or k == "dump" then
			one = Runs.van_step(st, s, spot, words)
		elseif Runs.extra[k] ~= nil then
			one = Runs.extra[k](st, s, spot, words)
		elseif k == "tag" then
			one = Runs.tag(spot(s[2]), s[3], words(s[4]))
		else
			one = Runs.wash_yard()
		end
		table.insert(st, one)
	end
	if far > 0 then
		vise.log(string.format("[FC] mission loin d'Ambrosia : %s, %.1f km", m.title, far / 1000))
	end
	return {
		id = m.id, seed = seed, title = m.title, brief = words(m.brief), pay = math.floor((m.pay + far * 0.02) * (1 + math.min(rep, 300) * 0.001) / 10) * 10, rep = m.rep, stages = st, at = 1,
		entered = false, key = false, foes = {}, cast = {}, left = nil, warned = false, won = nil, story = true, crew = m.crew, pic = Runs.picture(m, seed),
	}
end

function Runs.find_story(id: string): any
	for _, m in Missions.list do
		if m.id == id then
			return m
		end
	end
	return nil
end

function Runs.draw_story(): any
	local seen = vise.storage.get("seen") :: any
	if type(seen) ~= "table" then
		seen = {}
	end
	local fresh, open = {}, {}
	for _, m in Missions.list do
		if rep >= m.min and rep <= m.max then
			table.insert(open, m)
			if not seen[m.id] and m.id ~= Runs.last then
				table.insert(fresh, m)
			end
		end
	end
	if #fresh == 0 then
		vise.storage.set("seen", {})
		fresh = open
	end
	return fresh[math.random(1, #fresh)]
end

function Runs.mark_seen(id: string)
	local seen = vise.storage.get("seen") :: any
	if type(seen) ~= "table" then
		seen = {}
	end
	seen[id] = true
	Runs.last = id
	vise.storage.set("seen", seen)
end

function Runs.wrap(text: string, most: number): { string }
	local lines, line = {}, ""
	for word in string.gmatch(text, "%S+") do
		if #line + #word + 1 > most and line ~= "" then
			table.insert(lines, line)
			line = word
		else
			line = if line == "" then word else line .. " " .. word
		end
	end
	if line ~= "" then
		table.insert(lines, line)
	end
	return lines
end

Talk.hud(function()
	local b = Runs.bar
	if b ~= nil then
		local ui = vise.ui
		local w, h = ui.viewport_size()
		local s = h * 0.02
		local wide = h * 0.36
		local x, y = (w - wide) / 2, h * 0.8
		ui.draw_text_px(w / 2, y - s * 1.5, b.text, s, 1, 1, 1, 1, 2, 1)
		ui.draw_rect(x, y, wide, s * 0.6, 0.03, 0.03, 0.04, 0.75, s * 0.3)
		ui.draw_rect(x, y, math.max(s * 0.6, wide * math.clamp(b.part, 0, 1)), s * 0.6, 0.95, 0.72, 0.13, 1, s * 0.3)
	end
end)

function Runs.note(r: Run)
	if r.story then
		vise.storage.set("resume", { id = r.id, seed = r.seed, at = if (r :: any).van ~= nil then 1 elseif r.car ~= nil then math.max(1, r.at - 1) else r.at, load = Runs.load.kind })
	end
end

function Runs.start(r: Run, heading: string)
	Runs.now = r
	Runs.note(r)
	table.clear(Talk.cast)
	Talk.contact, Runs.body = nil, nil
	Runs.since = clock
	Runs.hint, Runs.bar, Runs.grab = nil, nil, nil
	table.clear(Escort.riders)
	go("job")
	say_now(heading, 4)
end

function Runs.tick(dt: number)
	local r = Runs.now
	if r == nil then
		return
	end
	Runs.dead_wait += dt
	if Runs.dead_wait > 1 then
		Runs.dead_wait = 0
		if not alive(player()) then
			Runs.fail("tu es tombé.")
			return
		end
	end
	if r.left ~= nil then
		r.left -= dt
		if r.left < 30 and not r.warned then
			r.warned = true
			say_now("Trente secondes, bordel !", 3)
		elseif r.left <= 0 then
			Runs.fail("trop tard.")
			return
		end
	end
	Escort.tick()
	local s = r.stages[r.at]
	if s == nil then
		Runs.win()
		return
	end
	if not r.entered then
		r.entered = true
		r.key = false
		r.waiting = false
		Runs.grab, goal.aim = nil, nil
		Runs.hint = s.hint or Runs.hint
		if s.enter ~= nil then
			s.enter()
		end
		if Runs.now ~= r then
			return
		end
	end
	local finished = s.tick(dt)
	if Runs.now ~= r then
		return
	end
	r.key = false
	if finished then
		r.at += 1
		Runs.note(r)
		r.entered = false
		if r.at == #r.stages then
			r.left = nil
		end
	end
end

-- Businesses

local Biz = require("fc_biz")({
	call = call, player = player, say = say, say_now = say_now, near = near, WorldNav = WorldNav, Runs = Runs, Make = Make, Money = Money, SPOTS = SPOTS,
	vehicle_of = vehicle_of, dist_to = dist_to, goal = goal, blips = blips, gps_to = gps_to, gps_off = gps_off, talking = talking,
	member = function(): boolean
		return rank ~= "none"
	end,
	rep = function(): number
		return rep
	end,
	step = function(): string
		return step
	end,
	fighting = function(): boolean
		return clock < fight_until
	end,
})

type Mate = { ped: string, bike: string?, order_at: number, mode: string, making: boolean }
type Offer = {
	kind: string, x: number, y: number, z: number, left: number, blip: number?,
	brother: string?, bike: string?, rivals: { string }, told: boolean, pending: number,
}
local Crew = {
	mates = {} :: { Mate }, wait = 0.0,
	follow = nil :: string?, follow_wait = 0.0,
	meets = vise.storage.get("meets") ~= false, next_meet = 240.0, back_wait = 0.0, meeting = nil :: any,
	offer = nil :: Offer?, vehicle_of = nil :: any, offer_blips = WorldNav.BlipTracker.new(), last_kind = 0,
}

Crew.vehicle_of = vehicle_of

function Crew.size(): number
	return if rep >= 45 then 4 else 2
end

function Crew.has(ped: string): boolean
	for _, m in Crew.mates do
		if m.ped == ped then
			return true
		end
	end
	return false
end

function Crew.join(ped: string)
	pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, true)
	table.insert(Crew.mates, { ped = ped, bike = Crew.vehicle_of(ped), order_at = -100, mode = "", making = false })
	vise.log("[FC] un frère roule avec le joueur (" .. #Crew.mates .. ")")
end

keep_with_crew = function(entity: string): boolean
	for _, m in Crew.mates do
		if m.ped == entity or m.bike == entity then
			return true
		end
	end
	return false
end

function Crew.invite(ped: string)
	if #Crew.mates >= Crew.size() then
		say_now(string.format("Tu as déjà %d frères avec toi.", #Crew.mates), 3)
		return
	end
	Crew.join(ped)
	say_now("Toi : Viens, on roule.", 2.5)
	say("Biker : Je te suis, frère.", 3)
end

function Crew.dismiss_one(ped: string)
	for i, m in Crew.mates do
		if m.ped == ped then
			table.remove(Crew.mates, i)
			Crew.free(m)
			say_now("Biker : À la prochaine, frère.", 3)
			return
		end
	end
end

function Crew.recruit()
	if rank == "none" then
		say_now("Il faut être du club.", 3)
		return
	end
	if #Crew.mates >= Crew.size() then
		say_now(string.format("Tu as déjà %d frères avec toi.", #Crew.mates), 3)
		return
	end
	local _, px, py = WorldNav.player_coords()
	local best, near_d = nil :: string?, 25
	for ped in allies do
		local d = dist_to(ped, px, py)
		if d < near_d and alive(ped) and not Crew.has(ped) and not fighting(ped, NO_ONE) then
			best, near_d = ped, d
		end
	end
	if best == nil then
		say_now("Aucun frère libre à moins de 25 m.", 3)
		return
	end
	Crew.invite(best)
end

function Crew.free(m: Mate)
	if not alive(m.ped) then
		return
	end
	local v = Crew.vehicle_of(m.ped)
	if v ~= nil and v == m.bike then
		pcall(call, "TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", m.ped, v, 18, 0x104087, false)
	else
		pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", m.ped, true, false)
		NpcDirector.set_ambient_wander(m.ped)
		pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", m.ped, true)
	end
end

function Crew.dismiss()
	for _, m in Crew.mates do
		Crew.free(m)
	end
	local n = #Crew.mates
	table.clear(Crew.mates)
	Make.cancel("crew")
	say_now(if n > 0 then "Toi : Merci les gars. À plus tard." else "Personne ne roule avec toi.", 3)
end

function Crew.lead(m: Mate, me: string, my_vehicle: string?, px: number, py: number, pz: number)
	local v = Crew.vehicle_of(m.ped)
	local d = dist_to(m.ped, px, py)
	if my_vehicle ~= nil then
		if v ~= nil then
			m.bike = m.bike or v
			if m.mode ~= "ride" or clock - m.order_at > 20 then
				m.mode, m.order_at = "ride", clock
				if v ~= my_vehicle then
					Escort.order(m.ped, v, my_vehicle)
				end
			end
			return
		end
		local bike = m.bike
		local ok, there = false, false
		if bike ~= nil then
			ok, there = pcall(call, "ENTITY::DOES_ENTITY_EXIST", "h->b", bike)
		end
		if bike ~= nil and ok and there and dist_to(bike, px, py) < 120 then
			if m.mode ~= "mount" or clock - m.order_at > 15 then
				m.mode, m.order_at = "mount", clock
				pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", m.ped, bike, 15000, -1, 2, 1)
			end
		elseif not m.making then
			m.making = true
			local ok_c, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", m.ped, true)
			if not ok_c then
				m.making = false
				return
			end
			Make.add("crew", "vehicle", if #Crew.mates % 2 == 0 then "nightblade2" else "zombieb", x + 2, y + 1, z + 0.2, 0, function(made: string?)
				m.making = false
				m.bike = made
				if made == nil then
					m.order_at = clock
				end
			end)
		end
		return
	end
	if v ~= nil then
		if d < 18 then
			if m.mode ~= "leave" or clock - m.order_at > 8 then
				m.mode, m.order_at = "leave", clock
				pcall(call, "TASK::TASK_LEAVE_VEHICLE", "h,h,i32,h,u64,i32->", m.ped, v, 0, NO_ONE, 0, 0)
			end
		elseif m.mode ~= "come" or clock - m.order_at > 6 then
			m.mode, m.order_at = "come", clock
			pcall(call, "TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", m.ped, v, px, py, pz, 35, 0, 0, Escort.STYLE, 8, -1)
		end
	elseif d > 6 then
		if m.mode ~= "walk" or clock - m.order_at > 5 then
			m.mode, m.order_at = "walk", clock
			pcall(call, "TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", m.ped, me, -1, 3, if d > 12 then 3 else 1.5)
		end
	elseif d < 4 and m.mode == "walk" then
		m.mode = "stand"
		pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", m.ped, true, false)
	end
end

function Crew.keep_up(dt: number)
	Escort.wait += dt
	if Escort.wait < 0.25 or (#Crew.mates == 0 and #Escort.riders == 0) then
		return
	end
	Escort.wait = 0
	local mine = Crew.vehicle_of(player())
	local ok, px, py, pz = WorldNav.player_coords()
	if mine == nil or not ok then
		return
	end
	Escort.note_trail(px, py, pz, mine)
	for _, m in Crew.mates do
		local v = if m.mode == "ride" then Crew.vehicle_of(m.ped) else nil
		if v ~= nil and v ~= mine and alive(m.ped) and Escort.keep_up(v, mine, px, py) then
			m.order_at = -100
		end
	end
	for _, e in Escort.riders do
		if e.bike ~= mine and alive(e.ped) and Crew.vehicle_of(e.ped) == e.bike and not fighting(e.ped, NO_ONE) and Escort.keep_up(e.bike, mine, px, py) then
			e.order = -100
		end
	end
end

function Crew.tick_mates()
	if #Crew.mates == 0 then
		return
	end
	local ok, px, py, pz = WorldNav.player_coords()
	if not ok then
		return
	end
	local me = player()
	local mine = Crew.vehicle_of(me)
	for i = #Crew.mates, 1, -1 do
		local m = Crew.mates[i]
		if not alive(m.ped) then
			table.remove(Crew.mates, i)
			say("Un frère est tombé.", 4)
		elseif dist_to(m.ped, px, py) > 60 and clock - goal.warped < 6 then
			local v = Crew.vehicle_of(m.ped)
			local x, y, z = Make.around(6 + i * 2.5, i * 1.3 + 2)
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", v or m.ped, x, y, z + 0.8, false, false, false, 0)
			pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", v or m.ped, false)
			m.order_at = -100
		elseif dist_to(m.ped, px, py) > 300 then
			table.remove(Crew.mates, i)
			Crew.free(m)
			say("Tu as semé un frère. Il rentre au QG.", 4)
		elseif fighting(m.ped, NO_ONE) then
			m.mode = ""
		else
			Crew.lead(m, me, mine, px, py, pz)
		end
	end
end

function Crew.start_follow()
	if Crew.follow ~= nil then
		Crew.follow = nil
		gps_off()
		say_now("Tu ne suis plus personne.", 3)
		return
	end
	if rank == "none" or step ~= "idle" then
		say_now(if rank == "none" then "Il faut être du club." else "Finis d'abord ta mission.", 3)
		return
	end
	local _, px, py = WorldNav.player_coords()
	local best, near_d = nil :: string?, math.huge
	for ped in allies do
		local d = dist_to(ped, px, py)
		if d > 15 and d < near_d and alive(ped) and not Crew.has(ped) and Crew.vehicle_of(ped) ~= nil then
			best, near_d = ped, d
		end
	end
	if best == nil then
		say_now("Aucun frère sur la route autour de toi.", 3)
		return
	end
	Crew.follow = best
	Crew.follow_wait = 99
	say_now(string.format("Un frère roule à %d m. Rejoins-le.", math.floor(near_d)), 4)
end

function Crew.tick_follow(dt: number)
	local ped = Crew.follow
	if ped == nil then
		return
	end
	if step ~= "idle" then
		Crew.follow = nil
		return
	end
	Crew.follow_wait += dt
	if Crew.follow_wait < 4 then
		return
	end
	Crew.follow_wait = 0
	local _, px, py = WorldNav.player_coords()
	local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if not ok or not alive(ped) or dist_to(ped, px, py) > 600 then
		Crew.follow = nil
		gps_off()
		say("Tu as perdu le frère de vue.", 3)
		return
	end
	if dist_to(ped, px, py) < 14 then
		Crew.follow = nil
		gps_off()
		say("Tu l'as rejoint. Quand il est à pied, touche F pour lui parler.", 5)
		return
	end
	gps_off()
	goal.add(x, y, z, true)
end

function Crew.street_spot(): (number?, number, number)
	local ok, x, y, z = WorldNav.player_coords()
	if not ok then
		return nil, 0, 0
	end
	for radius = 70, 120, 10 do
		for i = 0, 15 do
			local a = (i + Runs.done * 3) / 16 * 2 * math.pi
			local cx, cy = x + math.cos(a) * radius, y + math.sin(a) * radius
			local cz, exact = WorldNav.resolve_ground_z(cx, cy, z, z, {
				request_collision = false, probe_offsets = { 8 }, fallback_heights = {}, use_approx_fallback = false,
			})
			if exact and math.abs(cz - z) < 10 then
				local ok_r, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", cx, cy, cz)
				if ok_r and road then
					return cx, cy, cz
				end
			end
		end
	end
	return nil, 0, 0
end

function Crew.end_offer(text: string?)
	local o = Crew.offer
	if o == nil then
		return
	end
	Crew.offer = nil
	Crew.offer_blips:cleanup()
	Make.cancel("meet")
	if o.brother ~= nil then
		Make.let_go(o.brother)
	end
	if o.bike ~= nil then
		Make.let_go(o.bike)
	end
	for _, e in o.rivals do
		Make.let_go(e)
	end
	if text ~= nil then
		say(text, 4)
	end
end

function Crew.make_offer(back: any)
	if rank == "none" or step ~= "idle" or Crew.offer ~= nil or Biz.raid ~= nil then
		return
	end
	local x, y, z = Crew.street_spot()
	local kind = ({ "panne", "panne", "embrouille", "livraison" })[math.random(1, 4)]
	if back ~= nil then
		kind = back.kind
		if type(back.x) == "number" then
			x, y, z = back.x, back.y, back.z
		end
	end
	if x == nil then
		Crew.next_meet = 45
		return
	end
	vise.log("[FC] rencontre : " .. kind .. (if back ~= nil then ", reprise" else ""))
	local o: Offer = {
		kind = kind, x = x, y = y, z = z, left = 240, blip = nil, brother = nil, bike = nil,
		rivals = {}, told = false, pending = 1,
	}
	Crew.offer = o
	o.blip = Crew.offer_blips:add_coord_blip(x, y, z, { style = BLIP_FRIEND })
	Make.add("meet", "ped", MODEL_MEMBER_M, x, y, z, 0, function(ped: string?)
		o.pending -= 1
		o.brother = ped
		if ped == nil then
			Crew.end_offer(nil)
		end
	end)
	if kind ~= "embrouille" then
		o.pending += 1
		Make.add("meet", "vehicle", "zombieb", x + 2, y + 1, z + 0.4, 0, function(bike: string?)
			o.pending -= 1
			o.bike = bike
			if bike == nil then
				vise.log("[FC] rencontre : la moto du frère n'est pas venue")
				Crew.end_offer(nil)
			end
		end)
	else
		local crew = Runs.crew()
		for i = 1, 2 + math.min(2, math.floor(rep / 45)) do
			o.pending += 1
			Make.add("meet", "ped", crew(i), x + 3 + i, y + 2, z, 0, function(ped: string?)
				o.pending -= 1
				if ped ~= nil then
					table.insert(o.rivals, ped)
				end
			end)
		end
	end
	say(
		if kind == "panne" then "Un frère est en panne pas loin. Va lui donner un coup de main."
			elseif kind == "embrouille" then "Un frère a des ennuis avec des rivaux, tout près !"
			else "Un frère cherche quelqu'un pour une petite livraison, tout près.",
		5
	)
end

function Crew.repair(o: any): Stage
	local bike, brother = o.bike :: string?, o.brother :: string?
	local left, step_, t = nil :: number?, 0, 0.0
	local sx, sy, sz, face = o.x + 2, o.y + 1, o.z, 0.0
	local SECS = 15
	local function engine(on: boolean)
		if bike ~= nil then
			pcall(call, "VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", bike, on, false, not on)
		end
	end
	return {
		hint = "Agenouille-toi près de la moto, au point jaune : F.",
		enter = function()
			if bike ~= nil then
				local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
				local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", bike)
				if ok and type(x) == "number" and ok_h and type(h) == "number" then
					sx, sy, sz = x - math.cos(h) * 0.95, y - math.sin(h) * 0.95, z - 0.5
					face = WorldNav.heading_between(sx, sy, x, y)
				end
				engine(false)
				pcall(call, "VEHICLE::SET_VEHICLE_UNDRIVEABLE", "h,b->", bike, true)
			end
			goal.add(sx, sy, sz, false)
			say("Mets-toi à genoux près de la moto et répare-la : F.", 4)
		end,
		tick = function(dt: number): boolean
			local r = Runs.now :: Run
			local _, px, py = WorldNav.player_coords()
			local d = WorldNav.dist2d(px, py, sx, sy)
			local close = d < 2.4 or bike ~= nil and dist_to(bike, px, py) < 3
			if d > 80 then
				Runs.fail("tu as laissé un frère en rade.")
				return false
			end
			if step_ == 0 then
				if left == nil then
					r.waiting = d < 6
					if close and Runs.on_foot() then
						local function begin()
							if left == nil then
								Runs.grab = nil
								left = SECS
								blips:cleanup()
								local _, mx, my = WorldNav.player_coords()
								local ok_b, bx, by = false, 0, 0
								if bike ~= nil then
									ok_b, bx, by = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", bike, true)
								end
								pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", player(), if ok_b then WorldNav.heading_between(mx, my, bx, by) else face)
								vise.log("[FC] dépannage : à genoux")
								Runs.pose(player(), Runs.ANIMS.bricoler)
								if brother ~= nil then
									pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", brother, player(), 2500)
								end
							end
						end
						Runs.grab = { x = sx, y = sy, z = sz + 0.7, text = "RÉPARER LA MOTO", run = begin }
						if r.key then
							begin()
						end
					else
						Runs.grab = nil
					end
					return false
				end
				local before = left :: number
				left = before - dt
				Runs.hint = "Tu répares la moto..."
				Runs.bar = { part = 1 - math.max(0, left :: number) / SECS, text = "RÉPARER LA MOTO" }
				if before > 12 and (left :: number) <= 12 then
					Runs.pose(player(), Runs.ANIMS.moto)
				end
				if (left :: number) <= 0 then
					Runs.bar = nil
					Runs.unpose(player())
					step_, t = 1, 0
					if bike ~= nil then
						pcall(call, "VEHICLE::SET_VEHICLE_FIXED", "h->", bike)
						pcall(call, "VEHICLE::SET_VEHICLE_UNDRIVEABLE", "h,b->", bike, false)
					end
					say_now("Toi : Vas-y, essaie !", 2)
					if brother ~= nil and bike ~= nil then
						pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", brother, true, false)
						pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", brother, bike, 6000, -1, 2, 1)
					end
				end
				return false
			end
			local was = t
			t += dt
			local function at(s: number): boolean
				return was < s and t >= s
			end
			Runs.hint = "Écoute le moteur."
			if at(5) then
				if brother ~= nil and bike ~= nil and vehicle_of(brother) ~= bike then
					pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", brother, bike, -1)
				end
				engine(true)
			elseif at(6.2) then
				engine(false)
				say_now("Biker : Allez, ma belle...", 2)
			elseif at(8) then
				engine(true)
				if bike ~= nil then
					pcall(call, "VEHICLE::SET_VEHICLE_KEEP_ENGINE_ON_WHEN_ABANDONED", "h,b->", bike, true)
				end
			elseif at(9) or at(11) then
				if brother ~= nil and bike ~= nil then
					pcall(call, "TASK::TASK_VEHICLE_TEMP_ACTION", "h,h,i32,i32->", brother, bike, 31, 1500)
				end
			end
			return t > 12.8
		end,
	}
end

function Crew.begin_meet(o: Offer)
	Crew.offer = nil
	Crew.offer_blips:cleanup()
	local brother, bike = o.brother, o.bike
	local st: { Stage } = {}
	local r: Run = {
		title = "Rencontre", pay = 40, rep = 1, stages = st, at = 1, entered = false, key = false,
		foes = o.rivals, cast = {}, left = nil, warned = false, won = nil, story = false,
	}
	Crew.meeting = { run = r, kind = o.kind, x = o.x, y = o.y, z = o.z }
	if brother ~= nil then
		table.insert(r.cast, brother)
	end
	if bike ~= nil then
		table.insert(r.cast, bike)
	end
	if o.kind == "panne" then
		table.insert(st, Runs.talk({ "Biker : Elle m'a lâché. T'y connais quelque chose ?", "Toi : Pousse-toi, je regarde." }))
		table.insert(st, Crew.repair(o))
		table.insert(st, Runs.talk({ "Biker : Écoute-moi ça, elle ronronne ! Tiens, frère, c'est pour toi." }))
		r.won = function()
			if brother ~= nil and bike ~= nil and alive(brother) then
				if vehicle_of(brother) ~= bike then
					pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", brother, bike, -1)
				end
				pcall(call, "TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", brother, bike, 18, 0x104087, false)
			end
		end
	elseif o.kind == "embrouille" then
		r.pay = 90
		table.insert(st, {
			enter = function()
				say_now("Rentre-leur dedans !", 3)
				fight_until = clock + 20
				for i, foe in o.rivals do
					NpcDirector.set_combat_target(foe, if i % 2 == 0 or brother == nil then player() else brother)
					if brother ~= nil and i == 1 then
						pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", brother, false)
						NpcDirector.set_combat_target(brother, foe)
					end
				end
			end,
			tick = function(_dt: number): boolean
				fight_until = clock + 10
				local up = 0
				for _, foe in o.rivals do
					if not Runs.beaten(foe) then
						up += 1
					end
				end
				local _, px, py = WorldNav.player_coords()
				if WorldNav.dist2d(px, py, o.x, o.y) > 200 then
					Runs.fail("t'as lâché un frère.")
					return false
				end
				return up == 0
			end,
		})
		table.insert(st, {
			enter = nil,
			tick = function(_dt: number): boolean
				local up = brother ~= nil and alive(brother)
				say_now(if up then "Biker : Sans toi, j'étais mort. Je m'en souviendrai." else "Il ne s'en est pas sorti. Mais tu l'as vengé.", 5)
				return true
			end,
		})
	else
		r.pay = 110
		local goal = TOWN[pick(math.floor(clock) + Runs.done, 7, #TOWN)]
		table.insert(st, Runs.talk({ "Biker : J'ai un paquet à déposer. À deux, c'est plus sûr.", "Toi : Monte, je te suis. Enfin, l'inverse." }))
		table.insert(st, {
			enter = function()
				if brother ~= nil and alive(brother) and not Crew.has(brother) then
					Crew.join(brother)
					Crew.mates[#Crew.mates].bike = bike
				end
				say("Il roule avec toi. Prends ta moto.", 4)
			end,
			tick = function(_dt: number): boolean
				return true
			end,
		})
		table.insert(st, Runs.travel(goal, false, "Déposez le paquet à " .. SPOTS[goal].name .. "."))
		if rep >= 24 and Runs.done % 2 == 0 then
			table.insert(st, Runs.fight(2, 1, "On nous attendait !"))
		end
		table.insert(st, Runs.talk({ "Biker : Nickel. On fait une bonne équipe." }))
		r.won = function()
			say("Il reste avec toi. Parle-lui pour qu'il reprenne sa route.", 5)
		end
	end
	Runs.start(r, "Un frère a besoin de toi.")
end

function Crew.tick_meets(dt: number)
	local o = Crew.offer
	if o ~= nil then
		o.left -= dt
		if step ~= "idle" then
			Crew.end_offer(nil)
			return
		end
		local _, px, py = WorldNav.player_coords()
		local d = WorldNav.dist2d(px, py, o.x, o.y)
		if o.left <= 0 or d > 450 then
			Crew.end_offer("Le frère s'est débrouillé sans toi.")
		elseif d < (if o.kind == "embrouille" then 35 else 9) and o.pending <= 0 then
			Crew.begin_meet(o)
		end
		return
	end
	if not Crew.meets or step ~= "idle" or home.on or clock < fight_until then
		return
	end
	Crew.next_meet -= dt
	Crew.back_wait = (Crew.back_wait or 0) + dt
	if Crew.back_wait > 2 then
		Crew.back_wait = 0
		local back = vise.storage.get("meet_back") :: any
		if type(back) == "table" and type(back.kind) == "string" then
			vise.storage.set("meet_back", nil)
			Crew.make_offer(back)
			return
		end
	end
	if Crew.next_meet <= 0 then
		Crew.next_meet = math.random(360, 900)
		Crew.make_offer(nil)
	end
end

function Crew.keep_meeting()
	local o, m = Crew.offer :: any, Crew.meeting
	local run = Runs.now
	local kept, actors = nil :: any, {} :: { string }
	if o ~= nil then
		kept = o
		for _, e in { o.brother or NO_ONE, o.bike or NO_ONE } do
			table.insert(actors, e)
		end
		for _, e in o.rivals do
			table.insert(actors, e)
		end
	elseif m ~= nil and run ~= nil and m.run == run and m.kind ~= "livraison" then
		kept = m
		for _, list in { run.cast, run.foes } do
			for _, e in list do
				table.insert(actors, e)
			end
		end
	end
	if kept == nil then
		return
	end
	vise.storage.set("meet_back", { kind = kept.kind, x = kept.x, y = kept.y, z = kept.z })
	for _, e in actors do
		if e ~= NO_ONE then
			Make.delete(e)
		end
	end
end

-- Backup calls

local Help = { men = {} :: { any }, phase = "none", wait = 0.0, calm = 0.0, age = 0.0, pending = 0, ready_at = -1000.0, arrived = false, law = vise.joaat("law") }

function Help.spots(n: number): { { x: number, y: number, z: number } }
	local out = {}
	local ok, x, y, z = WorldNav.player_coords()
	if not ok then
		return out
	end
	for radius = 95, 65, -10 do
		for i = 0, 15 do
			local a = i / 16 * 2 * math.pi + radius
			local cx, cy = x + math.cos(a) * radius, y + math.sin(a) * radius
			local cz, exact = WorldNav.resolve_ground_z(cx, cy, z, z, {
				request_collision = false, probe_offsets = { 8 }, fallback_heights = {}, use_approx_fallback = false,
			})
			if exact and math.abs(cz - z) < 10 then
				local ok_r, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", cx, cy, cz)
				if ok_r and road then
					table.insert(out, { x = cx, y = cy, z = cz })
					if #out >= n then
						return out
					end
				end
			end
		end
	end
	if #out == 0 then
		local ax, ay, az = Make.around(45, Runs.done)
		out[1] = { x = ax, y = ay, z = az }
	end
	local base = #out
	for i = #out + 1, n do
		local s = out[(i - 1) % base + 1]
		local ring = math.ceil(i / base) * 3
		out[i] = { x = s.x + ring, y = s.y + ring, z = s.z }
	end
	return out
end

function Help.call()
	if rank == "none" then
		say_now("Il faut être du club.", 3)
		return
	end
	if Help.phase ~= "none" then
		say_now("Ils sont déjà là !", 3)
		return
	end
	if clock < Help.ready_at then
		say_now(string.format("Les frères soufflent un peu. Rappelle dans %d secondes.", math.ceil(Help.ready_at - clock)), 3)
		return
	end
	Help.phase, Help.age, Help.calm, Help.arrived = "coming", 0, 0, false
	say_now("Toi : J'ai besoin de monde. Maintenant !", 3)
	say("Sergent d'armes : Bouge pas. On arrive à dix.", 4)
	local spots = Help.spots(6)
	local _, px, py = WorldNav.player_coords()
	for i, s in spots do
		Help.pending += 1
		Make.add("help", "vehicle", ({ "zombieb", "nightblade2", "avarus" })[i % 3 + 1], s.x, s.y, s.z + 0.5, WorldNav.heading_between(s.x, s.y, px, py), function(bike: string?)
			Help.pending -= 1
			if bike == nil then
				return
			end
			if Help.phase ~= "coming" then
				Make.let_go(bike)
				return
			end
			for seat = -1, if i <= 4 then 0 else -1 do
				Help.pending += 1
				Make.add("help", "ped", if seat == -1 and i % 2 == 0 then MODEL_GUARD else MODEL_MEMBER_M, s.x + 1.5, s.y + seat, s.z + 1, 0, function(ped: string?)
					Help.pending -= 1
					if ped == nil then
						return
					end
					if Help.phase ~= "coming" then
						Make.let_go(ped)
						return
					end
					if gang_group ~= 0 then
						pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", ped, gang_group)
					end
					pcall(call, "PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, bike, seat)
					pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", ped, GUNS[(i + seat) % #GUNS + 1], 1)
					Runs.brave(ped)
					pcall(call, "PED::SET_PED_COMBAT_ABILITY", "h,i32->", ped, 2)
					pcall(call, "PED::SET_PED_ACCURACY", "h,i32->", ped, 45)
					pcall(call, "ENTITY::SET_ENTITY_MAX_HEALTH", "h,i32->", ped, 400)
					pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", ped, 400, NO_ONE, false, false)
					table.insert(Help.men, { ped = ped, bike = bike, seat = seat, order = -100.0, moved = clock })
				end)
			end
		end)
	end
end

function Help.targets(px: number, py: number): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(ped: string)
		if not seen[ped] and dist_to(ped, px, py) < 120 and not Runs.beaten(ped) then
			seen[ped] = true
			table.insert(out, ped)
		end
	end
	for ped in foes do
		add(ped)
	end
	local r = Runs.now
	if r ~= nil and clock < fight_until then
		for _, ped in r.foes do
			add(ped)
		end
	end
	local ok, stars = pcall(call, "PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player())
	if ok and type(stars) == "number" and stars > 0 then
		for ped, gang in known do
			if not gang and not seen[ped] and dist_to(ped, px, py) < 100 then
				local ok_f, f = pcall(call, "ENTITY::_GET_ENTITY_FACTION", "h->i32", ped)
				if ok_f and type(f) == "number" and f % 4294967296 == Help.law then
					add(ped)
				end
			end
		end
	end
	return out
end

function Help.dismiss(text: string?)
	if Help.phase == "none" or Help.phase == "leaving" then
		return
	end
	Make.cancel("help")
	Help.phase, Help.age = "leaving", 0
	say(text or "Biker : C'est bon, on décroche. À charge de revanche !", 4)
	for _, m in Help.men do
		if alive(m.ped) and Crew.vehicle_of(m.ped) == nil then
			pcall(call, "TASK::CLEAR_PED_TASKS", "h,b,b->", m.ped, true, false)
			pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", m.ped, m.bike, 9000, m.seat, 2, 1)
		end
	end
end

function Help.finish()
	Make.cancel("help")
	for _, m in Help.men do
		if alive(m.ped) then
			if m.seat == -1 and Crew.vehicle_of(m.ped) == m.bike then
				pcall(call, "TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", m.ped, m.bike, 20, 0x104087, false)
			elseif Crew.vehicle_of(m.ped) == nil then
				NpcDirector.set_ambient_wander(m.ped)
			end
		end
		Make.let_go(m.ped)
		if m.seat == -1 then
			Make.let_go(m.bike)
		end
	end
	table.clear(Help.men)
	Help.phase = "none"
	Help.ready_at = clock + 90
end

function Help.tick(dt: number)
	if Help.phase == "none" then
		return
	end
	Help.wait += dt
	if Help.wait < 0.5 then
		return
	end
	local gone = Help.wait
	Help.wait = 0
	Help.age += gone
	if Help.phase == "leaving" then
		if Help.age > 11 then
			Help.finish()
		end
		return
	end
	local ok, px, py, pz = WorldNav.player_coords()
	if not ok then
		return
	end
	if rank == "none" or not alive(player()) then
		Help.dismiss(nil)
		return
	end
	local mine = Crew.vehicle_of(player())
	local targets = Help.targets(px, py)
	if #targets > 0 then
		Help.calm = 0
		fight_until = math.max(fight_until, clock + 4)
	else
		Help.calm += gone
	end
	local up = 0
	for i, m in Help.men do
		if alive(m.ped) then
			up += 1
			local v = Crew.vehicle_of(m.ped)
			local d = dist_to(m.ped, px, py)
			if d < 35 and not Help.arrived then
				Help.arrived = true
				vise.log("[FC] renforts sur place : " .. #Help.men .. " frères")
				say_now("Biker : Le Final Chapter est là ! Qui on descend ?", 3)
			end
			if v ~= nil then
				if mine == nil and d < 32 then
					if clock - m.order > 3 then
						m.order = clock
						pcall(call, "TASK::TASK_LEAVE_VEHICLE", "h,h,i32,h,u64,i32->", m.ped, v, 0, NO_ONE, 0, 0)
					end
				elseif m.seat == -1 then
					if clock - m.order > 5 then
						m.order = clock
						if mine ~= nil and d < 150 then
							Escort.order(m.ped, m.bike, mine)
						else
							pcall(call, "TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", m.ped, v, px, py, pz, 38, 0, 0, Escort.STYLE, 8, -1)
						end
					end
					if d > 60 and clock - m.moved > 25 then
						m.moved = clock
						local ok_s, seen = pcall(call, "ENTITY::IS_ENTITY_ON_SCREEN", "h->b", m.bike)
						local x, y, z = spot_near(px, py, pz)
						if x ~= nil and not (ok_s and seen) then
							pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b->", m.bike, x + i, y :: number, (z :: number) + 0.6, false, false, false)
							m.order = -100
						end
					end
				elseif #targets > 0 and clock - m.order > 4 then
					m.order = clock
					NpcDirector.set_combat_target(m.ped, targets[i % #targets + 1])
				end
			elseif #targets > 0 then
				if clock - m.order > 3 and not fighting(m.ped, NO_ONE) then
					m.order = clock
					NpcDirector.set_combat_target(m.ped, targets[i % #targets + 1])
				end
			elseif clock - m.order > 5 then
				m.order = clock
				if mine ~= nil then
					pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", m.ped, m.bike, 9000, m.seat, 2, 1)
				elseif d > 16 then
					pcall(call, "TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", m.ped, px + math.cos(i) * 5, py + math.sin(i) * 5, pz, 2, NO_ONE, false, 0, -1)
				end
			end
		end
	end
	if Help.pending <= 0 and up == 0 then
		Help.finish()
		say_now("Tous les frères venus t'aider sont tombés...", 4)
	elseif Help.arrived and Help.calm > 40 or Help.age > 420 then
		Help.dismiss(nil)
	end
end

function Crew.tick(dt: number)
	if rank == "none" then
		if #Crew.mates > 0 then
			table.clear(Crew.mates)
		end
		Crew.end_offer(nil)
		return
	end
	Crew.offer_blips:tick()
	Crew.keep_up(dt)
	Crew.wait += dt
	if Crew.wait >= 0.5 then
		Crew.wait = 0
		Crew.tick_mates()
	end
	Crew.tick_follow(dt)
	Crew.tick_meets(dt)
end

type Slot = { model: string, entity: string?, x: number, y: number, z: number, busy: boolean, again: number, h: number }
type Row = { x: number, y: number, z: number, h: number, fixed: boolean?, line: boolean? }
local Expo = {
	place = nil :: string?, slots = {} :: { Slot }, wait = 0.0, near = nil :: Slot?,
	rows = {} :: { [string]: Row }, scan = 0, recheck = 0.0, given_up = {} :: { [string]: boolean },
	SPACING = 1.9, AISLE = 4.6,
	ready_for = 0.0, card = nil :: any, card_told = false, avoid = nil :: { x: number, y: number }?, checked = {} :: { [string]: boolean },
	post_mark = nil :: (() -> any)?,
	marks = {} :: { { x: number, y: number, size: number, a: number, pic: string, text: string } },
}
do
	Expo.rows.depot = { x = -3010.1918, y = 3934.6733, z = 21.0364, h = 4.7056, fixed = true }
	Expo.rows.farm = { x = -1207.9280, y = 3713.8003, z = 34.4901, h = 3.2530, fixed = true }
	local saved = vise.storage.get("expo") :: any
	if type(saved) == "table" then
		for key, row in saved do
			if type(row) == "table" and type(row.x) == "number" and type(row.y) == "number" and type(row.z) == "number" and type(row.h) == "number" then
				if row.fixed == true or vise.storage.get("expo_v") == 3 then
					Expo.rows[tostring(key)] = { x = row.x, y = row.y, z = row.z, h = row.h, fixed = row.fixed == true }
				end
			end
		end
	end
	vise.storage.set("expo", Expo.rows)
	vise.storage.set("expo_v", 3)
end

local EXPO_PLACES = { "qg", "garage", "depot", "farm" }

function Expo.slot_at(row: Row, i: number): (number, number, number)
	local n = #Bikes.list
	local side, ahead, h = (i - (n + 1) / 2) * Expo.SPACING, 0, row.h
	if not row.line then
		local half = math.ceil(n / 2)
		side = ((i - 1) % half - (half - 1) / 2) * Expo.SPACING
		if i > half then
			ahead, h = Expo.AISLE, WorldNav.normalize_heading(row.h + math.pi)
		end
	end
	return row.x + math.cos(row.h) * side - math.sin(row.h) * ahead, row.y + math.sin(row.h) * side + math.cos(row.h) * ahead, h
end

function Expo.world_ready(dt: number): boolean
	local ok, x, y, z = WorldNav.player_coords()
	local ok_c, loaded = pcall(call, "ENTITY::HAS_COLLISION_LOADED_AROUND_POSITION", "v3->b", x, y, z)
	Expo.ready_for = if ok and ok_c and loaded then Expo.ready_for + dt else 0
	return Expo.ready_for > 2
end

function Expo.walls(row: Row, first: number?): boolean
	local n = #Bikes.list
	for i = first or 1, n do
		local x, y = Expo.slot_at(row, i)
		for k = 0, 3 do
			local reach = if k % 2 == 0 then Expo.SPACING else 1.7
			for _, up in { 0.35, 0.9 } do
				if Gang.touches(x, y, row.z + up, row.h + k * math.pi / 2, reach) then
					return true
				end
			end
		end
	end
	return false
end

function Expo.shape(row: Row)
	row.line = false
	local half = math.ceil(#Bikes.list / 2)
	local bad = Expo.walls(row, half + 1)
	for i = half + 1, #Bikes.list do
		local x, y = Expo.slot_at(row, i)
		local z, exact = WorldNav.resolve_ground_z(x, y, row.z, row.z, {
			request_collision = false, probe_offsets = { 1.5 }, fallback_heights = {}, use_approx_fallback = false,
		})
		bad = bad or not exact or math.abs(z - row.z) > 0.9
	end
	if bad then
		row.line = true
		vise.log("[FC] expo : pas la place pour deux rangées, tout sur une ligne")
	end
end

function Expo.fits(row: Row): boolean
	if Expo.walls(row) then
		return false
	end
	for i = 1, #Bikes.list do
		local x, y = Expo.slot_at(row, i)
		local z, exact = WorldNav.resolve_ground_z(x, y, row.z, row.z, {
			request_collision = false, probe_offsets = { 1.5 }, fallback_heights = {}, use_approx_fallback = false,
		})
		if not exact or math.abs(z - row.z) > 0.6 then
			return false
		end
		local top, open = WorldNav.resolve_ground_z(x, y, row.z, row.z, {
			request_collision = false, probe_offsets = { 30 }, fallback_heights = {}, use_approx_fallback = false,
		})
		if not open or math.abs(top - z) > 0.6 then
			return false
		end
		local ok_r, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", x, y, z)
		if ok_r and road then
			return false
		end
	end
	if Expo.avoid ~= nil and WorldNav.dist2d(row.x, row.y, Expo.avoid.x, Expo.avoid.y) < 5 then
		return false
	end
	return Expo.in_the_way(row, 4) == nil
end

function Expo.car_on(points: { { x: number, y: number } }, margin: number?): string?
	local ok_n, n = pcall(call, "VISE::_POOL_SNAPSHOT", "i32->i32", 1)
	if not ok_n or type(n) ~= "number" then
		return nil
	end
	local cars = {}
	for i = 0, n - 1 do
		local ok, car = pcall(call, "VISE::_POOL_SNAPSHOT_AT", "i32,i32->h", 1, i)
		if ok and type(car) == "string" and car ~= NO_ONE and car ~= Bikes.entity then
			table.insert(cars, car)
		end
	end
	for _, car in cars do
		local ours = false
		for _, slot in Expo.slots do
			ours = ours or slot.entity == car
		end
		if not ours and dist_to(car, points[1].x, points[1].y) < 30 then
			local ok_c, cx, cy = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", car, true)
			local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", car)
			local ok_k, kind = pcall(call, "VEHICLE::GET_VEHICLE_CLASS", "h->i32", car)
			local long, wide = 3.6, 1.9
			if ok_k and (kind == 20 or kind == 10 or kind == 11 or kind == 17) then
				long, wide = 7, 2.3
			end
			if ok_c and ok_h and type(h) == "number" then
				for _, p in points do
					local dx, dy = p.x - cx, p.y - cy
					local ahead = math.abs(-math.sin(h) * dx + math.cos(h) * dy)
					local side = math.abs(math.cos(h) * dx + math.sin(h) * dy)
					if ahead < long + (margin or 0) and side < wide + (margin or 0) then
						return car
					end
				end
			end
		end
	end
	return nil
end

function Expo.in_the_way(row: Row, margin: number?): string?
	local points = {}
	for i = 1, #Bikes.list do
		local x, y = Expo.slot_at(row, i)
		table.insert(points, { x = x, y = y })
	end
	return Expo.car_on(points, margin)
end

function Expo.search(key: string): Row?
	local s = SPOTS[key]
	local ok_p, _, _, foot = WorldNav.player_coords()
	if not ok_p then
		return nil
	end
	foot -= 1
	for _ = 1, 6 do
		local n = Expo.scan
		Expo.scan += 1
		if n >= 7 * 12 * 2 then
			Expo.given_up[key] = true
			vise.log("[FC] expo : pas de place trouvée pour " .. s.name)
			return nil
		end
		local radius = 12 + math.floor(n / 24) * 5
		local a = (n % 24 // 2) / 12 * 2 * math.pi
		local x, y = s.x + math.cos(a) * radius, s.y + math.sin(a) * radius
		local z, exact = WorldNav.resolve_ground_z(x, y, foot, foot, {
			request_collision = false, probe_offsets = { 3 }, fallback_heights = {}, use_approx_fallback = false,
		})
		if exact and math.abs(z - foot) < 4 then
			local row: Row = { x = x, y = y, z = z, h = if n % 2 == 0 then a else a + math.pi / 2 }
			if Expo.fits(row) then
				return row
			end
		end
	end
	return nil
end

function Expo.save()
	vise.storage.set("expo", Expo.rows)
end

function Expo.close()
	Expo.card = nil
	Make.cancel("expo")
	for _, slot in Expo.slots do
		if slot.entity ~= nil then
			Make.delete(slot.entity)
		end
	end
	table.clear(Expo.slots)
	table.clear(Expo.marks)
	Expo.place = nil
	Expo.near = nil
end

function Expo.count(when: string)
	local ok, n = pcall(call, "VISE::_POOL_SNAPSHOT", "i32->i32", 1)
	local ok_p, px, py = WorldNav.player_coords()
	if not ok or type(n) ~= "number" or not ok_p then
		return
	end
	local ours: { [string]: boolean } = {}
	for _, slot in Expo.slots do
		if slot.entity ~= nil then
			ours[slot.entity] = true
		end
	end
	local around = 0
	for i = 0, n - 1 do
		local ok_c, car = pcall(call, "VISE::_POOL_SNAPSHOT_AT", "i32,i32->h", 1, i)
		if ok_c and type(car) == "string" and car ~= NO_ONE and not ours[car] and dist_to(car, px, py) < 90 then
			around += 1
		end
	end
	vise.log(string.format("[FC] véhicules du jeu autour, %s nos motos : %d", when, around))
end

function Expo.open(key: string, row: Row)
	Expo.close()
	Expo.place = key
	Expo.recheck = 15
	Expo.count("avant")
	if row.fixed then
		Expo.shape(row)
	end
	for i, b in Bikes.list do
		local x, y, h = Expo.slot_at(row, i)
		local z = WorldNav.resolve_ground_z(x, y, row.z, row.z, {
			request_collision = false, probe_offsets = { 1.5 }, fallback_heights = {}, use_approx_fallback = false,
		})
		table.insert(Expo.slots, { model = b.model, entity = nil, x = x, y = y, z = z, h = h, busy = false, again = 0 })
	end
	vise.log("[FC] expo ouverte : " .. SPOTS[key].name)
end

function Expo.fill(slot: Slot, row: Row)
	slot.busy = true
	Make.add("expo", "vehicle", slot.model, slot.x, slot.y, slot.z + 0.3, slot.h, function(entity: string?)
		slot.busy = false
		if entity == nil then
			slot.again = clock + 60
			return
		end
		slot.entity = entity
		pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", entity, true, 0, true)
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, true)
	end)
end

function Expo.put_here()
	if rank == "none" then
		say_now("Il faut être du club.", 3)
		return
	end
	local key = nil :: string?
	for _, k in EXPO_PLACES do
		if near(k, 80) then
			key = k
		end
	end
	local ok, x, y, z = WorldNav.player_coords()
	if key == nil or not ok then
		say_now("Il faut être dans un QG du club.", 3)
		return
	end
	local heading = 0
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if ok_h and type(h) == "number" then
		heading = h
	end
	local cx, cy = WorldNav.offset_from_heading(x, y, z, heading, 3, 0, 0)
	local gz = WorldNav.resolve_ground_z(cx, cy, z, z - 1)
	Expo.rows[key] = { x = cx, y = cy, z = gz, h = WorldNav.normalize_heading(heading + math.pi), fixed = true }
	Expo.given_up[key] = nil
	Expo.save()
	Expo.close()
	say_now("Les motos seront garées ici : " .. SPOTS[key].name .. ".", 4)
end

function Expo.clear_way()
	local row = if Expo.place ~= nil then Expo.rows[Expo.place] else nil
	if row == nil then
		say_now("Va d'abord près des motos d'un QG.", 3)
		return
	end
	local car = Expo.in_the_way(row)
	if car == nil then
		say_now("Rien ne gêne. Si c'est un décor, utilise « Garer les motos ici ».", 5)
		return
	end
	local ok, driver = pcall(call, "VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", car, -1)
	if ok and type(driver) == "string" and driver ~= NO_ONE then
		say_now("Il y a quelqu'un au volant.", 3)
		return
	end
	Make.delete(car)
	say_now("Voilà, c'est dégagé.", 3)
end

function Expo.tick_marks()
	local marks = {}
	local ok, px, py = WorldNav.player_coords()
	if ok and Expo.place ~= nil and clock > fight_until and not ListMenu.is_open() then
		for _, slot in Expo.slots do
			local d = WorldNav.dist2d(px, py, slot.x, slot.y)
			if slot.entity ~= nil and d < 18 then
				local bx, by = buffer.create(8), buffer.create(8)
				local ok_s, on = pcall(call, "GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", slot.x, slot.y, slot.z + 1.55, bx, by)
				if ok_s and on then
					local b = Bikes.info(slot.model)
					local mine = Bikes.owned[slot.model] ~= nil
					table.insert(marks, {
						x = buffer.readf32(bx, 0), y = buffer.readf32(by, 0),
						size = math.clamp(0.3 / math.max(d, 2.5), 0.02, 0.07) * (if slot == Expo.near then 1.5 else 1),
						a = math.clamp((18 - d) / 6, 0, 1),
						pic = if mine then "mine" elseif rep < b.rep then "lock" else "buy",
						text = if slot ~= Expo.near then "" elseif mine then "À TOI" elseif rep < b.rep then "RÉPUTATION " .. b.rep else b.price .. " $",
					})
				end
			end
		end
	end
	if Expo.post_mark ~= nil then
		local m = Expo.post_mark()
		if m ~= nil then
			table.insert(marks, m)
		end
	end
	Expo.marks = marks
end

Talk.hud(function()
	if #Expo.marks == 0 then
		return
	end
	local w, h = vise.ui.viewport_size()
	for _, m in Expo.marks do
		local size = m.size * h
		local x, y = m.x * w, m.y * h
		vise.ui.draw_image("fc/" .. m.pic .. ".png", x - size / 2, y - size, size, size, 1, 1, 1, m.a)
		vise.ui.draw_text_px(x + 1, y + 3, m.text, size * 0.24, 0, 0, 0, m.a, 2, 1)
		vise.ui.draw_text_px(x, y + 2, m.text, size * 0.24, 1, 0.85, 0.3, m.a, 2, 1)
	end
end)

function Expo.read_card()
	local slot = Expo.near
	if slot == nil or slot.entity == nil or ListMenu.is_open() then
		Expo.card = nil
		return
	end
	if Expo.card ~= nil and Expo.card.model == slot.model and Expo.card.entity == slot.entity then
		return
	end
	local e = slot.entity :: string
	local b = Bikes.info(slot.model)
	local ok, top = pcall(call, "VEHICLE::GET_VEHICLE_ESTIMATED_MAX_SPEED", "h->f32", e)
	local stats = {}
	if ok and type(top) == "number" and top > 5 then
		table.insert(stats, { name = "Vitesse", part = top / 70, text = string.format("%d km/h", top * 3.6) })
	end
	local level = Bikes.owned[slot.model]
	local gain = Gang.shop.gain(slot.model)
	table.insert(stats, { name = "Réglage moteur", part = gain / Gang.shop.MOST, text = string.format("+%.2f %%", gain * 100) })
	Expo.card = {
		model = slot.model, entity = e, name = b.name, stats = stats,
		state = if level ~= nil then "À TOI" elseif rep < b.rep then "RÉPUTATION " .. b.rep .. " REQUISE" else "EN VENTE",
		price = if level ~= nil then "" else b.price .. " $", locked = level == nil and rep < b.rep, mine = level ~= nil,
	}
	if not Expo.card_told then
		Expo.card_told = true
		vise.log(string.format("[FC] fiche moto : %s, vmax %s", b.name, tostring(top)))
	end
end

Talk.hud(function()
	local t = Talk.now
	if t == nil or line_left <= 0 then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local a = math.clamp(math.min((t.secs - line_left) * 6, line_left * 5), 0, 1)
	local size = h * 0.03
	local rows = Runs.wrap(t.text, 56)
	local most = 0
	for _, l in rows do
		most = math.max(most, Talk.count(l))
	end
	local wide = math.max(most * size * 0.53, Talk.count(t.who) * size * 0.62) + size * 2
	local tall = size * (1.75 + #rows * 1.28)
	local x, y = (w - wide) / 2, h * 0.775 - tall
	ui.draw_rect(x, y, wide, tall, 0.02, 0.02, 0.03, 0.62 * a, h * 0.008)
	ui.draw_rect(w / 2 - size * 1.6, y + size * 1.35, size * 3.2, h * 0.0025, 0.98, 0.78, 0.16, a)
	ui.draw_text_px(w / 2 + 1, y + size * 0.27 + 1, Talk.caps(t.who), size * 0.82, 0, 0, 0, a, 2, 1)
	ui.draw_text_px(w / 2, y + size * 0.27, Talk.caps(t.who), size * 0.82, 0.98, 0.78, 0.16, a, 2, 1)
	for i, l in rows do
		local ly = y + size * (0.25 + i * 1.28)
		ui.draw_text_px(w / 2 + 1.5, ly + 1.5, l, size, 0, 0, 0, a, 2, 1)
		ui.draw_text_px(w / 2, ly, l, size, t.tint[1], t.tint[2], t.tint[3], a, 2, 1)
	end
end)

Talk.hud(function()
	local m = Money.flash
	if m == nil or clock > m.till then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local a = math.clamp(m.till - clock, 0, 1)
	local green = string.sub(m.text, 1, 1) == "+"
	ui.draw_text_px(w * 0.97 + 2, h * 0.12 + 2, m.text, h * 0.045, 0, 0, 0, a, 2, 2)
	ui.draw_text_px(w * 0.97, h * 0.12, m.text, h * 0.045, if green then 0.45 else 0.9, if green then 0.85 else 0.35, if green then 0.45 else 0.3, a, 2, 2)
	ui.draw_text_px(w * 0.97 + 1, h * 0.17 + 1, m.sub, h * 0.022, 0, 0, 0, a, 2, 2)
	ui.draw_text_px(w * 0.97, h * 0.17, m.sub, h * 0.022, 1, 1, 1, a, 2, 2)
end)

Talk.hud(function()
	local c = Expo.card
	if c == nil then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local s = h * 0.021
	local wide, tall = h * 0.42, s * (5.6 + #c.stats * 2)
	local x, y = w * 0.97 - wide, (h - tall) / 2
	ui.draw_rect(x, y, wide, tall, 0.03, 0.03, 0.04, 0.85, h * 0.008)
	ui.draw_rect(x, y, wide, h * 0.004, 0.95, 0.72, 0.13, 1)
	ui.draw_text_px(x + s, y + s * 0.8, c.name, s * 1.25, 1, 1, 1, 1, 2, 0)
	local cr, cg, cb = 0.95, 0.72, 0.13
	if c.mine then
		cr, cg, cb = 0.45, 0.82, 0.45
	elseif c.locked then
		cr, cg, cb = 0.72, 0.72, 0.74
	end
	ui.draw_text_px(x + s, y + s * 2.4, c.state, s * 0.85, cr, cg, cb, 1, 2, 0)
	ui.draw_text_px(x + wide - s, y + s * 2.3, c.price, s * 1.1, 1, 1, 1, 1, 2, 2)
	for i, st in c.stats do
		local top = y + s * (2.4 + i * 2)
		ui.draw_text_px(x + s, top, st.name, s * 0.85, 0.85, 0.84, 0.8, 1, 1, 0)
		ui.draw_text_px(x + wide - s, top, st.text, s * 0.85, 1, 1, 1, 1, 1, 2)
		ui.draw_rect(x + s, top + s * 1.15, wide - s * 2, s * 0.32, 0.2, 0.2, 0.22, 1, s * 0.16)
		ui.draw_rect(x + s, top + s * 1.15, math.max(s * 0.32, (wide - s * 2) * math.clamp(st.part, 0, 1)), s * 0.32, 0.95, 0.72, 0.13, 1, s * 0.16)
	end
	ui.draw_text_px(x + s, y + tall - s * 1.4, if c.mine then "F : la prendre" elseif c.locked then "Encore un peu de réputation" else "F : l'acheter", s * 0.8, 0.7, 0.68, 0.62, 1, 1, 0)
end)

function Expo.try(): boolean
	local slot = Expo.near
	if slot == nil or slot.entity == nil or clock < (Expo.quiet or 0) then
		return false
	end
	local b = Bikes.info(slot.model)
	local mine = Bikes.owned[slot.model] ~= nil
	if not mine and not Bikes.pay(b) then
		return true
	end
	local entity = slot.entity :: string
	slot.entity = nil
	slot.again = clock + 45
	Expo.near = nil
	local old = Bikes.entity
	if old ~= nil and old ~= entity then
		local home_slot = Expo.from
		if home_slot ~= nil and home_slot.entity == nil and alive(old) and dist_to(old, home_slot.x, home_slot.y) < 40 then
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", old, home_slot.x, home_slot.y, (home_slot.z or 0) + 0.4, false, false, false, 0)
			pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", old, home_slot.h or 0)
			pcall(call, "VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", old, true, 0, true)
			home_slot.entity = old
		else
			Make.let_go(old)
		end
	end
	Expo.from, Expo.quiet = slot, clock + 9
	Bikes.entity = entity
	Bikes.current = slot.model
	Bikes.save()
	pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, false)
	Gang.shop.dress(entity, slot.model)
	pcall(call, "TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", player(), entity, 9000, -1, 1, 1)
	say_now(if mine then b.name .. " : elle t'attendait." else "Mécano : Elle est à toi. Prends-en soin.", 4)
	return true
end

function Expo.tick(dt: number)
	Expo.tick_marks()
	Expo.read_card()
	Expo.wait += dt
	if Expo.wait < 0.25 then
		return
	end
	Expo.wait = 0
	if rank == "none" then
		if Expo.place ~= nil then
			Expo.close()
		end
		return
	end
	if Expo.place ~= nil and not near(Expo.place, 130) then
		Expo.close()
	end
	if Expo.place == nil then
		if clock < fight_until or not Expo.world_ready(0.25) then
			return
		end
		for _, key in EXPO_PLACES do
			if near(key, 90) and not Expo.given_up[key] then
				local row = Expo.rows[key]
				if row ~= nil and not row.fixed and not Expo.checked[key] and Expo.ready_for > 3 then
					Expo.checked[key] = true
					if Expo.walls(row) then
						vise.log("[FC] expo : la rangée touche un mur, je cherche mieux")
						Expo.avoid = { x = row.x, y = row.y }
						Expo.rows[key] = nil
						row = nil
					end
				elseif row ~= nil and not Expo.checked[key] and not row.fixed then
					return
				end
				if row == nil and Expo.ready_for < 7 then
					return
				end
				if row == nil then
					row = Expo.search(key)
					if row ~= nil then
						Expo.rows[key] = row
						Expo.save()
					end
				end
				if row ~= nil then
					Expo.scan = 0
					Expo.open(key, row)
				elseif Expo.given_up[key] then
					Expo.scan = 0
					say("Pas de place pour les motos ici. Menu Motos : « Garer l'expo ici ».", 5)
				end
				return
			end
		end
		Expo.scan = 0
		return
	end
	local row = Expo.rows[Expo.place]
	if Expo.recheck > 0 then
		Expo.recheck -= 0.25
		if Expo.recheck <= 0 then
			for _, slot in Expo.slots do
				if slot.entity ~= nil and Expo.car_on({ { x = slot.x, y = slot.y } }) ~= nil then
					vise.log("[FC] expo : une place prise par un véhicule du jeu, j'enlève seulement ma moto")
					Make.delete(slot.entity)
					slot.entity = nil
					slot.again = clock + 60
				end
			end
			Expo.count("après")
		end
	end
	local _, px, py = WorldNav.player_coords()
	local best, best_d = nil :: Slot?, 2.4
	local filling = false
	for _, slot in Expo.slots do
		filling = filling or slot.busy
		if slot.entity ~= nil then
			local d = WorldNav.dist2d(px, py, slot.x, slot.y)
			if d < best_d then
				best, best_d = slot, d
			end
		end
	end
	if not filling and row ~= nil then
		for _, slot in Expo.slots do
			local free = WorldNav.dist2d(px, py, slot.x, slot.y) > 5
				and (Bikes.entity == nil or dist_to(Bikes.entity, slot.x, slot.y) > 4)
			if slot.entity == nil and not slot.busy and clock > slot.again and free then
				if Expo.car_on({ { x = slot.x, y = slot.y } }) ~= nil then
					slot.again = clock + 30
				else
					Expo.fill(slot, row)
				end
				break
			end
		end
	end
	if best ~= Expo.near then
		Expo.near = best
	end
end

abort_run = function()
	local r = Runs.now
	if r ~= nil then
		Runs.now = nil
		Runs.release(r)
		if not Runs.closing then
			vise.storage.set("resume", nil)
		end
	end
end

function Runs.next_story()
	if Gang.raid ~= nil and Gang.raid.now ~= nil then
		say_now("Sergent d'armes : Pas maintenant ! On nous attaque !", 3)
		return
	end
	if step ~= "idle" then
		say_now("Tu as déjà un objectif en cours.")
	elseif rank == "none" then
		say_now("Il faut d'abord être prospect.")
	else
		local m = Runs.draw_story()
		local r = Runs.assemble(m, math.random(1, 90000))
		Runs.last = m.id
		Runs.start(r, "Mission : " .. r.title .. ".")
	end
end

Chat = { talk = function(_ped: string) end, happened = function(_what: string) end, menu = function(_ped: string, _back: () -> ()) end }

function Chat.try(): boolean
	if rank == "none" then
		return false
	end
	local _, px, py = WorldNav.player_coords()
	local best, near_d = nil :: string?, 3.5
	for ped in allies do
		local d = dist_to(ped, px, py)
		if d < near_d and alive(ped) then
			best, near_d = ped, d
		end
	end
	if best == nil then
		return false
	end
	Chat.talk(best :: string)
	return true
end

type Target = { key: string, text: string, entity: string?, x: number, y: number, z: number, run: () -> () }

local Post = {
	place = nil :: string?, entity = nil :: string?, x = 0.0, y = 0.0, z = 0.0,
	spots = {} :: { [string]: { x: number, y: number, z: number } },
	wait = 0.0, scan = 0, models = { "prop_am_flagpole_race_tri_3m_01a", "mint_sign_low_notice_01a" }, told = false,
}
do
	local saved = vise.storage.get("posts2") :: any
	if type(saved) == "table" then
		for key, p in saved do
			if type(p) == "table" and type(p.x) == "number" and type(p.y) == "number" and type(p.z) == "number" then
				Post.spots[tostring(key)] = { x = p.x, y = p.y, z = p.z }
			end
		end
	end
end

function Post.close()
	Make.cancel("post")
	if Post.entity ~= nil then
		Make.delete(Post.entity)
		Post.entity = nil
	end
	Post.place = nil
	Post.scan = 0
end

function Post.open(key: string, p: { x: number, y: number, z: number })
	Post.close()
	Post.place, Post.x, Post.y, Post.z = key, p.x, p.y, p.z
	local function try(i: number)
		local model = Post.models[i]
		if model == nil then
			vise.log("[FC] poteau : aucun objet, il reste le patch et l'invite")
			return
		end
		Make.add("post", "object", model, p.x, p.y, p.z, 0, function(entity: string?)
			if entity == nil then
				try(i + 1)
				return
			end
			Post.entity = entity
			pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", entity, false)
			pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", entity, true)
		end)
	end
	try(1)
	vise.log(string.format("[FC] poteau du club : %s (%.1f, %.1f)", SPOTS[key].name, p.x, p.y))
	if not Post.told and rank ~= "none" then
		Post.told = true
		say("Le poteau du club est là : touche F dessus pour tout gérer.", 5)
	end
end

function Post.search(key: string): { x: number, y: number, z: number }?
	local s = SPOTS[key]
	local ok_p, _, _, foot = WorldNav.player_coords()
	if not ok_p then
		return nil
	end
	foot -= 1
	for _ = 1, 6 do
		local n = Post.scan
		Post.scan += 1
		if n >= 16 * 8 then
			Post.scan = 0
			return nil
		end
		local radius = 7 + n // 16 * 2
		local a = (n % 16) / 16 * 2 * math.pi
		local x, y = s.x + math.cos(a) * radius, s.y + math.sin(a) * radius
		local z, exact = WorldNav.resolve_ground_z(x, y, foot, foot, {
			request_collision = false, probe_offsets = { 3 }, fallback_heights = {}, use_approx_fallback = false,
		})
		local top, open = WorldNav.resolve_ground_z(x, y, z, z, {
			request_collision = false, probe_offsets = { 30 }, fallback_heights = {}, use_approx_fallback = false,
		})
		local good = exact and open and math.abs(z - foot) < 3 and math.abs(top - z) < 0.6
		if good then
			local ok_r, road = pcall(call, "PATH::IS_POINT_ON_ROAD", "v3->b", x, y, z)
			good = not (ok_r and road)
		end
		for _, slot in Expo.slots do
			good = good and WorldNav.dist2d(x, y, slot.x, slot.y) > 3.5
		end
		if good and Expo.car_on({ { x = x, y = y } }) == nil then
			return { x = x, y = y, z = z }
		end
	end
	return nil
end

function Post.home(key: string): { x: number, y: number, z: number }?
	local row = Expo.rows[key]
	if Post.spots[key] ~= nil or row == nil then
		return Post.spots[key]
	end
	local x, y = row.x + math.sin(row.h) * 3.6, row.y - math.cos(row.h) * 3.6
	if near(key, 90) then
		return { x = x, y = y, z = WorldNav.resolve_ground_z(x, y, row.z, row.z, {
			request_collision = false, probe_offsets = { 1.5 }, fallback_heights = {}, use_approx_fallback = false,
		}) }
	end
	return { x = x, y = y, z = row.z }
end

function Post.put_here()
	local ok, x, y, z = WorldNav.player_coords()
	if not ok or Post.place == nil then
		say_now("Il faut être dans un QG du club.", 3)
		return
	end
	local key = Post.place :: string
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	local px, py = WorldNav.offset_from_heading(x, y, z, if ok_h and type(h) == "number" then h else 0, 1.5, 0, 0)
	Post.spots[key] = { x = px, y = py, z = WorldNav.resolve_ground_z(px, py, z, z - 1) }
	vise.storage.set("posts2", Post.spots)
	Post.open(key, Post.spots[key])
	say_now("Le poteau du club est ici maintenant.", 3)
end

function Post.tick(dt: number)
	Post.wait += dt
	if Post.wait < 0.3 then
		return
	end
	Post.wait = 0
	if Post.place ~= nil then
		if not near(Post.place, 130) then
			Post.close()
		end
		return
	end
	if clock < fight_until or Expo.ready_for <= 2 and not Expo.world_ready(0.3) then
		return
	end
	for _, key in EXPO_PLACES do
		if near(key, 60) and (rank == "none" or Expo.place == key or Expo.given_up[key]) then
			local p = Post.home(key) or Post.search(key)
			if p ~= nil then
				Post.open(key, p)
			end
			return
		end
	end
end

Expo.post_mark = function(): any
	local ok, px, py = WorldNav.player_coords()
	if not ok or Post.place == nil or clock < fight_until or ListMenu.is_open() then
		return nil
	end
	local d = WorldNav.dist2d(px, py, Post.x, Post.y)
	if d > 40 then
		return nil
	end
	local bx, by = buffer.create(8), buffer.create(8)
	local ok_s, on = pcall(call, "GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", Post.x, Post.y, Post.z + 2.1, bx, by)
	if not ok_s or not on then
		return nil
	end
	return {
		x = buffer.readf32(bx, 0), y = buffer.readf32(by, 0), size = math.clamp(0.7 / math.max(d, 3), 0.035, 0.15),
		a = math.clamp((40 - d) / 10, 0, 1), pic = "club", text = "POTEAU DU CLUB",
	}
end

Runs.busy = function(x: number, y: number): boolean
	for _, slot in Expo.slots do
		if WorldNav.dist2d(x, y, slot.x, slot.y) < 2.5 then
			return true
		end
	end
	return Post.place ~= nil and WorldNav.dist2d(x, y, Post.x, Post.y) < 2.5
end
Runs.taken = function(x: number, y: number): string?
	return Expo.car_on({ { x = x, y = y } }, 0.8)
end
Runs.cars_near = function(x: number, y: number): boolean
	for _, slot in Expo.slots do
		if WorldNav.dist2d(x, y, slot.x, slot.y) < 5 then
			return true
		end
	end
	return Expo.car_on({ { x = x, y = y } }, 3) ~= nil
end

local Ui = {
	id = nil :: number?, target = nil :: Target?, wait = 0.0, pause = 0.0, logged = false,
	rows = {} :: { { text: string, run: () -> () } }, brother = nil :: string?,
	places = function() end, quick = function() end, post = function() end, root = nil :: (() -> ())?, is_root = true,
}

function Ui.clear()
	if Ui.id ~= nil then
		Prompt.remove(Ui.id)
	end
	Ui.id = nil
	Ui.target = nil
end

function Ui.list(rows: { any }, title: string?, root: (() -> ())?, hot: boolean?, fight: boolean?)
	local words, notes, tags = {}, {} :: { [number]: string }, {} :: { [number]: string }
	for i, r in rows do
		table.insert(words, r.text)
		notes[i], tags[i] = r.note, r.tag
	end
	local ok, why = (ListMenu.open :: any)(words, title, { head = if rank ~= "none" then Ui.head() else nil, notes = notes, tags = tags, hot = hot, fight = fight })
	if ok then
		Ui.fight = fight == true
		Ui.shown = clock
		Ui.rows = rows
		Ui.is_root = root ~= nil
		if root ~= nil then
			Ui.root = root
		end
		Ui.clear()
	else
		vise.log("[FC] menu refusé : " .. tostring(why))
	end
end

function Ui.brother_menu(ped: string)
	if not alive(ped) then
		return
	end
	local rows = {}
	local function add(text: string, run: () -> ())
		table.insert(rows, { text = text, run = run })
	end
	add("Discuter", function()
		Chat.menu(ped, function()
			Ui.brother_menu(ped)
		end)
	end)
	if Gang.place() ~= nil then
		add("J'ai besoin de came", function()
			Deals.page()
		end)
	end
	if Crew.has(ped) then
		add("Reprends ta route", function()
			Crew.dismiss_one(ped)
		end)
		if #Crew.mates > 1 then
			add("Libérer tout le monde", Crew.dismiss)
		end
	else
		add("Roule avec moi", function()
			Crew.invite(ped)
		end)
	end
	local place = Gang.place()
	if step == "idle" then
		if place ~= nil then
			add("T'as du boulot ?", Runs.next_story)
		end
	end
	if place ~= nil then
		for _, b in Biz.list do
			if b.place == place and Biz.open(b) then
				add(b.name .. " : les comptes", function()
					Biz.one(b)
				end)
			end
		end
	end
	add("Prendre le même gilet", function()
		local v = Colors.read(ped)
		if v == nil or Colors.top(v.items) == "" then
			say_now("Il ne porte pas de gilet à ta taille.", 3)
			return
		end
		Colors.keep(v)
		wear_vest()
	end)
	Ui.list(rows, Talk.caps((Chat.who(ped))), function()
		Ui.brother_menu(ped)
	end)
end

function Ui.clothes()
	local rows = {}
	local due = Colors.due()
	if due ~= nil and step == "idle" then
		table.insert(rows, { text = "NOUVELLE TENUE : " .. string.upper(string.gsub(due, "é", "É")), run = function()
			if Gang.promotion ~= nil then
				Gang.promotion()
			end
		end })
	end
	for i, r in RANKS do
		local v = Colors.all[Colors.slot(r.name)]
		if v ~= nil and i <= Colors.level() then
			table.insert(rows, { text = "Gilet : " .. r.name, run = function()
				vest = v
				vise.storage.set("vest", v)
				if not wear_vest() then
					say_now("Attends une seconde et réessaie.", 3)
				end
			end })
		end
	end
	if #rows == 0 or vest == nil then
		table.insert(rows, { text = "Prendre le gilet du biker à côté", run = function()
			if take_vest() then
				wear_vest()
			end
		end })
	end
	table.insert(rows, { text = "Mes vêtements", run = function()
		if not own_clothes() then
			say_now("Pas de copie de tes vêtements : passe par une armoire.", 4)
		end
	end })
	Ui.list(rows, "MA TENUE")
end

Ui.save = { left = 0.0, seen = false }
function Ui.save.run()
	local ok_w, wanted = pcall(call, "PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player())
	if step ~= "idle" or clock < fight_until or not alive(player()) or (ok_w and type(wanted) == "number" and wanted > 0) then
		say_now("Pas pendant une mission, une bagarre ou une poursuite.", 4)
		return
	end
	local ok, asked = pcall(call, "MISC::_REQUEST_SCRIPT_SAVE", "->b")
	vise.log("[FC] sauvegarde demandée au jeu : " .. tostring(ok) .. " / " .. tostring(asked))
	if not ok or asked == false then
		say_now("Le jeu refuse de sauvegarder ici.", 4)
		return
	end
	Ui.save.left, Ui.save.seen = 8, false
end

function Ui.save.tick(dt: number)
	if Ui.save.left <= 0 then
		return
	end
	Ui.save.left -= dt
	local ok, busy = pcall(call, "MISC::_IS_SAVE_IN_PROGRESS", "->b")
	if ok and busy == true then
		Ui.save.seen = true
	elseif Ui.save.seen then
		Ui.save.left = 0
		vise.log("[FC] sauvegarde faite")
		say_now("Partie sauvegardée (emplacement automatique).", 4)
		return
	end
	if Ui.save.left <= 0 then
		vise.log("[FC] sauvegarde : aucune écriture vue")
		say_now("Demande envoyée, mais je n'ai pas vu le jeu écrire. Vérifie l'heure de la sauvegarde automatique.", 6)
	end
end

function Ui.status()
	say_now(string.format("%s. Réputation : %d. Missions réussies : %d.", rank_name(rep), rep, Runs.done), 4)
end

function Ui.calm()
	local ok, x, y = WorldNav.player_coords()
	if rank == "none" or not ok then
		say_now("Il faut être du club.", 3)
		return
	end
	local n = 0
	for ped, a in allies do
		if alive(ped) and dist_to(ped, x, y) < 40 then
			pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", ped, false, false)
			make_loyal(ped, a)
			n += 1
		end
	end
	say_now(string.format("%d frères calmés.", n), 3)
end

function Ui.leave()
	leave_home()
	set_link(old_link)
	forget_allies()
	rank, rep = "none", 0
	save()
	own_clothes()
	stop_current("Tu as quitté le Final Chapter.")
end

function Ui.toggle_gps()
	goal.route = not goal.route
	vise.storage.set("gps", goal.route)
	local p = goal.last
	if not goal.route then
		blips:stop_gps_route(3)
	elseif p ~= nil and blips:count() > 0 then
		blips:start_gps_route(3, p.x, p.y, p.z, { color = WorldNav.COLORS.YELLOW })
	end
end

function Ui.ask_leave()
	Ui.list({
		{ text = "Non, je reste", run = function() end },
		{ text = "Oui, je rends mon gilet (réputation à zéro)", run = Ui.leave },
	}, "QUITTER LE CLUB ?")
end

local Logo = {
	ready = false, wait = 0.0, tries = 0, check_at = 0.0, style = nil :: number?, blips = {} :: { [string]: number },
	at = {} :: { [string]: string }, asked = nil :: string?,
}

function Logo.spot(key: string): Spot
	local p = Post.home(key)
	if p ~= nil then
		return { name = SPOTS[key].name, x = p.x, y = p.y, z = p.z }
	end
	return SPOTS[key]
end

function Logo.build()
	Logo.ready = true
	local map = GameUI.map
	local row, why_row = map.row("final_chapter", { label = "Final Chapter", image = "fc/club.png" })
	local sprite, why = map.sprite("final_chapter_logo", {
		image = "fc/club.png", shape = "circle", fit = "cover", rim = 4, rim_color = 0xF2B720,
	})
	if sprite ~= nil then
		Logo.style, why = map.style("final_chapter_qg", { parent = 0xFA79D23F, sprite = sprite, size = 1.35, category = row })
	end
	if Logo.style == nil then
		vise.log("[FC] logo refusé (" .. tostring(why) .. "), icône du jeu à la place")
	else
		vise.log("[FC] logo du club prêt" .. (if row == nil then ", sans ligne dans la légende : " .. tostring(why_row) else ""))
	end
end

function Logo.tick(dt: number)
	Logo.wait += dt
	if Logo.wait < 0.5 then
		return
	end
	Logo.wait = 0
	if Expo.ready_for <= 2 and not Expo.world_ready(0.5) then
		return
	end
	if not Logo.ready then
		Logo.build()
	end
	if clock > Logo.check_at then
		Logo.check_at = clock + 10
		for key, id in Logo.blips do
			local ok, x, y = pcall(call, "MAP::GET_BLIP_COORDS", "i32->v3", id)
			if ok and x == 0 and y == 0 then
				GameUI.map.remove_blip(id)
				Logo.blips[key], Logo.at[key] = nil, nil
				vise.log("[FC] logo perdu par le jeu, je le repose : " .. SPOTS[key].name)
			end
		end
	end
	for _, key in EXPO_PLACES do
		local s = Logo.spot(key)
		local place = string.format("%.0f %.0f", s.x, s.y)
		if Logo.at[key] ~= place and Logo.tries < 12 then
			local old = Logo.blips[key]
			if old ~= nil then
				GameUI.map.remove_blip(old)
				Logo.blips[key] = nil
			end
			local id, why = GameUI.map.blip({ x = s.x, y = s.y, z = s.z }, if Logo.style ~= nil
				then { style = Logo.style, text = "Final Chapter : " .. s.name }
				else { style = 0x25ED0947, sprite = vise.joaat("blip_location_garage"), text = "Final Chapter : " .. s.name })
			if id ~= nil then
				Logo.blips[key] = id
				Logo.at[key] = place
				vise.log("[FC] logo sur la carte : " .. s.name)
			else
				Logo.tries += 1
				vise.log("[FC] logo pas posé : " .. tostring(why))
			end
		end
	end
	Logo.watch()
end

function Logo.watch()
	if (step ~= "idle" and step ~= "job") or warp ~= nil or ListMenu.is_open() or clock < fight_until then
		return
	end
	local ok_a, active = pcall(call, "MAP::IS_WAYPOINT_ACTIVE", "->b")
	if not ok_a or not active then
		Logo.asked = nil
		return
	end
	local ok, x, y = pcall(call, "MAP::_GET_WAYPOINT_COORDS", "->v3")
	if not ok or type(x) ~= "number" or type(y) ~= "number" then
		return
	end
	local best, best_d = nil :: string?, 60
	for _, key in EXPO_PLACES do
		local s = Logo.spot(key)
		local d = WorldNav.dist2d(x, y, s.x, s.y)
		if d < best_d then
			best, best_d = key, d
		end
	end
	local mark = string.format("%.0f %.0f", x, y)
	if best == nil or Logo.asked == mark then
		return
	end
	Logo.asked = mark
	if near(best, 80) then
		return
	end
	local key = best :: string
	Ui.list({
		{ text = "Téléportation : " .. SPOTS[key].name, run = function()
			Logo.warp(key)
		end },
		{ text = "Non, j'y vais par la route", run = function() end },
	}, "TÉLÉPORTATION", function() end)
end

function Logo.warp(key: string)
	start_warp(SPOTS[key], false, true)
end

function Ui.places()
	local rows = {}
	for _, key in EXPO_PLACES do
		table.insert(rows, { text = SPOTS[key].name, run = function()
			Logo.warp(key)
		end })
	end
	Ui.list(rows, "TÉLÉPORTATION")
end

local Bar = {
	girl = nil :: string?, own = nil :: string?, spot = nil :: { x: number, y: number, z: number, h: number, pose: number }?,
	wait = 0.0, empty = 0.0, making = false, place = nil :: string?, spots = {} :: { [string]: any }, WIPES = {} :: { [number]: boolean }, noted = {} :: { [string]: boolean },
	order = nil :: any, glass = nil :: { entity: string?, x: number, y: number, z: number, drink: any }?, drinking = nil :: { left: number }?,
	cards = {
		{ name = "une Dreich bien fraîche", label = "BIÈRE DREICH", price = 5, model = "prop_am_drinkable_dreich_bottle_01a_open", life = 40, drunk = 0.08 },
		{ name = "une Patriot", label = "BIÈRE PATRIOT", price = 5, model = "prop_am_drinkable_patri_bottle_01a_open", life = 40, drunk = 0.08 },
		{ name = "une Barracho", label = "BIÈRE BARRACHO", price = 6, model = "prop_am_drinkable_barrac_bottle_01a_open", life = 40, drunk = 0.09 },
		{ name = "une pinte", label = "PINTE", price = 7, model = "prop_am_drinkable_pint_steamboat_01a", life = 50, drunk = 0.12 },
		{ name = "un whisky", label = "WHISKY", price = 10, model = "prop_am_drinkable_whiskey_glass_high_01a", life = 60, drunk = 0.18 },
		{ name = "un shot de tequila", label = "SHOT DE TEQUILA", price = 8, model = "prop_am_drink_shot_tequila_01a", life = 40, drunk = 0.2 },
		{ name = "un shot de vodka", label = "SHOT DE VODKA", price = 8, model = "prop_am_drinkable_glass_shot_01a", life = 40, drunk = 0.2 },
		{ name = "un mojito", label = "MOJITO", price = 12, model = "prop_am_drinkable_cocktail_mojito_01a", life = 60, drunk = 0.15 },
		{ name = "la bouteille de Macbeth", label = "LA BOUTEILLE DE WHISKY", price = 80, model = "prop_am_drinkable_macbeth_bottle_01a", life = 150, drunk = 0.5 },
	},
	hello = {
		{ "Serveuse : Alors, on a soif ?", "Toi : Toujours." },
		{ "Serveuse : Les gars parlent de toi. En bien, pour l'instant.", "Toi : Qu'ils continuent." },
		{ "Serveuse : Tu casses un verre, tu nettoies la salle.", "Toi : Compris, chef." },
		{ "Serveuse : Le président boit gratis. Toi, pas encore.", "Toi : Ça viendra." },
		{ "Serveuse : Hier, j'ai sorti trois types. À moi toute seule.", "Toi : Ils avaient fait quoi ?", "Serveuse : Demandé de l'eau." },
		{ "Serveuse : La table du fond, on ne s'y assoit pas.", "Toi : Pourquoi ?", "Serveuse : Celui qui l'aimait bien n'est pas revenu. On la lui garde." },
		{ "Serveuse : Tu paies tes verres, toi. C'est rare. Tu vas te faire mal voir.", "Toi : Je me rattraperai." },
		{ "Serveuse : Si un gars en costume me demande ton nom, je réponds quoi ?", "Toi : Que je suis mort.", "Serveuse : Lequel de tes noms ?" },
	},
	news = {
		{ "Serveuse : Le M7 cherche un fournisseur. Je dis ça, je dis rien.", "Toi : T'as rien dit." },
		{ "Serveuse : Deux gars des stups ont mangé ici à midi. Mal habillés. Bons pourboires.", "Toi : Ils ont vu quelque chose ?", "Serveuse : L'addition." },
		{ "Serveuse : Les Guardia paient mieux que les autres. Mais ils sourient trop.", "Toi : Je me méfierai du sourire." },
		{ "Serveuse : Sur la côte, les Kingfishers achètent tout ce qui se fume.", "Toi : Je passerai par la côte." },
		{ "Serveuse : L'adjoint Cole a perdu au poker. Il va avoir besoin d'argent.", "Toi : Je sais où le trouver." },
		{ "Serveuse : Y a un barrage sur la grande route, le vendredi. Prends par les marais.", "Toi : Et les alligators ?", "Serveuse : Eux, ils fouillent pas les sacs." },
	},
	served = { "Serveuse : Voilà. Et tu le reposes pas sur le bois.", "Serveuse : Santé. À ceux qui sont plus là.", "Serveuse : Bois doucement. Ou pas. Je m'en fous.", "Serveuse : Tiens. Celui-là, il est bien servi." },
	news_at = 0,
	at = 0,
	party = {
		on = false, men = {} :: { any }, props = {} :: { string }, left = 0.0, wait = 0.0, turn = 0, pending = 0,
		start = function() end, stop = function() end, laugh = {} :: { number }, tries = 0,
	},
}
do
	Bar.spots = { garage = { x = -2786.96, y = 4060.36, z = 23.66, h = 3.38, pose = 0x65DD0BBC } }
	local kept = vise.storage.get("bars") :: any
	if type(kept) ~= "table" then
		kept = { depot = vise.storage.get("irons_bar") }
	end
	for key, k in kept do
		if type(k) == "table" and type(k.x) == "number" and type(k.y) == "number" and type(k.z) == "number" and type(k.h) == "number" then
			Bar.spots[tostring(key)] = { x = k.x, y = k.y, z = k.z, h = k.h, pose = if type(k.pose) == "number" then k.pose else Runs.ANIMS.comptoir }
		end
	end
end
Bar.more = {} :: { [string]: { any } }
do
	local kept = vise.storage.get("bars2") :: any
	if type(kept) == "table" then
		for key, list in kept do
			Bar.more[tostring(key)] = {}
			for _, k in if type(list) == "table" then list else {} do
				if type(k) == "table" and type(k.x) == "number" and type(k.y) == "number" and type(k.z) == "number" and type(k.h) == "number" then
					table.insert(Bar.more[tostring(key)], { x = k.x, y = k.y, z = k.z, h = k.h, pose = Runs.ANIMS.comptoir })
				end
			end
		end
	end
end

function Bar.nearest(place: string, px: number, py: number): (any, number)
	local best, best_d = nil :: any, math.huge
	local function try(s: any)
		local d = WorldNav.dist2d(px, py, s.x, s.y)
		if d < best_d then
			best, best_d = s, d
		end
	end
	if Bar.spots[place] ~= nil then
		try(Bar.spots[place])
	end
	for _, s in Bar.more[place] or {} do
		try(s)
	end
	return best, best_d
end

function Bar.learn(place: string, s: any)
	if Bar.spots[place] == nil then
		Bar.spots[place] = s
		vise.storage.set("bars", Bar.spots)
	else
		Bar.more[place] = Bar.more[place] or {}
		table.insert(Bar.more[place], s)
		vise.storage.set("bars2", Bar.more)
	end
	vise.log(string.format("[FC] comptoir repéré (%s) : %.2f, %.2f, %.2f", place, s.x, s.y, s.z))
end

function Bar.here()
	local place = Gang.place()
	local ok, x, y, z = WorldNav.player_coords()
	local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player())
	if place == nil or not ok or not ok_h then
		say_now("Il faut être dans un QG, face au comptoir.", 3)
		return
	end
	local _, d = Bar.nearest(place, x, y)
	if d < 3.5 then
		for i, s in Bar.more[place] or {} do
			if WorldNav.dist2d(x, y, s.x, s.y) < 3.5 then
				table.remove(Bar.more[place], i)
				vise.storage.set("bars2", Bar.more)
				Bar.close()
				Bar.place = nil
				say_now("Ce bar-là est fermé.", 3)
				return
			end
		end
		say_now("Il y a déjà quelqu'un qui sert ici.", 3)
		return
	end
	Bar.learn(place, { x = x - math.sin(h) * 1.35, y = y + math.cos(h) * 1.35, z = z, h = WorldNav.normalize_heading(h + math.pi), pose = Runs.ANIMS.comptoir })
	Bar.close()
	Bar.spot, Bar.empty = (Bar.nearest(place, x, y)), 5
	say_now("Quelqu'un arrive derrière le comptoir.", 3)
end

Bar.WIPES = { [0xBAE80858] = true, [0x65DD0BBC] = true }

function Bar.woman(ped: string): boolean
	local ok, man = pcall(call, "PED::IS_PED_MALE", "h->b", ped)
	return ok and man == false
end

function Bar.doing(ped: string): number
	local ok, point = pcall(call, "TASK::_GET_SCENARIO_POINT_PED_IS_USING", "h,b->h", ped, false)
	if not ok or type(point) ~= "string" or point == NO_ONE then
		return 0
	end
	local ok_e, there = pcall(call, "TASK::DOES_SCENARIO_POINT_EXIST", "h->b", point)
	if not ok_e or there ~= true then
		return 0
	end
	local ok_k, kind = pcall(call, "TASK::_GET_SCENARIO_TYPE_OF_POINT", "h->u32", point)
	return if ok_k and type(kind) == "number" then kind else 0
end

function Bar.wipe(ped: string)
	local s = Bar.spot
	if s ~= nil then
		pcall(call, "TASK::TASK_START_SCENARIO_AT_POSITION", "h,u32,v3,f32,i32,b,b,i32,f32,b->", ped, s.pose, s.x, s.y, s.z - 1, s.h, -1, true, false, 0, 0, false)
	end
end

function Bar.close()
	Bar.party.stop()
	Make.cancel("bar")
	if Bar.own ~= nil then
		Make.delete(Bar.own)
	end
	if Bar.glass ~= nil and Bar.glass.entity ~= nil then
		Make.delete(Bar.glass.entity)
	end
	if Bar.order ~= nil and Bar.order.held ~= nil then
		Make.delete(Bar.order.held)
	end
	if Bar.drinking ~= nil then
		Runs.unpose(player())
	end
	Bar.girl, Bar.own, Bar.order, Bar.glass, Bar.drinking, Bar.making, Bar.empty = nil, nil, nil, nil, nil, false, 0
end

function Bar.top(x: number, y: number, z: number): number?
	for _, way in { { 1, 7 }, { 17, 4 }, { 511, 7 } } do
		local ok, id = pcall(call, "SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x, y, z + 0.5, x, y, z - 0.6, way[1], player(), way[2])
		if ok and type(id) == "number" and id ~= 0 then
			local hit, at, normal, what = buffer.create(16), buffer.create(16), buffer.create(16), buffer.create(16)
			local ok_r, state = pcall(call, "SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, at, normal, what, false)
			if ok_r and state == 2 and buffer.readi32(hit, 0) ~= 0 then
				return buffer.readf32(at, 8)
			end
		end
	end
	return nil
end

function Bar.behind(ped: string, px: number, py: number, pz: number): boolean
	local ok, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if not ok or type(x) ~= "number" or math.abs(z - pz) > 0.6 then
		return false
	end
	local d = WorldNav.dist2d(x, y, px, py)
	if d < 1 or d > 4.2 or Crew.vehicle_of(ped) ~= nil or Gang.rest.SITS[Bar.doing(ped)] then
		return false
	end
	local a = WorldNav.heading_between(px, py, x, y) + math.pi / 2
	local reach = d - 0.25
	local low = Wash.wall(px, py, pz - 0.2, a, reach) ~= nil or Wash.wall(px, py, pz - 0.5, a, reach) ~= nil or Gang.touches(px, py, pz - 0.2, a, reach)
	local high = Wash.wall(px, py, pz + 0.45, a, reach) ~= nil
	if not Bar.noted["b" .. ped] then
		Bar.noted["b" .. ped] = true
		vise.log(string.format("[FC] au comptoir ? %.1f m, obstacle bas %s, mur %s, pose 0x%08X", d, tostring(low), tostring(high), Bar.doing(ped)))
	end
	return low and not high
end

function Bar.line(text: string): string
	local girl = Bar.girl
	if girl ~= nil and not Bar.woman(girl) then
		text = string.gsub(text, "Serveuse", "Barman")
		text = string.gsub(text, "toute seule", "tout seul")
	end
	return text
end

function Bar.chat(list: { { string } }, field: string)
	if talking() then
		return
	end
	local at = (Bar :: any)[field] % #list + 1
	;(Bar :: any)[field] = at
	for _, l in list[at] do
		say(Bar.line(l), math.clamp(#l * 0.055 + 1.2, 2.4, 5))
	end
end

function Bar.serve(card: any)
	local girl = Bar.girl
	if girl == nil or not alive(girl) or Bar.order ~= nil then
		say_now(Bar.line("Serveuse : J'arrive, j'arrive..."), 3)
		return
	end
	if Bar.glass ~= nil then
		if Bar.glass.entity ~= nil then
			Make.delete(Bar.glass.entity)
		end
		Bar.glass = nil
	end
	if not Money.take(card.price) then
		say_now(Bar.line("Serveuse : Pas d'argent, pas de verre."), 3)
		return
	end
	say_now(Bar.line("Serveuse : Et " .. card.name .. ", c'est parti."), 2.4)
	local o = { card = card, t = 0, phase = 0, held = nil :: string? }
	Bar.order = o
	local ok, x, y, z = WorldNav.player_coords()
	Make.add("bar", "object", card.model, if ok then x else 0, if ok then y else 0, if ok then z - 6 else 0, 0, function(e: string?)
		if e == nil then
			vise.log("[FC] verre : objet refusé " .. card.model)
			return
		end
		if Bar.order ~= o then
			Make.delete(e)
			return
		end
		o.held = e
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
		pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, false)
	end)
end

function Bar.round_()
	if Bar.party.on or step == "chapel" then
		say_now(if Bar.party.on then "La fête bat déjà son plein." else "Pas pendant la réunion.", 3)
		return
	end
	if not Money.take(60) then
		say_now(Bar.line("Serveuse : T'as pas de quoi payer une tournée."), 3)
		return
	end
	say(Bar.line("Serveuse : Tournée générale ! C'est lui qui régale !"), 4)
	Biz.cheer(Bar.place, 4)
	Bar.party.start()
end

function Bar.menu()
	local girl = Bar.girl
	if girl == nil then
		return
	end
	local rows = {}
	for _, card in Bar.cards do
		table.insert(rows, { text = card.label, tag = card.price .. " $", run = function()
			Bar.serve(card)
		end })
	end
	table.insert(rows, { text = "TOURNÉE GÉNÉRALE", tag = "60 $", run = Bar.round_, note = "Toute la salle boit. Les gars s'en souviennent, et le bar se remplit." })
	table.insert(rows, { text = "Discuter", run = function()
		Bar.chat(Bar.hello, "at")
	end, note = "Derrière un comptoir, on voit tout." })
	table.insert(rows, { text = "Des rumeurs ?", run = function()
		Bar.chat(Bar.news, "news_at")
	end, note = "Qui achète, qui surveille, qui ment." })
	Ui.list(rows, if Bar.woman(girl) then "SERVEUSE" else "BARMAN", Bar.menu)
end

function Bar.drink()
	local g = Bar.glass
	if g == nil then
		return
	end
	Bar.glass = nil
	if g.entity ~= nil then
		Make.delete(g.entity)
	end
	Runs.pose(player(), Runs.ANIMS.boire)
	Bar.drinking = { left = 9 }
	pcall(call, "PED::_ADD_PED_DRUNKNESS", "h,f32,f32->", player(), g.drink.drunk, 6)
	local ok, life = pcall(call, "ENTITY::GET_ENTITY_HEALTH", "h->i32", player())
	local ok_m, most = pcall(call, "ENTITY::GET_ENTITY_MAX_HEALTH", "h,b->i32", player(), false)
	if ok and ok_m and type(life) == "number" and type(most) == "number" and life > 0 and life < most then
		pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", player(), math.min(most, life + g.drink.life), NO_ONE, false, false)
	end
end

function Bar.on_counter(gx: number, gy: number, floor: number, px: number, py: number): (number?, number, number)
	local bx, by, bz, best = nil :: number?, 0, 0, math.huge
	local mx, my = (gx + px) / 2, (gy + py) / 2
	local ux, uy = px - gx, py - gy
	local long = math.max(0.1, math.sqrt(ux * ux + uy * uy))
	ux, uy = ux / long, uy / long
	for _, i in { 0, 1, -1, 2, -2 } do
		if bx == nil then
			local qx, qy = mx - uy * i * 0.7, my + ux * i * 0.7
			local ok, e = pcall(call, "VISE::_POOL_FIND_NEAREST", "i32,f32,f32,f32,f32,h->h", 2, qx, qy, floor + 1, 0.6, Bar.order ~= nil and Bar.order.held or NO_ONE)
			if ok and type(e) == "string" and e ~= NO_ONE then
				local ok_a, held = pcall(call, "ENTITY::IS_ENTITY_ATTACHED", "h->b", e)
				local ok_c, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
				if ok_a and held == false and ok_c and type(x) == "number" and z > floor + 0.75 and z < floor + 1.25 then
					local far = (x - gx) * ux + (y - gy) * uy
					local d = WorldNav.dist2d(x, y, mx, my)
					if far > 0.3 and far < long - 0.15 and d < best then
						bx, by, bz, best = x, y, z, d
					end
				end
			end
		end
	end
	if bx == nil then
		return nil, 0, 0
	end
	local side = if (px - bx) * -uy + (py - by) * ux >= 0 then 0.17 else -0.17
	return bx - uy * side, by + ux * side, bz
end

function Bar.find_top(gx: number, gy: number, floor: number, px: number, py: number): (number?, number, number)
	local dx, dy = gx - px, gy - py
	local d = math.max(0.1, math.sqrt(dx * dx + dy * dy))
	dx, dy = dx / d, dy / d
	local first, last, height = nil :: number?, 0, 0
	local far = 0.3
	while far < math.min(d - 0.25, 2.4) do
		local z = Bar.top(px + dx * far, py + dy * far, floor + 1.2)
		if z ~= nil and z > floor + 0.8 and z < floor + 1.35 and (first == nil or math.abs(z - height) < 0.06) then
			first = first or far
			last, height = far, z
		elseif first ~= nil then
			break
		end
		far += 0.1
	end
	if first == nil then
		return nil, 0, 0
	end
	local at = math.min((first + last) / 2, first + 0.22)
	return px + dx * at, py + dy * at, height
end

function Bar.pour(card: any)
	local girl = Bar.girl :: string
	local ok, gx, gy, gz = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", girl, true)
	local ok_p, px, py, pz = WorldNav.player_coords()
	if not ok or not ok_p then
		return
	end
	local floor = pz - 1
	local how = "sondé"
	local x, y, top = Bar.find_top(gx, gy, floor, px, py)
	if x == nil then
		x, y, top = Bar.on_counter(gx, gy, floor, px, py)
		how = "à côté d'un objet du comptoir"
	end
	if x == nil then
		local d = math.max(0.1, WorldNav.dist2d(px, py, gx, gy))
		x, y, top, how = px + (gx - px) / d * 0.5, py + (gy - py) / d * 0.5, floor + 1.06, "devant toi"
	end
	vise.log(string.format("[FC] verre servi en %.2f, %.2f, à %.2f du sol (%s ; elle %.2f, %.2f ; toi %.2f, %.2f)", x, y, top - floor, how, gx, gy, px, py))
	local e = Bar.order.held
	Bar.order.held = nil
	Bar.glass = { entity = e, x = x, y = y, z = top, drink = card }
	if e ~= nil then
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, false)
		pcall(call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", e, true)
		pcall(call, "ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", e, 0, 0, 0, 2, true)
		pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, x, y, top + 0.12, false, false, false, 0)
		pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, true, true)
		pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
		local ok_z, _, _, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
		if not ok_z or type(z) ~= "number" or math.abs(z - top) > 0.12 then
			pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, x, y, top, false, false, false, 0)
		end
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
	end
end

function Bar.tick(dt: number)
	local w = Bar.drinking
	if w ~= nil then
		w.left -= dt
		if w.left <= 0 or clock < fight_until then
			Bar.drinking = nil
			Runs.unpose(player())
		end
	end
	local o = Bar.order
	if o ~= nil then
		local girl = Bar.girl
		o.t += dt
		if girl == nil or not alive(girl) then
			Bar.order = nil
			if o.held ~= nil then
				Make.delete(o.held)
			end
		elseif o.phase == 0 and o.t > 2.2 and (o.held ~= nil or o.t > 6) then
			o.phase = 1
			if o.held == nil then
				say_now(Bar.line("Serveuse : Y en a plus. Tiens, reprends tes billets."), 3)
				Money.give(o.card.price)
			else
				Bar.pour(o.card)
				if math.random() < 0.5 then
					say(Bar.line(Bar.served[math.random(1, #Bar.served)]), 2.6)
				end
			end
		elseif o.phase == 1 and o.t > 3.5 then
			Bar.order = nil
		end
	end
	Bar.wait += dt
	if Bar.wait < 1 then
		return
	end
	Bar.wait = 0
	local ok_w, wx, wy = WorldNav.player_coords()
	if ok_w then
		for ped in allies do
			if dist_to(ped, wx, wy) < 5 and alive(ped) then
				local kind = Bar.doing(ped)
				if kind ~= 0 and not Bar.noted[tostring(kind)] then
					Bar.noted[tostring(kind)] = true
					vise.log(string.format("[FC] geste vu à côté de toi : 0x%08X", kind))
				end
			end
		end
	end
	local place = Gang.place() or (if near("raceway", 45) then "raceway" else nil)
	if place ~= Bar.place then
		Bar.close()
		Bar.place = place
		Bar.spot = if place ~= nil then Bar.spots[place] else nil
	end
	if rank == "none" or place == nil then
		if Bar.girl ~= nil or Bar.own ~= nil or Bar.glass ~= nil then
			Bar.close()
		end
		return
	end
	if Bar.order ~= nil then
		return
	end
	local girl = nil :: string?
	local ok_p, px, py, pz = WorldNav.player_coords()
	local far = math.huge
	if ok_p then
		local close, d = Bar.nearest(place, px, py)
		far = d
		if close ~= Bar.spot and Bar.glass == nil and Bar.drinking == nil and (Bar.spot == nil or d + 2 < WorldNav.dist2d(px, py, Bar.spot.x, Bar.spot.y)) then
			if Bar.own ~= nil then
				Make.delete(Bar.own)
			end
			Bar.own, Bar.girl, Bar.empty, Bar.spot = nil, nil, 3, close
		end
	end
	if far > 6 and ok_p and Runs.on_foot() then
		for ped, gang in known do
			if (not gang or Bar.WIPES[Bar.doing(ped)]) and alive(ped) and Bar.behind(ped, px, py, pz) then
				local _, x, y, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
				Bar.learn(place, { x = x, y = y, z = z, h = WorldNav.heading_between(x, y, px, py), pose = Runs.ANIMS.comptoir })
				Bar.spot = (Bar.nearest(place, px, py))
				break
			end
		end
	end
	for ped in known do
		if alive(ped) and ped ~= Bar.own and (Bar.spot ~= nil and dist_to(ped, Bar.spot.x, Bar.spot.y) < 1.2 or Bar.woman(ped)) then
			local kind = Bar.doing(ped)
			local ok, gx, gy, gz = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
			local p = { x = gx, y = gy, z = gz }
			local ok_h, h = pcall(call, "ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
			if ok and ok_h then
				if Bar.WIPES[kind] and Bar.spot == nil then
					Bar.spot = { x = p.x, y = p.y, z = p.z, h = h, pose = kind }
					Bar.learn(place, Bar.spot)
				end
				local s = Bar.spot
				if s ~= nil and WorldNav.dist2d(p.x, p.y, s.x, s.y) < 2.5 and math.abs(p.z - s.z) < 1.5 then
					girl = ped
				end
			end
		end
	end
	if girl ~= nil then
		Bar.empty = 0
		if Bar.own ~= nil then
			Make.delete(Bar.own)
			Bar.own = nil
		end
		Bar.girl = girl
	elseif Bar.own ~= nil and alive(Bar.own) then
		Bar.girl = Bar.own
	else
		Bar.girl = nil
		Bar.empty += 1
		local s = Bar.spot
		if s ~= nil and Bar.empty >= 6 and not Bar.making and ok_p and WorldNav.dist2d(px, py, s.x, s.y) < 35 and clock > fight_until then
			Bar.making = true
			Make.add("bar", "ped", MODEL_MEMBER_F, s.x, s.y, s.z, s.h, function(e: string?)
				Bar.making = false
				Bar.empty = 0
				if e == nil then
					return
				end
				Bar.own, Bar.girl = e, e
				if gang_group ~= 0 then
					pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", e, gang_group)
				end
				pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
				Bar.wipe(e)
				vise.log("[FC] serveuse mise au comptoir")
			end)
		end
	end
	if Bar.girl ~= nil then
		Talk.cast["Serveuse"], Talk.cast["Barman"] = Bar.girl, Bar.girl
	end
end

function Bar.target(px: number, py: number): Target?
	local g = Bar.glass
	if g ~= nil and WorldNav.dist2d(px, py, g.x, g.y) < 3 then
		return { key = "verre" .. g.x, text = "BOIRE : " .. g.drink.label, entity = nil, x = g.x, y = g.y, z = g.z + 0.25, run = Bar.drink }
	end
	local girl = Bar.girl
	if girl ~= nil and Bar.order == nil and Bar.drinking == nil and alive(girl) and dist_to(girl, px, py) < 2.8 then
		return { key = "serveuse" .. girl, text = "COMMANDER À BOIRE", entity = girl, x = 0, y = 0, z = 0, run = Bar.menu }
	end
	return nil
end

function Ui.head(): any
	local now, nxt = RANKS[1], nil :: any
	for _, r in RANKS do
		if rep >= r.rep then
			now = r
		elseif nxt == nil then
			nxt = r
		end
	end
	local cash = Money.read(WALLET)
	return {
		name = rank_name(rep), rep = rep, from = now.rep, to = if nxt ~= nil then nxt.rep else nil, next = if nxt ~= nil then nxt.name else "",
		done = Runs.done, cash = if cash ~= nil then tostring(math.floor(cash)) else nil,
	}
end

function Ui.loud(name: string): string
	return string.upper((string.gsub(name, "é", "É")))
end

function Ui.give_up()
	Ui.list({
		{ text = "Non, je continue", run = function() end, note = "Tu reprends là où tu en es." },
		{ text = "Oui, j'abandonne", run = function()
			stop_current("Objectif abandonné.")
		end, note = "Pas de paie, pas de réputation." },
	}, "ABANDONNER LA MISSION ?", Ui.quick, true, clock < fight_until)
end

function Ui.quick()
	if rank == "none" then
		Ui.list({
			{ text = "Rejoindre le club", run = start_join, note = "Le président te reçoit à la table. On vote, et tu repars avec ton gilet." },
			{ text = "Téléportation au QG", run = function()
				start_warp()
			end, note = "Devant le Thirsty Wolf." },
		}, "FINAL CHAPTER", Ui.quick)
		return
	end
	local rows = {}
	local function add(text: string, run: () -> (), note: string?, tag: string?)
		table.insert(rows, { text = text, run = run, note = note, tag = tag })
	end
	if clock < fight_until then
		local wait = math.ceil(Help.ready_at - clock)
		if Help.phase == "none" then
			add("APPELER LE GANG À L'AIDE", Help.call, "Dix frères armés débarquent à moto. Entrée pour les appeler.", if wait > 0 then wait .. " s" else nil)
		else
			add("Les renforts sont là", function() end, "Tiens bon, ils se battent avec toi.")
			add("Renvoyer les renforts", function()
				Help.dismiss(nil)
			end, "Ils rentrent au QG.")
		end
		if step == "job" then
			add("Abandonner la mission", Ui.give_up)
		end
		Ui.list(rows, "EN PLEIN COMBAT", function() end, false, true)
		return
	end
	local due = Colors.due()
	if due ~= nil and step == "idle" and Gang.promotion ~= nil then
		add("NOUVELLE TENUE : " .. Ui.loud(due), Gang.promotion, "Tu as pris du grade. Le club se réunit à la table et te donne ton nouveau gilet.")
	end
	if step == "job" then
		local r = Runs.now
		add("Abandonner la mission", Ui.give_up, if r ~= nil then "En cours : " .. r.title .. "." else nil)
	else
		add("Mission suivante", Runs.next_story, "Une mission au hasard selon ton grade, n'importe où sur la carte.")
	end
	if Help.phase == "none" then
		add("APPELER LE GANG À L'AIDE", Help.call, "Dix frères armés débarquent à moto, contre les flics ou un autre gang.")
	else
		add("Renvoyer les renforts", function()
			Help.dismiss(nil)
		end, "Ils rentrent au QG.")
	end
	add("M'asseoir ici", Gang.rest.here, "Sur la chaise, le banc ou le tabouret libre le plus proche, à moins de deux mètres.")
	add("Mes frères", Ui.crew, "Suivre un frère, l'aider, les rencontres dans la rue.", if #Crew.mates > 0 then #Crew.mates .. " avec toi  >" else ">")
	add("Mes motos", Ui.bikes, "Appeler ou réparer ta moto.", ">")
	add("Le deal", Deals.page, "La came du club : ton sac, la rue, les gros clients.", if Deals.count() > 0 then Deals.count() .. " sachets  >" else ">")
	add("Les affaires du club", Ui.biz, "La caisse, les clients, le stock, les prix et les travaux.", ">")
	add("Ma tenue", Ui.clothes, "Un gilet par grade, et tes vêtements.", ">")
	add("Téléportation dans un QG", Ui.places, "Devant le bar, le garage, l'entrepôt ou la ferme.", ">")
	add("Réglages", Gang.shop.setup, "Affichage, aides, emplacements du QG, ta carrière.", ">")
	add("Sauvegarder la partie", Ui.save.run, "Demande au jeu une sauvegarde sur son emplacement automatique (elle remplace la précédente sauvegarde auto).")
	Ui.list(rows, "MENU DU CLUB", Ui.quick, due ~= nil and step == "idle")
end
Ui.post = Ui.quick

function Ui.crew()
	local rows = {} :: { any }
	if #Crew.mates > 0 then
		table.insert(rows, { text = "Libérer mes frères", run = Crew.dismiss, note = "Ils reprennent leur route." })
	end
	table.insert(rows, { text = if Crew.follow ~= nil then "Ne plus suivre le groupe" else "Suivre un frère sur la route", run = Crew.start_follow, note = "Le GPS colle au biker qui roule le plus près." })
	table.insert(rows, { text = "Rencontres dans la rue", tag = if Crew.meets then "OUI" else "NON", run = function()
		Crew.meets = not Crew.meets
		vise.storage.set("meets", Crew.meets)
		Ui.crew()
	end, note = "De temps en temps, au hasard, un frère a un souci près de toi." })
	Ui.list(rows, "MES FRÈRES")
end

function Ui.bikes()
	local rows = {} :: { any }
	for _, b in Bikes.list do
		if Bikes.owned[b.model] ~= nil then
			table.insert(rows, { text = b.name, tag = if Bikes.current == b.model then "LA TIENNE" else "", run = function()
				Bikes.choose(b)
			end, note = "Elle arrive à côté de toi." })
		end
	end
	if #rows == 0 then
		table.insert(rows, { text = "Aucune moto pour l'instant", run = function() end, note = "Va dans un QG : elles sont garées dehors, avec leur prix." })
	else
		table.insert(rows, { text = "Réparer ma moto", run = Bikes.fix, note = "Comme neuve." })
		table.insert(rows, { text = "Appeler un frère pour de l'essence", tag = "55 $", run = Gang.shop.call_fuel, note = "Il t'apporte un jerrican. Pour le prix, tu paies l'essence et le déplacement." })
	end
	Ui.list(rows, "MES MOTOS")
end

Biz.ui = { list = Ui.list, warp = function(place: string)
	Logo.warp(place)
end }
Ui.biz = Biz.page

function Ui.find(): Target?
	local ok, px, py, pz = WorldNav.player_coords()
	if not ok or Crew.vehicle_of(player()) ~= nil then
		return nil
	end
	if rank == "none" then
		if (step == "idle" or step == "travel") and near("qg", 5) then
			local q = SPOTS.qg
			return { key = "porte", text = "FRAPPER À LA PORTE DU CLUB", entity = nil, x = q.x, y = q.y, z = pz, run = function()
				if step == "idle" then
					go("travel")
				end
				action()
			end }
		end
		if step == "idle" and Post.place ~= nil and WorldNav.dist2d(px, py, Post.x, Post.y) < 2.5 then
			return { key = "poteau", text = "MENU DU CLUB", entity = nil, x = Post.x, y = Post.y, z = Post.z + 1.2, run = Ui.quick }
		end
		if step == "chapel" and Runs.grab ~= nil then
			local v = Runs.grab
			return { key = "sac" .. v.text, text = v.text, entity = nil, x = v.x, y = v.y, z = v.z, run = v.run }
		end
		return nil
	end
	if clock < fight_until then
		local c = Runs.grab
		if step == "job" and c ~= nil and c.fight then
			return { key = "sac" .. c.text, text = c.text, entity = nil, x = c.x, y = c.y, z = c.z, run = c.run }
		end
		return Gang.raid.target(px, py)
	end
	if Gang.rest.on ~= nil then
		return Gang.rest.target(px, py, pz)
	end
	local g = Runs.grab
	if (step == "job" or step == "chapel") and g ~= nil then
		return { key = "sac" .. g.text, text = g.text, entity = nil, x = g.x, y = g.y, z = g.z, run = g.run }
	end
	local slot = Expo.near
	local to_post = if Post.place ~= nil then WorldNav.dist2d(px, py, Post.x, Post.y) else math.huge
	if slot ~= nil and slot.entity ~= nil and clock >= (Expo.quiet or 0) and WorldNav.dist2d(px, py, slot.x, slot.y) <= to_post then
		local b = Bikes.info(slot.model)
		local text = if Bikes.owned[slot.model] ~= nil then "PRENDRE : " .. b.name
			elseif rep < b.rep then string.format("%s : %d $ (RÉPUTATION %d)", b.name, b.price, b.rep)
			else string.format("ACHETER : %s (%d $)", b.name, b.price)
		return { key = "moto" .. slot.model .. text, text = text, entity = slot.entity, x = 0, y = 0, z = 0, run = function()
			Expo.try()
		end }
	end
	if wash ~= nil then
		if not Wash.taken and WorldNav.dist2d(px, py, wash.x, wash.y) < 3 then
			return { key = "karcher", text = "PRENDRE LE KARCHER", entity = nil, x = wash.x, y = wash.y, z = wash.z, run = Wash.take }
		end
		return nil
	end
	if step == "job" and Runs.now ~= nil and (Runs.now :: Run).waiting then
		return nil
	end
	if Post.place ~= nil and WorldNav.dist2d(px, py, Post.x, Post.y) < 2.5 then
		return { key = "poteau", text = "MENU DU CLUB", entity = nil, x = Post.x, y = Post.y, z = Post.z + 1.2, run = Ui.quick }
	end
	local bar = Bar.target(px, py) or Gang.raid.target(px, py) or Gang.shop.target(px, py) or Gang.rest.target(px, py, pz)
	if bar ~= nil then
		return bar
	end
	local best, best_d = nil :: string?, 2.6
	for ped in allies do
		local d = dist_to(ped, px, py)
		if ped == Ui.brother then
			d -= 0.7
		end
		if d < best_d and alive(ped) and Crew.vehicle_of(ped) == nil then
			best, best_d = ped, d
		end
	end
	Ui.brother = best
	if best ~= nil then
		local ped = best
		return { key = "frere" .. ped, text = Chat.label(ped), entity = ped, x = 0, y = 0, z = 0, run = function()
			Ui.brother_menu(ped)
		end }
	end
	return Deals.target(px, py)
end

function Ui.point(): string?
	if rank == "none" or clock < fight_until or Gang.rest.on ~= nil or step == "chapel" or not Runs.on_foot() then
		return nil
	end
	local ok_w, armed = pcall(call, "WEAPON::IS_PED_ARMED", "h,i32->b", player(), 7)
	if ok_w and armed == true then
		return nil
	end
	local ok_r, _, _, yaw = pcall(call, "CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
	local ok_c, cx, cy = pcall(call, "CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
	local ok, px, py = WorldNav.player_coords()
	if not ok or not ok_r or not ok_c or type(yaw) ~= "number" or type(cx) ~= "number" then
		return nil
	end
	local best, best_a = nil :: string?, 0.22
	for ped in allies do
		if dist_to(ped, px, py) < 12 and alive(ped) and Crew.vehicle_of(ped) == nil then
			local ok_p, x, y = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
			if ok_p and type(x) == "number" then
				local ahead = -(x - cx) * math.sin(yaw) + (y - cy) * math.cos(yaw)
				local side = (x - cx) * math.cos(yaw) + (y - cy) * math.sin(yaw)
				local a = if ahead > 0 then math.abs(math.atan2(side, ahead)) else math.huge
				if a < best_a then
					best, best_a = ped, a
				end
			end
		end
	end
	return best
end

function Ui.tick(dt: number)
	local event, row = ListMenu.update(dt)
	if event == "back" and not Ui.is_root and Ui.root ~= nil then
		Ui.root()
		return
	end
	if event == "picked" and row ~= nil then
		local r = Ui.rows[row]
		Ui.pause = 0.6
		if r ~= nil then
			r.run()
		end
		return
	end
	if ListMenu.is_open() then
		if not alive(player()) or (if Ui.fight then clock - Ui.shown > 10 else clock < fight_until) then
			ListMenu.close()
		end
		return
	end
	Ui.pause = math.max(0, Ui.pause - dt)
	if Ui.pause <= 0 and vise.input.just_pressed("RMB") then
		local ped = Ui.point()
		if ped ~= nil then
			Ui.clear()
			Ui.pause = 0.6
			Ui.brother_menu(ped)
			return
		end
	end
	if Ui.id ~= nil and Ui.target ~= nil and Prompt.pressed(Ui.id) then
		local t = Ui.target :: Target
		Ui.clear()
		Ui.pause = 0.6
		t.run()
		return
	end
	Ui.wait += dt
	if Ui.wait < 0.2 then
		return
	end
	Ui.wait = 0
	if Ui.pause > 0 then
		return
	end
	local want = Ui.find()
	local have = Ui.target
	if want == nil then
		if have ~= nil then
			Ui.clear()
		end
		return
	end
	if have ~= nil and have.key == want.key and Ui.id ~= nil and Prompt.exists(Ui.id) then
		return
	end
	Ui.clear()
	local id, why = nil :: number?, nil :: string?
	if want.entity ~= nil then
		id, why = Prompt.on(want.entity, want.text, 0, 0, 0.4)
	else
		id, why = Prompt.at(want.x, want.y, want.z, want.text)
	end
	if id ~= nil then
		Ui.id = id
		Ui.target = want
		if not Ui.logged then
			Ui.logged = true
			vise.log("[FC] première invite affichée : " .. want.text)
		end
	else
		Ui.pause = 3
		vise.log("[FC] invite refusée : " .. tostring(why))
	end
end

function action()
	if step == "travel" then
		if near("qg", NEAR_QG_M) then
			gps_off()
			spawn_club()
			go("meet")
		else
			local ok, x, y = WorldNav.player_coords()
			local d = if ok then WorldNav.dist2d(x, y, SPOTS.qg.x, SPOTS.qg.y) else 0
			say_now(string.format("Le QG, c'est le Thirsty Wolf, à %d m. Suis le GPS.", math.floor(d)), 5)
		end
	elseif step == "job" then
		local r = Runs.now
		if r ~= nil then
			r.key = true
		end
	elseif step == "idle" and not Expo.try() and not Chat.try() then
		say_now("Rien à valider ici. Lance une mission depuis le menu.", 3)
	end
end

-- Voices

Talk.LINES = {
	greet = 0x9C023ECA, friendly = 0x9123729A, taunt = 0x7544FF0B, thanks = 0x697B520F, bye = 0x9AE2B3FC, insult = 0xA2BF3AD2,
	agree = 0x8A9AE125, disagree = 0x3D77AE56, curse = 0x0658876B, threat = 0x9A01A0EE, yes = 0x62AB52DC,
}
Talk.turn, Talk.ear = 0, 0.0
Talk.known, Talk.calm = {} :: { [number]: boolean }, {} :: { number }
do
	local kept = vise.storage.get("voices") :: any
	if type(kept) == "table" then
		for _, c in kept do
			if type(c) == "number" then
				Talk.known[c] = true
				table.insert(Talk.calm, c)
			end
		end
	end
end

function Talk.pick(who: string, text: string): { number }
	local L = Talk.LINES
	local low = string.lower(text)
	local function has(words: { string }): boolean
		for _, w in words do
			if string.find(low, w, 1, true) then
				return true
			end
		end
		return false
	end
	local enemy = Talk.tints[who] == Talk.tints["Rival"]
	if string.sub(low, 1, 3) == "oui" or string.find(low, "... oui", 1, true) then
		return { L.agree, L.yes, L.friendly }
	elseif enemy and has({ "tirez", "tuez", "butez", "feu", "abattez", "attrap", "descendez", "chopez", "finissez", "brûlez" }) then
		return { L.insult, L.curse, L.taunt }
	elseif enemy then
		return { L.taunt, L.threat, L.insult, L.greet }
	elseif has({ "merci", "cadeau", "pour toi" }) then
		return { L.thanks, L.agree, L.friendly }
	elseif has({ "salut", "approche", "bienvenue", "ça roule" }) then
		return { L.friendly, L.greet }
	elseif has({ "dégage", "casse-toi", "bonne route", "à plus", "on se casse" }) then
		return { L.bye, L.agree }
	elseif has({ "trahis", "creuse", "connard", "crétin", "enfoiré", "tue", "peau" }) then
		return { L.threat, L.taunt, L.agree }
	end
	Talk.turn = Talk.turn % 4 + 1
	return ({ { L.agree, L.friendly }, { L.friendly, L.agree }, { L.greet, L.agree }, { L.thanks, L.friendly } })[Talk.turn]
end

function Talk.speaker(who: string): string?
	local p = Talk.cast[who]
	if p ~= nil and alive(p) then
		return p
	end
	local ok, px, py = WorldNav.player_coords()
	if not ok then
		return nil
	end
	local best, best_d = nil :: string?, 30.0
	local function near_(ped: string)
		local d = dist_to(ped, px, py)
		if d < best_d and alive(ped) then
			best, best_d = ped, d
		end
	end
	if Talk.tints[who] == Talk.tints["Rival"] then
		local r = Runs.now
		if r ~= nil then
			for _, ped in r.foes do
				near_(ped)
			end
		end
		return best
	end
	if Talk.contact ~= nil and alive(Talk.contact) and dist_to(Talk.contact, px, py) < 15 then
		return Talk.contact
	end
	if Talk.tints[who] == Talk.tints["Biker"] then
		for ped in allies do
			near_(ped)
		end
	end
	return best
end

function Talk.say(ped: string, context: number, plain: boolean): any
	local b = buffer.create(80)
	buffer.writeu32(b, 0x10, context)
	buffer.writei32(b, 0x18, -1)
	buffer.writeu32(b, 0x1C, 0xA7D938A5)
	buffer.writeu32(b, 0x24, 4)
	buffer.writeu32(b, 0x28, 2)
	buffer.writeu32(b, 0x40, 2)
	buffer.writeu32(b, 0x44, 0x00010101)
	pcall(call, "AUDIO::STOP_PED_SPEAKING", "h,b->", ped, false)
	local ok, said = pcall(call, "AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE", if plain then "h,buf->b" else "h,sbuf->b", ped, b)
	return if ok then said else tostring(said)
end

function Talk.learn(dt: number)
	Talk.ear += dt
	if Talk.ear < 0.4 then
		return
	end
	Talk.ear = 0
	local ok, px, py = WorldNav.player_coords()
	if not ok then
		return
	end
	for ped in allies do
		if dist_to(ped, px, py) < 25 then
			local ok_s, now = pcall(call, "AUDIO::_GET_PLAYING_SPEECH_CONTEXT", "h->u32", ped)
			if ok_s and type(now) == "number" and now ~= 0 and not Talk.known[now] then
				local ok_d, cross = pcall(call, "PED::_GET_IS_PED_IN_DISPUTE_WITH_PED", "h,h->b", ped, player())
				Talk.known[now] = true
				vise.log(string.format("[FC] voix entendue : 0x%08X%s", now, if ok_d and cross then " (fâché)" else ""))
				if not (ok_d and cross) and #Talk.calm < 40 then
					table.insert(Talk.calm, now)
					vise.storage.set("voices", Talk.calm)
				end
			end
		end
	end
end

function Talk.tick(dt: number)
	Talk.learn(dt)
	local v = Talk.voice
	if v == nil then
		return
	end
	v.left -= dt
	v.wait -= dt
	if v.wait > 0 then
		return
	end
	if v.left <= 0 then
		Talk.voice = nil
		return
	end
	if v.ped == nil then
		v.ped = Talk.speaker(v.who)
		v.wait = 0.4
		if v.ped == nil then
			return
		end
	end
	if v.at > 0 then
		local ok, now = pcall(call, "AUDIO::_GET_PLAYING_SPEECH_CONTEXT", "h->u32", v.ped)
		if ok and type(now) == "number" and now ~= 0 then
			if not Talk.heard[now] then
				Talk.heard[now] = true
				vise.log(string.format("[FC] voix : %s dit 0x%08X", v.who, now))
			end
			Talk.voice = nil
			return
		end
	end
	v.at += 1
	if v.at == 1 and #Talk.calm > 0 and Talk.tints[v.who] == Talk.tints["Biker"] then
		table.insert(v.list, 2, Talk.calm[math.random(1, #Talk.calm)])
	end
	local context = v.list[(v.at + 1) // 2]
	if context == nil then
		if not Talk.mute[v.who] then
			Talk.mute[v.who] = true
			vise.log("[FC] voix : rien à dire pour " .. v.who .. " (" .. v.trace .. ")")
		end
		Talk.voice = nil
		return
	end
	local said = Talk.say(v.ped, context, v.at % 2 == 0)
	v.trace ..= string.format(" %08X=%s", context, tostring(said))
	v.wait = 0.7
end

function Talk.noise(file: string, volume: number)
	local ok, x, y, z = WorldNav.player_coords()
	if ok then
		pcall(vise.audio.listener, x, y, z, 0)
		pcall(vise.audio.play_at, file, x, y, z, { volume = volume, near = 5, far = 40 })
	end
end

-- Initiation

local Chapel = {
	phase = "off", men = {} :: { any }, wait = 0.0, pending = 0, again = false, hint = nil :: string?, vest = nil :: string?, mallet = nil :: string?, promo = nil :: string?,
	Z = 21.19, spot = { x = -3023.2, y = 3967.2 }, top = { x = -3023.15, y = 3965.0, z = 21.97 },
}
Chapel.SEATS = {
	{ x = -3023.27, y = 3960.34, h = 0, model = MODEL_LEADER, grade = "president", pose = 0x3E5C6B0D, name = "Président" },
	{ x = -3024.18, y = 3961.26, h = 4.712, model = MODEL_GUARD, grade = "sergent", pose = 0xCA681FE7, name = "Sergent d'armes" },
	{ x = -3022.22, y = 3961.30, h = 1.571, model = MODEL_LEADER, grade = "vice", pose = 0x1D47D2B5, name = "Vice-président" },
	{ x = -3024.08, y = 3962.27, h = 4.712, model = MODEL_MEMBER_M, pose = 0x1D47D2B5, name = "Biker" },
	{ x = -3022.35, y = 3963.54, h = 1.571, model = MODEL_MEMBER_F, pose = 0xCA681FE7, name = "Biker" },
	{ x = -3023.96, y = 3963.57, h = 4.712, model = MODEL_MEMBER_M, pose = 0xE7B42FE6, name = "Biker" },
	{ x = -3022.24, y = 3964.70, h = 1.571, model = MODEL_MEMBER_M, pose = 0x8EBFF16B, name = "Biker" },
}

function Chapel.close()
	Make.cancel("chapel")
	for _, m in Chapel.men do
		if m.kept then
			continue
		end
		if alive(m.ped) then
			pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", m.ped, false)
			pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", m.ped, true, true)
		end
		Make.let_go(m.ped)
	end
	table.clear(Chapel.men)
	if Chapel.vest ~= nil then
		Make.delete(Chapel.vest)
		Chapel.vest = nil
	end
	if Chapel.mallet ~= nil then
		Make.delete(Chapel.mallet)
		Chapel.mallet = nil
	end
	local over = Chapel.phase == "after"
	Chapel.phase, Chapel.hint = "off", nil
	Gang.guest = false
	if step ~= "job" then
		table.clear(Talk.cast)
	end
	if over then
		return
	end
	Runs.grab = nil
	blips:cleanup()
end

function Chapel.promotion()
	local name = Colors.due()
	if name == nil or step ~= "idle" then
		say_now("Finis d'abord ce que tu as en cours.", 3)
		return
	end
	Chapel.start(name)
end

function Chapel.start(promo: string?)
	Chapel.close()
	Chapel.promo = promo
	Chapel.again = rank ~= "none"
	Chapel.phase, Chapel.wait = "go", 0
	Gang.guest = true
	go("chapel")
	Logo.warp("depot")
	say(if promo ~= nil then "Sergent d'armes : Réunion. On a parlé de toi. Viens à la table." else "Sergent d'armes : Le président veut te voir. Passe le portail et viens à la table.", 6)
	goal.add(Chapel.spot.x, Chapel.spot.y, Chapel.Z, true)
end

function Chapel.sit(m: any)
	local s = m.seat
	if m.try == 0 then
		pcall(call, "TASK::TASK_USE_NEAREST_SCENARIO_TO_COORD_WARP", "h,v3,f32,i32,b,b,b,b->", m.ped, s.x, s.y, Chapel.Z + 0.4, 0.45, -1, true, true, false, false)
	else
		local pose = if m.try == 1 then s.pose elseif m.try == 2 then 0x3E5C6B0D elseif m.try == 3 then 0xA8D07DD7 else 0xCE2530B4
		pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", m.ped, false, false)
		pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", m.ped, false, false)
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", m.ped, true)
		pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", m.ped, s.x, s.y, Chapel.Z + 1, false, false, false, 0)
		pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", m.ped, s.h)
		pcall(call, "TASK::TASK_START_SCENARIO_AT_POSITION", "h,u32,v3,f32,i32,b,b,i32,f32,b->", m.ped, pose, s.x, s.y, Chapel.Z + 0.47, s.h, -1, true, true, 0, 0, false)
	end
	m.try += 1
	m.since = clock
end

function Chapel.lay_vest()
	local t = Chapel.top
	Chapel.pending += 1
	Make.add("chapel", "object", "gmt_jacket_biker_u_hang_02a", t.x, t.y, t.z + 0.1, 0, function(e: string?)
		Chapel.pending -= 1
		Chapel.vest = e
		if e == nil then
			return
		end
		pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", e, false, false)
		pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
		for _, turn in { math.pi / 2, 90 } do
			pcall(call, "ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b->", e, turn, 0, 0, 2, true)
			local ok, _, _, z = pcall(call, "ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", e, 0, 1, 0)
			local ok_c, _, _, z0 = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
			if ok and ok_c and type(z) == "number" and type(z0) == "number" and math.abs(math.abs(z - z0) - 1) < 0.2 then
				vise.log(string.format("[FC] gilet posé à plat (%.2f)", turn))
				break
			end
		end
		pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, t.x, t.y, t.z, false, false, false, 0)
	end)
end

function Chapel.promote(name: string): boolean
	if Colors.true_one(name) then
		return wear_vest()
	end
	local order = if Colors.woman then { MODEL_MEMBER_F } elseif name == "Président" then { MODEL_LEADER, MODEL_GUARD, MODEL_MEMBER_M }
		elseif name == "Membre" then { MODEL_MEMBER_M, MODEL_GUARD, MODEL_LEADER }
		else { MODEL_GUARD, MODEL_MEMBER_M, MODEL_LEADER }
	local had = {} :: { [string]: boolean }
	for _, v in Colors.all do
		had[Colors.top(v.items)] = true
	end
	if vest ~= nil then
		had[Colors.top(vest.items)] = true
	end
	local fallback = nil :: any
	Colors.rank = name
	vise.storage.set("vest_rank", name)
	for _, model in order do
		for _, m in Chapel.men do
			if m.seat.model == model and alive(m.ped) then
				local v = Colors.read(m.ped)
				local top = if v ~= nil then Colors.top(v.items) else ""
				if v ~= nil and top ~= "" then
					if not had[top] then
						Colors.keep(v)
						return wear_vest() or wear_colors(m.ped)
					end
					fallback = fallback or v
				end
			end
		end
	end
	vise.log("[FC] aucun gilet différent à table")
	if fallback ~= nil then
		Colors.keep(fallback)
	end
	return wear_vest()
end

function Chapel.take()
	if Chapel.phase ~= "vest" then
		return
	end
	Chapel.phase, Chapel.wait, Runs.grab = "after", 0, nil
	blips:cleanup()
	if Chapel.vest ~= nil then
		Make.delete(Chapel.vest)
		Chapel.vest = nil
	end
	local promo = Chapel.promo
	if promo ~= nil then
		if not Chapel.promote(promo) then
			say("(Le nouveau gilet n'a pas pu être mis : réessaie dans « Ma tenue ».)", 4)
		end
		say("Président : @N, à partir d'aujourd'hui, t'es " .. promo .. ". Porte ces couleurs, ou crève avec.", 5)
		say("Sergent d'armes : Bienvenue, frère. Un vrai, cette fois.", 4)
		say("Toi : Final Chapter jusqu'au bout.", 3)
		say("Tout le club : FINAL CHAPTER !", 3)
		return
	end
	if rank == "none" then
		accept()
	elseif not wear_vest() and model_biker ~= nil then
		wear_colors(model_biker)
	end
	say("Président : Porte-le bien. Il se mérite tous les jours.", 4)
	say("Sergent d'armes : Et si tu nous trahis, on te l'enlève. Avec la peau.", 4)
	say("Tout le club : FINAL CHAPTER !", 3)
end

function Chapel.sitter(s: any, men: { any }): string?
	for ped in allies do
		if dist_to(ped, s.x, s.y) < 0.85 and alive(ped) then
			local mine = false
			for _, m in men do
				mine = mine or m.ped == ped
			end
			if not mine then
				local ok, using = pcall(call, "PED::IS_PED_USING_ANY_SCENARIO", "h,b->b", ped, true)
				if ok and using == true then
					return ped
				end
			end
		end
	end
	return nil
end

Chapel.look_at = 0.0
function Chapel.settle(men: { any })
	if clock - Chapel.look_at > 1.5 then
		Chapel.look_at = clock
		for _, m in men do
			local other = if m.kept or m.seat.up then nil else Chapel.sitter(m.seat, men)
			if other ~= nil then
				vise.log("[FC] chaise déjà prise par un biker du jeu : il garde sa place (" .. m.seat.name .. ")")
				local old = m.ped
				for who, ped in Talk.cast do
					if ped == old then
						Talk.cast[who] = other
					end
				end
				if model_biker == old then
					model_biker = other
				end
				m.ped, m.ok, m.kept = other, true, true
				Make.delete(old)
			end
		end
	end
	for _, m in men do
		if not m.ok and clock - m.since > 2.5 then
			local ok_u, using = pcall(call, "PED::IS_PED_USING_ANY_SCENARIO", "h,b->b", m.ped, true)
			local at = dist_to(m.ped, m.seat.x, m.seat.y)
			if ok_u and using == true and at < 0.6 or m.try >= 5 then
				m.ok = true
				if ok_u and using ~= true then
					local gone_x = m.seat.x + math.sin(m.seat.h) * 0.8
					pcall(call, "TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", m.ped, false, false)
					pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", m.ped, gone_x, m.seat.y, Chapel.Z + 1, false, false, false, 0)
					pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", m.ped, m.seat.h)
					pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", m.ped, false)
					pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", m.ped, true, true)
					Runs.pose(m.ped, m.seat.stand or 0x240964F6)
				end
				local ok_z, _, _, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", m.ped, true)
				vise.log(string.format("[FC] à table : %s, essai %d, assis %s, écart %.2f, hauteur %.2f", m.seat.name, m.try, tostring(using), at, if ok_z and type(z) == "number" then z - Chapel.Z else 0))
			else
				Chapel.sit(m)
			end
		end
	end
end

-- Bar round

Bar.party.SEATS = {
	{ x = -3024.18, y = 3961.26, h = 4.712, model = MODEL_GUARD, pose = 0x1D47D2B5, name = "Biker" },
	{ x = -3022.22, y = 3961.30, h = 1.571, model = MODEL_MEMBER_M, pose = 0x81495A48, name = "Biker" },
	{ x = -3024.08, y = 3962.27, h = 4.712, model = MODEL_MEMBER_M, pose = 0x7ABC10C3, name = "Biker" },
	{ x = -3022.35, y = 3963.54, h = 1.571, model = MODEL_MEMBER_F, pose = 0x1D47D2B5, name = "Biker" },
	{ x = -3023.96, y = 3963.57, h = 4.712, model = MODEL_MEMBER_M, pose = 0x81495A48, name = "Biker" },
	{ x = -3025.40, y = 3965.60, h = 3.9, model = MODEL_MEMBER_M, pose = 0x0B063999, name = "Biker", up = true },
	{ x = -3021.20, y = 3965.70, h = 2.3, model = MODEL_MEMBER_F, pose = 0xF07EF94F, name = "Bikeuse", up = true },
	{ x = -3023.60, y = 3966.60, h = 3.2, model = MODEL_GUARD, pose = 0x739EC644, name = "Biker", up = true },
} :: { any }
Bar.party.BEERS = { "prop_am_beer_dreich_bottle_01a_open", "prop_am_beer_barracho_bottle_01a_open", "prop_am_beer_benedict_bottle_01a_open", "prop_am_beer_blarneys_bottle_01a_open", "prop_am_drink_whiskey_01a" }
Bar.party.JOKES = {}
for _, name in { "LAUGH", "GENERIC_LAUGH", "CHEERS", "CHEER", "GENERIC_CHEER", "TOAST", "GENERIC_TOAST", "DRUNK", "GENERIC_HOWS_IT_GOING", "CHAT_STATE", "PED_CHAT", "GENERIC_WHOOP" } do
	local hash = vise.joaat(name) :: any
	if type(hash) == "number" then
		table.insert(Bar.party.laugh, hash)
	end
end

Bar.party.stop = function()
	local p = Bar.party
	Make.cancel("party")
	for _, m in p.men do
		if m.kept then
			continue
		end
		if alive(m.ped) then
			pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", m.ped, false)
			pcall(call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", m.ped, true, true)
			pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", m.ped, false)
			Runs.unpose(m.ped)
		end
		Make.let_go(m.ped)
	end
	for _, e in p.props do
		Make.delete(e)
	end
	table.clear(p.men)
	table.clear(p.props)
	p.on, p.pending = false, 0
end

Bar.party.around = function(): { any }
	local out = {}
	local s = Bar.spot
	if s == nil then
		return out
	end
	local fx, fy = -math.sin(s.h), math.cos(s.h)
	local poses = { 0x0B063999, 0xF07EF94F, 0x739EC644, 0x4C3FB54F, 0x0B063999, 0x1C597AC0, 0x0B063999 }
	for i, side in { 0.9, -1.1, 2.2, -2.4, 0, 1.6, -1.8 } do
		local ahead = if i <= 4 then 2.3 else 3.5
		local x, y = s.x + fx * ahead + fy * side, s.y + fy * ahead - fx * side
		local d = WorldNav.dist2d(s.x, s.y, x, y)
		local hit = Wash.wall(s.x, s.y, s.z + 0.55, WorldNav.heading_between(s.x, s.y, x, y) + math.pi / 2, d + 0.5)
		local free = hit == nil
		for ped in allies do
			free = free and dist_to(ped, x, y) > 0.8
		end
		if free then
			table.insert(out, {
				x = x, y = y, h = WorldNav.heading_between(x, y, s.x + fy * side * 0.4, s.y - fx * side * 0.4), up = true, pose = poses[i],
				model = if i % 3 == 2 then MODEL_MEMBER_F else MODEL_MEMBER_M, name = "Biker",
			})
		end
	end
	return out
end

Bar.party.start = function()
	local p = Bar.party
	p.stop()
	p.on, p.left, p.wait, p.tries = true, 180, 3, 0
	local spot = Bar.spot
	local home_table = Bar.place == "depot" or spot == nil
	for i, s in if home_table then p.SEATS else p.around() do
		p.pending += 1
		Make.add("party", "ped", if s.grade ~= nil then Make.chief(s.grade) else s.model, s.x, s.y, if home_table then Chapel.Z + 1 else spot.z, s.h, function(e: string?)
			p.pending -= 1
			if e == nil then
				return
			end
			if not p.on then
				Make.let_go(e)
				return
			end
			on_biker(e)
			if gang_group ~= 0 then
				pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", e, gang_group)
			end
			pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", e, true)
			local m = { ped = e, seat = s, try = 1, since = clock, ok = s.up == true }
			table.insert(p.men, m)
			if s.up then
				Runs.pose(e, s.pose)
			else
				Chapel.sit(m)
			end
		end)
		if not s.up then
			local side = if s.h > 3 then 0.55 else -0.55
			Make.add("party", "object", p.BEERS[(i - 1) % #p.BEERS + 1], s.x + side, s.y, 22.1, 0, function(e: string?)
				if e == nil then
					return
				end
				if not p.on then
					Make.delete(e)
					return
				end
				table.insert(p.props, e)
				pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", e, false)
				local ok, _, _, z = pcall(call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
				if not ok or type(z) ~= "number" or z < 21.75 or z > 22.3 then
					pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, s.x + side, s.y, 21.97, false, false, false, 0)
				end
				pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
			end)
		end
	end
	if not home_table then
		local fx, fy = -math.sin(spot.h), math.cos(spot.h)
		for i, side in { -1.2, -0.5, 0.6, 1.3 } do
			local x, y = spot.x + fx * 0.75 + fy * side, spot.y + fy * 0.75 - fx * side
			local z = Bar.top(x, y, spot.z + 0.1)
			if z ~= nil and z > spot.z - 0.3 and z < spot.z + 0.4 then
				Make.add("party", "object", p.BEERS[i], x, y, z, 0, function(e: string?)
					if e ~= nil and p.on then
						table.insert(p.props, e)
						pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", e, x, y, z, false, false, false, 0)
						pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
					elseif e ~= nil then
						Make.delete(e)
					end
				end)
			end
		end
	end
	vise.log("[FC] tournée générale : la fête commence, " .. (if home_table then "à table" else "au comptoir"))
end

function Bar.party.tick(dt: number)
	local p = Bar.party
	if not p.on then
		return
	end
	p.left -= dt
	if step == "chapel" or clock < fight_until or p.left <= 0 then
		p.stop()
		return
	end
	Chapel.settle(p.men)
	p.wait -= dt
	if p.wait > 0 or #p.men == 0 then
		return
	end
	p.wait = 1.6 + math.random() * 1.6
	p.turn += 1
	local m = p.men[math.random(1, #p.men)]
	if not alive(m.ped) then
		return
	end
	if m.seat.up and math.random() < 0.4 then
		Runs.pose(m.ped, ({ 0x0B063999, 0xF07EF94F, 0x739EC644, 0x4C3FB54F })[math.random(1, 4)])
	end
	if p.turn % 4 == 1 and not talking() then
		say(p.JOKES[p.turn // 4 % #p.JOKES + 1], 3)
		return
	end
	local L = Talk.LINES
	local list = { L.friendly, L.agree, L.greet, L.thanks, L.yes }
	local try = p.laugh[p.tries % math.max(1, #p.laugh) + 1]
	if try ~= nil and p.turn % 2 == 0 then
		p.tries += 1
		local ok = Talk.say(m.ped, try, false)
		if ok == true then
			if not Talk.heard[try] then
				Talk.heard[try] = true
				vise.log(string.format("[FC] voix de fête acceptée : 0x%08X", try))
			end
			return
		end
		local i = table.find(p.laugh, try)
		if i ~= nil then
			table.remove(p.laugh, i)
		end
	end
	Talk.say(m.ped, list[math.random(1, #list)], false)
end

function Chapel.tick(dt: number)
	if Chapel.phase == "off" then
		return
	end
	Chapel.wait += dt
	local ok, px, py = WorldNav.player_coords()
	if not ok then
		return
	end
	local d = WorldNav.dist2d(px, py, Chapel.spot.x, Chapel.spot.y)
	if step ~= "chapel" and Chapel.phase ~= "after" then
		Chapel.close()
		return
	end
	if d > 260 and warp == nil and Chapel.wait > 15 then
		say_now("Tu as laissé tomber la réunion. Relance quand tu es prêt.", 4)
		if step == "chapel" then
			go("idle")
		end
		Chapel.close()
		return
	end
	if Chapel.phase == "go" then
		Chapel.hint = "Passe le portail et entre dans le dépôt. Le club t'attend à la table, au point jaune."
		if d < 45 and warp == nil and Chapel.wait > 3 then
			Chapel.phase, Chapel.wait = "seat", 0
			table.clear(Talk.cast)
			Make.add("chapel", "object", "prop_am_tool_mallet_01a", -3023.05, 3961.05, 21.97, 0, function(e: string?)
				if e ~= nil and Chapel.phase ~= "off" then
					Chapel.mallet = e
					pcall(call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", e, true)
				elseif e ~= nil then
					Make.delete(e)
				end
			end)
			for i, s in Chapel.SEATS do
				Chapel.pending += 1
				Make.add("chapel", "ped", if s.grade ~= nil then Make.chief(s.grade) else s.model, s.x, s.y, Chapel.Z + 1, s.h, function(p: string?)
					Chapel.pending -= 1
					if p == nil then
						return
					end
					if Chapel.phase == "off" then
						Make.let_go(p)
						return
					end
					on_biker(p)
					pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", p, true)
					if i == 4 then
						model_biker = p
					end
					local m = { ped = p, seat = s, try = 0, since = clock, ok = false }
					table.insert(Chapel.men, m)
					if Talk.cast[s.name] == nil or s.name ~= "Biker" then
						Talk.cast[s.name] = p
					end
					if s.model == MODEL_MEMBER_F then
						Talk.cast["Bikeuse"] = p
					end
					Chapel.sit(m)
				end)
			end
		end
		return
	end
	Chapel.settle(Chapel.men)
	if Chapel.phase == "seat" then
		Chapel.hint = "Va te placer au bout de la table, au point jaune."
		if #Chapel.men == 0 and Chapel.pending <= 0 then
			say_now("Personne à la table. Relance la réunion depuis le menu.", 4)
			go("idle")
			Chapel.close()
			return
		end
		if d < 1.5 and Runs.on_foot() and Chapel.pending <= 0 then
			Chapel.phase, Chapel.hint = "talk", nil
			blips:cleanup()
			pcall(call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", player(), math.pi)
			if Chapel.promo ~= nil then
				Chapel.praise(Chapel.promo)
				return
			end
			say_now("Président : Approche. Tu veux porter nos couleurs ?", 4)
			say("Toi : Plus que tout.", 2.5)
			say("Président : Ici, on roule ensemble, on saigne ensemble, et on se tait. Toujours.", 5)
			say("Sergent d'armes : S'il parle aux flics, c'est moi qui creuse le trou.", 4)
			say("Vice-président : Il sait conduire, il sait se battre. Moi, ça me va.", 4)
			say("Président : Alors on vote. Un seul non, et il repart à pied.", 4)
			say("Vice-président : Oui.", 2)
			say("Biker : Oui.", 1.8)
			say("Bikeuse : Oui. Il a une bonne gueule de tueur.", 3)
			say("Biker : Oui.", 1.8)
			say("Sergent d'armes : ... Oui. Mais je l'ai à l'œil.", 3.5)
			say("Président : Et moi, je dis oui. C'est unanime.", 3.5)
			say("* Coup de marteau *", 2)
		end
	elseif Chapel.phase == "talk" then
		if d > 6 then
			Chapel.hint = "Reste au bout de la table : ils parlent de toi."
		else
			Chapel.hint = nil
		end
		if not talking() and Chapel.vest == nil and Chapel.pending <= 0 then
			Chapel.lay_vest()
			say(if Chapel.promo ~= nil then "Président : L'ancien gilet, c'est fini. Voilà le tien." else "Président : Ton gilet. Prends-le.", 4)
			Chapel.phase = "vest"
			goal.add(Chapel.top.x, Chapel.top.y, Chapel.top.z, false)
		end
	elseif Chapel.phase == "vest" then
		Chapel.hint = "Prends ton gilet sur la table : F."
		local to = WorldNav.dist2d(px, py, Chapel.top.x, Chapel.top.y)
		if to < 3 and Chapel.pending <= 0 then
			Runs.grab = { x = Chapel.top.x, y = Chapel.top.y, z = Chapel.top.z + 0.25, text = "PRENDRE LE GILET", run = Chapel.take }
		else
			Runs.grab = nil
		end
	elseif Chapel.phase == "after" then
		Chapel.hint = nil
		if step == "chapel" and not talking() then
			go("idle")
			say(if Chapel.promo ~= nil then "Te voilà " .. Chapel.promo .. " du Final Chapter. Tes gilets sont dans « Ma tenue »." else "Tu es chez toi, maintenant. Parle au poteau du club pour du boulot.", 5)
		end
		if step ~= "chapel" and d > 60 then
			Chapel.close()
		end
	end
end

Talk.hud(function()
	local text = Chapel.hint
	if text == nil then
		return
	end
	local ui = vise.ui
	local w, h = ui.viewport_size()
	local s = h * 0.02
	local lines = Runs.wrap(text, 44)
	local x, y = w * 0.018, h * 0.2
	ui.draw_rect(x, y, h * 0.42, s * (2 + #lines * 1.35), 0.03, 0.03, 0.04, 0.55, h * 0.005)
	ui.draw_rect(x, y, h * 0.004, s * (2 + #lines * 1.35), 0.95, 0.72, 0.13, 0.9)
	ui.draw_text_px(x + s * 0.7, y + s * 0.4, if Chapel.promo ~= nil then "NOUVEAU GRADE" else "L'ENTRÉE AU CLUB", s * 0.82, 0.95, 0.72, 0.13, 1, 2, 0)
	for i, l in lines do
		ui.draw_text_px(x + s * 0.7, y + s * (0.25 + i * 1.35), l, s * 0.86, 0.95, 0.94, 0.9, 1, 1, 0)
	end
end)

do
	local shared: any = {
		call = call, player = player, say = say, say_now = say_now, alive = alive, dist_to = dist_to, near = near, WorldNav = WorldNav, Runs = Runs, Make = Make, Money = Money,
		SPOTS = SPOTS, Biz = Biz, Bikes = Bikes, Talk = Talk, known = known, goal = goal, gps_to = gps_to, gps_off = gps_off, vehicle_of = vehicle_of, talking = talking,
		GUNS = GUNS, MECHANIC = MODEL_MEMBER_M, wall = Wash.wall, model_hash = NpcDirector.resolve_model_hash, list = Ui.list,
		member = function(): boolean
			return rank ~= "none"
		end,
		rep = function(): number
			return rep
		end,
		clock = function(): number
			return clock
		end,
		step = function(): string
			return step
		end,
		fighting = function(): boolean
			return clock < fight_until
		end,
		hold_fight = function()
			fight_until = clock + 10
		end,
		place = function(): string?
			return Gang.place()
		end,
		attack = function(ped: string)
			pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, false)
			NpcDirector.set_combat_target(ped, player())
			fight_until = clock + 10
		end,
		flee = function(ped: string)
			NpcDirector.set_flee_from_player(ped)
		end,
		face = function(ped: string)
			if vehicle_of(ped) == nil and not Gang.rest.SITS[Bar.doing(ped)] and ped ~= Bar.girl then
				pcall(call, "TASK::TASK_TURN_PED_TO_FACE_ENTITY", "h,h,i32->", ped, player(), 2500)
			end
		end,
		kind = function(ped: string): string
			local ok, model = pcall(call, "ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
			local m = if ok and type(model) == "string" then string.upper(model) else ""
			local function is(name: string): boolean
				local h = NpcDirector.resolve_model_hash(name)
				return h ~= nil and string.upper(h) == m
			end
			return if is(MODEL_LEADER) then "leader" elseif is(MODEL_GUARD) then "guard" elseif Bar.woman(ped) then "woman" else "man"
		end,
	}
	Deals = require("fc_deal")(shared)
	Deals.ui = { list = function(rows: { any }, title: string)
		Ui.list(rows, title, if title == "LE DEAL" then nil else Deals.page)
	end, side = ListMenu.side, open = ListMenu.is_open }
	shared.Deal = Deals
	shared.blips, shared.project, shared.leave_home = blips, Wash.project, leave_home
	shared.calm = function()
		fight_until = clock
	end
	shared.disown, shared.gang_faction, shared.allies = Gang.disown, gang_faction, allies
	shared.Words, shared.Gang, shared.member = Words, Gang, function(): boolean
		return rank ~= "none"
	end
	shared.all_peds, shared.Colors, shared.RANKS = all_peds, Colors, RANKS
	shared.raid_on = function(): any
		return Gang.raid ~= nil and Gang.raid.now or nil
	end
	shared.gang_group = function(): number
		return gang_group
	end
	shared.mark = function(ped: string)
		follow_blip(blips, ped, BLIP_FOE)
	end
	Runs.Escort, Runs.Crew = Escort, Crew
	require("fc_jobs")(shared)
	Gang.shop = require("fc_shop")(shared)
	Gang.shop.ui = { list = Ui.list }
	Gang.shop.main = { Menu = ListMenu, Ui = Ui, Gang = Gang, Expo = Expo, Post = Post, Bar = Bar, quit = function()
		if not Gang.everywhere and not home.on then
			quit_faction()
		end
	end }
	Chat = require("fc_talk")(shared)
	shared.Chat = Chat
	for _, l in Chat.lines.party do
		table.insert(Bar.party.JOKES, (string.gsub(l[1], "^@", "Biker")))
	end
	shared.NO_ONE, shared.MODELS = NO_ONE, { guard = MODEL_GUARD, member = MODEL_MEMBER_M }
	shared.noise = function(file: string, volume: number)
		Talk.noise(file, volume)
	end
	shared.warp = function(place: string)
		Logo.warp(place)
	end
	shared.settled = function(): boolean
		return warp == nil
	end
	shared.happened = function(what: string)
		Chat.happened(what)
	end
	shared.reward = function(amount: number, points: number)
		Money.give(amount)
		rep += points * 0.5
		save()
	end
	shared.shoot = function(ped: string, foe: string)
		if not fighting(ped, foe) then
			NpcDirector.set_combat_target(ped, foe)
		end
	end
	shared.enemy = function(ped: string)
		if gang_group ~= 0 then
			local ok, theirs = pcall(call, "PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", ped)
			if ok and type(theirs) == "number" and theirs ~= 0 and theirs ~= gang_group then
				pcall(call, "PED::SET_RELATIONSHIP_BETWEEN_GROUPS", "i32,u32,u32->", 5, theirs, gang_group)
				pcall(call, "PED::SET_RELATIONSHIP_BETWEEN_GROUPS", "i32,u32,u32->", 5, gang_group, theirs)
			end
		end
	end
	shared.friend = function(ped: string, i: number)
		if gang_group ~= 0 then
			pcall(call, "PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", ped, gang_group)
		end
		pcall(call, "VISE::_GIVE_ITEM_TO_PED", "h,u32,i32->i32", ped, GUNS[i % #GUNS + 1], 1)
		Runs.brave(ped)
		pcall(call, "PED::SET_PED_ACCURACY", "h,i32->", ped, 40)
		pcall(call, "ENTITY::SET_ENTITY_MAX_HEALTH", "h,i32->", ped, 350)
		pcall(call, "ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", ped, 350, NO_ONE, false, false)
		Runs.pose(ped, Runs.POSES[4])
	end
	shared.unfriend = function(ped: string)
		if alive(ped) then
			Runs.unpose(ped)
			NpcDirector.set_ambient_wander(ped)
		end
	end
	Gang.raid = require("fc_raid")(shared)
	Gang.raid.ui = { list = Ui.list }
	Talk.hud(Gang.raid.hud)
end

Runs.wall, Make.ray = Wash.wall, Gang.ray
Gang.rest = require("fc_rest")({
	shop = Gang.shop,
	call = call, player = player, say = say, say_now = say_now, alive = alive, dist_to = dist_to, WorldNav = WorldNav, Runs = Runs, Chapel = Chapel,
	Bar = Bar, Bikes = Bikes, allies = allies, NO_ONE = NO_ONE,
	fighting = function(): boolean
		return clock < fight_until
	end,
	step = function(): string
		return step
	end,
	place = Gang.place,
	hud = Talk.hud,
	home = function(): boolean
		return home.on
	end,
	vehicle_of = vehicle_of,
	busy = function(): boolean
		return ListMenu.is_open() or step == "chapel" or step == "job" and Runs.grab ~= nil
	end,
	clock = function(): number
		return clock
	end,
	hash = NpcDirector.resolve_model_hash, Make = Make, MODEL = MODEL_MEMBER_M,
	gesture = function(ped: string): boolean
		return Deals.gesture(ped)
	end,
})
Gang.promotion = Chapel.promotion
Gang.chapel = function()
	Chapel.start(nil)
end

step_idle = function(): boolean
	return step == "idle" and not talking()
end

local hinted = false
local watch_wait = 0.0
local link_wait = 5.0

local function tick_story(dt: number)
	step_time += dt
	if rank ~= "none" or Gang.guest then
		tick_loyalty(dt)
		move_blips(dt)
		tick_home(dt)
		Gang.tell_plugin(false)
		if tick_allies(dt) then
			expel()
			return
		end
	else
		clock += dt
		if Gang.word ~= 0 then
			Gang.tell_plugin(false)
		end
		watch_wait += dt
		if watch_wait >= 0.5 then
			watch_wait = 0
			for _, ped in bikers do
				if hit_by_player(ped) then
					expel()
					return
				end
			end
		end
	end
	link_wait += dt
	if rank ~= "none" and link_wait >= 5 then
		link_wait = 0
		set_link(1)
	end

	if step == "travel" then
		local close = near("qg", NEAR_QG_M)
		if close and not hinted then
			say_now("Va devant la porte du bar et frappe : touche d'action (F).", 6)
		end
		hinted = close
	elseif step == "meet" then
		if #bikers > 0 and #spawn_queue == 0 and cast:pending_count() == 0 then
			say("Biker : T'es perdu, toi ? Ici c'est chez le Final Chapter.", 5)
			say("Toi : Je veux entrer dans le club.", 4)
			say("Biker : Tout le monde veut entrer. On va en parler à table.", 5)
			say("Biker : Toi, tu restes dehors. On ferme la porte.", 5)
			go("talk")
		elseif #spawn_queue == 0 and cast:pending_count() == 0 and step_time > 1 then
			stop_current("Les bikers n'ont pas pu apparaître. Relance depuis le menu.")
		end
	elseif step == "talk" then
		if not talking() then
			say("Biker : Écarte-toi de la porte, on rentre.", 4)
			for i, ped in bikers do
				send_inside(i, ped)
			end
			go("enter")
		end
	elseif step == "enter" then
		local waiting = 0
		for i, ped in bikers do
			if alive(ped) and not is_inside(ped) then
				waiting += 1
				if step_time > 14 then
					local x, y, z = inside_spot(i)
					vise.log("[FC] biker " .. i .. " coincé dehors : posé à l'intérieur")
					pcall(call, "ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, x, y, z + 0.6, false, false, false, 0)
					pcall(call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", ped, false)
				end
			end
		end
		if waiting == 0 or step_time > 14.5 then
			lock_bar(true)
			say("La porte se ferme à clef. Attends dehors, tu peux bouger.", 4)
			go("wait")
		end
	elseif step == "wait" then
		if step_time >= DOOR_WAIT_S and not talking() then
			say("(À l'intérieur) Président : Asseyez-vous. On a un gars à la porte.", 5)
			say("(À l'intérieur) Sergent d'armes : Je le connais pas. Il sort d'où ?", 4.5)
			say("(À l'intérieur) Vice-président : Il est venu seul, à pied, sans trembler.", 4.5)
			say("(À l'intérieur) Sergent d'armes : Ça prouve rien. Il peut être flic.", 4.5)
			say("(À l'intérieur) Président : Alors on le teste. Prospect, et on voit ce qu'il vaut.", 5)
			say("(À l'intérieur) Président : On vote.", 3)
			say("(À l'intérieur) Vice-président : Pour.", 2.5)
			say("(À l'intérieur) Sergent d'armes : Pour. Mais je l'ai à l'œil.", 4)
			say("(À l'intérieur) Président : Pour. C'est unanime.", 3)
			say("* Coup de marteau *", 2.5)
			go("vote")
		end
	elseif step == "vote" then
		if not talking() then
			lock_bar(false)
			for _, ped in bikers do
				local x, y, z = inside_spot(2)
				NpcDirector.set_ambient_wander(ped, { x = x, y = y, z = z, radius = 4 })
			end
			accept()
		end
	elseif step == "job" then
		Runs.tick(dt)
	elseif step == "idle" and #bikers > 0 and not near("qg", 150) then
		clear_cast()
	end
end

-- Menu

local queue: { () -> () } = {}
local function later(fn: () -> ()): () -> ()
	return function()
		table.insert(queue, fn)
	end
end

local bridge = MenuBridge.new()
local page = bridge:add_menu("final_chapter", "Blood & Chrome", "Le club de bikers. En jeu, la touche Fin ouvre le menu du club.")
page:add_action("menu", "Ouvrir le menu du club", "Le même qu'avec la touche Fin.", later(Ui.quick))
page:add_action("join", "Rejoindre le club", "Te pose devant le dépôt : le club t'attend à la table.", later(start_join))
page:add_action("warp", "Téléportation au QG", "Te pose devant le Thirsty Wolf.", later(function()
	start_warp()
end))
page:add_action("abort", "Abandonner l'objectif", "Annule la mission en cours.", later(function()
	stop_current("Objectif abandonné.")
end))
page:add_action("leave", "Quitter le club", "Tu rends ton gilet. Le grade repart à zéro.", later(Ui.ask_leave))
Bikes.labels = Bikes.labels or function() end
bridge:sync(true)

-- Main loop

local sync_wait = 0.0
local last_error = ""

local function tick(dt: number)
	if vise.input.just_pressed("END") then
		if ListMenu.is_open() then
			ListMenu.close()
		elseif Gang.raid.key() then
			Ui.pause = 0.6
		elseif step == "idle" or step == "job" then
			Ui.quick()
		else
			action()
		end
	end
	while #queue > 0 do
		(table.remove(queue, 1) :: () -> ())()
	end
	blips:tick()
	ally_blips:tick()
	foe_blips:tick()
	tick_spawns(dt)
	cast:tick(dt)
	tick_warp(dt)
	Make.tick(dt)
	Colors.body_tick(dt)
	Gang.tick(dt)
	Gang.tick_gates(dt)
	Wash.tick(dt)
	tick_story(dt)
	Biz.tick(dt)
	Crew.tick(dt)
	Help.tick(dt)
	Chapel.tick(dt)
	Bar.tick(dt)
	Bar.party.tick(dt)
	Gang.rest.tick(dt)
	Expo.tick(dt)
	Post.tick(dt)
	Logo.tick(dt)
	Runs.pick_up_again()
	Runs.load_tick(dt)
	Deals.tick(dt)
	Gang.shop.tick(dt)
	Gang.raid.tick(dt)
	Chat.live(dt)
	Runs.fill(dt)
	Ui.save.tick(dt)
	Ui.tick(dt)
	tick_dressing(dt)
	tick_vest(dt)
	tick_lines(dt)
	Talk.tick(dt)
end

vise.on_tick(function(raw_dt: number)
	local dt = if raw_dt > 0 and raw_dt < 0.5 then raw_dt else 1 / 60
	Talk.frames = 0
	local ok_p, menu = pcall(call, "GRAPHICS::_IS_ANIMPOSTFX_STACKHASH_PLAYING", "u32->b", 0xF4089660)
	Talk.paused = ok_p and menu == true
	bridge:poll()
	sync_wait += dt
	if bridge:is_dirty() and sync_wait >= 0.25 then
		sync_wait = 0
		bridge:sync(false)
	end
	if not vise.native.available() then
		return
	end
	local ok, err = pcall(tick, dt)
	if not ok and tostring(err) ~= last_error then
		last_error = tostring(err)
		vise.log("[FC] erreur : " .. last_error)
	end
end)

Runs.resume = vise.storage.get("resume")

function Runs.pick_up_again()
	local back = Runs.resume
	if back == nil or Expo.ready_for <= 2 then
		return
	end
	Runs.resume = nil
	if type(back) ~= "table" or rank == "none" or step ~= "idle" or type(back.id) ~= "string" or type(back.seed) ~= "number" or type(back.at) ~= "number" then
		return
	end
	local m = Runs.find_story(back.id)
	if m == nil then
		vise.storage.set("resume", nil)
		return
	end
	vise.log("[FC] mission reprise : " .. back.id .. ", étape " .. tostring(back.at))
	local r = Runs.assemble(m, back.seed)
	r.at = math.clamp(back.at, 1, math.max(1, #r.stages))
	if type(back.load) == "string" and Runs.BAGS[back.load] ~= nil then
		Runs.load.kind = back.load
	end
	Runs.start(r, "On reprend la mission : " .. r.title .. ".")
end

if vise.storage.get("farm_moved") ~= true then
	local old = Expo.rows.farm
	if old ~= nil and not old.fixed then
		Expo.avoid = { x = old.x, y = old.y }
		Expo.rows.farm = nil
		Expo.save()
	end
	vise.storage.set("farm_moved", true)
end

vise.on_unload(function(reason: string)
	if reason == "shutdown" then
		return
	end
	Runs.closing = true
	Chapel.close()
	Gang.rest.stop()
	Runs.Hand.close()
	Gang.rest.hush.off()
	Bar.close()
	Gang.pardon_all(false)
	Gang.hush(false)
	quit_faction()
	Help.finish()
	Gang.close()
	if dressing ~= nil and not dressing.keep then
		release(dressing.coll)
	end
	Gang.tell_plugin(true)
	leave_home()
	Crew.keep_meeting()
	abort_run()
	Crew.end_offer(nil)
	wash = nil
	Wash.put_away()
	Gang.shop.focus_off()
	Gang.shop.close()
	Gang.raid.stop()
	Deals.strip()
	Deals.save()
	Expo.close()
	Post.close()
	Ui.clear()
	ListMenu.close()
	GameUI.close_all()
	for _, m in Crew.mates do
		Crew.free(m)
	end
	lock_bar(false)
	if reason ~= "reload" or vise.hot == nil then
		release(own_look)
	end
	drop_vest_load()
	if warp ~= nil then
		end_warp()
	end
end)

vise.log("[FC] Blood & Chrome v1.1.0-beta.2 charge")
