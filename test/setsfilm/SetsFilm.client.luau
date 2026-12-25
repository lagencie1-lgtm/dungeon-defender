-- Sets film (test/setsfilm.project.json, with test/film's server rig): the hero in each of the 8 faction sets, a
-- whole-body front shot and a phone close-up of the head and shoulders, so helm size and set looks can be judged.
-- Marks "[FILM] <unix ms> set <Id> full|close" cut the clip (scripts/film.ps1 -Project test/setsfilm.project.json).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GearLooks = require(ReplicatedStorage.Shared.GearLooks)
local cue = ReplicatedStorage.FilmCue
local player = Players.LocalPlayer

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end
local waiting = {}
cue.OnClientEvent:Connect(function(step)
	waiting[step] = true
end)
local function ask(step, arg)
	cue:FireServer(step, arg)
end
local function await(step, limit)
	local deadline = os.clock() + (limit or 60)
	while not waiting[step] and os.clock() < deadline do
		task.wait(0.1)
	end
	waiting[step] = nil
end

local _ = player.Character or player.CharacterAdded:Wait()
workspace:WaitForChild("Outpost")
task.wait(12) -- art streams in; ffmpeg starts on the "film start" mark
mark("film start")
local cam = workspace.CurrentCamera
local function hold(cf, seconds)
	local untilT = os.clock() + seconds
	while os.clock() < untilT do   -- (held every frame: a respawn can take the camera back)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf
		RunService.RenderStepped:Wait()
	end
end
-- (2026-12-13, helm fit) the headwear measured on the head, as numbers: a test, not only a picture.
-- helm/hood: at least as wide as the head; crown: its bottom in the hair (at or below the hair's top) and at least
-- 60 % of its height above the hair, so the band shows whole
local function hairTopOf(character, top)
	local best = 0
	for _, a in character:GetChildren() do
		local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if h and (a.AccessoryType == Enum.AccessoryType.Hair or h:FindFirstChild("HairAttachment")) and h.Transparency < 1 then
			local rel = top:ToObjectSpace(h.CFrame)
			local s = h.Size
			best = math.max(best, rel.Y + (math.abs(rel.RightVector.Y) * s.X + math.abs(rel.UpVector.Y) * s.Y
				+ math.abs(rel.LookVector.Y) * s.Z) / 2)
		end
	end
	return best
end
local failures = 0
local function measure(character, set, avatar)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	-- (the head's own frame at the attachment's height, as HeroService places it)
	local att = head:FindFirstChild("HatAttachment")
	local top = head.CFrame * CFrame.new(0, att and head.CFrame:PointToObjectSpace(att.WorldPosition).Y or head.Size.Y / 2, 0)
	local turn = 0
	local inner = nil   -- (helm, hood: the server's measured inside as a share of the head, x width, z depth)
	local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
	local any = false
	for _, p in character:GetChildren() do
		-- (pad cycle 1: the split Rimewarden chest piece's tall collar reached into the head zone; body gear carries
		-- its own fit attribute and is left out)
		if p.Name == "HeroWeapon" and p:IsA("BasePart") and not (p:GetAttribute("ArmourFit") or p:GetAttribute("PadFit")
			or p:GetAttribute("BracerFit") or p:GetAttribute("Sleeve")) then
			local rel = top:PointToObjectSpace(p.Position)
			-- (pieces on the head only: near its axis and above its middle)
			if math.abs(rel.X) < head.Size.X * 1.5 and math.abs(rel.Z) < head.Size.Z * 1.5 and rel.Y > -head.Size.Y * 0.6 then
				turn = math.max(turn, p:GetAttribute("HeadwearTurn") or 0)
				inner = p:GetAttribute("HeadwearInner") or inner
				local cf = top:ToObjectSpace(p.CFrame)
				local s = p.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local q = cf * Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)
							lo = lo:Min(q)
							hi = hi:Max(q)
							any = true
						end
					end
				end
			end
		end
	end
	if not any then
		mark(string.format("fit %s %s no headwear FAIL", set.Id, avatar))
		failures += 1
		return
	end
	local w, ht = math.max(hi.X - lo.X, hi.Z - lo.Z), hi.Y - lo.Y
	local hair = hairTopOf(character, top)
	-- (PR 33 round 2, Lemp: helms turned sideways and off the head) every piece faces the way the face does (under
	-- 10 degrees) and sits centred over the head (its box middle within 0.1 head widths of the head's axis)
	local mid = (lo + hi) / 2
	local off = math.max(math.abs(mid.X), math.abs(mid.Z)) / head.Size.X
	local ok = turn < 10 and off <= 0.1
	if set.Helm == "Crown" then
		-- (helm cycle 5: a crown rests round the hair where it is as wide as the crown, partway down: its lower edge
		-- under the hair's top, at least a quarter of it above)
		ok = ok and lo.Y <= hair + 0.02 and (hi.Y - hair) >= 0.25 * ht
	else
		-- (round 2: the shell's INSIDE goes round the boxy head, wide AND deep; the box middle is not the shell's
		-- middle when a plume or cape sticks out, so the centre check is the server's: inside measured, shell placed)
		ok = turn < 10 and inner ~= nil and inner.X >= 1.04 and inner.Z >= 1.04
		-- (cycle 11, judge: "the hood leaves a wide gap beside the face", inner 1.38 head widths) and not loose
		ok = ok and inner.X <= 1.15
	end
	if not ok then
		failures += 1
	end
	mark(string.format("fit %s %s %s head %.2fx%.2f piece %.2fx%.2fx%.2f bottom %.2f top %.2f hair %.2f turn %.1f off %.2f inner %s %s",
		set.Id, avatar, set.Helm, head.Size.X, head.Size.Y, hi.X - lo.X, hi.Z - lo.Z, ht, lo.Y, hi.Y, hair, turn, off,
		inner and string.format("%.2fx%.2f", inner.X, inner.Z) or "-", ok and "PASS" or "FAIL"))
end

-- (gear fit cycles, 2026-12-13) body armour replaces the torso (HeroService attachGear): the torso hidden, the
-- armour's waist over the tops of the legs, its shoulders over 3/8 of each arm (HeroService ARMOUR_REACH),
-- its shoulders to its lower edge at least the torso's shoulders to hips
-- (2026-12-14, Lemp on the wrapped pads: "on the back there is still a small gap on each armour", the dark shirt
-- between the back plate and the pads) rays from behind across the upper back and both upper arms, the shoulders'
-- top down to 0.6 of the torso: a ray that meets a visible body part (the shirt) before any armour is a gap.
-- Hidden body parts and the scenery are left out; the head and accessories (hair) count as covered. Gear is not queryable
-- (CanQuery false), so it is switched on here, on this client only, for the check.
local function backGap(character)
	local ut = character:FindFirstChild("UpperTorso")
	local arm = character:FindFirstChild("RightUpperArm")
	if not (ut and arm) then
		return 0, 0
	end
	local was = {}
	for _, p in character:GetDescendants() do
		if p:IsA("BasePart") then
			was[p] = p.CanQuery
			p.CanQuery = true
		end
	end
	-- (only the character's visible parts: the hidden torso and arms are passed through, the scenery left out)
	local visible = {}
	for p in was do
		if p.Transparency < 0.99 then
			table.insert(visible, p)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = visible
	local tc = ut.CFrame
	local halfW = ut.Size.X / 2 + arm.Size.X * 0.95
	local top = ut.Size.Y / 2 + 0.05
	local gaps, total = 0, 0
	for i = 0, 23 do
		for j = 0, 9 do
			local x = -halfW + 2 * halfW * (i + 0.5) / 24
			local y = top - ut.Size.Y * 0.6 * (j + 0.5) / 10
			local origin = (tc * CFrame.new(x, y, 0)).Position - tc.LookVector * 4
			local hit = workspace:Raycast(origin, tc.LookVector * 8, params)
			if hit then
				total += 1
				local part = hit.Instance
				if part.Name ~= "HeroWeapon" and part.Name ~= "HeroBoot" and part.Name ~= "HeroAmulet" and part.Name ~= "Head" and not part:FindFirstAncestorOfClass("Accessory") then
					gaps += 1
				end
			end
		end
	end
	for p, q in was do
		p.CanQuery = q
	end
	return gaps, total
end

local armourFailures = 0
local function measureArmour(character, set, avatar)
	local fit
	for _, p in character:GetChildren() do
		if p.Name == "HeroWeapon" and p:GetAttribute("ArmourFit") then
			fit = p:GetAttribute("ArmourFit")
		end
	end
	local upper, lower = character:FindFirstChild("UpperTorso"), character:FindFirstChild("LowerTorso")
	local hidden = upper and lower and upper.Transparency >= 1 and lower.Transparency >= 1
	-- (armour cycle 1, judge: plates wide on slim avatars, no complaint about the waist) shoulders 0.95-1.15 of the
	-- arms' middles, the waist at least 0.45 of the hips (cycle 7: 7 rounds, the judge never named the waist; Riftkeeper's
	-- narrow waist 0.48 reads fine)
	local ok = fit ~= nil and hidden and fit.X >= 0.45 and fit.Y >= 0.95 and fit.Y <= 1.15 and fit.Z >= 1.0
	-- (2026-12-14, bracers) a set with a bracer model wears one on each forearm: (bracer cycle 5: it replaces the forearm) its outside 0.9-1.12 of the arm's width
	-- and depth, 0.95-1.05 of its length, the forearm hidden (HeroService BRACER_OUTER, BRACER_LENGTH)
	local count, bracerOk, bracerText = 0, true, "none"
	for _, p in character:GetChildren() do
		local b = p.Name == "HeroWeapon" and p:GetAttribute("BracerFit")
		if b then
			count += 1   -- (parts: a bracer model is its painted part and its glow part)
			-- (2026-12-25: the other guards end where their limb ends, HeroService guardEnd: a sleeve, thigh or shin guard may be shorter)
			local on = p:FindFirstChildOfClass("WeldConstraint")
			local short = on and on.Part0 and on.Part0.Name:match("LowerArm$") and 0.95 or 0.5
			bracerOk = bracerOk and b.X >= 0.9 and b.X <= 1.12 and b.Z >= 0.9 and b.Z <= 1.12 and b.Y >= short and b.Y <= 1.16
			bracerText = string.format("%.2fx%.2f len %.2f (%d parts)", b.X, b.Z, b.Y, count)
		end
	end
	-- (2026-12-14, shoulder pads) a set with pad models wears one on each upper arm, welded to it (it moves with the
	-- arm), on both arms, its outside at most 1.3 of the arm's width (pad cycle 1)
	-- (pad cycle 1: the numbers of the tightest pad, and how many arms wear one)
	local pads, padOk, padText = 0, true, "none"
	local lo, hiOut, arms, allOn = Vector3.one * 9, 0, {}, true
	for _, p in character:GetChildren() do
		local f = p.Name == "HeroWeapon" and p:GetAttribute("PadFit")
		if f then
			local w = p:FindFirstChildOfClass("WeldConstraint")
			local onArm = w and w.Part0 and w.Part0.Name:match("UpperArm$") ~= nil
			if onArm then
				arms[w.Part0.Name] = true
			end
			allOn = allOn and onArm
			pads += 1
			lo = lo:Min(f)
			hiOut = math.max(hiOut, f.Y)
		end
	end
	if pads > 0 then
		local nArms = (arms.LeftUpperArm and 1 or 0) + (arms.RightUpperArm and 1 or 0)
		-- (pad cycle 1, judge: pads past the arm leave gaps under their outer edges at outside 1.13-1.6) the outside
		-- at most 1.15 by cycle 6; (cycle 7, the pads wrapped round the arm in Blender) the arm box each was wrapped round
		-- at least the arm, the outside at most 1.6
		-- (cycle 7: depth 1.6-1.9 passed and the judge saw gaps: the arm box at most 1.1 of the arm too)
		local hiIn = 0
		for _, p in character:GetChildren() do
			local f = p.Name == "HeroWeapon" and p:GetAttribute("PadFit")
			if f then
				hiIn = math.max(hiIn, f.X, f.Z)
			end
		end
		padOk = allOn and nArms == 2 and lo.X >= 0.98 and lo.Z >= 0.98 and hiIn <= 1.1 and hiOut <= 1.6
		-- (Lemp: "a small gap on the back of each armour") a cloth sleeve on each upper arm, the arm itself hidden
		-- (21:49, Lemp: the plain sleeve "just a square": the set's arm guard on each upper arm instead)
		local sleeves = 0
		local guarded = {}
		for _, p in character:GetChildren() do
			local w = p.Name == "HeroWeapon" and p:FindFirstChildOfClass("WeldConstraint")
			if w and w.Part0 and (p:GetAttribute("Sleeve") or (p:GetAttribute("BracerFit") and w.Part0.Name:match("UpperArm$"))) then
				guarded[w.Part0.Name] = true
			end
		end
		sleeves = (guarded.LeftUpperArm and 1 or 0) + (guarded.RightUpperArm and 1 or 0)
		for _, name in { "LeftUpperArm", "RightUpperArm" } do
			local arm = character:FindFirstChild(name)
			padOk = padOk and arm ~= nil and arm.Transparency >= 0.99
		end
		padOk = padOk and sleeves == 2
		padText = string.format("inside %.2fx%.2f outside %.2f %s on %d arms (%d parts) upper arms covered %d", lo.X, lo.Z, hiOut,
			allOn and "welded" or "NOT ON ARM", nArms, pads, sleeves)
	end
	bracerOk = bracerOk and padOk
	bracerText = bracerText .. " pads " .. padText
	if count > 0 then   -- (bracer cycle 5: the forearms hidden under the bracers)
		for _, name in { "LeftLowerArm", "RightLowerArm" } do
			local arm = character:FindFirstChild(name)
			bracerOk = bracerOk and arm ~= nil and arm.Transparency >= 0.99
		end
	end
	-- (2026-12-15, leg guards) a set with leg guard models wears one on each of the 4 leg parts (thigh and shin),
	-- welded to it, the leg part hidden under it (its outside inside the bracer ranges above)
	local legParts, legsHidden = {}, true
	for _, p in character:GetChildren() do
		local w = p.Name == "HeroWeapon" and p:GetAttribute("BracerFit") and p:FindFirstChildOfClass("WeldConstraint")
		if w and w.Part0 and w.Part0.Name:match("Leg$") then
			legParts[w.Part0.Name] = true
		end
	end
	local nLegs = 0
	for _, name in { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do
		if legParts[name] then
			nLegs += 1
			local leg = character:FindFirstChild(name)
			legsHidden = legsHidden and leg ~= nil and leg.Transparency >= 0.99
		end
	end
	if nLegs > 0 then
		bracerOk = bracerOk and nLegs == 4 and legsHidden
	end
	bracerText = bracerText .. string.format(" legs %d of 4 %s", nLegs, legsHidden and "hidden" or "SHOWN")
	-- (2026-12-17, boots) a set with boot models wears one on each foot, the foot hidden under it
	local nBoots, feetHidden = 0, true
	for _, p in character:GetChildren() do
		local w = p.Name == "HeroBoot" and p:GetAttribute("BootFit") and p:FindFirstChildOfClass("WeldConstraint")
		if w and w.Part0 and w.Part0.Name:match("Foot$") then
			nBoots += 1
			feetHidden = feetHidden and w.Part0.Transparency >= 0.99
		end
	end
	if nBoots > 0 then
		bracerOk = bracerOk and nBoots >= 2 and feetHidden
	end
	bracerText = bracerText .. string.format(" boots %d %s", nBoots, feetHidden and "hidden" or "SHOWN")
	ok = ok and bracerOk
	local gaps, rays = 0, 0
	if pads > 0 then
		gaps, rays = backGap(character)
		ok = ok and gaps == 0
		bracerText = bracerText .. string.format(" back gaps %d of %d", gaps, rays)
	end
	if not ok then
		armourFailures += 1
	end
	mark(string.format("armourfit %s %s waist %s reach %s height %s torso %s bracers %s %s", set.Id, avatar,
		fit and string.format("%.2f", fit.X) or "-", fit and string.format("%.2f", fit.Y) or "-",
		fit and string.format("%.2f", fit.Z) or "-", hidden and "hidden" or "SHOWN", bracerText, ok and "PASS" or "FAIL"))
end

-- (gear fit judge calibration, coordinator 2026-12-14) after each avatar's sets, the same shots of known-perfect
-- gear built round that avatar (Film.server "Showcase calibration"), marked as the set "Calibration"
local function shoot(set, avatar)
	local id = set and set.Id or "Calibration"
	ask("Showcase", set and set.Id or "calibration")
	await("ShowcaseReady", 15)
	task.wait(2.5) -- (the set's models stream in)
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart")
	local head = character:WaitForChild("Head")
	if set then
		measure(character, set, avatar)
		measureArmour(character, set, avatar)
	end
	-- (from the open side: the first of 8 directions with nothing in the way for 10 studs, turning the hero to it)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	local dir = root.CFrame.LookVector
	for i = 0, 7 do
		local d = (root.CFrame * CFrame.Angles(0, i * math.pi / 4, 0)).LookVector
		if not workspace:Raycast(root.Position + Vector3.new(0, 2, 0), d * 10, params) then
			dir = d
			break
		end
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
	task.wait(0.5)
	local side = Vector3.new(-dir.Z, 0, dir.X)
	mark("set " .. id .. " " .. avatar .. " full")
	hold(CFrame.lookAt(root.Position + dir * 8 + Vector3.new(0, 2, 0), root.Position + Vector3.new(0, 0.6, 0)), 1.5)
	mark("set " .. id .. " " .. avatar .. " close")
	local h = head.Position
	-- (framed on the top of the head, so a crown on tall hair stays in the picture; the same camera distance for every
	-- avatar, so the 1.4x head shows bigger on the sheet: PR 33 review, the scaled distance made it look the same)
	local s = head.Size.Y / 1.2
	hold(CFrame.lookAt(h + (dir + side * 0.45).Unit * 5.6 + Vector3.new(0, 1.1, 0), h + Vector3.new(0, 0.35 * s, 0)), 1.5)
	-- (PR 33 round 2) straight at the face and from the side, from the HEAD's own frame (not the body's): shows whether
	-- the headwear sits square on the head
	local hc = head.CFrame
	mark("set " .. id .. " " .. avatar .. " face")
	hold(CFrame.lookAt(hc.Position + hc.LookVector * 4.2 * s + hc.UpVector * 0.4 * s, hc.Position + hc.UpVector * 0.25 * s), 1.2)
	mark("set " .. id .. " " .. avatar .. " side")
	-- (cycle 12: from a little above, a brown lamp roof stood right behind the head and the judge read it as "hair
	-- sticking out above the helmet" (Cinderforge 10 -> 7, same helm); from a little below, the sky and treetops are behind)
	hold(CFrame.lookAt(hc.Position + hc.RightVector * 4.2 * s - hc.UpVector * 0.35 * s, hc.Position + hc.UpVector * 0.25 * s), 1.2)
	-- (the armour: the body straight from the front, a little from above, and from behind-left)
	local torso = character:FindFirstChild("UpperTorso") or root
	local tc = torso.CFrame
	mark("set " .. id .. " " .. avatar .. " body")
	hold(CFrame.lookAt(tc.Position + tc.LookVector * 6 + tc.UpVector * 1.2 + tc.RightVector * 1.5, tc.Position - tc.UpVector * 0.3), 1.2)
	mark("set " .. id .. " " .. avatar .. " back")
	hold(CFrame.lookAt(tc.Position - tc.LookVector * 6 + tc.UpVector * 1.2 - tc.RightVector * 2, tc.Position - tc.UpVector * 0.3), 1.2)
	-- (Lemp: "on the back there is still a small gap") close behind the shoulders, a little above them
	mark("set " .. id .. " " .. avatar .. " backclose")
	hold(CFrame.lookAt(tc.Position - tc.LookVector * 3.6 + tc.UpVector * 1.0, tc.Position + tc.UpVector * 0.35), 1.2)
	-- (2026-12-14, bracers) close on the forearms: from the front-right, a little above, aimed between the two lower arms
	local la, ra = character:FindFirstChild("LeftLowerArm"), character:FindFirstChild("RightLowerArm")
	if la and ra then
		local m = (la.Position + ra.Position) / 2
		mark("set " .. id .. " " .. avatar .. " arms")
		hold(CFrame.lookAt(m + tc.LookVector * 3.4 + tc.RightVector * 1.3 + tc.UpVector * 0.4, m - tc.UpVector * 0.15), 1.2)
	end
	-- (2026-12-14, shoulder pads) the right arm raised forward like an attack, from the front-right: the pad and the
	-- bracer must go with the arm (the shoulder joint turned on this client only, then put back)
	local ra2 = character:FindFirstChild("RightUpperArm")
	local joint = ra2 and ra2:FindFirstChild("RightShoulder")
	if joint then
		-- (C0 is read only here on the upgraded avatar joints: the pose goes in the joint's Transform after the
		-- animator each frame, which a Motor6D and an AnimationConstraint both have)
		local raise = CFrame.Angles(math.rad(90), 0, 0)
		local pose = game:GetService("RunService").PreSimulation:Connect(function()
			joint.Transform = raise
		end)
		task.wait(0.3)
		mark("set " .. id .. " " .. avatar .. " attack")
		hold(CFrame.lookAt(tc.Position + tc.LookVector * 5.5 + tc.RightVector * 3 + tc.UpVector * 1.2, tc.Position + tc.UpVector * 0.4), 1.2)
		pose:Disconnect()
	end
	-- (2026-12-15, leg guards) the legs: close from the front, close from behind, and mid-stride from the side (hips and
	-- knees turned on this client only, as the attack pose), the guards must go with the legs and not part at the knee
	local ll, rl = character:FindFirstChild("LeftLowerLeg"), character:FindFirstChild("RightLowerLeg")
	local lu = character:FindFirstChild("LeftUpperLeg")
	if ll and rl and lu then
		local m = (ll.Position + rl.Position) / 2 + (lu.Position - ll.Position) * 0.5
		mark("set " .. id .. " " .. avatar .. " legs")
		hold(CFrame.lookAt(m + tc.LookVector * 3.6 + tc.RightVector * 1.1 + tc.UpVector * 0.5, m), 1.2)
		mark("set " .. id .. " " .. avatar .. " legsback")
		hold(CFrame.lookAt(m - tc.LookVector * 3.6 - tc.RightVector * 1.1 + tc.UpVector * 0.5, m), 1.2)
		-- (2026-12-17) the boots close, from the front-side, and the amulet on the chest
		local lf = character:FindFirstChild("LeftFoot")
		if lf then
			local f = (lf.Position + (character:FindFirstChild("RightFoot") or lf).Position) / 2
			mark("set " .. id .. " " .. avatar .. " boots")
			hold(CFrame.lookAt(f + tc.LookVector * 2.6 + tc.RightVector * 1.4 + tc.UpVector * 0.9, f + tc.UpVector * 0.2), 1.2)
		end
		local ut = character:FindFirstChild("UpperTorso")
		if ut then
			mark("set " .. id .. " " .. avatar .. " amulet")
			hold(CFrame.lookAt(ut.Position + tc.LookVector * 3 + tc.RightVector * 0.6 + tc.UpVector * 0.6, ut.Position + tc.UpVector * 0.25), 1.2)
		end
		local joints = {}
		for _, j in { { "RightUpperLeg", "RightHip", 35 }, { "LeftUpperLeg", "LeftHip", -30 }, { "RightLowerLeg", "RightKnee", -45 },
			{ "LeftLowerLeg", "LeftKnee", -25 } } do
			local part = character:FindFirstChild(j[1])
			local jt = part and part:FindFirstChild(j[2])
			if jt then
				table.insert(joints, { jt, CFrame.Angles(math.rad(j[3]), 0, 0) })
			end
		end
		local stride = game:GetService("RunService").PreSimulation:Connect(function()
			for _, j in joints do
				j[1].Transform = j[2]
			end
		end)
		task.wait(0.3)
		mark("set " .. id .. " " .. avatar .. " walk")
		hold(CFrame.lookAt(m - tc.RightVector * 4.4 + tc.LookVector * 1.2 + tc.UpVector * 0.4, m), 1.2)   -- (legs2: from the right the sword hid the legs)
		stride:Disconnect()
	end
end

-- (2026-12-15) a shorter film of only these sets (nil: all 8), e.g. { Brambleguard = true } while one set is new
local ONLY_SETS = nil
for _, avatar in { "own", "bighead", "longhair", "bald", "widebody" } do
	ask("Avatar", avatar)
	await("AvatarReady", 30)
	task.wait(2)
	for _, set in GearLooks.Sets do
		if ONLY_SETS and not ONLY_SETS[set.Id] then
			continue
		end
		shoot(set, avatar)
	end
	shoot(nil, avatar)
end
mark(string.format("helm fit %d failures %s", failures, failures == 0 and "PASS" or "FAIL"))
mark(string.format("armour fit %d failures %s", armourFailures, armourFailures == 0 and "PASS" or "FAIL"))
cam.CameraType = Enum.CameraType.Custom
mark("film end")
task.wait(1)
ask("Done")
