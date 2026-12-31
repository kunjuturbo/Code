--!strict
-- Every number worth tuning lives here. Shared by server and client.

export type Egg = { name: string, model: string, color: Color3 }
export type Animal = { name: string, model: string, rarity: number, luck: number, income: number }

local rgb = Color3.fromRGB

local Config = {}

Config.FLOOR_Y = 0.201 -- top of the pen floors
Config.START_EGGS = 3
Config.MAX_EGGS = 12
local FIRST_MAX_EGGS = 6 -- on the floor at once, one more with every Spawn Rate level
Config.TOUCH_DISTANCE = 4.6 -- how close you run to an egg to grab it or merge it
local SELL_SECONDS = 30 -- an animal sells for this many seconds of its cash
local STALL_REACH = 18 -- studs from the middle of the stall where they can sell

-- Worst to best. The position in this list is the egg's level.
Config.EGGS = {
	{ name = "Egg", model = "BaseEgg_Rig", color = rgb(235, 235, 225) },
	{ name = "Leaf Egg", model = "Nature_Egg", color = rgb(110, 230, 70) },
	{ name = "Bunny Egg", model = "Bunny_Egg", color = rgb(255, 180, 215) },
	{ name = "Cat Egg", model = "Ear_Egg", color = rgb(255, 170, 170) },
	{ name = "Dog Egg", model = "Dog_Egg", color = rgb(240, 190, 120) },
	{ name = "Fox Egg", model = "Fox_Egg", color = rgb(255, 150, 60) },
	{ name = "Bear Egg", model = "Bear_Egg", color = rgb(200, 135, 80) },
	{ name = "Owl Egg", model = "Owl_Egg", color = rgb(205, 170, 120) },
	{ name = "Acorn Egg", model = "Acorn_Egg", color = rgb(255, 190, 110) },
	{ name = "Elephant Egg", model = "Elephant_Egg", color = rgb(175, 185, 205) },
	{ name = "Giraffe Egg", model = "Giraffe_Egg", color = rgb(255, 200, 90) },
	{ name = "Lion Egg", model = "Lion_Egg", color = rgb(255, 180, 60) },
	{ name = "Tiger Egg", model = "Tiger_Egg", color = rgb(255, 140, 40) },
	{ name = "Water Egg", model = "Water_Egg", color = rgb(70, 160, 255) },
	{ name = "Coral Egg", model = "Coral_Egg", color = rgb(255, 130, 120) },
	{ name = "Whale Egg", model = "Whale_Egg", color = rgb(90, 150, 230) },
	{ name = "Shark Egg", model = "Shark_Egg", color = rgb(130, 170, 210) },
	{ name = "Toadstool Egg", model = "Toadstool_Egg", color = rgb(255, 85, 85) },
	{ name = "Frog Egg", model = "Frog_Egg", color = rgb(190, 255, 120) },
	{ name = "Moth Egg", model = "Moth_Egg", color = rgb(225, 185, 140) },
	{ name = "Fairy Egg", model = "Fairy_Egg", color = rgb(255, 150, 150) },
	{ name = "Bee Egg", model = "Bee_Egg", color = rgb(255, 210, 50) },
	{ name = "Honey Egg", model = "Honey_Egg", color = rgb(255, 185, 40) },
	{ name = "Wasp Egg", model = "Wasp_Egg", color = rgb(255, 130, 90) },
	{ name = "Queen Bee Egg", model = "Queen_Bee_Egg", color = rgb(255, 230, 110) },
	{ name = "Ice Egg", model = "Ice_Egg", color = rgb(110, 210, 255) },
	{ name = "Penguin Egg", model = "Penguin_Egg", color = rgb(150, 170, 255) },
	{ name = "Wolf Egg", model = "Wolf_Egg", color = rgb(170, 190, 220) },
	{ name = "Diamond Egg", model = "Diamond_Egg", color = rgb(140, 240, 255) },
	{ name = "Candy Egg", model = "Candy_Egg", color = rgb(255, 140, 210) },
	{ name = "Choco Egg", model = "Chocolate_Egg", color = rgb(190, 120, 75) },
	{ name = "Bubblegum Egg", model = "Bubblegum_Egg", color = rgb(255, 150, 215) },
	{ name = "Mint Egg", model = "Mint_Egg", color = rgb(150, 255, 200) },
	{ name = "Butterfly Egg", model = "Butterfly_Egg", color = rgb(255, 150, 230) },
	{ name = "Magic Egg", model = "Magical_Egg", color = rgb(180, 110, 255) },
	{ name = "Amethyst Egg", model = "Amethyst_Egg", color = rgb(225, 130, 255) },
	{ name = "Crystal Egg", model = "Crystal_Egg", color = rgb(215, 120, 255) },
	{ name = "Monkey Egg", model = "Monkey_Egg", color = rgb(255, 205, 150) },
	{ name = "Panther Egg", model = "Panther_Egg", color = rgb(115, 115, 170) },
	{ name = "Parrot Egg", model = "Parrot_Egg", color = rgb(255, 235, 130) },
	{ name = "Idol Egg", model = "Idol_Egg", color = rgb(150, 255, 180) },
	{ name = "Poison Egg", model = "Poison_Egg", color = rgb(150, 240, 60) },
	{ name = "Snake Egg", model = "Snake_Egg", color = rgb(130, 220, 80) },
	{ name = "Slime Egg", model = "Slime_Egg", color = rgb(200, 255, 90) },
	{ name = "Radioactive Egg", model = "Radioactive_Egg", color = rgb(210, 255, 70) },
	{ name = "Spider Egg", model = "Spider_Egg", color = rgb(170, 110, 210) },
	{ name = "Pumpkin Egg", model = "Pumpkin_Egg", color = rgb(255, 140, 40) },
	{ name = "Zombie Egg", model = "Zombie_Egg", color = rgb(130, 200, 120) },
	{ name = "Spooky Egg", model = "Halloween_Egg", color = rgb(190, 100, 255) },
	{ name = "Ghost Egg", model = "Ghost_Egg", color = rgb(215, 225, 255) },
	{ name = "Raptor Egg", model = "Raptor_Egg", color = rgb(165, 255, 140) },
	{ name = "Rex Egg", model = "Rex_Egg", color = rgb(255, 175, 125) },
	{ name = "Fossil Egg", model = "Fossil_Egg", color = rgb(255, 225, 170) },
	{ name = "Ancient Egg", model = "Ancient_Egg", color = rgb(210, 190, 130) },
	{ name = "Lava Egg", model = "Lava_Egg", color = rgb(255, 120, 40) },
	{ name = "Magma Egg", model = "Magma_Egg", color = rgb(255, 120, 50) },
	{ name = "Fire Egg", model = "Fire_Egg", color = rgb(255, 90, 40) },
	{ name = "Phoenix Egg", model = "Phoenix_Egg", color = rgb(255, 140, 70) },
	{ name = "Storm Egg", model = "Storm_Egg", color = rgb(160, 170, 225) },
	{ name = "Cloud Egg", model = "Cloud_Egg", color = rgb(220, 235, 255) },
	{ name = "Electric Egg", model = "Electric_Egg", color = rgb(255, 235, 70) },
	{ name = "Thunderbird Egg", model = "Thunderbird_Egg", color = rgb(255, 235, 110) },
	{ name = "Sky Egg", model = "Sky_Egg", color = rgb(150, 215, 255) },
	{ name = "Feather Egg", model = "Feather_Egg", color = rgb(190, 235, 255) },
	{ name = "Pirate Egg", model = "Pirate_Egg", color = rgb(220, 90, 80) },
	{ name = "Pegasus Egg", model = "Pegasus_Egg", color = rgb(195, 220, 255) },
	{ name = "Rainbow Egg", model = "Rainbow_Egg", color = rgb(255, 120, 200) },
	{ name = "Sunshine Egg", model = "Sunshine_Egg", color = rgb(255, 235, 90) },
	{ name = "Prism Egg", model = "Prism_Egg", color = rgb(255, 150, 225) },
	{ name = "Unicorn Egg", model = "Unicorn_Egg", color = rgb(255, 170, 235) },
	{ name = "Balloon Egg", model = "Balloon_Egg", color = rgb(255, 85, 130) },
	{ name = "Ninja Egg", model = "Ninja_Egg", color = rgb(230, 70, 90) },
	{ name = "Robot Egg", model = "Robot_Egg", color = rgb(170, 200, 230) },
	{ name = "Hero Egg", model = "Super_Hero_Egg", color = rgb(255, 80, 80) },
	{ name = "Neon Egg", model = "Neon_Egg", color = rgb(255, 70, 220) },
	{ name = "Laser Egg", model = "Laser_Egg", color = rgb(130, 255, 170) },
	{ name = "Disco Egg", model = "Disco_Egg", color = rgb(255, 160, 255) },
	{ name = "Glow Egg", model = "Glow_Egg", color = rgb(100, 255, 225) },
	{ name = "Cyber Egg", model = "Cyber_Egg", color = rgb(60, 240, 230) },
	{ name = "Android Egg", model = "Android_Egg", color = rgb(255, 150, 205) },
	{ name = "Glitch Egg", model = "Glitch_Egg", color = rgb(130, 255, 255) },
	{ name = "Holo Egg", model = "Holographic_Egg", color = rgb(150, 255, 240) },
	{ name = "Moon Egg", model = "Moon_Egg", color = rgb(165, 175, 215) },
	{ name = "Moon Rabbit Egg", model = "Moon_Rabbit_Egg", color = rgb(185, 195, 255) },
	{ name = "Astro Egg", model = "Astro_Egg", color = rgb(205, 220, 255) },
	{ name = "Rover Egg", model = "Rover_Egg", color = rgb(255, 225, 165) },
	{ name = "Mars Egg", model = "Mars_Egg", color = rgb(240, 110, 60) },
	{ name = "Dust Egg", model = "Dust_Egg", color = rgb(255, 150, 95) },
	{ name = "Crimson Egg", model = "Crimson_Egg", color = rgb(255, 130, 110) },
	{ name = "Ruby Egg", model = "Ruby_Egg", color = rgb(255, 110, 95) },
	{ name = "Asteroid Egg", model = "Asteroid_Egg", color = rgb(205, 175, 150) },
	{ name = "Meteor Egg", model = "Meteor_Egg", color = rgb(255, 205, 120) },
	{ name = "Satellite Egg", model = "Satellite_Egg", color = rgb(215, 205, 190) },
	{ name = "Comet Egg", model = "Comet_Egg", color = rgb(255, 200, 140) },
	{ name = "Goo Egg", model = "Goo_Egg", color = rgb(255, 140, 255) },
	{ name = "Alien Egg", model = "Alien_Egg", color = rgb(150, 255, 130) },
	{ name = "Tentacle Egg", model = "Tentacle_Egg", color = rgb(150, 255, 165) },
	{ name = "UFO Egg", model = "UFO_Egg", color = rgb(160, 255, 160) },
	{ name = "Nebula Egg", model = "Nebula_Egg", color = rgb(255, 160, 205) },
	{ name = "Stardust Egg", model = "Stardust_Egg", color = rgb(205, 135, 255) },
	{ name = "Cosmic Egg", model = "Cosmic_Egg", color = rgb(190, 120, 255) },
	{ name = "Pulsar Egg", model = "Pulsar_Egg", color = rgb(255, 140, 220) },
	{ name = "Saturn Egg", model = "Saturn_Egg", color = rgb(255, 215, 150) },
	{ name = "Star Egg", model = "Star_Egg", color = rgb(255, 235, 120) },
	{ name = "Aurora Egg", model = "Aurora_Egg", color = rgb(150, 220, 255) },
	{ name = "Galaxy Egg", model = "Galactic_Egg", color = rgb(130, 120, 255) },
	{ name = "Void Egg", model = "Void_Egg", color = rgb(120, 70, 200) },
	{ name = "Dark Matter Egg", model = "Dark_Matter_Egg", color = rgb(180, 100, 255) },
	{ name = "Shadow Egg", model = "Shadow_Egg", color = rgb(150, 90, 220) },
	{ name = "Singularity Egg", model = "Singularity_Egg", color = rgb(165, 100, 215) },
	{ name = "Dream Egg", model = "Dream_Egg", color = rgb(205, 175, 255) },
	{ name = "Nightmare Egg", model = "Nightmare_Egg", color = rgb(185, 120, 235) },
	{ name = "Dream Moth Egg", model = "Dream_Moth_Egg", color = rgb(255, 195, 240) },
	{ name = "Lucid Egg", model = "Lucid_Egg", color = rgb(185, 175, 255) },
	{ name = "Golden Lion Egg", model = "Golden_Lion_Egg", color = rgb(255, 235, 120) },
	{ name = "Golden Owl Egg", model = "Golden_Owl_Egg", color = rgb(255, 225, 115) },
	{ name = "Treasure Egg", model = "Treasure_Egg", color = rgb(255, 200, 150) },
	{ name = "Royal Egg", model = "Royal_Egg", color = rgb(180, 90, 255) },
	{ name = "Angel Egg", model = "Angel_Egg", color = rgb(255, 250, 225) },
	{ name = "Halo Egg", model = "Halo_Egg", color = rgb(255, 240, 190) },
	{ name = "Dragon Egg", model = "Dragon_Egg", color = rgb(255, 80, 70) },
	{ name = "Golden Egg", model = "Golden_Egg", color = rgb(255, 215, 60) },
} :: { Egg }
Config.MAX_LEVEL = #Config.EGGS

-- Luck ----------------------------------------------------------------------------------------

-- Half of all level 8 eggs crash between 100x and 200x. Level 1 starts at 2x to 4x.
local FIRST_BAND, BAND_LEVEL, BAND_LUCK = 2, 8, 100
local MAIN_CHANCE = 0.5
-- Chance of each band, and where it runs from and to, in multiples of the egg's own band.
local BANDS: { { chance: number, from: number, to: number } } = {
	{ chance = 0.01, from = 0, to = 0.01 }, -- a real dud, anything from the bottom up
	{ chance = 0.29, from = 0.01, to = 1 },
	{ chance = MAIN_CHANCE, from = 1, to = 2 },
	{ chance = 0.15, from = 2, to = 10 },
	{ chance = 0.04, from = 10, to = 100 },
}
-- The rest of the time luck can go all the way up, so any egg can hatch any animal. The number needed for an
-- animal gets closer with every level, and so does its chance.
local WILD_CHANCE, WILD_FROM, WILD_POWER = 0.01, 100, 0.3
local LOWEST_LUCK = 1.05
local mostLuck = math.huge -- one step past the last animal, set once the list is made

-- Help after bad luck. The odds window reads these out, so it is always true.
Config.PITY = {
	duds = 3, -- the most hatches in a row under the egg's usual luck
	big = 20, bigTimes = 10, -- the most without a win this many times over it
	jackpot = 80, jackpotTimes = 100,
	second = 10, -- this long without a big win, they get two rolls and keep the better one
}

-- The low end of an egg's usual crash.
function Config.bandOf(level: number): number
	return FIRST_BAND * (BAND_LUCK / FIRST_BAND) ^ ((level - 1) / (BAND_LEVEL - 1))
end

-- Rounds to two digits, for prices.
local function neat(value: number): number
	local step = 10 ^ math.max(math.floor(math.log10(value)) - 1, 0)
	return math.floor(value / step + 0.5) * step
end

-- times is the player's extra luck.
function Config.rollLuck(level: number, times: number, rng: Random): number
	local band = Config.bandOf(level) * times
	local roll = rng:NextNumber()
	for _, entry in BANDS do
		if roll < entry.chance then
			local low = math.max(entry.from * band, LOWEST_LUCK)
			local high = math.max(entry.to * band, low)
			return low * (high / low) ^ rng:NextNumber()
		end
		roll -= entry.chance
	end
	local from = WILD_FROM * band
	if from >= mostLuck then
		return mostLuck
	end
	local least = (from / mostLuck) ^ WILD_POWER
	return from / (least + (1 - least) * rng:NextNumber()) ^ (1 / WILD_POWER)
end

-- The chance that an egg's luck reaches a number.
local function chanceAbove(level: number, times: number, luck: number): number
	local band = Config.bandOf(level) * times
	local from = WILD_FROM * band
	local wild = 1
	if from < luck then
		local least = (from / mostLuck) ^ WILD_POWER
		wild = ((from / luck) ^ WILD_POWER - least) / (1 - least)
	end
	local total = WILD_CHANCE * wild
	for _, entry in BANDS do
		local low = math.max(entry.from * band, LOWEST_LUCK)
		local high = math.max(entry.to * band, low)
		if luck <= low then
			total += entry.chance
		elseif luck < high then
			total += entry.chance * math.log(high / luck) / math.log(high / low)
		end
	end
	return total
end

-- Animals -------------------------------------------------------------------------------------

Config.RARITIES = {
	{ name = "Common", color = rgb(225, 225, 230) },
	{ name = "Uncommon", color = rgb(90, 230, 80) },
	{ name = "Rare", color = rgb(90, 180, 255) },
	{ name = "Epic", color = rgb(180, 95, 255) },
	{ name = "Legendary", color = rgb(255, 165, 40) },
	{ name = "Mythic", color = rgb(255, 70, 110) },
}

local LUCK_STEP = 1.57 -- each animal needs this many times more luck than the one before
local FIRST_INCOME, INCOME_STEP = 5, 1.1507 -- $5 a second for the worst, $50B for the best
local LOOSE_CHANCE = 0.3 -- how often you get the animal one below your luck

-- name, model, rarity
local LADDER: { { any } } = {
	{ "Chicken", "Chicken", 1 }, { "Bunny", "Bunny", 1 }, { "Hamster", "Hamster", 1 }, { "Pigeon", "Pigeon", 1 },
	{ "Frog", "Frog", 1 }, { "Cat", "Cat", 1 }, { "Dog", "GoldenRetriver", 1 }, { "Goat", "Goat", 1 },
	{ "Guinea Pig", "GuiennaPig", 1 }, { "Snail", "Snail", 1 }, { "Goldfish", "Goldfish", 1 }, { "Duck", "Muscovy Duck", 1 },
	{ "Crab", "Crab", 1 }, { "Lizard", "Lizard", 1 }, { "Maltese", "Maltese", 1 }, { "Papillon", "Papillon", 1 },
	{ "Boston Terrier", "Boston Terrier", 1 }, { "Bichon", "BichonFrise", 1 }, { "Cow", "Cow", 1 }, { "Bat", "Bat", 1 },
	{ "Capybara", "Capybara", 1 }, { "Boxfish", "Boxfish", 1 }, { "Trumpetfish", "trumpet", 1 }, { "Cowfish", "cowfish", 1 },
	{ "Wrasse", "Wrasse", 1 }, { "Hawkfish", "hawkfish", 1 }, { "Coral Goby", "CoralGoby", 1 }, { "Butterflyfish", "Butterflyfish", 1 },
	{ "Archerfish", "archerfish", 1 }, { "Surgeonfish", "Surgeonfish", 1 }, { "Tuna", "tuna", 1 }, { "Pony", "Pony", 1 },
	{ "Turtle", "Turtle", 1 }, { "Owl", "Owl", 1 }, { "Parrot", "Parrot", 1 }, { "Horse", "Horse", 1 },
	{ "Koala", "Koala", 2 }, { "Quokka", "Quokka", 2 }, { "Badger", "Badger", 2 }, { "Kookaburra", "Kookaburra", 2 },
	{ "Wolf", "Wolf", 2 }, { "Zebra", "Zebra", 2 }, { "Kangaroo", "Kangaroo", 2 }, { "Dingo", "Dingo", 2 },
	{ "Jackal", "Jackal", 2 }, { "Cattle Dog", "Australian Cattle Dog", 2 }, { "Cavalier Spaniel", "Cavalier King Charles Spaniel", 2 }, { "Bulldog", "English Bulldog", 2 },
	{ "Chow Chow", "ChowChow", 2 }, { "Akita", "Akita", 2 }, { "Great Dane", "Great Dane", 2 }, { "Snake", "Snake", 2 },
	{ "Seahorse", "Seahorse", 2 }, { "Pufferfish", "pufferfish", 2 }, { "Regal Tang", "Regal", 2 }, { "Moorish Idol", "Moorish idol", 2 },
	{ "Mandarinfish", "Mandarinfish", 2 }, { "Lionfish", "Lionfish", 2 }, { "Stingray", "stingray", 2 }, { "Barracuda", "barracuda", 2 },
	{ "Sailfish", "sailfish", 2 }, { "Swordfish", "Swordfish", 2 }, { "Wobbegong", "wobbegong", 2 }, { "Jellyfish", "Jellyfish", 2 },
	{ "Seal", "Seal", 2 }, { "Albatross", "Albatross", 2 }, { "Emu", "Emu", 2 }, { "Ostrich", "Ostrich", 2 },
	{ "Cassowary", "Cassowary", 2 }, { "Secretary Bird", "SecretaryBird", 2 }, { "Shoebill", "Shoebill", 2 }, { "Yak", "Yak", 2 },
	{ "Llama", "Llama", 3 }, { "Aardvark", "Aardvark", 3 }, { "Anteater", "Anteater", 3 }, { "Serval", "Serval", 3 },
	{ "Caracal", "Caracal", 3 }, { "Fossa", "Fossa", 3 }, { "Binturong", "Binturong", 3 }, { "Honey Badger", "HoneyBadger", 3 },
	{ "Hyena", "Hyena", 3 }, { "Bear", "Bear", 3 }, { "Gorilla", "Gorilla", 3 }, { "Crocodile", "Crocodile", 3 },
	{ "Cobra", "Cobra", 3 }, { "Tiger", "Tiger", 3 }, { "Lion", "Lion", 3 }, { "Polar Bear", "Polar Bear", 3 },
	{ "Elephant", "Elephant", 3 }, { "Giraffe", "Giraffee", 3 }, { "Bull", "Bull", 3 }, { "Cuttlefish", "Cuttlefish", 3 },
	{ "Nautilus", "Nautilus", 3 }, { "Dumbo Octopus", "DumboOctopus", 3 }, { "Mantis Shrimp", "MantisShrimp", 3 }, { "Giant Isopod", "GiantIsopod", 3 },
	{ "Blobfish", "Blobfish", 3 }, { "Fangtooth", "FangtoothFish", 3 }, { "Anglerfish", "Anglerfish", 3 }, { "Leafy Sea Dragon", "LeafySeaDragon", 3 },
	{ "Goblin Shark", "GoblinShark", 3 }, { "Shark", "Shark", 3 }, { "Whale", "Whale", 3 }, { "Giant Dragonfly", "PREHISTORIC_DRAGONFLY", 3 },
	{ "Giant Moth", "PREHISTORIC_MOTH", 4 }, { "Microraptor", "MICRORAPTOR", 4 }, { "Archaeopteryx", "ARCHAEOPTERYX", 4 }, { "Yi Qi", "YI_QI", 4 },
	{ "Gallimimus", "Gallimimus", 4 }, { "Dimetrodon", "DIMETRODON", 4 }, { "Velociraptor", "Velicoraptor", 4 }, { "Mammoth", "Mamoth", 4 },
	{ "Sabertooth", "SABER_TOOTHED_TIGER", 4 }, { "Triceratops", "Triceratops", 4 }, { "Stegosaurus", "STEGOSAURUS", 4 }, { "Ankylosaurus", "Ankylosaurus", 4 },
	{ "Pterodactyl", "PTERODACTYL", 4 }, { "Pteranodon", "PTERANODON", 4 }, { "Argentavis", "ARGENTAVIS", 4 }, { "Azhdarchid", "AZHDARCHID", 4 },
	{ "Plesiosaur", "PLESIOSAUR", 4 }, { "Mosasaurus", "Mosasaurus", 4 }, { "Brachiosaurus", "Brachiosaurus", 4 }, { "Spinosaurus", "Spinosaurus", 4 },
	{ "Quetzalcoatlus", "QUETZALCOATLUS", 4 }, { "Megalodon", "MEGALODON", 4 },
	{ "T-Rex", "T-Rex", 5 }, { "Jackalope", "Jackalope", 5 }, { "Bunyip", "Bunyip", 5 }, { "Tanuki", "Tanuki", 5 },
	{ "Kappa", "Kappa", 5 }, { "Triple Cobra", "TripleCobra", 5 }, { "Chupacabra", "Chupacabra", 5 }, { "Mothman", "MOTHMAN", 5 },
	{ "Winged Imp", "WINGED_IMP", 5 }, { "Gargoyle Bat", "GARGOYLE_BAT", 5 }, { "Harpy", "HARPY", 5 }, { "Stymphalian Bird", "STYMPHALIANBIRD", 5 },
	{ "Cockatrice", "COCKATRICE", 5 }, { "Caladrius", "CALADRIUS", 5 }, { "Chimera", "CHIREMA", 5 }, { "Minotaur", "MINOTAUR", 5 },
	{ "Raiju", "Raiju", 5 }, { "Unicorn", "Unicorn", 5 }, { "Pegasus", "PEGASUS", 5 }, { "Griffin", "GRIFFIN", 5 },
	{ "Sphinx", "SPHINX", 5 }, { "Manticore", "MANTICORE", 5 }, { "Kitsune", "Kitsune", 5 }, { "Cerberus", "CERBERUS", 5 },
	{ "Dullahan", "Dullahan", 6 }, { "Garuda", "GARUDA", 6 }, { "Roc", "ROC", 6 }, { "Simurgh", "SIMURGH", 6 },
	{ "Fenrir", "Fenrir", 6 }, { "Lindworm", "Lindworm", 6 }, { "Amphiptere", "Amphiptere", 6 }, { "Wyvern", "WYVERN", 6 },
	{ "Thunderbird", "THUNDERBIRD", 6 }, { "Leviathan", "LEVIATHAN", 6 }, { "Hydra", "HYDRA", 6 }, { "Kraken", "KRAKEN", 6 },
	{ "Phoenix", "FIREPHOENIX", 6 }, { "Qilin", "QILIN", 6 }, { "Dragon", "CLASSICDRAGON", 6 },
}
local ANIMALS: { Animal } = {}
for index, entry in LADDER do
	ANIMALS[index] = {
		name = entry[1],
		model = entry[2],
		rarity = entry[3],
		luck = LUCK_STEP ^ (index - 1),
		income = neat(FIRST_INCOME * INCOME_STEP ^ (index - 1)),
	}
end
Config.ANIMALS = ANIMALS
mostLuck = LUCK_STEP ^ #ANIMALS
Config.MOST_LUCK = mostLuck

-- More luck, better animal.
function Config.animalFor(luck: number, rng: Random): number
	local index = math.floor(math.log(luck) / math.log(LUCK_STEP)) + 1
	if rng:NextNumber() < LOOSE_CHANCE then
		index -= 1
	end
	return math.clamp(index, 1, #ANIMALS)
end

-- The real chance of hatching an animal from an egg of this level.
function Config.chanceOf(animal: number, level: number, times: number): number
	-- How often the luck lands on exactly that animal, before it slips down one.
	local function landsOn(index: number): number
		if index > #ANIMALS then
			return 0
		end
		local reaches = if index == 1 then 1 else chanceAbove(level, times, ANIMALS[index].luck)
		return reaches - (if index == #ANIMALS then 0 else chanceAbove(level, times, ANIMALS[index + 1].luck))
	end
	local stays = if animal == 1 then 1 else 1 - LOOSE_CHANCE
	return landsOn(animal) * stays + landsOn(animal + 1) * LOOSE_CHANCE
end

-- Selling -------------------------------------------------------------------------------------

-- times is how many times more cash their animals make.
function Config.sellPrice(animal: number, times: number): number
	return ANIMALS[animal].income * times * SELL_SECONDS
end

-- extra studs make up for the server being a moment behind.
function Config.isAtStall(position: Vector3, stall: Vector3, extra: number): boolean
	return ((position - stall) * Vector3.new(1, 0, 1)).Magnitude < STALL_REACH + extra
end

-- Offline -------------------------------------------------------------------------------------

Config.OFFLINE_HOURS = 6 -- the most that counts
Config.OFFLINE_SHARE = 0.5 -- of what the animals make while they play
Config.OFFLINE_LEAST = 120 -- seconds away before it is worth mentioning

-- Rebirths ------------------------------------------------------------------------------------

-- What each one costs. The animals stay and keep earning, so the prices climb fast. For someone playing
-- well the 1st takes minutes, the 5th a few hours and the 10th well over 100.
local REBIRTH_COSTS = { 50e3, 1e6, 50e6, 3e9, 100e9, 15e12, 400e12, 7e15, 100e15, 600e15 }
Config.MAX_REBIRTHS = #REBIRTH_COSTS
local REBIRTH_CASH, REBIRTH_LUCK, REBIRTH_LEVELS = 1, 0.25, 5 -- what each one adds: x2 cash, then x3...

-- Nil once they are all done.
function Config.rebirthCost(rebirths: number): number?
	return REBIRTH_COSTS[rebirths + 1]
end

function Config.cashTimes(rebirths: number): number
	return 1 + rebirths * REBIRTH_CASH
end

function Config.luckTimes(rebirths: number): number
	return 1 + rebirths * REBIRTH_LUCK
end

-- The egg level a run starts at.
function Config.startLevel(rebirths: number): number
	return 1 + rebirths * REBIRTH_LEVELS
end

-- Upgrades ------------------------------------------------------------------------------------

Config.PEN_HALF_WIDTH = 18 -- where animals walk, from the middle of the pen
Config.PEN_MARGIN = 6 -- and how far they stay from the fence and the eggs
Config.EGG_ROWS = 4 -- the front of the pen is for eggs and never changes, everything behind is for animals
Config.ROWS = { 6, 7, 8, 9, 10, 11, 12 } -- how deep the whole pen is at each plot level, in fence rows
Config.PET_ROOM = { 3, 5, 7, 9, 11, 13, 15 }
Config.MORE_ROOM = 5 -- extra places from the pass
Config.MAX_PLOT = #Config.ROWS
Config.MAX_SPAWN_LEVEL = Config.MAX_LEVEL - 6 -- the last ones only come from merging

Config.MAX_SPEED = 12
local EARLY_STEP = 1.6
local STEEP_LEVELS, LATER_STEP = 18, 1.36 -- how fast the price of better eggs grows
local EASY_LEVELS, EASIEST = 15, 0.15 -- the first levels are this much cheaper, back to full price by the last one

-- Seconds between new eggs.
function Config.spawnSeconds(level: number, isDouble: boolean): number
	return 1.2 * 0.92 ^ (level - 1) / (if isDouble then 2 else 1)
end

-- New eggs stop dropping at this many, so a new player's floor stays easy to read.
function Config.eggRoom(speedLevel: number): number
	return math.min(FIRST_MAX_EGGS + speedLevel - 1, Config.MAX_EGGS)
end

-- How many animals fit in a pen.
function Config.petRoom(plotLevel: number, hasMore: boolean): number
	return Config.PET_ROOM[plotLevel] + (if hasMore then Config.MORE_ROOM else 0)
end

function Config.speedCost(level: number): number?
	return if level >= Config.MAX_SPEED then nil else neat(25 * 2.6 ^ (level - 1))
end

-- What it costs to go up from this level. Nil once it is maxed.
function Config.spawnCost(level: number): number?
	if level >= Config.MAX_SPAWN_LEVEL then
		return nil
	end
	local cost = 60
	for step = 2, level do
		cost *= if step <= STEEP_LEVELS then EARLY_STEP else LATER_STEP
	end
	return neat(cost * EASIEST ^ math.max(1 - (level - 1) / (EASY_LEVELS - 1), 0))
end

function Config.plotCost(level: number): number?
	return if level >= Config.MAX_PLOT then nil else neat(100 * 60 ^ (level - 1))
end

return table.freeze(Config)
