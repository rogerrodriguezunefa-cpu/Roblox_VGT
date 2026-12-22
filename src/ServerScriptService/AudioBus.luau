--!strict
-- ServerScriptService/AudioBus.luau
-- Canal centralizado Servidor -> Clientes para emitir efectos de sonido 3D de armas, impactos y pickups.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local combatAudio = remotes:FindFirstChild("CombatAudio") :: RemoteEvent?
if not combatAudio then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "CombatAudio"
	ev.Parent = remotes
	combatAudio = ev
end

local AudioBus = {}

local throttleMap: { [string]: number } = {}

function AudioBus.Emit(recipeKey: string, position: Vector3, pitchScale: number?, throttleKey: string?, minInterval: number?)
	if throttleKey and minInterval and minInterval > 0 then
		local now = os.clock()
		local prev = throttleMap[throttleKey]
		if prev and (now - prev) < minInterval then
			return
		end
		throttleMap[throttleKey] = now
	end
	if combatAudio then
		combatAudio:FireAllClients(recipeKey, position, pitchScale or 1.0)
	end
end

return AudioBus
