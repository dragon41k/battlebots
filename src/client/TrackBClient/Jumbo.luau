--!strict
-- Jumbo (Трек Б): большие экраны в зале (теги TrackBJumbo) — то же, что на ТВ-табло:
-- имена и роботы углов, полоски HP, таймер, светофор, итог; между боями — очередь.
-- Рисуется на клиенте по MatchState, поэтому таймер идёт плавно и сервер не шлёт лишнего.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Venue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackB"):WaitForChild("Venue"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local T = UIKit.Theme
local F = UIKit.Font
local new = UIKit.new

local Jumbo = {}

type Screen = {
	top: TextLabel,
	names: { [string]: TextLabel },
	robots: { [string]: TextLabel },
	hp: { [string]: Frame },
	timer: TextLabel,
	status: TextLabel,
}
local screens: { Screen } = {}
local state: any = nil

local function text(parent: Instance, props: UIKit.Props): TextLabel
	local l = UIKit.label(props)
	l.TextScaled = true
	l.Parent = parent
	return l
end

local function buildOn(gui: SurfaceGui)
	gui:ClearAllChildren()
	local bg = new("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(22, 26, 32), BorderSizePixel = 0 })
	local top = text(bg, { Position = UDim2.fromScale(0.03, 0.03), Size = UDim2.fromScale(0.94, 0.12), FontFace = F.Heavy, TextColor3 = T.Amber, Text = Venue.Name, TextXAlignment = Enum.TextXAlignment.Left })
	local names, robots, hp = {}, {}, {}
	for _, d in { { "red", 0.03, Enum.TextXAlignment.Left, T.Red }, { "blue", 0.6, Enum.TextXAlignment.Right, T.Blue } } do
		local slot = d[1] :: string
		local x = d[2] :: number
		new("Frame", { Parent = bg, Position = UDim2.fromScale(x, 0.2), Size = UDim2.fromScale(0.37, 0.025), BackgroundColor3 = d[4], BorderSizePixel = 0 })
		names[slot] = text(bg, { Position = UDim2.fromScale(x, 0.25), Size = UDim2.fromScale(0.37, 0.16), FontFace = F.Heavy, TextXAlignment = d[3] })
		robots[slot] = text(bg, { Position = UDim2.fromScale(x, 0.42), Size = UDim2.fromScale(0.37, 0.1), FontFace = F.Medium, TextColor3 = T.Muted, TextXAlignment = d[3] })
		local barBg = new("Frame", { Parent = bg, Position = UDim2.fromScale(x, 0.56), Size = UDim2.fromScale(0.37, 0.06), BackgroundColor3 = Color3.fromRGB(10, 12, 14), BorderSizePixel = 0 })
		UIKit.corner(6, barBg)
		local fill = new("Frame", { Parent = barBg, Size = UDim2.fromScale(1, 1), BackgroundColor3 = d[4], BorderSizePixel = 0 })
		UIKit.corner(6, fill)
		if slot == "blue" then
			fill.AnchorPoint = Vector2.new(1, 0)
			fill.Position = UDim2.fromScale(1, 0)
		end
		hp[slot] = fill
	end
	local timer = text(bg, { Position = UDim2.fromScale(0.41, 0.24), Size = UDim2.fromScale(0.18, 0.3), FontFace = F.Mono, Text = "" })
	local status = text(bg, { Position = UDim2.fromScale(0.05, 0.7), Size = UDim2.fromScale(0.9, 0.22), FontFace = F.Heavy, Text = "" })
	table.insert(screens, { top = top, names = names, robots = robots, hp = hp, timer = timer, status = status })
end

local function setup(part: Instance)
	for _, g in part:GetChildren() do
		if g:IsA("SurfaceGui") then
			buildOn(g)
		end
	end
end

local function render()
	local s = state
	for _, sc in screens do
		if not s or s.stage == "idle" then
			sc.top.Text = Venue.Name .. (if s and s.arenaName then ("  ·  " .. s.arenaName) else "")
			for slot, l in sc.names do
				l.Text = ""
				sc.robots[slot].Text = ""
				sc.hp[slot].Size = UDim2.fromScale(0, 1)
			end
			sc.timer.Text = ""
			local lines = {}
			if s and s.queue then
				for i, e in s.queue do
					if i > 3 then
						break
					end
					table.insert(lines, e.name)
				end
			end
			sc.status.Text = if #lines > 0 then ("СЛЕДУЮЩИЙ БОЙ: " .. table.concat(lines, ", ")) else "АРЕНА СВОБОДНА · ЗАПИШИСЬ В ПИТ-ЗОНЕ"
			sc.status.TextColor3 = T.Text
			continue
		end
		sc.top.Text = Venue.Name .. "  ·  " .. (s.arenaName or "") .. (if s.exhibition then "  ·  ПОКАЗАТЕЛЬНЫЙ БОЙ" else "")
		for slot, l in sc.names do
			local p = s.pilots and s.pilots[slot]
			local tel = s.robots and s.robots[slot]
			l.Text = if p then p.name else ""
			sc.robots[slot].Text = if p then p.robotName else ""
			local ratio = if tel then math.clamp((tel.hp or 0) / math.max(1, tel.maxHp or 100), 0, 1) else 1
			sc.hp[slot].Size = UDim2.fromScale(ratio, 1)
		end
		if s.stage == "fighting" then
			sc.timer.Text = UIKit.clock(math.max(0, (s.stageEndsAt or 0) - Workspace:GetServerTimeNow()))
		else
			sc.timer.Text = UIKit.clock(s.remainingSec or 0)
		end
		if s.stage == "intro" then
			sc.status.Text = "ПРЕДСТАВЛЕНИЕ БОЙЦОВ"
			sc.status.TextColor3 = T.Text
		elseif s.stage == "countdown" then
			sc.status.Text = if (s.countdownValue or 3) >= 3 then "ПРИГОТОВИТЬСЯ" else ("ВНИМАНИЕ… " .. s.countdownValue)
			sc.status.TextColor3 = if (s.countdownValue or 3) >= 3 then T.Red else T.Amber
		elseif s.stage == "fighting" then
			if s.koTarget and s.pilots and s.pilots[s.koTarget] then
				sc.status.Text = string.format("%s НЕ ДВИГАЕТСЯ · %d", UIKit.upper(s.pilots[s.koTarget].robotName or ""), math.ceil(s.koCountdownSec or 0))
				sc.status.TextColor3 = T.Amber
			else
				sc.status.Text = "БОЙ!"
				sc.status.TextColor3 = T.Green
			end
		elseif s.stage == "finished" and s.result then
			local r = s.result
			if r.reason == "aborted" then
				sc.status.Text = "НА АРЕНУ ВЫХОДЯТ ПИЛОТЫ"
				sc.status.TextColor3 = T.Text
			elseif r.winner == "draw" then
				sc.status.Text = "НИЧЬЯ"
				sc.status.TextColor3 = T.Text
			else
				local score = if r.redTotal then string.format("  %d : %d", r.redTotal, r.blueTotal) else ""
				sc.status.Text = "ПОБЕДА: " .. UIKit.upper(r.winnerName or "") .. score
				sc.status.TextColor3 = if r.winner == "red" then T.Red else T.Blue
			end
		end
	end
end

function Jumbo.setState(s: any)
	state = s
end

function Jumbo.start()
	for _, p in CollectionService:GetTagged("TrackBJumbo") do
		setup(p)
	end
	CollectionService:GetInstanceAddedSignal("TrackBJumbo"):Connect(setup)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			render()
		end
	end)
end

return Jumbo
