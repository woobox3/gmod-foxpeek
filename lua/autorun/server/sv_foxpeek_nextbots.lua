if CLIENT then return end

local NET_MESSAGE = "foxpeek_nextbot_settings"
local MAX_LISTED_NEXTBOTS = 255
local overrides = setmetatable({}, { __mode = "k" })

util.AddNetworkString(NET_MESSAGE)

local function IsAuthorized(player)
	return IsValid(player) and (player:IsAdmin() or game.SinglePlayer())
end

local function SendStatus(player, success, message)
	net.Start(NET_MESSAGE)
	net.WriteUInt(4, 3)
	net.WriteBool(success)
	net.WriteString(message)
	net.Send(player)
end

local function GetDesiredSpeed(nextbot)
	local locomotion = nextbot.loco
	if locomotion and isfunction(locomotion.GetDesiredSpeed) then
		return locomotion:GetDesiredSpeed()
	end
	return 0
end

local function SendNextBotList(player)
	local nextbots = {}
	for _, entity in ipairs(ents.GetAll()) do
		if entity:IsNextBot() then
			nextbots[#nextbots + 1] = entity
		end
	end
	table.sort(nextbots, function(left, right)
		return left:EntIndex() < right:EntIndex()
	end)

	local truncated = #nextbots > MAX_LISTED_NEXTBOTS
	net.Start(NET_MESSAGE)
	net.WriteUInt(3, 3)
	net.WriteUInt(math.min(#nextbots, MAX_LISTED_NEXTBOTS), 8)
	net.WriteBool(truncated)
	for index = 1, math.min(#nextbots, MAX_LISTED_NEXTBOTS) do
		local entity = nextbots[index]
		local settings = entity.FoxpeekNextBotSettings
		net.WriteUInt(entity:EntIndex(), 16)
		net.WriteString(entity:GetClass())
		net.WriteString(entity:GetModel() or "")
		net.WriteFloat(settings and settings.speed or GetDesiredSpeed(entity))
		net.WriteFloat(settings and settings.hullScale or 1)
	end
	net.Send(player)
end

local function IsFiniteNumber(value)
	return isnumber(value) and value == value and value ~= math.huge and value ~= -math.huge
end

local function ApplySettings(nextbot, speed, hullScale)
	local locomotion = nextbot.loco
	if not locomotion or not isfunction(locomotion.SetDesiredSpeed) then
		return false, "This NextBot does not expose a compatible locomotor."
	end
	if not isfunction(nextbot.GetCollisionBounds) or not isfunction(nextbot.SetCollisionBounds) then
		return false, "This NextBot does not expose collision bounds."
	end

	if not nextbot.FoxpeekOriginalCollisionBounds then
		local mins, maxs = nextbot:GetCollisionBounds()
		nextbot.FoxpeekOriginalCollisionBounds = { mins = mins, maxs = maxs }
	end
	local bounds = nextbot.FoxpeekOriginalCollisionBounds
	nextbot:SetCollisionBounds(bounds.mins * hullScale, bounds.maxs * hullScale)
	locomotion:SetDesiredSpeed(speed)

	local settings = { speed = speed, hullScale = hullScale }
	nextbot.FoxpeekNextBotSettings = settings
	overrides[nextbot] = settings
	return true
end

local function ResetSettings(nextbot)
	local bounds = nextbot.FoxpeekOriginalCollisionBounds
	if bounds and isfunction(nextbot.SetCollisionBounds) then
		nextbot:SetCollisionBounds(bounds.mins, bounds.maxs)
	end
	nextbot.FoxpeekOriginalCollisionBounds = nil
	nextbot.FoxpeekNextBotSettings = nil
	overrides[nextbot] = nil
end

net.Receive(NET_MESSAGE, function(_, player)
	local action = net.ReadUInt(3)
	if not IsAuthorized(player) then
		SendStatus(player, false, "Only server admins can view or change NextBot settings.")
		return
	end

	if action == 0 then
		SendNextBotList(player)
		return
	end

	if action ~= 1 and action ~= 2 then return end
	local entityIndex = net.ReadUInt(16)
	local nextbot = Entity(entityIndex)
	if not IsValid(nextbot) or not nextbot:IsNextBot() then
		SendStatus(player, false, "That NextBot is no longer available.")
		return
	end

	if action == 2 then
		ResetSettings(nextbot)
		SendStatus(player, true, "Settings reset; the NextBot's own behavior is restored.")
		return
	end

	local speed = net.ReadFloat()
	local hullScale = net.ReadFloat()
	if not IsFiniteNumber(speed) or speed < 0 or speed > 1500
		or not IsFiniteNumber(hullScale) or hullScale < 0.1 or hullScale > 5 then
		SendStatus(player, false, "Settings are outside the allowed range.")
		return
	end

	local success, message = ApplySettings(nextbot, speed, hullScale)
	if success then
		SendStatus(player, true, "Settings applied to " .. nextbot:GetClass() .. ".")
	else
		SendStatus(player, false, message)
	end
end)

timer.Create("Foxpeek.NextBotSettings", 0.1, 0, function()
	for nextbot, settings in pairs(overrides) do
		if not IsValid(nextbot) then
			overrides[nextbot] = nil
		elseif nextbot:IsNextBot() and nextbot.loco
			and isfunction(nextbot.loco.SetDesiredSpeed) then
			nextbot.loco:SetDesiredSpeed(settings.speed)
		end
	end
end)
