local NeedohType = "Needoh"

local Config = {}
Config.SoundName    = "Needoh" -- Change this to whatever your sound is called.
Config.SquashHeight = 0.35 -- How flat it goes (0.35 = 35% of its height).
Config.SquashWidth  = 1.4 -- How much it bulges out sideways (1.4 = 40% wider).
Config.SquashSpeed  = 1 -- How fast it gives way under you.
Config.RiseSpeed    = 5 -- How fast it springs back after you step off.
Config.Bounce       = 0.25 -- Wobble on the way back up (0 = none, 0.4 = very bouncy).
Config.MinSoundGap  = 0.12 -- Minimum seconds between squish sounds.
Config.Volume       = 1 -- Squish volume.
Config.Pitch        = 1 -- Squish pitch.

Config.VolumeJitter  = 0.1
Config.PitchJitter   = 0.12
Config.MaxConcurrent = 8
Config.RollOffMin    = 8
Config.RollOffMax    = 55

local coreModule = game:GetService("ReplicatedStorage"):WaitForChild("ASMRCore", 10)
if not coreModule then
	warn("[ASMR] 'ASMRCore' ModuleScript missing from ReplicatedStorage.")
	return
end
local Core = require(coreModule)

local function applySquash(s, alpha)
	local part = s.Surface
	if not (part and part.Parent) then return end
	local base = s.BaseSize
	local h = 1 + (Config.SquashHeight - 1) * alpha
	local w = 1 + (Config.SquashWidth - 1) * alpha
	local size = Vector3.new(base.X * w, base.Y * h, base.Z * w)
	if (size - part.Size).Magnitude < 0.001 then return end
	part.Size = size
	part.CFrame = s.BaseCFrame * CFrame.new(0, -(base.Y - size.Y) * 0.5, 0)
end

Core.RegisterHandler({
	Type = NeedohType,
	Requirements = "Needs a MeshPart named 'Surface' (Anchored, CollisionFidelity Box).",

	Resolve = function(obj)
		local model = obj.Model
		local surface = model:FindFirstChild("Surface", true)
		if not (surface and surface:IsA("BasePart")) then return false end

		local s = obj.State
		s.Surface = surface
		if not s.BaseSize then
			s.BaseSize, s.BaseCFrame = surface.Size, surface.CFrame
		end
		s.Alpha, s.Vel = s.Alpha or 0, s.Vel or 0
		s.Inside, s.WasInside, s.Latched = false, false, false
		s.LastSound = s.LastSound or 0
		obj.Root = surface

		local hitbox = model:FindFirstChild("Hitbox")
		if hitbox and hitbox:IsA("BasePart") then
			obj.TriggerCF, obj.TriggerSize = hitbox.CFrame, hitbox.Size
		else
			local drop = s.BaseSize.Y * (1 - Config.SquashHeight)
			local height = 4 + drop
			obj.TriggerCF = s.BaseCFrame * CFrame.new(0, s.BaseSize.Y / 2 + height / 2 - drop - 0.5, 0)
			obj.TriggerSize = Vector3.new(s.BaseSize.X * 0.98, height, s.BaseSize.Z * 0.98)
		end
		return true
	end,

	Reset = function(obj)
		local s = obj.State
		if not s.BaseSize then return end
		s.Alpha, s.Vel = 0, 0
		s.Inside, s.WasInside, s.Latched = false, false, false
		applySquash(s, 0)
	end,

	Cleanup = function(obj)
		obj.State.Inside, obj.State.WasInside = false, false
	end,

	Update = function(obj, dt, core, char)
		local s = obj.State
		if not s.BaseSize then return end

		s.WasInside = s.Inside
		s.Inside = obj.Occupied and char:FindFirstChild("HumanoidRootPart") ~= nil
		if s.WasInside and not s.Inside then s.Latched = false end
		if not s.Inside and not s.WasInside and s.Alpha == 0 and s.Vel == 0 then return end

		if s.Inside and not s.WasInside and not s.Latched then
			local now = os.clock()
			if (now - s.LastSound) >= Config.MinSoundGap then
				s.LastSound, s.Latched = now, true
				Core.PlaySound(Config.SoundName, s.Surface, Config)
			end
		end

		local target = s.Inside and 1 or 0
		if not s.Inside and Config.Bounce > 0 then
			local k = Config.RiseSpeed * 6
			s.Vel += ((target - s.Alpha) * k - s.Vel * (2 * math.sqrt(k) * (1 - Config.Bounce))) * dt
			s.Alpha += s.Vel * dt
		else
			local rate = s.Inside and Config.SquashSpeed or Config.RiseSpeed
			s.Alpha += (target - s.Alpha) * math.min(1, rate * dt)
			s.Vel = 0
		end

		if not s.Inside and math.abs(s.Alpha) < 0.01 and math.abs(s.Vel) < 0.01 then
			s.Alpha, s.Vel = 0, 0
		end

		applySquash(s, s.Alpha)
	end,
})
