--!strict
-- ReplicatedStorage/Shared/CampaignData.luau
-- Trama, Facciones, Pilotos y Campaña de Misiones estilo Vigilante 8 sobre los 13 vehículos y 10 arenas.

export type FactionId = "Vigilantes" | "Coyotes" | "Visitors"

export type FactionInfo = {
	Id: FactionId,
	Name: string,
	Motto: string,
	Color: Color3,
	Description: string,
	Members: { string },
}

export type MissionInfo = {
	Id: string,
	Order: number,
	ArenaId: string,
	Faction: FactionId,
	Title: string,
	Briefing: string,
	ObjectiveType: "EliminateAll" | "DestroyTargets" | "SurviveEvent",
	TargetCount: number,
	BossVehicle: string?,
}

local CampaignData = {}

CampaignData.FACTIONS = {
	Vigilantes = {
		Id = "Vigilantes",
		Name = "The Vigilantes",
		Motto = "Proteger las rutas del suroeste a toda costa",
		Color = Color3.fromRGB(65, 165, 255),
		Description = "Conductores civiles y agentes que defienden pueblos, presas y estaciones petroleras contra el consorcio OMAR.",
		Members = { "Rattler", "Glenn4x4", "Leprechaun", "StagPickup", "SchoolBus" },
	},
	Coyotes = {
		Id = "Coyotes",
		Name = "Coyotes Consortium (OMAR)",
		Motto = "El monopolio del petróleo se impone por la fuerza",
		Color = Color3.fromRGB(245, 115, 45),
		Description = "Mercenarios motorizados contratados por Sid Burn para sabotear la infraestructura energética de los EE. UU.",
		Members = { "Scorpion", "Manta", "Van", "Clydesdale", "MothTruck" },
	},
	Visitors = {
		Id = "Visitors",
		Name = "Drifters & Visitors",
		Motto = "Tecnología alienígena más allá del Área 51",
		Color = Color3.fromRGB(145, 255, 120),
		Description = "Fuerzas experimentales y visitantes extraterrestres atraídos por los portales de Canyonlands y Site 4.",
		Members = { "Tsunami", "Strider", "LuxoSaucer" },
	},
} :: { [string]: FactionInfo }

CampaignData.MISSIONS = {
	{
		Id = "M01_OilFields",
		Order = 1,
		ArenaId = "OilFields",
		Faction = "Vigilantes",
		Title = "Sabotaje en Oil Fields",
		Briefing = "Los Coyotes intentan volar los pozos petroleros. Usa los tanques explosivos a tu favor y derrota a la patrulla enemiga.",
		ObjectiveType = "EliminateAll",
		TargetCount = 3,
		BossVehicle = "Scorpion",
	},
	{
		Id = "M02_SkiResort",
		Order = 2,
		ArenaId = "SkiResort",
		Faction = "Vigilantes",
		Title = "Avalancha en Ski Resort",
		Briefing = "Derriba los 3 árboles clave en la cima para desatar la avalancha sobre los invasores en la pista nevada.",
		ObjectiveType = "DestroyTargets",
		TargetCount = 3,
		BossVehicle = "Manta",
	},
	{
		Id = "M03_Canyonlands",
		Order = 3,
		ArenaId = "Canyonlands",
		Faction = "Visitors",
		Title = "Portal de Canyonlands",
		Briefing = "Domina el cañón rojo y aprovecha el monolito teletransportador para emboscar a tus rivales.",
		ObjectiveType = "EliminateAll",
		TargetCount = 3,
		BossVehicle = "Clydesdale",
	},
	{
		Id = "M04_GhostTown",
		Order = 4,
		ArenaId = "GhostTown",
		Faction = "Coyotes",
		Title = "Tormenta en Ghost Town",
		Briefing = "Sobrevive al tornado del valle mientras reduces a chatarra a los vehículos rivales entre las ruinas.",
		ObjectiveType = "EliminateAll",
		TargetCount = 4,
		BossVehicle = "MothTruck",
	},
	{
		Id = "M05_HooverDam",
		Order = 5,
		ArenaId = "HooverDam",
		Faction = "Vigilantes",
		Title = "Alto Voltaje en Hoover Dam",
		Briefing = "Destruye el generador de la presa para electrificar el canal y neutralizar la flota enemiga.",
		ObjectiveType = "EliminateAll",
		TargetCount = 4,
		BossVehicle = "LuxoSaucer",
	},
} :: { MissionInfo }

function CampaignData.GetFactionForVehicle(vehicleType: string): FactionInfo
	for _, faction in pairs(CampaignData.FACTIONS) do
		for _, member in ipairs(faction.Members) do
			if member == vehicleType then
				return faction
			end
		end
	end
	return CampaignData.FACTIONS.Vigilantes
end

return CampaignData
