--!strict
-- Conversations with club members.
return function(E: any): any
local call = E.call
local Chat: any = { names = {} :: { [string]: string }, used = {} :: { [string]: number }, turn = {} :: { [string]: number }, news = nil :: string?, news_at = -1000.0, gave = -1000.0 }

local NICKS = {
	man = { "Tank", "Rooster", "Bones", "Diesel", "Preacher", "Gator", "Smokey", "Hammer", "Whiskey", "Crow", "Shovel", "Lucky", "Moose", "Razor", "Dutch", "Sarge", "Pops", "Spider", "Grizz", "Rusty" },
	woman = { "Roxy", "Viper", "Cherry", "Dixie", "Raven", "Jolene", "Storm", "Trigger" },
}

local LINES: { [string]: { { string } } } = {
	any = {
		{ "@ : So, @A, holding up?", "You : I've seen worse.", "@ : Wait till next week." },
		{ "@ : Nobody gets left behind here. Even dead, we bring you home.", "You : That's comforting. I think." },
		{ "@ : 1982. This club survived everything: cops, cartels, three hurricanes.", "You : And Bones's cooking?", "@ : On that one, we're still counting bodies." },
		{ "@ : My wife wants me to hang it up.", "You : And you?", "@ : Me, I want my wife to stop asking." },
		{ "@ : Slept three hours. Dreamed I was sleeping.", "You : Have a coffee.", "@ : I had nine. That's the problem." },
		{ "@ : Know why we pull up in front of the cars at red lights?", "You : To be first off the line?", "@ : So they get to look at the vest for two minutes." },
		{ "@ : A tourist asked me for a picture. I said yes.", "You : You're getting soft.", "@ : I kept the phone." },
		{ "@ : I quit smoking.", "You : Since when?", "@ : Since this one. No, the next one." },
		{ "@ : The doctor told me to avoid stress.", "You : And what did you tell him you do?", "@ : Florist." },
	},
	g1 = {
		{ "@ : @N, right? Don't bother learning my name yet. We don't know if you're staying.", "You : I'm staying.", "@ : They all say that. Dirty glasses are over there." },
		{ "@ : Who parked their bike in front of the door?", "You : Wasn't me.", "@ : Around here, when nobody knows who did it, the prospect did it." },
		{ "@ : You know what's great about a prospect?", "You : What?", "@ : He cleans. And he says thank you." },
		{ "@ : The old man's watching you. That's a good sign.", "You : Or I owe him a beer." },
		{ "@ : The day you get your patch, you'll cry. We all do.", "You : Did you?", "@ : I had gravel in my eye." },
		{ "@ : Last prospect who talked back to the sergeant walks with a cane.", "You : I know how to shut up.", "@ : There you go. Keep it up." },
	},
	g2 = {
		{ "@ : Notice anything, @N? Nobody asks you to wash the glasses anymore.", "You : I almost did it this morning. Habit.", "@ : Leave it. We've got new guys for that." },
		{ "@ : I used to count the money after you.", "You : And now?", "@ : Now I count it in front of you. That's what trust is." },
		{ "@ : You haven't worn our colors long, and they already talk about you in Vice City.", "You : Good things?", "@ : Scared things. Even better." },
		{ "@ : I voted against you. I'm telling you to your face.", "You : And now?", "@ : Now I'd take a bullet for you. Not in the leg, I've done that one." },
	},
	g3 = {
		{ "@ : @N, two guys were fighting over a seat at the bar.", "You : So?", "@ : I just said your name. Now they're both standing." },
		{ "@ : You're the one holding the door now.", "You : That bother you?", "@ : No. I sleep better. It's the door that doesn't." },
		{ "@ : The one before you yelled all day. You don't say a word.", "You : Nothing to say.", "@ : That's much worse." },
		{ "@ : The new guys want to know if you've ever smiled.", "You : What did you tell them?", "@ : Once. And that we never found the guy." },
	},
	g4 = {
		{ "@ : The president listens to you more than to his wife.", "You : Does she know?", "@ : She's the one who told me, @N." },
		{ "@ : If the old man ever lets go of that gavel, it's yours.", "You : He won't let go.", "@ : No. We'd have to cut his hand off. I'm joking. Half joking." },
		{ "@ : Number two in the club... You get an office, at least?", "You : I get the chair next to his.", "@ : Hottest seat in the house. Don't get burned." },
		{ "@ : The guys follow you. Watch where you take them.", "You : Forward. Always forward.", "@ : That's the right answer. It's also what the dead ones said." },
	},
	g5 = {
		{ "@ : President @N. Has a nice ring to it.", "You : It's heavy, mostly.", "@ : If it ever gets too heavy, say so. We'll carry it. But you ride up front." },
		{ "@ : Remember your first day? You were scared of the barmaid.", "You : I'm still scared of the barmaid.", "@ : And that's why you're still alive, @N." },
		{ "@ : The guys want to know where we're headed this year.", "You : Forward.", "@ : That's what I tell them?", "You : Tell them to fill up." },
		{ "@ : When you talk now, the room goes quiet.", "You : It's the vest.", "@ : No. We all have the vest." },
		{ "@ : There's a kid outside. Wants to shake your hand.", "You : Tell him to go home.", "@ : That's what they told me too." },
	},
	rookie = {
		{ "@ : Anything I can do, @A?", "You : Breathe quieter.", "@ : Right away." },
		{ "@ : Is it true what they say about you, @N?", "You : What do they say?", "@ : Nothing. Nobody says anything. I didn't say anything." },
		{ "@ : I washed all the bikes.", "You : Mine too?", "@ : Twice, @A." },
	},
	rookie1 = {
		{ "@ : You're a prospect too?", "You : Same as you.", "@ : Then we flip a coin for the dishes tonight." },
		{ "@ : How long until they vote?", "You : Nobody knows. That's the point.", "@ : So that's why I sleep in my boots." },
	},
	enforcer = {
		{ "@ : My hands hurt.", "You : Hit softer.", "@ : They should pay faster." },
		{ "@ : Some people collect stamps.", "You : And you?", "@ : Teeth. But I only keep the nice ones." },
		{ "@ : I always ask nicely the first time.", "You : And the second time?", "@ : There's never been one." },
	},
	captain = {
		{ "@ : Sunday, we ride. A hundred and twenty miles, and nobody passes me.", "You : What if somebody does?", "@ : He walks home. Carrying his gas tank." },
		{ "@ : I know every road from here to Kalaga.", "You : Even the ones we don't take?", "@ : Especially those." },
		{ "@ : Your headlight's too high. You'll blind the owls.", "You : They can press charges.", "@ : Fix it, @N. I won't say it twice." },
	},
	treasurer = {
		{ "@ : We're twelve dollars short.", "You : That's not much.", "@ : It's twelve dollars. I can't sleep, @N." },
		{ "@ : Did you keep the gas receipt?", "You : We're outlaws.", "@ : Outlaws who keep their receipts." },
	},
	secretary = {
		{ "@ : I wrote it all down. Votes, debts, deaths.", "You : What did you put for me?", "@ : Your name. In pencil. For now." },
		{ "@ : Your signature in the book, @N, is a disgrace.", "You : I had two broken fingers.", "@ : That's written down too." },
	},
	vice = {
		{ "@ : The president decides. I make sure it works.", "You : And when it doesn't?", "@ : Then I'm the one who decided." },
		{ "@ : I've got my eye on you, @N.", "You : Did I do something?", "@ : Not yet. That's why I'm watching." },
	},
	equal = {
		{ "@ : Let's be honest, @N. The guys look at you as much as they look at me.", "You : That bother you?", "@ : It's a relief." },
		{ "@ : When I got my seat at the table, I didn't even know what to do with my hands.", "You : Did you figure it out?", "@ : A glass in one. The other on the gun." },
	},
	night = {
		{ "@ : At night, this state is ours.", "You : And in the daytime?", "@ : In the daytime, we sleep." },
		{ "@ : Hear that? The frogs went quiet.", "You : So?", "@ : So somebody's walking in the swamp." },
		{ "@ : At this hour, it's just us, the cops and the gators.", "You : In what order?", "@ : Nicest to meanest. I'll let you guess." },
	},
	day = {
		{ "@ : Hundred degrees and a leather vest. We really are idiots.", "You : Good-looking idiots." },
		{ "@ : Nice day for a ride.", "You : Nice day for anything.", "@ : For getting pulled over too. Stay under the limit with that bag." },
	},
	qg = {
		{ "@ : The bartender knows all my exes by name.", "You : What does she think of them?", "@ : She gives me discounts." },
		{ "@ : See the pictures on the wall? Every frame is a brother we buried.", "You : There's still some room.", "@ : Exactly. Leave it empty." },
		{ "@ : Doc Shotgun, in that picture. He fixed people, and he fixed problems.", "You : With the same tool?", "@ : Now you get the nickname." },
		{ "@ : The parking lot's filthy again.", "You : Don't look at me like that." },
	},
	garage = {
		{ "@ : Seen the Avarus? A work of art.", "You : One day she'll be mine.", "@ : Get in line. It starts with me." },
		{ "@ : A bike never lies. If she makes a noise, she's hurting.", "You : And when you make a noise?", "@ : That's the chili." },
		{ "@ : Somebody sorted my wrenches by size. Who did that?", "You : That's better, isn't it?", "@ : I can't find a thing. I'm going to kill somebody." },
	},
	depot = {
		{ "@ : Don't touch anything. Don't breathe too hard either.", "You : Is it that dangerous?", "@ : Ask the last guy. What's left of him." },
		{ "@ : Officially, we sell cement.", "You : Do we actually sell any?", "@ : Once. The customer was surprised." },
		{ "@ : If the labor inspector shows up, you run.", "You : Which way?", "@ : At him. He can't walk back out." },
	},
	farm = {
		{ "@ : Country air, birds, plants...", "You : Barbed wire.", "@ : Keeps the cows in. And the neighbors out." },
		{ "@ : The farmer talks to his plants.", "You : Do they answer?", "@ : At the right dose, yeah." },
	},
	road = {
		{ "@ : This isn't our ground. Keep your eyes open.", "You : Even the ones in the back of my head." },
		{ "@ : Two hundred miles and not one cop. I don't like it.", "You : You never like anything.", "@ : That's why I'm alive." },
	},
	won = {
		{ "@ : Heard about your last job. Clean.", "You : Almost clean.", "@ : Almost is the word. Change your shirt." },
		{ "@ : You're the one who handled that mess? The old man smiled.", "You : He can do that?", "@ : It worried all of us." },
		{ "@ : You did good work. I won't say it twice.", "You : Can you say that again?", "@ : Get lost." },
	},
	raid = {
		{ "@ : You see their faces when we opened up?", "You : Mostly saw their backs.", "@ : That's my favorite side." },
		{ "@ : I counted eleven holes in the wall.", "You : Do we patch them?", "@ : Never. Gives the tourists something to talk about." },
		{ "@ : You stayed. Others would've run.", "You : I hadn't finished my beer.", "@ : There. That's a brother." },
	},
	lost = {
		{ "@ : I heard it went south.", "You : Won't happen again.", "@ : It will. What matters is being around to tell the story." },
		{ "@ : Everybody screws up. Me, I once robbed the wrong bank.", "You : There are right banks?", "@ : That one, the manager was my brother-in-law." },
	},
	dry = {
		{ "@ : The bar's empty. Not a drop. Can you believe it?", "You : I'll go get some cases.", "@ : Hurry. One of the guys started drinking water." },
	},
	hot = {
		{ "@ : Some narc is asking questions about you.", "You : What does he look like?", "@ : Like a guy with your picture. Go see Cole." },
	},
	carry = {
		{ "@ : Nice bag. Smells good, your bag.", "You : Hands off my bag.", "@ : I'm not touching. I'm sniffing." },
	},
	story = {
		{ "@ : One winter, we rode to Kalaga in the rain. Eighteen bikes.", "@ : When we got there, we were seventeen. We turned around.", "You : Did you find him?", "@ : In a motel, nice and warm, with the owner. We hit him. Then we got rooms." },
		{ "@ : The first president won this bar at poker.", "@ : He had a pair of twos. The other guy had three of a kind.", "You : So how did he win?", "@ : The other guy had three of a kind. The president had a shotgun." },
		{ "@ : A fed went undercover in here for eleven months.", "@ : He rode well, he drank well. We loved the bastard.", "You : And then?", "@ : He quit the FBI. He does our books now. No, I'm kidding. He's in the swamp." },
		{ "@ : One day, a gator walked in through the back door.", "@ : Nobody moved. The sergeant poured him a beer.", "You : Did he drink it?", "@ : He ate the glass. We kept him three weeks." },
		{ "@ : I've been married four times. Twice to the same woman.", "You : Why the second time?", "@ : She'd kept my bike." },
	},
	advice = {
		{ "You : Got any advice for me?", "@ : Never resupply late. A bar without beer is a waiting room." },
		{ "You : Any advice?", "@ : At a meeting, count their hands. If there's one less than there should be, shoot." },
		{ "You : Any advice?", "@ : With the big buyers, ask for more once they know you. Not before. Before, they get offended." },
		{ "You : Any advice?", "@ : Change corners when you sell. After ten customers, even the pigeons rat you out." },
		{ "You : Any advice?", "@ : Park the bike facing the exit. Always." },
		{ "You : Any advice?", "@ : When the old man goes quiet, you go quiet. When he laughs, watch out." },
		{ "You : Any advice?", "@ : Buy your share in the businesses. Money sleeping at the club works harder than you do." },
	},
	smoke = {
		{ "You : Here. Have one.", "@ : You're all right. My doctor hates you already." },
		{ "You : Smoke?", "@ : I'll pay you back tomorrow.", "You : You owe me forty." },
		{ "You : Help yourself.", "@ : I'm taking the pack. That's brotherhood." },
	},
	tease = {
		{ "You : Your bike sounds like a lawn mower.", "@ : Your mother told me the same thing.", "You : ... Well played." },
		{ "You : You put on some weight, didn't you?", "@ : It's muscle at rest." },
		{ "You : Is that you, that smell?", "@ : It's the leather. And a little bit me." },
		{ "You : Heard you ran, back in Gellhorn.", "@ : I went around. Very fast. The other way." },
	},
	boss = {
		{ "@ : Sit down. No, stay standing. I like to see who's shaking.", "You : I'm not shaking.", "@ : I see that. That's what worries me." },
		{ "@ : I've buried more friends than you'll ever have.", "You : I'll try not to join the list.", "@ : Nobody does it on purpose, kid." },
		{ "@ : A club isn't motorcycles. It's people who show up when you call at three in the morning.", "You : I'll show up.", "@ : I know. Otherwise you wouldn't be here." },
		{ "@ : Money comes and goes. Respect only leaves once.", "You : I'll remember that." },
	},
	sergeant = {
		{ "@ : Your hands are clean. That's suspicious.", "You : I washed them.", "@ : Exactly what a guy with something to hide would say." },
		{ "@ : Counted the guns this morning. Zero missing.", "You : That's good, right?", "@ : Usually two are missing. Somebody's planning something." },
		{ "@ : If I ever tell you \"get down\", you don't think.", "You : I get down.", "@ : Right. The ones who asked why are on the wall." },
	},
	woman = {
		{ "@ : Some guy at a red light asked if this was my husband's bike.", "You : What did you tell him?", "@ : That his nose was his. Not anymore." },
		{ "@ : I've been riding since I was fourteen. You?", "You : Not that long.", "@ : It shows in the corners." },
	},
}

local GATE: { { string } } = {
	{ "Biker : Open up, it's the prospect, @N!", "Biker : It's only @N. Open up, and hide the good bottle." },
	{ "Biker : Open up, it's @N, that's family!", "Biker : It's @N. Open up before the honking starts." },
	{ "Biker : Open up, it's @G, @N!", "Biker : Hide the dice, it's @N!" },
	{ "Biker : Open up, it's @G, @N!", "Biker : Here's @N. Move it, you don't keep number two waiting." },
	{ "Biker : Open up! It's @G!", "Biker : @N's here! Kill the music and clean up this mess!" },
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
	{ "the prospect", "a brother", "the Sergeant-at-Arms", "the Vice President", "the President" },
	{ "the prospect", "a sister", "the Sergeant-at-Arms", "the Vice President", "the President" },
}
local CALLS = {
	{ "prospect", "brother", "Sarge", "boss", "Prez" },
	{ "prospect", "sister", "Sarge", "boss", "Prez" },
}
local INSTEAD = { [3] = "Enforcer", [4] = "Road Captain", [5] = "Vice President" }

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
		text = string.gsub(text, "the prospect", "@G")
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
		return "President", role
	elseif role == "vice" then
		return "Vice President", role
	elseif role == "sergeant" then
		return "Sergeant-at-Arms", role
	end
	local woman = kind == "woman"
	local name = Chat.nick(ped, woman)
	E.Talk.tints[name] = E.Talk.tints[if woman then "Lady Biker" else "Biker"]
	return name, if role ~= "" then role else kind
end

local SHOWN = { prospect = "PROSPECT", enforcer = "ENFORCER", captain = "ROAD CAPTAIN", secretary = "SECRETARY", treasurer = "TREASURER" } :: { [string]: string }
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
		{ text = "What's new?", note = "What's going on at the club and around.", run = function()
			Chat.talk(ped)
		end },
		row("Any advice?", "advice", "The old-timers know things."),
		row("Tell me a story", "story", "Almost all of them are true."),
	} :: { any }
	if kind ~= "president" then
		table.insert(rows, row("Offer a smoke", "smoke", "Costs nothing, and it counts."))
		table.insert(rows, row("Give him a hard time", "tease", "He'll give it right back."))
	end
	E.list(rows, string.upper(who), back)
end

return Chat
end
