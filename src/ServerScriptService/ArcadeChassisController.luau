--!strict
-- ServerScriptService/ArcadeChassisController.luau
-- Inicializa el VectorForce y NetworkOwnership del chasis arcade; simula en el servidor solo cuando no hay conductor humano.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArcadeChassisSimulation = require(Shared:WaitForChild("ArcadeChassisSimulation"))

local ArcadeChassisController = {}

function ArcadeChassisController.Attach(vehicle: Model): RBXScriptConnection?
	if vehicle:GetAttribute("ArcadeChassisAttached") then
		return nil
	end

	local chassisInst = vehicle:FindFirstChild("Chassis")
	if not chassisInst or not chassisInst:IsA("BasePart") then
		return nil
	end
	local chassis = chassisInst :: BasePart

	local seatInst = chassis:FindFirstChild("Seat") or vehicle:FindFirstChild("DriverSeat")
	if not seatInst or not seatInst:IsA("VehicleSeat") then
		return nil
	end
	local seat = seatInst :: VehicleSeat

	if not vehicle:FindFirstChild("Wheels") then
		return nil
	end

	vehicle:SetAttribute("ArcadeChassisAttached", true)

	-- Crear VectorForce central si aún no existe
	if not chassis:FindFirstChild("ArcadeDriveForce") then
		local centerAtt = Instance.new("Attachment")
		centerAtt.Name = "ArcadeCenterAttachment"
		centerAtt.Parent = chassis

		local driveForce = Instance.new("VectorForce")
		driveForce.Name = "ArcadeDriveForce"
		driveForce.Attachment0 = centerAtt
		driveForce.RelativeTo = Enum.ActuatorRelativeTo.World
		driveForce.ApplyAtCenterOfMass = true
		driveForce.Parent = chassis
	end

	-- Asignar NetworkOwner al jugador que se suba para física local a 60 FPS
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local humanoid = seat.Occupant
		if humanoid and humanoid.Parent then
			local player = Players:GetPlayerFromCharacter(humanoid.Parent)
			if player and chassis:CanSetNetworkOwnership() then
				chassis:SetNetworkOwner(player)
			end
		else
			if chassis:CanSetNetworkOwnership() then
				chassis:SetNetworkOwner(nil)
			end
		end
	end)

	-- Simular en el servidor únicamente cuando el servidor es el NetworkOwner (bots o autos vacíos)
	local heartbeatConn: RBXScriptConnection
	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		if not vehicle.Parent or not chassis.Parent then
			heartbeatConn:Disconnect()
			return
		end
		if chassis:GetNetworkOwner() == nil then
			ArcadeChassisSimulation.Step(vehicle, dt)
		end
	end)

	return heartbeatConn
end

return ArcadeChassisController
