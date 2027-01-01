-- 170 mm shell. The server moves it along its trajectory (init.lua); clients draw it from the same
-- formula (cl_init.lua), so only the start of each path has to be networked.

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "170 mm shell"
ENT.Spawnable = false

--- A path starts at the muzzle, or at the plate the shell last glanced off.
-- Position at any time: JPZE100.GetShellPosition(Origin, LaunchVelocity, CurTime() - LaunchTime).
function ENT:SetupDataTables()
	self:NetworkVar("Vector", 0, "Origin")
	self:NetworkVar("Vector", 1, "LaunchVelocity")
	self:NetworkVar("Float", 0, "LaunchTime")
	self:NetworkVar("Int", 0, "ShellType") -- index in JPZE100.Config.Shells
end
