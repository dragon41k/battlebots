--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ENABLED = true

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local RobotCatalog = require(Shared:WaitForChild("RobotCatalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local RobotPhysics = require(script.Parent:WaitForChild("RobotPhysics"))
local BotAI = require(script.Parent:WaitForChild("BotAI"))

task.defer(function()
	-- Automatically step aside if Track B's MatchManager is present
	if not ENABLED or script.Parent:FindFirstChild("MatchManager") ~= nil then
		return
	end

	local physics = RobotPhysics.new("kstu_official")
	local botAI = BotAI.new()

	local pilotPlayer: Player? = nil
	local playerRobotId = "bars_v"
	local aiRobotId = "tulpar_h"
	local resetAtSec: number? = nil

	local latestPlayerInput: Types.ControlInput = {
		throttle = 0,
		steer = 0,
		weapon = 0,
		boost = false,
		invertDrive = false,
		failsafe = false,
	}

	local function syncSandboxAttributes(): ()
		local folder = Workspace:FindFirstChild("BattleBotsRobots")
		if folder then
			folder:SetAttribute("AiDifficulty", botAI:getDifficulty())
			folder:SetAttribute("AiRobotName", RobotCatalog.getRobotSpecById(aiRobotId).name)
		end
	end

	local function spawnSandboxPair(): ()
		resetAtSec = nil
		latestPlayerInput = {
			throttle = 0,
			steer = 0,
			strafe = 0,
			weapon = 0,
			boost = false,
			invertDrive = false,
			failsafe = false,
		}
		physics:clearRobots()
		botAI:reset()

		-- Red faces +X (yaw = +pi/2), Blue faces -X (yaw = -pi/2)
		physics:spawnRobot("red", playerRobotId, Vector3.new(-10, 0, 0), math.pi / 2, pilotPlayer)
		physics:spawnRobot("blue", aiRobotId, Vector3.new(10, 0, 0), -math.pi / 2, nil)
		syncSandboxAttributes()
	end

	local function setupPilotCharacter(player: Player, character: Model): ()
		if player ~= pilotPlayer then
			return
		end
		local root = character:WaitForChild("HumanoidRootPart", 5)
		if root and root:IsA("BasePart") then
			task.wait(0.1)
			character:PivotTo(CFrame.lookAt(Vector3.new(0, 4, 28), Vector3.new(0, 2, 0)))
		end
	end

	local function onPlayerAdded(player: Player): ()
		if pilotPlayer == nil then
			pilotPlayer = player
		end
		if player.Character then
			task.spawn(setupPilotCharacter, player, player.Character)
		end
		player.CharacterAdded:Connect(function(char: Model)
			setupPilotCharacter(player, char)
		end)
		if not physics:getRobot("red") then
			spawnSandboxPair()
		end
	end

	for _, existingPlayer in Players:GetPlayers() do
		onPlayerAdded(existingPlayer)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)

	Players.PlayerRemoving:Connect(function(player: Player)
		if player == pilotPlayer then
			pilotPlayer = nil
			for _, other in Players:GetPlayers() do
				if other ~= player then
					pilotPlayer = other
					break
				end
			end
		end
	end)

	local controlRemote = Remotes.getEvent("ControlInput")
	controlRemote.OnServerEvent:Connect(function(player: Player, rawInput: any)
		if player ~= pilotPlayer then
			return
		end
		latestPlayerInput = physics:sanitizeInput(rawInput)
	end)

	local selectRemote = Remotes.getEvent("SelectRobot")
	selectRemote.OnServerEvent:Connect(function(player: Player, robotId: any, targetSlot: any, aiDifficulty: any)
		if player ~= pilotPlayer then
			return
		end
		if aiDifficulty == "easy" or aiDifficulty == "normal" or aiDifficulty == "pro" then
			botAI:setDifficulty(aiDifficulty :: BotAI.Difficulty)
			syncSandboxAttributes()
			if typeof(robotId) ~= "string" then
				return
			end
		end
		if typeof(robotId) ~= "string" then
			return
		end
		local spec = RobotCatalog.getRobotSpecById(robotId)
		if targetSlot == "blue" then
			aiRobotId = spec.id
		else
			playerRobotId = spec.id
		end
		spawnSandboxPair()
	end)

	local tapOutRemote = Remotes.getEvent("TapOut")
	tapOutRemote.OnServerEvent:Connect(function(player: Player)
		if player ~= pilotPlayer then
			return
		end
		spawnSandboxPair()
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		local red = physics:getRobot("red")
		local blue = physics:getRobot("blue")
		if not red or not blue then
			return
		end

		local allRobots = physics:getAllRobots()
		local aiInput = botAI:computeInput(blue, allRobots, 0, dt, nil)
		local inputs: { [Types.SlotId]: Types.ControlInput } = {
			red = latestPlayerInput,
			blue = aiInput,
		}

		physics:step(dt, inputs, true, true)

		-- Reset immediately if any robot falls off the Baseplate or is destroyed
		if
			not red.chassis.Parent
			or not blue.chassis.Parent
			or red.chassis.Position.Y < -20
			or blue.chassis.Position.Y < -20
		then
			spawnSandboxPair()
			return
		end

		if (red.hp <= 0 or blue.hp <= 0) and resetAtSec == nil then
			resetAtSec = os.clock() + 4.0
		elseif resetAtSec ~= nil and os.clock() >= resetAtSec then
			spawnSandboxPair()
		end
	end)

	print(`[TrackASandbox] Autonomous test arena ready ({#RobotCatalog.getAllRobots()} robots, [/] or 1-0 switch, R reset)`)
end)
