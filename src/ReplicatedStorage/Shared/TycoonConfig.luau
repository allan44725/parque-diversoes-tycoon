--!strict
-- TycoonConfig.luau
-- Configuração central do Parque de Diversões Tycoon

export type TycoonItem = {
	Id: string,
	Name: string,
	Description: string,
	Cost: number,
	Dependency: string?,
	DropValue: number?,
	DropInterval: number?,
	DropColor: Color3?,
	ButtonOffset: Vector3,
	BuildOffset: Vector3,
	BuildType: string,
	AccentColor: Color3,
}

export type ShopUpgrade = {
	Id: string,
	Name: string,
	Description: string,
	Cost: number,
	Icon: string,
}

local TycoonConfig = {}

TycoonConfig.MaxPlots = 4
TycoonConfig.PlotSize = Vector3.new(150, 2, 170)

-- Posições e rotações dos 4 terrenos ao redor da Praça Central e avenidas
TycoonConfig.PlotTransforms = {
	{ Position = Vector3.new(-105, 0, -135), RotationY = 0 },
	{ Position = Vector3.new(105, 0, -135), RotationY = 0 },
	{ Position = Vector3.new(-105, 0, 135), RotationY = 180 },
	{ Position = Vector3.new(105, 0, 135), RotationY = 180 },
}

-- Multiplicador ganho por Rebirth (+50% cumulativo por rebirth)
TycoonConfig.RebirthBonusPerLevel = 0.5
TycoonConfig.BaseRebirthCost = 500000

function TycoonConfig.getRebirthCost(currentRebirths: number): number
	return math.floor(TycoonConfig.BaseRebirthCost * (currentRebirths + 1))
end

function TycoonConfig.getRebirthMultiplier(rebirths: number): number
	return 1 + (rebirths * TycoonConfig.RebirthBonusPerLevel)
end

-- Lista ordenada dos itens construíveis do Parque de Diversões (espaçamento amplo, sem sobreposição)
TycoonConfig.Items = {
	{
		Id = "BilheteriaInicial",
		Name = "Bilheteria Inicial",
		Description = "Começa a gerar ingressos na esteira!",
		Cost = 0,
		Dependency = nil,
		DropValue = 5,
		DropInterval = 2.5,
		DropColor = Color3.fromRGB(255, 221, 87),
		ButtonOffset = Vector3.new(-14, 1.5, 42),
		BuildOffset = Vector3.new(-24, 1, 40),
		BuildType = "Bilheteria",
		AccentColor = Color3.fromRGB(231, 76, 60),
	},
	{
		Id = "BarracaPipoca",
		Name = "Barraca de Pipoca",
		Description = "Pipoca quentinha que gera $15 por ficha.",
		Cost = 75,
		Dependency = "BilheteriaInicial",
		DropValue = 15,
		DropInterval = 2.4,
		DropColor = Color3.fromRGB(255, 243, 176),
		ButtonOffset = Vector3.new(-14, 1.5, 22),
		BuildOffset = Vector3.new(-24, 1, 20),
		BuildType = "BarracaPipoca",
		AccentColor = Color3.fromRGB(241, 196, 15),
	},
	{
		Id = "BarracaAlgodaoDoce",
		Name = "Barraca de Algodão-Doce",
		Description = "Doce rosa que gera $35 por ficha.",
		Cost = 250,
		Dependency = "BarracaPipoca",
		DropValue = 35,
		DropInterval = 2.2,
		DropColor = Color3.fromRGB(255, 159, 243),
		ButtonOffset = Vector3.new(-14, 1.5, 2),
		BuildOffset = Vector3.new(-24, 1, 0),
		BuildType = "BarracaAlgodao",
		AccentColor = Color3.fromRGB(255, 121, 198),
	},
	{
		Id = "MelhoriaEsteira",
		Name = "Esteira Turbo Neon",
		Description = "Acelera a esteira de ingressos do parque!",
		Cost = 500,
		Dependency = "BarracaAlgodaoDoce",
		DropValue = nil,
		DropInterval = nil,
		DropColor = nil,
		ButtonOffset = Vector3.new(14, 1.5, 40),
		BuildOffset = Vector3.new(0, 1, 16),
		BuildType = "EsteiraTurbo",
		AccentColor = Color3.fromRGB(0, 210, 211),
	},
	{
		Id = "Carrossel",
		Name = "Carrossel Clássico",
		Description = "Brinquedo giratório que gera $51 por ficha.",
		Cost = 1200,
		Dependency = "MelhoriaEsteira",
		DropValue = 51,
		DropInterval = 2.0,
		DropColor = Color3.fromRGB(84, 160, 255),
		ButtonOffset = Vector3.new(16, 1.5, 28),
		BuildOffset = Vector3.new(36, 1, 32),
		BuildType = "Carrossel",
		AccentColor = Color3.fromRGB(52, 152, 219),
	},
	{
		Id = "BateBate",
		Name = "Pista Bate-Bate",
		Description = "Carrinhos elétricos que geram $108 por ficha.",
		Cost = 3000,
		Dependency = "Carrossel",
		DropValue = 108,
		DropInterval = 2.0,
		DropColor = Color3.fromRGB(255, 107, 107),
		ButtonOffset = Vector3.new(16, 1.5, 0),
		BuildOffset = Vector3.new(38, 1, -2),
		BuildType = "BateBate",
		AccentColor = Color3.fromRGB(230, 126, 34),
	},
	{
		Id = "PortalMultiplicador",
		Name = "Portal Mágico (1.5x)",
		Description = "Ativa 1.5x na esteira por 1 min! Depois, reative por $10K para +1 min.",
		Cost = 6500,
		Dependency = "BateBate",
		DropValue = nil,
		DropInterval = nil,
		DropColor = nil,
		ButtonOffset = Vector3.new(-14, 1.5, 10),
		BuildOffset = Vector3.new(0, 1, 26),
		BuildType = "PortalMultiplicador",
		AccentColor = Color3.fromRGB(155, 89, 182),
	},
	{
		Id = "RodaGigante",
		Name = "Roda-Gigante Panorâmica",
		Description = "Atração gigante que gera $252 por ficha.",
		Cost = 15000,
		Dependency = "PortalMultiplicador",
		DropValue = 252,
		DropInterval = 1.8,
		DropColor = Color3.fromRGB(46, 204, 113),
		ButtonOffset = Vector3.new(-22, 1.5, -18),
		BuildOffset = Vector3.new(-40, 1, -18),
		BuildType = "RodaGigante",
		AccentColor = Color3.fromRGB(46, 204, 113),
	},
	{
		Id = "CasaDoTerror",
		Name = "Casa do Terror",
		Description = "Mansão assombrada que gera $570 por ficha.",
		Cost = 35000,
		Dependency = "RodaGigante",
		DropValue = 570,
		DropInterval = 1.8,
		DropColor = Color3.fromRGB(142, 68, 173),
		ButtonOffset = Vector3.new(24, 1.5, -24),
		BuildOffset = Vector3.new(46, 1, -28),
		BuildType = "CasaDoTerror",
		AccentColor = Color3.fromRGB(142, 68, 173),
	},
	{
		Id = "TorreQuedaLivre",
		Name = "Torre Queda Livre",
		Description = "Adrenalina pura! Gera $1.32K por ficha.",
		Cost = 80000,
		Dependency = "CasaDoTerror",
		DropValue = 1320,
		DropInterval = 1.5,
		DropColor = Color3.fromRGB(255, 159, 67),
		ButtonOffset = Vector3.new(-32, 1.5, 26),
		BuildOffset = Vector3.new(-46, 1, 26),
		BuildType = "TorreQuedaLivre",
		AccentColor = Color3.fromRGB(255, 159, 67),
	},
	{
		Id = "MontanhaRussa",
		Name = "Mega Montanha-Russa",
		Description = "A estrela do parque! Gera $3.3K por ficha.",
		Cost = 200000,
		Dependency = "TorreQuedaLivre",
		DropValue = 3300,
		DropInterval = 1.5,
		DropColor = Color3.fromRGB(238, 82, 83),
		ButtonOffset = Vector3.new(-14, 1.5, -36),
		BuildOffset = Vector3.new(-30, 1, -66),
		BuildType = "MontanhaRussa",
		AccentColor = Color3.fromRGB(238, 82, 83),
	},
	{
		Id = "CasteloDoParque",
		Name = "Castelo Mágico do Parque",
		Description = "O marco final do parque! Gera $7.2K por ficha e libera o Rebirth.",
		Cost = 500000,
		Dependency = "MontanhaRussa",
		DropValue = 7200,
		DropInterval = 1.4,
		DropColor = Color3.fromRGB(255, 215, 0),
		ButtonOffset = Vector3.new(14, 1.5, -34),
		BuildOffset = Vector3.new(24, 1, -52),
		BuildType = "CasteloDoParque",
		AccentColor = Color3.fromRGB(52, 172, 224),
	},
}

TycoonConfig.PortalMultiplierDuration = 60
TycoonConfig.PortalReactivateCost = 10000

TycoonConfig.ItemsById = {} :: { [string]: TycoonItem }
for _, item in ipairs(TycoonConfig.Items) do
	TycoonConfig.ItemsById[item.Id] = item
end

-- Retorna a próxima atração paga que o jogador está construindo (ou a última se já concluiu)
function TycoonConfig.getNextBuildItem(unlockedItems: { [string]: boolean }): TycoonItem
	for _, item in ipairs(TycoonConfig.Items) do
		if item.Cost > 0 and not unlockedItems[item.Id] then
			return item
		end
	end
	return TycoonConfig.Items[#TycoonConfig.Items]
end

-- Limite estrito da Roleta: máximo de 10% do custo da atração em construção
function TycoonConfig.getWheelMaxPrize(unlockedItems: { [string]: boolean }): number
	local nextItem = TycoonConfig.getNextBuildItem(unlockedItems)
	return math.max(5, math.floor(nextItem.Cost * 0.10))
end

-- Loja de Upgrades permanentes (mantidos após Rebirth)
TycoonConfig.ShopUpgrades = {
	{
		Id = "SpeedBoost",
		Name = "Tênis Turbo",
		Description = "Aumenta sua velocidade de corrida no parque (28 WalkSpeed).",
		Cost = 1500,
		Icon = "⚡",
	},
	{
		Id = "DoubleCash",
		Name = "2x Dinheiro",
		Description = "Dobra permanentemente todo o dinheiro coletado no parque!",
		Cost = 10000,
		Icon = "💰",
	},
	{
		Id = "AutoCollector",
		Name = "Coletor Automático",
		Description = "Coleta o dinheiro do seu cofre automaticamente a cada 3 segundos.",
		Cost = 25000,
		Icon = "🤖",
	},
	{
		Id = "VIPPass",
		Name = "Passe VIP Dourado",
		Description = "+50% de bônus extra em todos os ganhos + efeito brilhante!",
		Cost = 100000,
		Icon = "👑",
	},
}

TycoonConfig.UpgradesById = {} :: { [string]: ShopUpgrade }
for _, upg in ipairs(TycoonConfig.ShopUpgrades) do
	TycoonConfig.UpgradesById[upg.Id] = upg
end

-- ==========================================
-- MASCOTES (PETS) DO PARQUE
-- ==========================================
export type PetDef = {
	Id: string,
	Name: string,
	Rarity: string,
	Weight: number,
	BonusMultiplier: number,
	Color: Color3,
	Icon: string,
}

TycoonConfig.EggCost = 2500

TycoonConfig.Pets = {
	{ Id = "PipocaMagica", Name = "Pipoca Mágica", Rarity = "Comum", Weight = 55, BonusMultiplier = 0.10, Color = Color3.fromRGB(255, 243, 176), Icon = "🍿" },
	{ Id = "UrsinhoPelucia", Name = "Ursinho de Pelúcia", Rarity = "Raro", Weight = 30, BonusMultiplier = 0.25, Color = Color3.fromRGB(210, 140, 80), Icon = "🧸" },
	{ Id = "Palhacinho", Name = "Palhacinho Feliz", Rarity = "Épico", Weight = 12, BonusMultiplier = 0.50, Color = Color3.fromRGB(255, 107, 107), Icon = "🤡" },
	{ Id = "DragaoCastelo", Name = "Dragão do Castelo", Rarity = "Lendário", Weight = 3, BonusMultiplier = 1.00, Color = Color3.fromRGB(255, 215, 0), Icon = "🐉" },
}

TycoonConfig.PetsById = {} :: { [string]: PetDef }
for _, pet in ipairs(TycoonConfig.Pets) do
	TycoonConfig.PetsById[pet.Id] = pet
end

-- ==========================================
-- MISSÕES (QUESTS)
-- ==========================================
TycoonConfig.Quests = {
	{ Id = "Build3", Title = "Construa 3 atrações", Target = 3, Type = "Builds", RewardCash = 120 },
	{ Id = "Build8", Title = "Construa 8 atrações", Target = 8, Type = "Builds", RewardCash = 2500 },
	{ Id = "BuyUpgrade", Title = "Compre 1 Upgrade na Loja", Target = 1, Type = "Upgrades", RewardCash = 500 },
	{ Id = "HatchPet", Title = "Choque 1 Mascote", Target = 1, Type = "Pets", RewardCash = 750 },
	{ Id = "DoRebirth", Title = "Faça 1 Rebirth", Target = 1, Type = "Rebirths", RewardCash = 8000 },
}

-- ==========================================
-- RECOMPENSAS POR TEMPO JOGADO (segundos)
-- ==========================================
TycoonConfig.PlaytimeRewards = {
	{ Id = "PT_1m", Seconds = 60, Label = "1 min", RewardCash = 40 },
	{ Id = "PT_3m", Seconds = 180, Label = "3 min", RewardCash = 150 },
	{ Id = "PT_5m", Seconds = 300, Label = "5 min", RewardCash = 450 },
	{ Id = "PT_10m", Seconds = 600, Label = "10 min", RewardCash = 1500 },
	{ Id = "PT_15m", Seconds = 900, Label = "15 min", RewardCash = 4000 },
}

-- ==========================================
-- MONETIZAÇÃO (Substitua pelos seus IDs do Roblox)
-- ==========================================
TycoonConfig.Gamepasses = {
	DoubleCash = 0, -- Cole aqui o ID do Gamepass 2x Dinheiro
	VIPPass = 0, -- Cole aqui o ID do Gamepass VIP
	AutoCollector = 0, -- Cole aqui o ID do Gamepass Coletor Automático
}

TycoonConfig.DevProducts = {
	-- [ProductId] = CashAmount
	-- Exemplo: [123456789] = 50000,
}

-- ==========================================
-- ITENS CUSTOMIZÁVEIS (SKINS DE ATRAÇÕES)
-- 5 skins compráveis com dinheiro do jogo + 3 skins exclusivas em Robux (10, 15 e 25 Robux).
-- ==========================================
export type CustomSkin = {
	Id: string,
	TargetItemId: string,
	Name: string,
	Description: string,
	Icon: string,
	CashCost: number, -- 0 = exclusivo em Robux (não comprável com moeda do jogo)
	RobuxPrice: number, -- 0 = apenas moeda do jogo
	DevProductId: number, -- Cole aqui o ID do Developer Product do Roblox para venda em Robux
	PrimaryColor: Color3,
	SecondaryColor: Color3,
	EffectType: string, -- "Fire", "Rocket", "Capybara", "Ice", "Cyber", "Gold", "UFO", "Space"
}

TycoonConfig.CustomSkins = {
	{
		Id = "RodaGiganteFogo",
		TargetItemId = "RodaGigante",
		Name = "Roda-Gigante de Fogo",
		Description = "Roda-Gigante flamejante com chamas vivas e estrutura de lava!",
		Icon = "🔥",
		CashCost = 0,
		RobuxPrice = 10,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(255, 85, 0),
		SecondaryColor = Color3.fromRGB(255, 200, 0),
		EffectType = "Fire",
	},
	{
		Id = "MontanhaRussaFoguete",
		TargetItemId = "MontanhaRussa",
		Name = "Montanha-Russa Foguete",
		Description = "Transforma sua Montanha-Russa em um foguete espacial pronto para decolar!",
		Icon = "🚀",
		CashCost = 0,
		RobuxPrice = 15,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(245, 248, 255),
		SecondaryColor = Color3.fromRGB(231, 76, 60),
		EffectType = "Rocket",
	},
	{
		Id = "CarrosselCapivara",
		TargetItemId = "Carrossel",
		Name = "Carrossel com Capivara",
		Description = "Capivaras fofas com laranja na cabeça girando no seu Carrossel!",
		Icon = "🦫",
		CashCost = 15000,
		RobuxPrice = 0,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(165, 113, 78),
		SecondaryColor = Color3.fromRGB(46, 204, 113),
		EffectType = "Capybara",
	},
	{
		Id = "CasteloCristal",
		TargetItemId = "CasteloDoParque",
		Name = "Castelo de Cristal Gelado",
		Description = "Castelo inteiro de gelo cristalino brilhante com flocos mágicos!",
		Icon = "❄️",
		CashCost = 0,
		RobuxPrice = 25,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(130, 225, 255),
		SecondaryColor = Color3.fromRGB(220, 248, 255),
		EffectType = "Ice",
	},
	{
		Id = "CasaTerrorCyber",
		TargetItemId = "CasaDoTerror",
		Name = "Casa do Terror Cyber Neon",
		Description = "Mansão futurista cyberpunk com luzes roxas e ciano pulsantes!",
		Icon = "🤖",
		CashCost = 90000,
		RobuxPrice = 0,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(20, 20, 35),
		SecondaryColor = Color3.fromRGB(0, 255, 255),
		EffectType = "Cyber",
	},
	{
		Id = "PipocaDourada",
		TargetItemId = "BarracaPipoca",
		Name = "Barraca de Pipoca Dourada",
		Description = "Barraca de ouro maciço com brilho VIP e partículas douradas!",
		Icon = "✨",
		CashCost = 8000,
		RobuxPrice = 0,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(255, 215, 0),
		SecondaryColor = Color3.fromRGB(255, 245, 150),
		EffectType = "Gold",
	},
	{
		Id = "BateBateOVNI",
		TargetItemId = "BateBate",
		Name = "Pista Bate-Bate de OVNIs",
		Description = "Carrinhos trocados por discos voadores alienígenas brilhantes!",
		Icon = "🛸",
		CashCost = 25000,
		RobuxPrice = 0,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(46, 255, 130),
		SecondaryColor = Color3.fromRGB(140, 82, 255),
		EffectType = "UFO",
	},
	{
		Id = "TorreEspacial",
		TargetItemId = "TorreQuedaLivre",
		Name = "Torre Queda Livre Galáxia",
		Description = "Torre cósmica roxa com estrelas neon subindo até o espaço!",
		Icon = "🌌",
		CashCost = 180000,
		RobuxPrice = 0,
		DevProductId = 0,
		PrimaryColor = Color3.fromRGB(60, 20, 120),
		SecondaryColor = Color3.fromRGB(255, 100, 220),
		EffectType = "Space",
	},
}

TycoonConfig.CustomSkinsById = {} :: { [string]: CustomSkin }
for _, skin in ipairs(TycoonConfig.CustomSkins) do
	TycoonConfig.CustomSkinsById[skin.Id] = skin
end

return TycoonConfig
