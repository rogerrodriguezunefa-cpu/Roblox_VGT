--!strict
-- StarterPlayer/StarterPlayerScripts/ArcadeChassisClient.client.luau
-- Ejecuta la física arcade (suspensión Raycast + tracción + derrape) en el cliente dueño de red a 60 FPS.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArcadeChassisSimulation = require(Shared:WaitForChild("ArcadeChassisSimulation"))

local player = Players.LocalPlayer
print("[ArcadeChassis] Cliente v3 cargado (eje de ruedas auto-detectado + rayos sin piloto)")

RunService.Heartbeat:Connect(function(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat or not seat:IsA("VehicleSeat") then
		return
	end

	local vehicle = seat:FindFirstAncestorOfClass("Model")
	if vehicle and vehicle:HasTag("CombatVehicle") and vehicle:FindFirstChild("Wheels") then
		ArcadeChassisSimulation.Step(vehicle, dt)
	end
end)
