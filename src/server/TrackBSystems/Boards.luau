--!strict
-- Boards (Трек Б): 3 физические доски рекордов Хаба и Подиум Топ-3 сервера.
-- Источник значений (контракт с системами прогресса): атрибут игрока Kills / MechPower / DuelWins
-- или одноимённое значение в leaderstats. Обновление раз в 5 секунд.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Boards = {}

local function stat(player: Player, id: string): number
	local attr = player:GetAttribute(id)
	if typeof(attr) == "number" then
		return attr
	end
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(id)
	if v and (v:IsA("IntValue") or v:IsA("NumberValue")) then
		return v.Value
	end
	return 0
end

local function fmt(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(math.floor(n))
end

local function ranked(id: string): { { name: string, value: number } }
	local list = {}
	for _, p in Players:GetPlayers() do
		table.insert(list, { name = p.DisplayName, value = stat(p, id) })
	end
	table.sort(list, function(a, b)
		return a.value > b.value
	end)
	return list
end

local MEDAL = { "<font color=\"#FFD232\">1.</font>", "<font color=\"#CDD7EB\">2.</font>", "<font color=\"#E6965A\">3.</font>" }

local function refresh()
	for _, board in CollectionService:GetTagged("Leaderboard") do
		local id = board:GetAttribute("Stat")
		local screen = board:FindFirstChild("Screen")
		local sg = screen and screen:FindFirstChildOfClass("SurfaceGui")
		local list = sg and sg:FindFirstChild("List") :: TextLabel?
		if typeof(id) == "string" and list then
			local rows = ranked(id)
			local lines = {}
			for i = 1, math.min(8, #rows) do
				local prefix = MEDAL[i] or (tostring(i) .. ".")
				table.insert(lines, string.format("%s %s  <font color=\"#00E1FF\">%s</font>", prefix, rows[i].name, fmt(rows[i].value)))
			end
			list.Text = if #lines > 0 then table.concat(lines, "\n") else "Пока нет рекордов"
		end
	end
	-- подиум: лучшие по убийствам
	local rows = ranked("Kills")
	for _, podium in CollectionService:GetTagged("TopPodium") do
		for rank = 1, 3 do
			local label = podium:FindFirstChild("Rank" .. rank .. "Label", true)
			local sg = label and label:FindFirstChildOfClass("SurfaceGui")
			local text = sg and sg:FindFirstChild("Text") :: TextLabel?
			if text then
				local row = rows[rank]
				text.Text = if row then string.format("#%d %s · %s", rank, row.name, fmt(row.value)) else "#" .. rank .. "  —"
			end
			local statue = podium:FindFirstChild("Rank" .. rank .. "Statue")
			if statue and statue:IsA("Model") then
				local occupied = rows[rank] ~= nil
				for _, d in statue:GetDescendants() do
					if d:IsA("BasePart") then
						d.Transparency = if occupied then 0 else 0.55
					end
				end
			end
		end
	end
end

function Boards.start()
	task.spawn(function()
		while true do
			refresh()
			task.wait(5)
		end
	end)
	Players.PlayerAdded:Connect(function()
		task.delay(2, refresh)
	end)
end

return Boards
