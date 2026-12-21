--!strict
-- Shake (Трек Б): тряска камеры по системе «травмы» (0..1) с шумом Перлина.
-- Смещение ∝ trauma², поэтому мелкие удары едва заметны, а взрывы ощущаются мощно.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shake = {}

local trauma = 0
local enabled = true
local t = 0

function Shake.add(amount: number)
	if enabled then
		trauma = math.clamp(trauma + amount, 0, 1)
	end
end

function Shake.setEnabled(on: boolean)
	enabled = on
	if not on then
		trauma = 0
	end
end

function Shake.isEnabled(): boolean
	return enabled
end

function Shake.start()
	RunService:BindToRenderStep("TrackBShake", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if trauma <= 0 then
			return
		end
		t += dt * 22
		local s = trauma * trauma
		local cam = Workspace.CurrentCamera
		local yaw = math.noise(t, 1.3) * math.rad(2.6) * s
		local pitch = math.noise(t, 7.1) * math.rad(2.6) * s
		local roll = math.noise(t, 13.7) * math.rad(1.8) * s
		cam.CFrame *= CFrame.Angles(pitch, yaw, roll)
		trauma = math.max(0, trauma - dt * 1.4)
	end)
end

return Shake
