-- The Collection Book on the server (shared/Collection.luau): stamps every form a player has owned, shows the book
-- on the player ("Book" attribute) and pays the stamp milestones once each.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Collection = require(ReplicatedStorage.Shared.Collection)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)

local BookService = {}

-- the book on the player: { [key] = "ngrs" } (the forms found) and the claimed milestones
local function publish(player, profile)
	local compact = {}
	for key, page in type(profile.Book) == "table" and profile.Book or {} do
		if type(page) == "table" then
			local forms = ""
			for _, f in Collection.Forms do
				if page[f.Id] then
					forms ..= f.Id
				end
			end
			compact[key] = forms
		end
	end
	player:SetAttribute("Book", HttpService:JSONEncode(compact))
	player:SetAttribute("BookClaimed", HttpService:JSONEncode(profile.BookClaimed or {}))
	local have, total = Collection.Count(profile.Book)
	player:SetAttribute("BookStamps", have)
	player:SetAttribute("BookTotal", total)
end

-- looks at everything the player holds and stamps new forms. Tells the player about new ones (one line).
function BookService.Scan(player, quiet)
	local profile = DataService.Get(player)
	if not profile then
		return {}
	end
	local new = Collection.Scan(profile)
	publish(player, profile)
	if not quiet and #new > 0 then
		local first = new[1]
		local entry = Collection.ByKey[first.Key]
		local formName = Collection.FormName(first.Form)
		local text = string.format("New in your Collection Book: %s %s%s", Collection.NumberText(entry), entry.Name,
			first.Form ~= "n" and (" (" .. formName .. ")") or "")
		if #new > 1 then
			text ..= string.format(" and %d more", #new - 1)
		end
		Remotes.Notify:FireClient(player, text, Color3.fromRGB(235, 215, 160))
	end
	return new
end

-- pays every milestone the book has reached and not been paid for
local function claim(player)
	local profile = DataService.Get(player)
	if not profile then
		return false, "Still loading"
	end
	profile.BookClaimed = type(profile.BookClaimed) == "table" and profile.BookClaimed or {}
	local have = Collection.Count(profile.Book)
	local gold, gems = 0, 0
	for i, m in Collection.Milestones do
		-- (string keys: a save can't hold an array with gaps)
		if have >= m.At and not profile.BookClaimed[tostring(i)] then
			profile.BookClaimed[tostring(i)] = true
			gold += m.Gold or 0
			gems += m.Gems or 0
		end
	end
	if gold == 0 and gems == 0 then
		local nextOne = Collection.NextMilestone(profile.BookClaimed)
		return false, nextOne and ("Collect " .. nextOne.At .. " stamps for the next reward") or "Every reward claimed"
	end
	DataService.AddGold(player, gold)
	DataService.AddGems(player, gems)
	publish(player, profile)
	task.spawn(DataService.Save, player)
	return true, gold, gems
end

function BookService.Start()
	Remotes.ClaimBook.OnServerInvoke = claim
	table.insert(DataService.OnLoaded, function(player)
		BookService.Scan(player, true)
	end)
end

return BookService
