-- Trading between two players in the same server (the Trading Plaza, or any Outpost). Rules: shared/Trade.luau.
--
-- Safety, in the order a trade runs:
--   1. Both players must be able to save (DataService.CanSave), be allowed paid-item trading by Roblox
--      (PolicyService IsPaidItemTradingAllowed), and have won Trade.UnlockWins maps.
--   2. Offers: any change takes back both Ready presses and greys Ready for Trade.ChangeLockSeconds.
--   3. Both Ready -> Confirm screen; Confirm works only after Trade.ConfirmSeconds; any change goes back to 2.
--   4. Both Confirm -> everything is checked again, then the trade is written to both players' ledgers
--      ("Trades_v1", key pending_<userId>) BEFORE anything moves. Then both saves change in memory in one step
--      (no yield between), and both are saved at once. If the server dies between the two saves, the player whose
--      save missed the trade replays their side from the ledger on their next join (DataService.BeforeReady), so
--      an item can never be on both sides (copied) or on neither (lost). Saves are session-locked (DataService), so
--      an old copy of a save can't be loaded elsewhere meanwhile.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Trade = require(ReplicatedStorage.Shared.Trade)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local State = require(script.Parent.State)
local Plaza = require(script.Parent.Plaza)

local TradeService = {}

local ledger = nil
pcall(function()
	ledger = DataStoreService:GetDataStore("Trades_v1")
end)

local sessions = {} -- [player] = the trade they are in (both players point at the same table)
local requests = {} -- [target player] = { From = player, At = os.clock() }
local lastAsked = {} -- ["fromId>toId"] = os.clock() (request cooldown)
local policyOk = {} -- [player] = true/false (PolicyService IsPaidItemTradingAllowed)

-------------------------------------------------------------------------------
-- who may trade
-------------------------------------------------------------------------------
local function readPolicy(player)
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if ok and type(info) == "table" then
		policyOk[player] = info.IsPaidItemTradingAllowed == true
	else
		-- (Studio has no policy service to ask; a live server that can't ask keeps trading off: the safe side)
		policyOk[player] = RunService:IsStudio()
	end
	player:SetAttribute("TradeAllowed", policyOk[player])
end

-- true, or false and a reason in plain words
function TradeService.CanTrade(player)
	local profile = DataService.Get(player)
	if not profile then
		return false, "still loading"
	end
	if policyOk[player] == nil then
		readPolicy(player)
	end
	if not policyOk[player] then
		return false, "trading isn't available where you live"
	end
	if not DataService.CanSave(player) then
		return false, "saving is off here, so trading is off"
	end
	if (tonumber(profile.Wins) or 0) < Trade.UnlockWins then
		return false, "win " .. Trade.UnlockWins .. " map first"
	end
	local state = State.Get("State")
	if state == "Wave" or state == "Break" then
		return false, "in a battle right now"
	end
	-- (finished trades in the last hour)
	local recent = 0
	for _, at in type(profile.TradeTimes) == "table" and profile.TradeTimes or {} do
		if os.time() - at < 3600 then
			recent += 1
		end
	end
	if recent >= Trade.MaxPerHour then
		return false, "trading again in a little while (" .. Trade.MaxPerHour .. " trades an hour)"
	end
	return true
end

-------------------------------------------------------------------------------
-- the ledger (crash safety)
-------------------------------------------------------------------------------
local function ledgerKey(userId)
	return "pending_" .. tostring(userId)
end

local function ledgerAdd(userId, record)
	if not ledger then
		return false
	end
	return pcall(function()
		ledger:UpdateAsync(ledgerKey(userId), function(old)
			local pending = type(old) == "table" and old or {}
			pending[record.Id] = record
			return pending
		end)
	end)
end

local function ledgerRemove(userId, ids)
	if not ledger then
		return false
	end
	return pcall(function()
		ledger:UpdateAsync(ledgerKey(userId), function(old)
			if type(old) ~= "table" then
				return nil
			end
			for _, id in ids do
				old[id] = nil
			end
			return old
		end)
	end)
end

-- my side of a ledger record: what I gave (assets) and what I got (snapshots)
local function sideOf(record, userId)
	if record.A == userId then
		return record.AGives, record.BGives
	end
	return record.BGives, record.AGives
end

-- on join, before anything reads the save: replays every trade a crash cut short, then clears the ledger
function TradeService.Replay(player, profile)
	if not ledger or player:GetAttribute("SavesOff") then
		return 0
	end
	local ok, pending = pcall(function()
		return ledger:GetAsync(ledgerKey(player.UserId))
	end)
	if not ok or type(pending) ~= "table" or next(pending) == nil then
		return 0
	end
	local replayed, done = 0, {}
	for id, record in pending do
		if type(record) == "table" and (record.A == player.UserId or record.B == player.UserId) then
			local give, get = sideOf(record, player.UserId)
			if Trade.ApplySide(profile, id, give or {}, get or {}) then
				replayed += 1
				warn(("[TradeService] replayed trade %s for %s"):format(id, player.Name))
			end
		end
		table.insert(done, id)
	end
	if replayed > 0 and not DataService.SaveNow(player) then
		return replayed -- (couldn't save: keep the ledger, the next join replays again; AppliedTrades stops doubles)
	end
	ledgerRemove(player.UserId, done)
	return replayed
end

-------------------------------------------------------------------------------
-- the trade window's state, as each player sees it
-------------------------------------------------------------------------------
local function other(session, player)
	return session.A == player and session.B or session.A
end

local function describeOffer(owner, offer)
	local profile = DataService.Get(owner)
	local list, total = {}, 0
	for _, asset in offer do
		local snap = profile and Trade.Snapshot(profile, asset) or asset
		local d = Trade.Describe(snap)
		local value = Trade.Value(snap)
		total += value
		table.insert(list, { Key = Trade.Key(asset), Asset = asset, Name = d.Name, Rarity = d.Rarity, Sub = d.Sub,
			Starlit = d.Starlit, Kind = asset.Kind, PetKind = snap.Data and snap.Data.kind or nil,
			Base = snap.Data and snap.Data.base or nil,
			Stars = asset.Kind == "Unit" and math.clamp(tonumber(snap.Data and snap.Data.stars) or 1, 1, 5) or nil,
			Tier = snap.Data and snap.Data.tier or nil })
	end
	return list, total
end

local function push(session)
	local now = os.clock()
	for _, player in { session.A, session.B } do
		local partner = other(session, player)
		local mine, myValue = describeOffer(player, session.Offers[player])
		local theirs, theirValue = describeOffer(partner, session.Offers[partner])
		Remotes.Trade:FireClient(player, "State", {
			Id = session.Id,
			Stage = session.Stage,
			Partner = partner.DisplayName,
			PartnerId = partner.UserId,
			Mine = mine,
			Theirs = theirs,
			ReadyMe = session.Ready[player] == true,
			ReadyThem = session.Ready[partner] == true,
			ConfirmMe = session.Confirm[player] == true,
			ConfirmThem = session.Confirm[partner] == true,
			LockLeft = math.max(0, session.ChangedAt + Trade.ChangeLockSeconds - now),
			ConfirmLeft = session.Stage == "Confirm" and math.max(0, session.ConfirmAt + Trade.ConfirmSeconds - now) or 0,
			Balance = Trade.Balance(myValue, theirValue),
			Busy = session.Busy == true,
		})
	end
end

local function close(session, why)
	for _, player in { session.A, session.B } do
		if sessions[player] == session then
			sessions[player] = nil
			if player.Parent then
				Remotes.Trade:FireClient(player, "Closed", why or "Trade cancelled")
			end
		end
	end
end

-- any change to an offer: both Ready/Confirm presses are taken back, Ready greys for a moment
local function changed(session)
	session.Ready, session.Confirm = {}, {}
	session.Stage = "Offer"
	session.ChangedAt = os.clock()
	push(session)
	-- (tell the windows again when Ready opens, so the grey button turns live without the client guessing)
	local stamp = session.ChangedAt
	task.delay(Trade.ChangeLockSeconds + 0.05, function()
		if sessions[session.A] == session and session.ChangedAt == stamp then
			push(session)
		end
	end)
end

-------------------------------------------------------------------------------
-- doing the trade
-------------------------------------------------------------------------------
local function trimHistory(profile, entry)
	profile.TradeHistory = type(profile.TradeHistory) == "table" and profile.TradeHistory or {}
	table.insert(profile.TradeHistory, 1, entry)
	while #profile.TradeHistory > Trade.HistorySize do
		table.remove(profile.TradeHistory)
	end
	profile.TradeTimes = type(profile.TradeTimes) == "table" and profile.TradeTimes or {}
	table.insert(profile.TradeTimes, os.time())
	for i = #profile.TradeTimes, 1, -1 do
		if os.time() - profile.TradeTimes[i] > 3600 then
			table.remove(profile.TradeTimes, i)
		end
	end
end

local function names(snaps)
	local out = {}
	for _, snap in snaps do
		table.insert(out, Trade.Describe(snap).Name)
	end
	return out
end

-- after a trade the players' screens need their new pets, backpack and looks
TradeService.OnTraded = {} -- functions called with (player) for each side after a trade (PetService, ItemService...)

local function execute(session)
	local a, b = session.A, session.B
	local pa, pb = DataService.Get(a), DataService.Get(b)
	if not pa or not pb then
		return false, "A player left"
	end
	for _, p in { a, b } do
		local ok, why = TradeService.CanTrade(p)
		if not ok then
			return false, p.DisplayName .. ": " .. why
		end
	end
	-- everything offered must still be there and free to go
	for _, side in { { a, pa }, { b, pb } } do
		for _, asset in session.Offers[side[1]] do
			local ok, why = Trade.CanOffer(side[2], asset)
			if not ok then
				return false, side[1].DisplayName .. ": " .. why
			end
		end
	end
	local snapsA, snapsB = {}, {}
	for _, asset in session.Offers[a] do
		table.insert(snapsA, Trade.Snapshot(pa, asset))
	end
	for _, asset in session.Offers[b] do
		table.insert(snapsB, Trade.Snapshot(pb, asset))
	end
	local okA, whyA = Trade.CanReceive(pa, snapsB, session.Offers[a])
	if not okA then
		return false, a.DisplayName .. "'s " .. whyA
	end
	local okB, whyB = Trade.CanReceive(pb, snapsA, session.Offers[b])
	if not okB then
		return false, b.DisplayName .. "'s " .. whyB
	end

	local record = { Id = HttpService:GenerateGUID(false), At = os.time(), A = a.UserId, B = b.UserId,
		AGives = snapsA, BGives = snapsB }
	-- 1. the ledger first: if this fails, nothing has moved
	local l1 = ledgerAdd(a.UserId, record)
	local l2 = l1 and ledgerAdd(b.UserId, record)
	if not (l1 and l2) then
		if l1 then
			ledgerRemove(a.UserId, { record.Id })
		end
		return false, "Couldn't reach the saves. Nothing was traded, try again"
	end
	-- the players may have left or changed something while the ledger was written (it yields)
	if sessions[a] ~= session or sessions[b] ~= session or not a.Parent or not b.Parent then
		ledgerRemove(a.UserId, { record.Id })
		ledgerRemove(b.UserId, { record.Id })
		return false, "A player left"
	end
	for _, side in { { a, pa }, { b, pb } } do
		for _, asset in session.Offers[side[1]] do
			if not Trade.CanOffer(side[2], asset) then
				ledgerRemove(a.UserId, { record.Id })
				ledgerRemove(b.UserId, { record.Id })
				return false, "Something changed. Nothing was traded"
			end
		end
	end
	-- 2. both sides at once (nothing in here yields)
	Trade.ApplySide(pa, record.Id, session.Offers[a], snapsB)
	Trade.ApplySide(pb, record.Id, session.Offers[b], snapsA)
	trimHistory(pa, { At = record.At, With = b.DisplayName, WithId = b.UserId, Gave = names(snapsA), Got = names(snapsB) })
	trimHistory(pb, { At = record.At, With = a.DisplayName, WithId = a.UserId, Gave = names(snapsB), Got = names(snapsA) })
	-- 3. both saves at once; the ledger is cleared once both are written
	local saved = {}
	for _, p in { a, b } do
		task.spawn(function()
			saved[p] = DataService.SaveNow(p)
			for _ = 1, 5 do
				if saved[p] or not p.Parent then
					break
				end
				task.wait(8)
				saved[p] = DataService.SaveNow(p)
			end
			if saved[p] then
				ledgerRemove(p.UserId, { record.Id })
			end
		end)
	end
	for _, p in { a, b } do
		DataService.Publish(p)
		for _, callback in TradeService.OnTraded do
			task.spawn(callback, p)
		end
	end
	print(("[TradeService] trade %s: %s gave %d, %s gave %d"):format(record.Id, a.Name, #snapsA, b.Name, #snapsB))
	return true
end

-------------------------------------------------------------------------------
-- what the client may ask
-------------------------------------------------------------------------------
-- everything this player has, for the "your stuff" list in the trade window
local function myStuff(player)
	local profile = DataService.Get(player)
	if not profile then
		return {}
	end
	local out = {}
	local function add(asset)
		local ok, why = Trade.CanOffer(profile, asset)
		if not ok and why == "This look can't be traded" then
			return -- (free looks and found looks are not things: leave them out of the list)
		end
		local snap = Trade.Snapshot(profile, asset)
		local d = Trade.Describe(snap)
		table.insert(out, { Key = Trade.Key(asset), Asset = asset, Name = d.Name, Rarity = d.Rarity, Sub = d.Sub,
			Starlit = d.Starlit, Kind = asset.Kind, PetKind = snap.Data and snap.Data.kind or nil,
			Base = snap.Data and snap.Data.base or nil,
			Stars = asset.Kind == "Unit" and math.clamp(tonumber(snap.Data and snap.Data.stars) or 1, 1, 5) or nil,
			Tier = snap.Data and snap.Data.tier or nil, CanOffer = ok, Why = why })
	end
	for _, pet in type(profile.Pets) == "table" and profile.Pets or {} do
		add({ Kind = "Pet", Id = pet.id })
	end
	for _, unit in type(profile.Units) == "table" and profile.Units or {} do
		add({ Kind = "Unit", Id = unit.id })
	end
	for _, item in type(profile.Items) == "table" and profile.Items or {} do
		add({ Kind = "Item", Id = item.id })
	end
	for slot, owned in type(profile.Owned) == "table" and profile.Owned or {} do
		if type(owned) == "table" then
			for id, has in owned do
				if has == true then
					local asset = Trade.Clean({ Kind = "Look", Slot = slot, Id = id })
					if asset then
						add(asset)
					end
				end
			end
		end
	end
	table.sort(out, function(x, y)
		if x.CanOffer ~= y.CanOffer then
			return x.CanOffer
		end
		if x.Rarity ~= y.Rarity then
			return x.Rarity > y.Rarity
		end
		return x.Name < y.Name
	end)
	return out
end

local function request(player, targetId)
	local target = type(targetId) == "number" and Players:GetPlayerByUserId(targetId)
	if not target or target == player then
		return false, "That player isn't here"
	end
	if sessions[player] then
		return false, "Finish your trade first"
	end
	if sessions[target] then
		return false, target.DisplayName .. " is trading with someone"
	end
	local ok, why = TradeService.CanTrade(player)
	if not ok then
		return false, "You can't trade yet: " .. why
	end
	local okT, whyT = TradeService.CanTrade(target)
	if not okT then
		return false, target.DisplayName .. " can't trade: " .. whyT
	end
	local key = player.UserId .. ">" .. target.UserId
	if lastAsked[key] and os.clock() - lastAsked[key] < Trade.RequestCooldown then
		return false, "Wait a moment before asking again"
	end
	lastAsked[key] = os.clock()
	-- asking someone who already asked you = yes
	local theirs = requests[player]
	if theirs and theirs.From == target and os.clock() - theirs.At < Trade.RequestSeconds then
		requests[player] = nil
		return TradeService.Open(target, player)
	end
	requests[target] = { From = player, At = os.clock() }
	Remotes.Trade:FireClient(target, "Request", { From = player.DisplayName, FromId = player.UserId,
		Seconds = Trade.RequestSeconds })
	return true, "Asked " .. target.DisplayName
end

-- (the Plaza's stalls ask through this: BoothService)
function TradeService.Request(player, targetId)
	return request(player, targetId)
end

function TradeService.Open(a, b)
	local session = { Id = HttpService:GenerateGUID(false), A = a, B = b, Offers = { [a] = {}, [b] = {} },
		Ready = {}, Confirm = {}, Stage = "Offer", ChangedAt = os.clock() - Trade.ChangeLockSeconds, ConfirmAt = 0 }
	sessions[a], sessions[b] = session, session
	push(session)
	return true
end

local function answer(player, yes)
	local req = requests[player]
	requests[player] = nil
	if not req or os.clock() - req.At > Trade.RequestSeconds or not req.From.Parent then
		return false, "That request ran out"
	end
	if not yes then
		if req.From.Parent then
			Remotes.Trade:FireClient(req.From, "Closed", player.DisplayName .. " said no thanks")
		end
		return true
	end
	if sessions[player] or sessions[req.From] then
		return false, "Someone is already trading"
	end
	for _, p in { player, req.From } do
		local ok, why = TradeService.CanTrade(p)
		if not ok then
			return false, p.DisplayName .. ": " .. why
		end
	end
	return TradeService.Open(req.From, player)
end

local function action(player, kind, arg)
	if kind == "Request" then
		return request(player, arg)
	elseif kind == "Answer" then
		return answer(player, arg == true)
	elseif kind == "MyStuff" then
		return true, myStuff(player)
	elseif kind == "History" then
		local profile = DataService.Get(player)
		return true, profile and profile.TradeHistory or {}
	elseif kind == "CanTrade" then
		return TradeService.CanTrade(player)
	elseif kind == "GoPlaza" then
		return Plaza.ToPlaza(player)
	elseif kind == "GoGame" then
		return Plaza.ToGame(player)
	elseif kind == "StallShow" then
		return require(script.Parent.BoothService).SetShow(player, arg)
	elseif kind == "StallLeave" then
		return require(script.Parent.BoothService).Leave(player)
	end
	local session = sessions[player]
	if not session then
		return false, "You're not in a trade"
	end
	if session.Busy then
		return false, "Trading..."
	end
	local profile = DataService.Get(player)
	if kind == "Cancel" then
		close(session, player.DisplayName .. " cancelled the trade")
		return true
	elseif kind == "Add" then
		local asset = Trade.Clean(arg)
		if not asset or not profile then
			return false, "Unknown thing"
		end
		local offer = session.Offers[player]
		if #offer >= Trade.MaxPerSide then
			return false, "Up to " .. Trade.MaxPerSide .. " things a side"
		end
		local key = Trade.Key(asset)
		for _, a in offer do
			if Trade.Key(a) == key then
				return false, "Already in the trade"
			end
		end
		local ok, why = Trade.CanOffer(profile, asset)
		if not ok then
			return false, why
		end
		table.insert(offer, asset)
		changed(session)
		return true
	elseif kind == "Remove" then
		local offer = session.Offers[player]
		for i, a in offer do
			if Trade.Key(a) == arg then
				table.remove(offer, i)
				changed(session)
				return true
			end
		end
		return false, "Not in the trade"
	elseif kind == "Ready" then
		if arg ~= true then
			changed(session) -- (taking Ready back also sends a Confirm screen back to the offers)
			return true
		end
		if os.clock() < session.ChangedAt + Trade.ChangeLockSeconds then
			return false, "The offer just changed. Check it"
		end
		if #session.Offers[session.A] == 0 and #session.Offers[session.B] == 0 then
			return false, "Put something in first"
		end
		session.Ready[player] = true
		if session.Ready[session.A] and session.Ready[session.B] then
			session.Stage = "Confirm"
			session.ConfirmAt = os.clock()
			session.Confirm = {}
			push(session)
			task.delay(Trade.ConfirmSeconds + 0.05, function()
				if sessions[player] == session and session.Stage == "Confirm" then
					push(session)
				end
			end)
		else
			push(session)
		end
		return true
	elseif kind == "Confirm" then
		if session.Stage ~= "Confirm" then
			return false, "Both press Ready first"
		end
		if os.clock() < session.ConfirmAt + Trade.ConfirmSeconds then
			return false, "Take a last look first"
		end
		session.Confirm[player] = true
		if not (session.Confirm[session.A] and session.Confirm[session.B]) then
			push(session)
			return true
		end
		session.Busy = true
		push(session)
		local ok, why = execute(session)
		session.Busy = false
		if ok then
			close(session, "Trade done!")
			return true
		end
		if sessions[session.A] == session then
			changed(session)
			for _, p in { session.A, session.B } do
				Remotes.Trade:FireClient(p, "Message", why)
			end
		end
		return false, why
	end
	return false, "Unknown action"
end

function TradeService.Start()
	Remotes.TradeAction.OnServerInvoke = action
	table.insert(DataService.BeforeReady, function(player, profile)
		TradeService.Replay(player, profile)
	end)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(readPolicy, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(readPolicy, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			close(session, player.DisplayName .. " left")
		end
		requests[player] = nil
		policyOk[player] = nil
	end)
	-- a run starting closes every open trade (the hero needs the screen)
	local folder = ReplicatedStorage:WaitForChild("GameState")
	folder:GetAttributeChangedSignal("State"):Connect(function()
		local state = State.Get("State")
		if state == "Wave" or state == "Break" then
			local seen = {}
			for _, session in sessions do
				if not seen[session] then
					seen[session] = true
					close(session, "The battle started")
				end
			end
		end
	end)
end

-- (for the autotest)
TradeService._Execute = execute
TradeService._Sessions = sessions

return TradeService
