--!strict
-- Tracker (Трек Б): следит за правилами во время боя.
--  • неподвижность: раз в 0.5 с смотрим, сдвинулся ли робот; 10 с без движения = нокаут.
--    Робот, прижатый соперником, не считается неподвижным — считается прижатие.
--  • прижатие: соперник рядом и смотрит на неподвижного робота → копится pinSec у прижимающего;
--    дольше 10 с — предупреждение (штраф к «контролю» у судей).
--  • агрессия (approachSec): едет на соперника; контроль (controlSec): управляет боем, пока соперник
--    перевёрнут, стоит или его толкают.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrackB"):WaitForChild("MatchRules"))

export type Track = {
	immobileSec: number,
	pinSec: number,
	controlSec: number,
	approachSec: number,
	warnings: number,
	moving: boolean,
	samplePos: Vector3?,
	sampleT: number,
}

local Tracker = {}

function Tracker.new(): Track
	return {
		immobileSec = 0,
		pinSec = 0,
		controlSec = 0,
		approachSec = 0,
		warnings = 0,
		moving = true,
		samplePos = nil,
		sampleT = 0,
	}
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- robots: { red = PhysicsRobot, blue = PhysicsRobot }; возвращает слот, получивший предупреждение за прижатие
function Tracker.step(tracks: { [string]: Track }, robots: { [string]: any }, dt: number): string?
	-- 1) выборка движения
	for slot, t in tracks do
		local r = robots[slot]
		local c = r and r.chassis :: BasePart?
		if c and c.Parent then
			t.sampleT += dt
			if not t.samplePos then
				t.samplePos = c.Position
			end
			if t.sampleT >= Rules.ImmobileWindowSec then
				t.moving = flat(c.Position - (t.samplePos :: Vector3)).Magnitude >= Rules.ImmobileStuds
				t.samplePos = c.Position
				t.sampleT = 0
			end
		end
	end

	local warned: string? = nil
	for slot, t in tracks do
		local other = if slot == "red" then "blue" else "red"
		local r, o = robots[slot], robots[other]
		local ot = tracks[other]
		if not (r and o and ot and r.chassis.Parent and o.chassis.Parent) then
			continue
		end
		local rc: BasePart = r.chassis
		local oc: BasePart = o.chassis
		local toOther = flat(oc.Position - rc.Position)
		local dist = toOther.Magnitude
		local dir = if dist > 0.01 then toOther / dist else Vector3.zero
		local contact = dist <= Rules.ContactStuds
		local immobile = not t.moving

		-- неподвижность и прижатие (меня прижимает other, если он рядом и смотрит на меня)
		local look = flat(oc.CFrame.LookVector)
		local otherFacesMe = look.Magnitude > 0.1 and look.Unit:Dot(-dir) > 0.35
		if immobile and contact and otherFacesMe and not o.inverted then
			ot.pinSec += dt
			if ot.pinSec >= Rules.PinLimitSec then
				ot.pinSec = 0
				ot.warnings += 1
				warned = other
			end
		elseif immobile and not contact then
			t.immobileSec += dt
		elseif not immobile then
			t.immobileSec = 0
		end
		if not contact then
			ot.pinSec = math.max(0, ot.pinSec - dt * 2)
		end

		-- агрессия и контроль
		local vel = flat(rc.AssemblyLinearVelocity)
		local closing = vel:Dot(dir)
		if not r.inverted and closing > 1.5 then
			t.approachSec += dt
		end
		if t.moving and not r.inverted and (o.inverted or not ot.moving or (contact and closing > 0.5)) then
			t.controlSec += dt
		end
	end
	return warned
end

return Tracker
