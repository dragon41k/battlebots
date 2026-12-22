--!strict
-- Judges (Трек Б): решение судей, если бой дошёл до конца времени.
-- 3 судьи × (урон 5 + агрессия 3 + контроль 3) = 33 очка на двоих — ничьей не бывает.
-- Каждый судья видит бой чуть по-своему (небольшой разброс), как в настоящих соревнованиях.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackB"):WaitForChild("MatchRules"))

local Judges = {}

local function share(a: number, b: number): number
	if a + b <= 0.0001 then
		return 0.5
	end
	return a / (a + b)
end

local function split(points: number, redShare: number, rng: Random): (number, number)
	local s = math.clamp(redShare + (rng:NextNumber() - 0.5) * 0.16, 0, 1)
	local exact = points * s
	local red = math.floor(exact)
	local frac = exact - red
	if frac > 0.5 or (math.abs(frac - 0.5) < 1e-6 and rng:NextNumber() < 0.5) then
		red += 1
	end
	return red, points - red
end

-- tel: телеметрия RobotPhysics:getTelemetry; tracks: Tracker.Track
function Judges.decide(tel: { [string]: any }, tracks: { [string]: any }): (string, { any }, number, number)
	local rng = Random.new()
	local red, blue = tel.red or {}, tel.blue or {}
	local tr, tb = tracks.red, tracks.blue
	local dmg = share(red.damageDealt or 0, blue.damageDealt or 0)
	local agg = share((red.aggressionHits or 0) * 2 + tr.approachSec * 0.25, (blue.aggressionHits or 0) * 2 + tb.approachSec * 0.25)
	local ctl = share(tr.controlSec, tb.controlSec) - 0.12 * tr.warnings + 0.12 * tb.warnings
	local judges = {}
	local redTotal, blueTotal = 0, 0
	for i = 1, Rules.Judges do
		local rd, bd = split(Rules.Points.damage, dmg, rng)
		local ra, ba = split(Rules.Points.aggression, agg, rng)
		local rc, bc = split(Rules.Points.control, ctl, rng)
		table.insert(judges, {
			judgeIndex = i,
			redDamage = rd,
			blueDamage = bd,
			redAggression = ra,
			blueAggression = ba,
			redControl = rc,
			blueControl = bc,
		})
		redTotal += rd + ra + rc
		blueTotal += bd + ba + bc
	end
	return (if redTotal > blueTotal then "red" else "blue"), judges, redTotal, blueTotal
end

return Judges
