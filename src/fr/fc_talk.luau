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
		{ "@ : Alors, @A, tu tiens le coup ?", "Toi : J'ai connu pire.", "@ : Attends la semaine prochaine." },
		{ "@ : Ici, on n'abandonne personne. Même mort, on te ramène.", "Toi : C'est rassurant. Je crois." },
		{ "@ : 1982. Le club a survécu à tout : les flics, les cartels, trois ouragans.", "Toi : Et la cuisine de Bones ?", "@ : Ça, on compte encore les morts." },
		{ "@ : Ma femme veut que je raccroche.", "Toi : Et toi ?", "@ : Moi, je veux que ma femme arrête de demander." },
		{ "@ : J'ai dormi trois heures. J'ai rêvé que je dormais.", "Toi : Bois un café.", "@ : J'en ai bu neuf. C'est pour ça." },
		{ "@ : Tu sais pourquoi on roule devant les voitures au feu ?", "Toi : Pour partir les premiers ?", "@ : Pour qu'ils voient le gilet pendant deux minutes." },
		{ "@ : Un touriste m'a demandé une photo. J'ai dit oui.", "Toi : T'es devenu gentil.", "@ : J'ai gardé le téléphone." },
		{ "@ : J'ai arrêté de fumer.", "Toi : Depuis quand ?", "@ : Depuis cette clope-là. Non, celle d'après." },
		{ "@ : Le médecin m'a dit d'éviter le stress.", "Toi : Et tu lui as dit que tu faisais quoi ?", "@ : Fleuriste." },
	},
	g1 = {
		{ "@ : @N, c'est ça ? Retiens pas mon nom tout de suite. On sait pas encore si tu restes.", "Toi : Je reste.", "@ : Ils disent tous ça. Les verres sales sont là-bas." },
		{ "@ : Qui a garé sa moto devant la porte ?", "Toi : C'est pas moi.", "@ : Ici, quand on sait pas qui c'est, c'est le prospect." },
		{ "@ : Tu sais ce qu'il y a de bien avec un prospect ?", "Toi : Quoi ?", "@ : Il nettoie. Et il dit merci." },
		{ "@ : Le vieux te regarde. C'est bon signe.", "Toi : Ou alors je lui dois une bière." },
		{ "@ : Le jour où t'auras ton patch, tu pleureras. On pleure tous.", "Toi : T'as pleuré, toi ?", "@ : J'avais du gravier dans l'œil." },
		{ "@ : Dernier prospect qui a répondu au sergent, il marche avec une canne.", "Toi : Je saurai me taire.", "@ : Voilà. Continue." },
	},
	g2 = {
		{ "@ : T'as remarqué, @N ? Plus personne te demande de laver les verres.", "Toi : J'ai failli le faire ce matin. Par habitude.", "@ : Laisse. Y a des nouveaux pour ça." },
		{ "@ : Avant, je comptais les billets derrière toi.", "Toi : Et maintenant ?", "@ : Maintenant, je les compte devant toi. C'est ça, la confiance." },
		{ "@ : Tu portes nos couleurs depuis pas longtemps, et on parle déjà de toi à Vice City.", "Toi : En bien ?", "@ : En peur. C'est mieux." },
		{ "@ : J'étais contre toi, au vote. Je te le dis en face.", "Toi : Et maintenant ?", "@ : Maintenant, je prends une balle pour toi. Pas dans la jambe, j'ai déjà donné." },
	},
	g3 = {
		{ "@ : @N, y avait deux gars qui se disputaient une place au comptoir.", "Toi : Et alors ?", "@ : J'ai juste dit ton nom. Ils sont debout tous les deux, maintenant." },
		{ "@ : C'est toi qui tiens la porte, maintenant.", "Toi : Ça te gêne ?", "@ : Non. Je dors mieux. C'est la porte qui dort mal." },
		{ "@ : Ton prédécesseur, il criait tout le temps. Toi, tu dis rien.", "Toi : J'ai rien à dire.", "@ : C'est bien pire." },
		{ "@ : Les nouveaux demandent si t'as déjà souri.", "Toi : Tu leur as répondu quoi ?", "@ : Une fois. Et qu'on a jamais retrouvé le type." },
	},
	g4 = {
		{ "@ : Le président t'écoute plus que sa femme.", "Toi : Elle le sait ?", "@ : C'est elle qui me l'a dit, @N." },
		{ "@ : Si le vieux lâche le marteau un jour, c'est pour toi.", "Toi : Il le lâchera pas.", "@ : Non. Faudra lui couper la main. Je plaisante. À moitié." },
		{ "@ : Numéro deux du club... T'as un bureau, au moins ?", "Toi : J'ai une chaise à côté de la sienne.", "@ : C'est la plus chaude de la maison. Te brûle pas." },
		{ "@ : Les gars te suivent. Fais gaffe où tu les emmènes.", "Toi : Devant. Toujours devant.", "@ : C'est la bonne réponse. C'est aussi celle des morts." },
	},
	g5 = {
		{ "@ : Président @N. Ça sonne bien.", "Toi : Ça pèse, surtout.", "@ : Si un jour c'est trop lourd, tu le dis. On portera. Mais c'est toi devant." },
		{ "@ : Tu te souviens de ton premier jour ? T'avais peur de la serveuse.", "Toi : J'ai toujours peur de la serveuse.", "@ : Voilà pourquoi t'es encore en vie, @N." },
		{ "@ : Les gars veulent savoir où on va, cette année.", "Toi : Devant.", "@ : Je leur dis ça ?", "Toi : Dis-leur de faire le plein." },
		{ "@ : Quand tu parles, maintenant, la salle se tait.", "Toi : C'est le gilet.", "@ : Non. Le gilet, on l'a tous." },
		{ "@ : Y a un gamin dehors. Il veut te serrer la main.", "Toi : Dis-lui de rentrer chez lui.", "@ : C'est ce qu'on m'avait dit aussi." },
	},
	rookie = {
		{ "@ : Je peux faire quelque chose, @A ?", "Toi : Respirer moins fort.", "@ : Tout de suite." },
		{ "@ : C'est vrai ce qu'on raconte sur toi, @N ?", "Toi : On raconte quoi ?", "@ : Rien. Personne raconte rien. J'ai rien dit." },
		{ "@ : J'ai lavé toutes les motos.", "Toi : La mienne aussi ?", "@ : Deux fois, @A." },
	},
	rookie1 = {
		{ "@ : Toi aussi, t'es prospect ?", "Toi : Comme toi.", "@ : Alors la vaisselle, ce soir, on la joue à pile ou face." },
		{ "@ : Combien de temps, avant le vote ?", "Toi : Personne sait. C'est fait exprès.", "@ : Je dors avec mes bottes, du coup." },
	},
	enforcer = {
		{ "@ : J'ai mal aux mains.", "Toi : Faut taper moins fort.", "@ : Faut surtout qu'ils paient plus vite." },
		{ "@ : Y en a qui collectionnent les timbres.", "Toi : Et toi ?", "@ : Des dents. Mais je garde que les belles." },
		{ "@ : Je demande toujours poliment la première fois.", "Toi : Et la deuxième ?", "@ : Y en a jamais eu." },
	},
	captain = {
		{ "@ : Dimanche, on roule. Deux cents bornes, et personne me double.", "Toi : Et si quelqu'un te double ?", "@ : Il rentre à pied. Avec son réservoir dans les bras." },
		{ "@ : Je connais toutes les routes d'ici à Kalaga.", "Toi : Même celles qu'on prend pas ?", "@ : Surtout celles-là." },
		{ "@ : Ton phare éclaire trop haut. Tu vas éblouir les chouettes.", "Toi : Elles porteront plainte.", "@ : Règle-le, @N. Je le répéterai pas." },
	},
	treasurer = {
		{ "@ : Il manque douze dollars dans la caisse.", "Toi : C'est pas grand-chose.", "@ : C'est douze dollars. Je dors plus, @N." },
		{ "@ : T'as gardé le ticket de l'essence ?", "Toi : On est des hors-la-loi.", "@ : Des hors-la-loi qui gardent leurs tickets." },
	},
	secretary = {
		{ "@ : J'ai tout noté. Les votes, les dettes, les morts.", "Toi : Et moi, t'as noté quoi ?", "@ : Ton nom. Au crayon. Pour l'instant." },
		{ "@ : Ta signature sur le registre, @N, c'est une honte.", "Toi : J'avais deux doigts cassés.", "@ : Ça aussi, c'est noté." },
	},
	vice = {
		{ "@ : Le président décide. Moi, je fais en sorte que ça marche.", "Toi : Et quand ça marche pas ?", "@ : Alors c'est moi qui avais décidé." },
		{ "@ : Je t'ai à l'œil, @N.", "Toi : J'ai fait quelque chose ?", "@ : Pas encore. C'est pour ça que je regarde." },
	},
	equal = {
		{ "@ : On va pas se raconter d'histoires, @N. Les gars te regardent autant que moi.", "Toi : Ça te dérange ?", "@ : Ça me repose." },
		{ "@ : Quand j'ai pris ma place à la table, je savais même pas quoi faire de mes mains.", "Toi : Et tu as trouvé ?", "@ : Un verre dans l'une. L'autre sur l'arme." },
	},
	night = {
		{ "@ : La nuit, l'État est à nous.", "Toi : Et le jour ?", "@ : Le jour, on dort." },
		{ "@ : T'entends ? Les grenouilles se sont tues.", "Toi : Et alors ?", "@ : Alors quelqu'un marche dans le marais." },
		{ "@ : À cette heure-ci, y a que nous, les flics et les alligators.", "Toi : Dans quel ordre ?", "@ : Du plus gentil au moins gentil. Je te laisse deviner." },
	},
	day = {
		{ "@ : Quarante degrés et un gilet en cuir. On est vraiment des cons.", "Toi : Des cons qui ont de l'allure." },
		{ "@ : Belle journée pour rouler.", "Toi : Belle journée pour n'importe quoi.", "@ : Pour se faire arrêter aussi. Reste sous la limite avec ton sac." },
	},
	qg = {
		{ "@ : La serveuse connaît le nom de tous mes ex.", "Toi : Elle en pense quoi ?", "@ : Elle me fait des prix." },
		{ "@ : Tu vois les photos au mur ? Chaque cadre, c'est un frère qu'on a enterré.", "Toi : Y a encore de la place.", "@ : Justement. Laisse-la vide." },
		{ "@ : Doc Shotgun, sur la photo. Il soignait les gens, et il soignait les problèmes.", "Toi : Avec le même outil ?", "@ : T'as compris le surnom." },
		{ "@ : Le parking est encore dégueulasse.", "Toi : Me regarde pas comme ça." },
	},
	garage = {
		{ "@ : T'as vu l'Avarus ? Une merveille.", "Toi : Un jour, elle sera à moi.", "@ : Fais la queue. Elle commence par moi." },
		{ "@ : Une moto, ça ne ment jamais. Si elle fait du bruit, c'est qu'elle a mal.", "Toi : Et toi, quand tu fais du bruit ?", "@ : C'est le chili." },
		{ "@ : Quelqu'un a rangé mes clés par taille. Qui a fait ça ?", "Toi : C'est mieux, non ?", "@ : Je trouve plus rien. Je vais tuer quelqu'un." },
	},
	depot = {
		{ "@ : Touche à rien. Respire pas trop fort non plus.", "Toi : C'est si dangereux ?", "@ : Demande au dernier. Enfin, à ce qui reste." },
		{ "@ : Officiellement, on vend du ciment.", "Toi : Et on en vend ?", "@ : Une fois. Le client était surpris." },
		{ "@ : Si l'inspecteur du travail passe, tu cours.", "Toi : Vers où ?", "@ : Vers lui. Faut pas qu'il ressorte." },
	},
	farm = {
		{ "@ : L'air de la campagne, les oiseaux, les plants...", "Toi : Les barbelés.", "@ : Ça tient les vaches. Et les voisins." },
		{ "@ : Le fermier parle à ses plantes.", "Toi : Elles répondent ?", "@ : À la bonne dose, oui." },
	},
	road = {
		{ "@ : Ici, on n'est pas chez nous. Garde les yeux ouverts.", "Toi : J'ai même ceux de derrière." },
		{ "@ : Trois cents bornes, et pas un seul flic. J'aime pas ça.", "Toi : T'aimes jamais rien.", "@ : C'est pour ça que je suis vivant." },
	},
	won = {
		{ "@ : On m'a raconté ta dernière mission. Propre.", "Toi : Presque propre.", "@ : Presque, c'est le mot. Change de chemise." },
		{ "@ : C'est toi qui as réglé cette histoire ? Le vieux a souri.", "Toi : Il sait faire ça ?", "@ : Ça nous a tous inquiétés." },
		{ "@ : T'as fait du bon boulot. Je te le dirai pas deux fois.", "Toi : Tu peux répéter ?", "@ : Dégage." },
	},
	raid = {
		{ "@ : T'as vu leur tête quand on a ouvert le feu ?", "Toi : J'ai surtout vu leur dos.", "@ : C'est ça que je préfère." },
		{ "@ : J'ai compté onze trous dans le mur.", "Toi : On rebouche ?", "@ : Jamais. Ça fait parler les touristes." },
		{ "@ : T'es resté. D'autres auraient couru.", "Toi : J'avais pas fini ma bière.", "@ : Voilà. Ça, c'est un frère." },
	},
	lost = {
		{ "@ : J'ai su que ça a mal tourné.", "Toi : Ça arrivera plus.", "@ : Ça arrivera. L'important, c'est d'être encore là pour le raconter." },
		{ "@ : Tout le monde se plante. Moi, une fois, j'ai braqué la mauvaise banque.", "Toi : Y a des bonnes banques ?", "@ : Celle-là, le directeur, c'était mon beau-frère." },
	},
	dry = {
		{ "@ : Le bar est vide. Plus une goutte. Tu te rends compte ?", "Toi : Je vais aller chercher des caisses.", "@ : Vite. Y en a un qui a commencé à boire de l'eau." },
	},
	hot = {
		{ "@ : Un gars des stups pose des questions sur toi.", "Toi : Il a l'air de quoi ?", "@ : D'un gars qui a ta photo. Va voir Cole." },
	},
	carry = {
		{ "@ : T'as un beau sac. Il sent bon, ton sac.", "Toi : Touche pas à mon sac.", "@ : Je touche pas. Je renifle." },
	},
	story = {
		{ "@ : Un hiver, on a roulé jusqu'à Kalaga sous la pluie. Dix-huit motos.", "@ : À l'arrivée, on était dix-sept. On a fait demi-tour.", "Toi : Et vous l'avez trouvé ?", "@ : Dans un motel, au chaud, avec la patronne. On l'a frappé. Puis on a pris des chambres." },
		{ "@ : Le premier président a gagné ce bar au poker.", "@ : Il avait une paire de deux. L'autre avait un brelan.", "Toi : Alors comment il a gagné ?", "@ : L'autre avait un brelan. Le président avait un fusil." },
		{ "@ : Un fédéral s'est infiltré ici pendant onze mois.", "@ : Il roulait bien, il buvait bien. On l'aimait, ce con.", "Toi : Et après ?", "@ : Il a démissionné du FBI. C'est lui qui fait les comptes, maintenant. Non, je déconne. Il est dans le marais." },
		{ "@ : Un jour, un alligator est entré par la porte de derrière.", "@ : Personne a bougé. Le sergent lui a servi une bière.", "Toi : Il l'a bue ?", "@ : Il a mangé le verre. On l'a gardé trois semaines." },
		{ "@ : J'ai été marié quatre fois. Deux fois avec la même.", "Toi : Pourquoi la deuxième ?", "@ : Elle avait gardé ma moto." },
	},
	advice = {
		{ "Toi : T'as un conseil pour moi ?", "@ : Ne ravitaille jamais en retard. Un bar sans bière, c'est une salle d'attente." },
		{ "Toi : Un conseil ?", "@ : Au rendez-vous, compte leurs mains. Si y en a une de moins que prévu, tire." },
		{ "Toi : Un conseil ?", "@ : Avec les gros clients, demande plus quand ils te connaissent. Pas avant. Avant, ils se vexent." },
		{ "Toi : Un conseil ?", "@ : Change de coin quand tu vends. Au bout de dix clients, même les pigeons te balancent." },
		{ "Toi : Un conseil ?", "@ : Garde la moto tournée vers la sortie. Toujours." },
		{ "Toi : Un conseil ?", "@ : Quand le vieux se tait, tu te tais. Quand il rit, tu te méfies." },
		{ "Toi : Un conseil ?", "@ : Achète ta part dans les affaires. L'argent qui dort au club, il travaille mieux que toi." },
	},
	smoke = {
		{ "Toi : Tiens. Prends-en une.", "@ : T'es un bon, toi. Mon médecin te déteste déjà." },
		{ "Toi : Une clope ?", "@ : Je te la rends demain.", "Toi : Tu m'en dois quarante." },
		{ "Toi : Sers-toi.", "@ : Je prends le paquet. C'est ça, la fraternité." },
	},
	tease = {
		{ "Toi : Ta moto fait un bruit de tondeuse.", "@ : Ta mère m'a dit la même chose.", "Toi : ... Bien joué." },
		{ "Toi : T'as pris du ventre, non ?", "@ : C'est du muscle au repos." },
		{ "Toi : C'est toi qui sens comme ça ?", "@ : C'est le cuir. Et un peu moi." },
		{ "Toi : On m'a dit que t'avais fui, à Gellhorn.", "@ : J'ai contourné. Très vite. Dans l'autre sens." },
	},
	boss = {
		{ "@ : Assieds-toi. Non, reste debout. J'aime bien voir qui tremble.", "Toi : Je tremble pas.", "@ : Je vois. C'est ça qui m'inquiète." },
		{ "@ : J'ai enterré plus d'amis que tu n'en auras jamais.", "Toi : Je ferai en sorte de pas m'ajouter à la liste.", "@ : Personne le fait exprès, petit." },
		{ "@ : Un club, c'est pas des motos. C'est des gens qui viennent quand tu appelles à trois heures du matin.", "Toi : Je viendrai.", "@ : Je sais. Sinon, tu serais pas là." },
		{ "@ : L'argent, ça va, ça vient. Le respect, ça part qu'une fois.", "Toi : Je m'en souviendrai." },
	},
	sergeant = {
		{ "@ : T'as les mains propres. C'est louche.", "Toi : Je les ai lavées.", "@ : Exactement ce que dirait un type qui a quelque chose à cacher." },
		{ "@ : J'ai compté les armes ce matin. Il en manque zéro.", "Toi : C'est bien, non ?", "@ : D'habitude, il en manque deux. Quelqu'un prépare un truc." },
		{ "@ : Si un jour je te dis « couche-toi », tu réfléchis pas.", "Toi : Je me couche.", "@ : Voilà. Ceux qui ont demandé pourquoi, ils sont au mur." },
	},
	woman = {
		{ "@ : Un type au feu rouge m'a demandé si la moto était à mon mari.", "Toi : T'as répondu quoi ?", "@ : Que son nez, il était à lui. Plus maintenant." },
		{ "@ : Je roule depuis mes quatorze ans. Et toi ?", "Toi : Depuis moins longtemps.", "@ : Ça se voit dans les virages." },
	},
}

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
