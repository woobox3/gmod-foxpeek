if SERVER then return end

local Foxpeek = {}
local THEME_PALETTES = {
	dark = {
		background = Color(13, 13, 13),
		surface = Color(21, 21, 21),
		surfaceRaised = Color(30, 30, 30),
		border = Color(48, 48, 48),
		text = Color(255, 255, 255),
		muted = Color(142, 153, 170),
		accent = Color(100, 170, 255),
		accentHover = Color(127, 188, 255),
		accentText = Color(255, 255, 255),
		hoverSurface = Color(39, 39, 39),
		selectedSurface = Color(48, 48, 48),
		success = Color(113, 211, 160),
		warning = Color(241, 190, 101),
		error = Color(255, 120, 120)
	},
	light = {
		background = Color(239, 242, 247),
		surface = Color(255, 255, 255),
		surfaceRaised = Color(229, 235, 243),
		border = Color(196, 205, 216),
		text = Color(0, 0, 0),
		muted = Color(100, 113, 130),
		accent = Color(45, 112, 205),
		accentHover = Color(65, 130, 220),
		accentText = Color(0, 0, 0),
		hoverSurface = Color(214, 224, 237),
		selectedSurface = Color(203, 221, 245),
		success = Color(35, 130, 82),
		warning = Color(170, 105, 0),
		error = Color(190, 45, 45)
	}
}
local C = {}
local themeConVar = CreateClientConVar("foxpeek_theme", "dark", true, false, "Foxpeek color theme (dark or light).")
local languageConVar = CreateClientConVar("foxpeek_language", "en", true, false, "Foxpeek interface language.")
local AVAILABLE_LANGUAGES = {
	en = "English"
}
local ApplyOpenTheme

local function SetTheme(name)
	local palette = THEME_PALETTES[name] or THEME_PALETTES.dark
	for role, color in pairs(palette) do
		C[role] = color
	end
	C.name = palette == THEME_PALETTES.light and "light" or "dark"
end

SetTheme(themeConVar:GetString())
cvars.AddChangeCallback("foxpeek_theme", function(_, _, value)
	SetTheme(value)
	if ApplyOpenTheme then ApplyOpenTheme() end
end, "Foxpeek.Theme")

local MAX_FILE_SIZE = 512 * 1024
local MAX_IMAGE_SIZE = 8 * 1024 * 1024
local MAX_PACKET_LOG = 200
local NEXTBOT_NET_MESSAGE = "foxpeek_nextbot_settings"
local SWEP_NET_MESSAGE = "foxpeek_swep_settings"
local MODEL_SCALE_NET_MESSAGE = "foxpeek_model_scale"
local ACTIVITY_NET_MESSAGE = "foxpeek_server_activity"
local packetLog = {}
local OnPacketLogged
local packetUpdateScheduled = false
local READABLE_EXTENSIONS = {
	cfg = true,
	csv = true,
	css = true,
	html = true,
	js = true,
	json = true,
	lua = true,
	log = true,
	md = true,
	text = true,
	txt = true,
	vdf = true,
	xml = true,
	yaml = true,
	yml = true
}
local IMAGE_MIME_TYPES = {
	bmp = "image/bmp",
	gif = "image/gif",
	jpeg = "image/jpeg",
	jpg = "image/jpeg",
	png = "image/png",
	webp = "image/webp"
}

surface.CreateFont("Foxpeek.Title", {
	font = "Roboto",
	size = 20,
	weight = 700,
	extended = true
})

surface.CreateFont("Foxpeek.Body", {
	font = "Roboto",
	size = 14,
	weight = 400,
	extended = true
})

surface.CreateFont("Foxpeek.Small", {
	font = "Roboto",
	size = 12,
	weight = 400,
	extended = true
})

local function SetStatus(label, message, color)
	if IsValid(label) then
		label:SetText(message)
		local role = label.FoxpeekTextRole
		if not role then
			role = "muted"
			for _, candidate in ipairs({ "muted", "success", "warning", "error" }) do
				if color == C[candidate] then
					role = candidate
					break
				end
			end
		end
		label.FoxpeekTextRole = role
		label:SetTextColor(C[role])
	end
end

local function SetThemeTextColor(panel, role)
	panel.FoxpeekTextRole = role
	panel:SetTextColor(C[role])
end

local function RecordPacket(direction, name, sizeBytes)
	local entry = {
		time = os.date("%H:%M:%S"),
		direction = direction,
		name = name,
		sizeBytes = math.max(0, math.ceil(tonumber(sizeBytes) or 0))
	}
	packetLog[#packetLog + 1] = entry
	if #packetLog > MAX_PACKET_LOG then
		table.remove(packetLog, 1)
	end
	if OnPacketLogged and not packetUpdateScheduled then
		packetUpdateScheduled = true
		timer.Simple(0, function()
			packetUpdateScheduled = false
			if OnPacketLogged then OnPacketLogged() end
		end)
	end
end

local function SendTrackedPacket(name)
	local sizeBytes = net.BytesWritten()
	net.SendToServer()
	RecordPacket("Client -> Server", name, sizeBytes)
end

local function CssColor(color)
	return string.format("rgb(%d, %d, %d)", color.r, color.g, color.b)
end

local function CssColorAlpha(color, alpha)
	return string.format("rgba(%d, %d, %d, %.2f)", color.r, color.g, color.b, alpha)
end

local function ApplyThemeColors(panel)
	if not IsValid(panel) then return end
	if panel.FoxpeekTextRole and isfunction(panel.SetTextColor) then
		panel:SetTextColor(C[panel.FoxpeekTextRole])
	end
	if not panel.FoxpeekTextRole and isfunction(panel.SetTextColor) then
		panel:SetTextColor(C.text)
	end
	if panel.FoxpeekPlaceholderRole and isfunction(panel.SetPlaceholderColor) then
		panel:SetPlaceholderColor(C[panel.FoxpeekPlaceholderRole])
	end
	for _, child in ipairs(panel:GetChildren()) do
		ApplyThemeColors(child)
	end
end

local function StyleNumberSlider(slider)
	SetThemeTextColor(slider.Label, "text")
	SetThemeTextColor(slider.TextArea, "text")
	slider.TextArea.Paint = function(self, width, height)
		draw.RoundedBox(4, 0, 0, width, height, C.surface)
		self:DrawTextEntryText(C.text, C.accent, C.text)
	end
	slider.Slider.Paint = function(_, width, height)
		draw.RoundedBox(3, 0, height / 2 - 2, width, 4, C.border)
	end
	slider.Slider.Knob.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.accent)
	end
end

local function MakeButton(parent, text, onClick, accent)
	local button = vgui.Create("DButton", parent)
	button:SetText(text)
	button:SetFont("Foxpeek.Body")
	SetThemeTextColor(button, accent and "accentText" or "text")
	button:SetCursor("hand")
	button:SetTall(34)
	button:DockMargin(0, 0, 8, 0)
	button.Paint = function(self, width, height)
		local color = accent and C.accent or C.surfaceRaised
		if not self:IsEnabled() then
			color = C.border
		elseif self:IsHovered() then
			color = accent and C.accentHover or C.hoverSurface
		end
		draw.RoundedBox(6, 0, 0, width, height, color)
		draw.SimpleText(self:GetText(), "Foxpeek.Body", width / 2, height / 2,
			accent and C.accentText or C.text, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	button.DoClick = onClick
	return button
end

local function StyleScrollBar(bar)
	bar:SetWide(8)
	bar.Paint = function(_, width, height)
		draw.RoundedBox(4, 0, 0, width, height, C.surface)
	end
	bar.btnUp.Paint = function() end
	bar.btnDown.Paint = function() end
	bar.btnGrip.Paint = function(self, width, height)
		draw.RoundedBox(4, 1, 0, width - 2, height, self:IsHovered() and C.accent or C.border)
	end
end

local function StyleScrollPanel(panel)
	StyleScrollBar(panel:GetVBar())
end

local function AnimatePanelIn(panel)
	if not IsValid(panel) then return end
	panel:SetAlpha(0)
	panel:SetVisible(true)
	panel:AlphaTo(255, 0.18, 0)
end

local function NormalizePath(path)
	path = tostring(path or ""):gsub("\\", "/"):gsub("^/+", ""):gsub("/+$", "")
	for component in string.gmatch(path, "[^/]+") do
		if component == "." or component == ".." then return nil end
	end
	return path
end

local function JoinPath(parent, child)
	if parent == "" then return child end
	return parent .. "/" .. child
end

local function IsReadableTextFile(path)
	local extension = string.GetExtensionFromFilename(path)
	return extension and READABLE_EXTENSIONS[string.lower(extension)] == true
end

local function GetImageThumbnail(path)
	local extension = string.lower(string.GetExtensionFromFilename(path) or "")
	if not IMAGE_MIME_TYPES[extension] then return nil end

	local lowerPath = string.lower(path)
	local materialsStart = string.find(lowerPath, "materials/", 1, true)
	if not materialsStart then return nil end

	local materialPath = string.sub(path, materialsStart + #"materials/")
	if materialPath == "" or not file.Exists("materials/" .. materialPath, "GAME") then
		return nil
	end

	local size = file.Size(path, "GAME")
	if size and size > MAX_IMAGE_SIZE then return nil end

	local material = Material(materialPath, "smooth")
	if material:IsError() then return nil end
	return material
end

local function GetLogoMaterialPath()
	local path = "foxpeek/icon.png"
	if not file.Exists("materials/" .. path, "GAME") then
		return "icon16/application.png"
	end

	local material = Material(path, "smooth")
	if material:IsError() then
		return "icon16/application.png"
	end

	return path
end

local function IsLuaFile(path)
	return string.lower(string.GetExtensionFromFilename(path) or "") == "lua"
end

local function RunClientCode(source, path, statusLabel)
	local identifier = "@foxpeek/" .. path
	local compiled = CompileString(source, identifier, false)
	if isstring(compiled) then
		SetStatus(statusLabel, "Compile error. See the console for details.", C.error)
		ErrorNoHalt("[foxpeek] " .. tostring(compiled) .. "\n")
		return
	end

	local ok, err = pcall(RunString, source, identifier, true)
	if not ok then
		SetStatus(statusLabel, "Run failed. See the console for details.", C.error)
		ErrorNoHalt("[foxpeek] " .. tostring(err) .. "\n")
		return
	end

	SetStatus(statusLabel, "Run finished. Check the console for runtime errors.", C.success)
	print("[foxpeek] Ran client Lua from " .. path)
end

function Foxpeek.Close()
	if IsValid(Foxpeek.Frame) then
		Foxpeek.Frame:Close()
	end
end

function Foxpeek.Open()
	if IsValid(Foxpeek.Frame) then
		Foxpeek.Frame:MakePopup()
		return
	end

	local frame = vgui.Create("DFrame")
	Foxpeek.Frame = frame
	frame:SetTitle("")
	frame:SetDraggable(true)
	frame:ShowCloseButton(false)
	frame:SetSizable(false)
	local screenWidth = math.max(420, ScrW() - 48)
	local screenHeight = math.max(360, ScrH() - 48)
	local minWidth = math.min(820, screenWidth)
	local minHeight = math.min(540, screenHeight)
	frame:SetMinWidth(minWidth)
	frame:SetMinHeight(minHeight)
	local savedSize = Foxpeek.WindowSize or {}
	frame:SetSize(
		math.max(minWidth, math.min(savedSize[1] or 1180, screenWidth)),
		math.max(minHeight, math.min(savedSize[2] or 780, screenHeight))
	)
	frame:Center()
	frame:MakePopup()
	frame.Paint = function(_, width, height)
		draw.RoundedBox(10, 0, 0, width, height, C.background)
		surface.SetDrawColor(C.border)
		surface.DrawOutlinedRect(0, 0, width, height, 1)
	end
	frame.OnClose = function(self)
		if Foxpeek.Frame == self then
			Foxpeek.Frame = nil
			ApplyOpenTheme = nil
		end
	end
	local resizeGrip
	frame.OnSizeChanged = function(_, width, height)
		Foxpeek.WindowSize = { width, height }
		if IsValid(resizeGrip) then
			resizeGrip:SetPos(width - resizeGrip:GetWide(), height - resizeGrip:GetTall())
		end
	end

	local header = vgui.Create("DPanel", frame)
	header:Dock(TOP)
	header:SetTall(64)
	header:DockMargin(16, 10, 16, 8)
	header.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local logo = vgui.Create("DImage", header)
	logo:Dock(LEFT)
	logo:DockMargin(12, 9, 8, 9)
	logo:SetWide(46)
	logo:SetMaterial(Material(GetLogoMaterialPath(), "smooth"))
	logo:SetKeepAspect(true)
	logo:SetMouseInputEnabled(false)

	local title = vgui.Create("DLabel", header)
	title:Dock(LEFT)
	title:DockMargin(4, 0, 0, 0)
	title:SetWide(190)
	title:SetText("foxpeek v0.4.3")
	title:SetFont("Foxpeek.Title")
	SetThemeTextColor(title, "text")

	local subtitle = vgui.Create("DLabel", header)
	subtitle:Dock(FILL)
	subtitle:SetText("Garry's Mod file browser and tuning tools")
	subtitle:SetFont("Foxpeek.Small")
	SetThemeTextColor(subtitle, "muted")

	local closeButton = vgui.Create("DButton", header)
	closeButton:Dock(RIGHT)
	closeButton:DockMargin(0, 14, 14, 14)
	closeButton:SetWide(36)
	closeButton:SetText("X")
	closeButton:SetFont("Foxpeek.Title")
	SetThemeTextColor(closeButton, "muted")
	closeButton.Paint = function(self, width, height)
		draw.RoundedBox(6, 0, 0, width, height, self:IsHovered() and C.surfaceRaised or C.surface)
		draw.SimpleText("X", "Foxpeek.Title", width / 2, height / 2, C.muted,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	closeButton.DoClick = function() Foxpeek.Close() end

	local navigation = vgui.Create("DPanel", frame)
	navigation:Dock(TOP)
	navigation:DockMargin(16, 0, 16, 10)
	navigation:SetTall(38)
	navigation.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local activePage = "files"
	local tabButtons = {}
	for _, tab in ipairs({
		{ page = "files", text = "Files" },
		{ page = "nextbots", text = frame:GetWide() < 500 and "Bots" or "NextBots" },
		{ page = "sweps", text = "SWEPs" },
		{ page = "modelscale", text = frame:GetWide() < 600 and "Scale" or "Model Scale" },
		{ page = "activity", text = "Activity" },
		{ page = "packets", text = "Packets" },
		{ page = "settings", text = "Settings" }
	}) do
		local currentTab = tab
		local button = vgui.Create("DButton", navigation)
		button:Dock(LEFT)
		button:DockMargin(5, 4, 2, 4)
		button:SetWide(math.floor(math.min(88, (frame:GetWide() - 81) / 7)))
		button:SetText("")
		button:SetCursor("hand")
		button.Paint = function(self, width, height)
			local selected = activePage == currentTab.page
			if selected or self:IsHovered() then
				draw.RoundedBox(5, 0, 0, width, height, selected and C.selectedSurface or C.hoverSurface)
			end
			draw.SimpleText(currentTab.text, "Foxpeek.Small", width / 2, height / 2,
				selected and C.text or C.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			if selected then
				draw.RoundedBox(2, 12, height - 3, width - 24, 2, C.accent)
			end
		end
		tabButtons[currentTab.page] = button
	end

	local content = vgui.Create("DPanel", frame)
	content:Dock(FILL)
	content:DockMargin(16, 0, 16, 12)
	content.Paint = nil

	local filesPage = vgui.Create("DPanel", content)
	filesPage:Dock(FILL)
	filesPage.Paint = nil

	local nextbotPage = vgui.Create("DPanel", content)
	nextbotPage:Dock(FILL)
	nextbotPage:SetVisible(false)
	nextbotPage.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local swepPage = vgui.Create("DPanel", content)
	swepPage:Dock(FILL)
	swepPage:SetVisible(false)
	swepPage.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local modelScalePage = vgui.Create("DPanel", content)
	modelScalePage:Dock(FILL)
	modelScalePage:SetVisible(false)
	modelScalePage.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local activityPage = vgui.Create("DPanel", content)
	activityPage:Dock(FILL)
	activityPage:SetVisible(false)
	activityPage.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local packetsPage = vgui.Create("DPanel", content)
	packetsPage:Dock(FILL)
	packetsPage:SetVisible(false)
	packetsPage.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local settingsPage = vgui.Create("DPanel", content)
	settingsPage:Dock(FILL)
	settingsPage:SetVisible(false)
	settingsPage.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local settingsHeading = vgui.Create("DLabel", settingsPage)
	settingsHeading:Dock(TOP)
	settingsHeading:DockMargin(18, 16, 18, 4)
	settingsHeading:SetTall(26)
	settingsHeading:SetText("SETTINGS")
	settingsHeading:SetFont("Foxpeek.Small")
	SetThemeTextColor(settingsHeading, "muted")

	local settingsCard = vgui.Create("DPanel", settingsPage)
	settingsCard:Dock(TOP)
	settingsCard:DockMargin(14, 8, 14, 0)
	settingsCard:SetTall(210)
	settingsCard.Paint = function(_, width, height)
		draw.RoundedBox(6, 0, 0, width, height, C.background)
	end

	local appearanceHeading = vgui.Create("DLabel", settingsCard)
	appearanceHeading:Dock(TOP)
	appearanceHeading:DockMargin(14, 12, 14, 2)
	appearanceHeading:SetTall(24)
	appearanceHeading:SetText("Appearance")
	appearanceHeading:SetFont("Foxpeek.Body")
	SetThemeTextColor(appearanceHeading, "text")

	local appearanceDescription = vgui.Create("DLabel", settingsCard)
	appearanceDescription:Dock(TOP)
	appearanceDescription:DockMargin(14, 0, 14, 8)
	appearanceDescription:SetTall(20)
	appearanceDescription:SetText("Choose the look that feels right.")
	appearanceDescription:SetFont("Foxpeek.Small")
	SetThemeTextColor(appearanceDescription, "muted")

	local themeOptions = vgui.Create("DPanel", settingsCard)
	themeOptions:Dock(TOP)
	themeOptions:DockMargin(14, 0, 14, 12)
	themeOptions:SetTall(34)
	themeOptions.Paint = nil

	local function AddThemeOption(label, theme)
		local button = MakeButton(themeOptions, label, function()
			RunConsoleCommand("foxpeek_theme", theme)
		end)
		button:SetText("")
		button:Dock(LEFT)
		button:SetWide(92)
		button:DockMargin(0, 0, 8, 0)
		button.Paint = function(self, width, height)
			local selected = C.name == theme
			draw.RoundedBox(6, 0, 0, width, height,
				selected and C.selectedSurface or self:IsHovered() and C.hoverSurface or C.surfaceRaised)
			if selected then
				surface.SetDrawColor(C.accent)
				surface.DrawOutlinedRect(0, 0, width, height, 1)
			end
			draw.SimpleText(label, "Foxpeek.Small", width / 2, height / 2, C.text,
				TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		return button
	end

	AddThemeOption("Dark", "dark")
	AddThemeOption("Light", "light")

	local languageHeading = vgui.Create("DLabel", settingsCard)
	languageHeading:Dock(TOP)
	languageHeading:DockMargin(14, 0, 14, 2)
	languageHeading:SetTall(22)
	languageHeading:SetText("Language")
	languageHeading:SetFont("Foxpeek.Body")
	SetThemeTextColor(languageHeading, "text")

	local languageChoice = vgui.Create("DComboBox", settingsCard)
	languageChoice:Dock(TOP)
	languageChoice:DockMargin(14, 0, 14, 4)
	languageChoice:SetTall(30)
	languageChoice:SetSortItems(false)
	local currentLanguage = languageConVar:GetString()
	if not AVAILABLE_LANGUAGES[currentLanguage] then currentLanguage = "en" end
	languageChoice:SetValue(AVAILABLE_LANGUAGES[currentLanguage])
	for code, label in pairs(AVAILABLE_LANGUAGES) do
		languageChoice:AddChoice(label, code, code == currentLanguage)
	end
	SetThemeTextColor(languageChoice, "text")
	languageChoice.Paint = function(self, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.surfaceRaised)
		draw.SimpleText(self:GetValue(), "Foxpeek.Small", 10, height / 2, C.text,
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText("v", "Foxpeek.Small", width - 12, height / 2, C.muted,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	languageChoice.OnSelect = function(_, _, _, value)
		if value then RunConsoleCommand("foxpeek_language", value) end
	end

	local languageNote = vgui.Create("DLabel", settingsCard)
	languageNote:Dock(TOP)
	languageNote:DockMargin(14, 0, 14, 8)
	languageNote:SetTall(18)
	languageNote:SetText("English is currently the only available language.")
	languageNote:SetFont("Foxpeek.Small")
	SetThemeTextColor(languageNote, "muted")

	local activityHeading = vgui.Create("DLabel", activityPage)
	activityHeading:Dock(TOP)
	activityHeading:DockMargin(14, 12, 14, 4)
	activityHeading:SetTall(24)
	activityHeading:SetText("SERVER ACTIVITY")
	activityHeading:SetFont("Foxpeek.Small")
	SetThemeTextColor(activityHeading, "text")

	local activityInfo = vgui.Create("DLabel", activityPage)
	activityInfo:Dock(TOP)
	activityInfo:DockMargin(14, 0, 14, 8)
	activityInfo:SetTall(44)
	activityInfo:SetWrap(true)
	activityInfo:SetText("Requires FoxPeek installed server-side. Lists mounted Workshop addons, spawned entities, and recent server-side sound events; emissions do not prove a sound is still playing.")
	activityInfo:SetFont("Foxpeek.Small")
	SetThemeTextColor(activityInfo, "text")

	local activityActions = vgui.Create("DPanel", activityPage)
	activityActions:Dock(TOP)
	activityActions:DockMargin(14, 0, 14, 8)
	activityActions:SetTall(34)
	activityActions.Paint = nil

	local activityLists = {}
	local activityStatus

	local activityContent = vgui.Create("DPanel", activityPage)
	activityContent:Dock(FILL)
	activityContent:DockMargin(12, 0, 12, 10)
	activityContent.Paint = nil

	local activitySections = {}
	local activityColumns = {}
	local function CreateActivitySection(title, firstColumn, firstColumnRatio, secondColumn)
		local section = vgui.Create("DPanel", activityContent)
		section:Dock(LEFT)
		section:DockMargin(0, 0, 8, 0)
		section.Paint = nil
		activitySections[#activitySections + 1] = section

		local heading = vgui.Create("DLabel", section)
		heading:Dock(TOP)
		heading:DockMargin(2, 4, 2, 4)
		heading:SetTall(22)
		heading:SetText(title)
		heading:SetFont("Foxpeek.Body")
		SetThemeTextColor(heading, "text")

		local list = vgui.Create("DListView", section)
		list:Dock(FILL)
		list:DockMargin(0, 0, 0, 4)
		list.Paint = function(_, width, height)
			draw.RoundedBox(5, 0, 0, width, height, C.background)
		end
		local firstColumnControl = list:AddColumn(firstColumn)
		list:AddColumn(secondColumn)
		StyleScrollBar(list.VBar)
		activityLists[#activityLists + 1] = list
		activityColumns[#activityColumns + 1] = {
			control = firstColumnControl,
			ratio = firstColumnRatio
		}
		return list
	end

	local addonActivityList = CreateActivitySection("Mounted addons", "Addon", 0.55, "Workshop ID")
	local entityActivityList = CreateActivitySection("Spawned entities", "Type", 0.34, "Entity")
	local soundActivityList = CreateActivitySection("Recent sound events", "Sound", 0.58, "Source")

	local function LayoutActivitySections(width)
		if width <= 0 then width = frame:GetWide() - 56 end
		local sectionWidth = math.floor((width - 24) / 3)
		for index, section in ipairs(activitySections) do
			section:SetWide(sectionWidth)
			local column = activityColumns[index]
			column.control:SetFixedWidth(math.max(56, math.floor(sectionWidth * column.ratio)))
		end
	end
	activityContent.OnSizeChanged = function(_, width)
		LayoutActivitySections(width)
	end
	LayoutActivitySections(activityContent:GetWide())

	local function RefreshActivity()
		if not IsValid(activityStatus) then return end
		for _, list in ipairs(activityLists) do
			list:Clear()
		end
		SetStatus(activityStatus, "Requesting server activity...", C.text)
		net.Start(ACTIVITY_NET_MESSAGE)
		net.WriteUInt(0, 2)
		SendTrackedPacket(ACTIVITY_NET_MESSAGE)
	end

	local refreshActivityButton = MakeButton(activityActions, "Refresh", RefreshActivity)
	refreshActivityButton:Dock(LEFT)
	activityStatus = vgui.Create("DLabel", activityActions)
	activityStatus:Dock(FILL)
	activityStatus:DockMargin(8, 0, 0, 0)
	activityStatus:SetFont("Foxpeek.Small")
	activityStatus:SetText("Select Refresh to request a server snapshot.")
	SetThemeTextColor(activityStatus, "text")

	local packetsHeading = vgui.Create("DLabel", packetsPage)
	packetsHeading:Dock(TOP)
	packetsHeading:DockMargin(14, 12, 14, 4)
	packetsHeading:SetTall(24)
	packetsHeading:SetText("PACKETS")
	packetsHeading:SetFont("Foxpeek.Small")
	SetThemeTextColor(packetsHeading, "text")

	local packetsInfo = vgui.Create("DLabel", packetsPage)
	packetsInfo:Dock(TOP)
	packetsInfo:DockMargin(14, 0, 14, 8)
	packetsInfo:SetTall(44)
	packetsInfo:SetWrap(true)
	packetsInfo:SetText("Monitors FoxPeek network messages in both directions. Only message names, direction, size, and time are recorded; packet contents are not stored.")
	packetsInfo:SetFont("Foxpeek.Small")
	SetThemeTextColor(packetsInfo, "text")

	local packetsActions = vgui.Create("DPanel", packetsPage)
	packetsActions:Dock(TOP)
	packetsActions:DockMargin(14, 0, 14, 8)
	packetsActions:SetTall(34)
	packetsActions.Paint = nil

	local packetStatus
	local packetList = vgui.Create("DListView", packetsPage)
	packetList:Dock(FILL)
	packetList:DockMargin(12, 0, 12, 10)
	packetList.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end
	local packetTimeColumn = packetList:AddColumn("Time")
	local packetDirectionColumn = packetList:AddColumn("Direction")
	local packetNameColumn = packetList:AddColumn("Message")
	local packetSizeColumn = packetList:AddColumn("Size")
	local function LayoutPacketColumns(width)
		local available = width - 24
		if available <= 0 then available = frame:GetWide() - 88 end
		local timeWidth = math.max(55, math.min(72, math.floor(available * 0.12)))
		local directionWidth = math.max(80, math.min(120, math.floor(available * 0.2)))
		local sizeWidth = math.max(50, math.min(72, math.floor(available * 0.12)))
		packetTimeColumn:SetFixedWidth(timeWidth)
		packetDirectionColumn:SetFixedWidth(directionWidth)
		packetNameColumn:SetFixedWidth(math.max(100, available - timeWidth - directionWidth - sizeWidth))
		packetSizeColumn:SetFixedWidth(sizeWidth)
	end
	packetList.OnSizeChanged = function(_, width)
		LayoutPacketColumns(width)
	end
	LayoutPacketColumns(packetList:GetWide())
	StyleScrollBar(packetList.VBar)

	local function RenderPacketLog()
		if not IsValid(packetList) then return end
		packetList:Clear()
		for index = #packetLog, 1, -1 do
			local entry = packetLog[index]
			local row = packetList:AddLine(
				entry.time,
				entry.direction,
				entry.name,
				entry.sizeBytes .. " B"
			)
			ApplyThemeColors(row)
		end
		SetStatus(packetStatus, #packetLog .. " FoxPeek messages recorded (latest "
			.. MAX_PACKET_LOG .. " retained).", C.text)
	end

	OnPacketLogged = function()
		if activePage == "packets" then RenderPacketLog() end
	end

	local clearPacketLogButton = MakeButton(packetsActions, "Clear", function()
		for index = #packetLog, 1, -1 do
			packetLog[index] = nil
		end
		RenderPacketLog()
	end)
	clearPacketLogButton:Dock(LEFT)
	packetStatus = vgui.Create("DLabel", packetsActions)
	packetStatus:Dock(FILL)
	packetStatus:DockMargin(8, 0, 0, 0)
	packetStatus:SetFont("Foxpeek.Small")
	packetStatus:SetText("No FoxPeek messages recorded.")
	SetThemeTextColor(packetStatus, "text")

	local browser = vgui.Create("DPanel", filesPage)
	browser:Dock(LEFT)
	browser:SetWide(320)
	browser:DockMargin(0, 0, 12, 0)
	browser.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local browserHeading = vgui.Create("DLabel", browser)
	browserHeading:Dock(TOP)
	browserHeading:DockMargin(14, 12, 14, 8)
	browserHeading:SetTall(22)
	browserHeading:SetText("BROWSE GAME FILES")
	browserHeading:SetFont("Foxpeek.Small")
	SetThemeTextColor(browserHeading, "muted")

	local shortcuts = vgui.Create("DPanel", browser)
	shortcuts:Dock(TOP)
	shortcuts:DockMargin(12, 0, 8, 8)
	shortcuts:SetTall(34)
	shortcuts.Paint = nil

	local path = ""
	local entries = {}
	local selectedPath
	local originalText
	local editorReady = false
	local refreshList
	local openFile
	local status
	local pathLabel
	local list
	local search
	local editor
	local imagePreview
	local imagePreviewSource
	local runButton
	local resetButton

	local function SendEditorText(text)
		if not editorReady or not IsValid(editor) then return end
		local encoded = util.TableToJSON({ text })
		if not encoded then
			SetStatus(status, "Could not transfer text to the editor.", C.error)
			return
		end
		editor:QueueJavascript("window.foxpeekSetText(" .. encoded .. "[0]);")
	end

	local function Navigate(nextPath)
		local normalized = NormalizePath(nextPath)
		if not normalized then
			SetStatus(status, "Invalid path.", C.error)
			return
		end
		path = normalized
		refreshList()
	end

	for _, shortcut in ipairs({
		{ text = "Addons", path = "addons" },
		{ text = "Lua", path = "lua" },
		{ text = "Gamemodes", path = "gamemodes" }
	}) do
		local currentShortcut = shortcut
		local button = vgui.Create("DButton", shortcuts)
		button:Dock(LEFT)
		button:DockMargin(0, 0, 4, 0)
		button:SetWide(90)
		button:SetText(currentShortcut.text)
		button:SetFont("Foxpeek.Small")
		SetThemeTextColor(button, "text")
		button.Paint = function(self, width, height)
			draw.RoundedBox(5, 0, 0, width, height, self:IsHovered() and C.surfaceRaised or C.background)
		end
		button.DoClick = function() Navigate(currentShortcut.path) end
	end

	local location = vgui.Create("DPanel", browser)
	location:Dock(TOP)
	location:DockMargin(12, 0, 12, 7)
	location:SetTall(32)
	location.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end

	local backButton = vgui.Create("DButton", location)
	backButton:Dock(LEFT)
	backButton:SetWide(34)
	backButton:SetText("<")
	backButton:SetFont("Foxpeek.Title")
	SetThemeTextColor(backButton, "text")
	backButton.Paint = function(self, width, height)
		if self:IsHovered() then draw.RoundedBox(5, 0, 0, width, height, C.surfaceRaised) end
	end
	backButton.DoClick = function()
		if path == "" then return end
		local parent = string.match(path, "^(.*)/[^/]+$")
		Navigate(parent or "")
	end

	pathLabel = vgui.Create("DLabel", location)
	pathLabel:Dock(FILL)
	pathLabel:DockMargin(4, 0, 8, 0)
	pathLabel:SetFont("Foxpeek.Small")
	SetThemeTextColor(pathLabel, "muted")
	pathLabel:SetContentAlignment(4)

	search = vgui.Create("DTextEntry", browser)
	search:Dock(TOP)
	search:DockMargin(12, 0, 12, 8)
	search:SetTall(32)
	search:SetFont("Foxpeek.Body")
	search:SetPlaceholderText("Filter this folder...")
	search:SetUpdateOnType(true)
	SetThemeTextColor(search, "text")
	search:SetPlaceholderColor(C.muted)
	search.FoxpeekPlaceholderRole = "muted"
	search:SetCursorColor(C.accent)
	search.Paint = function(self, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
		self:DrawTextEntryText(C.text, C.accent, C.text)
	end

	list = vgui.Create("DScrollPanel", browser)
	list:Dock(FILL)
	list:DockMargin(8, 0, 8, 8)
	StyleScrollPanel(list)

	local editorPanel = vgui.Create("DPanel", filesPage)
	editorPanel:Dock(FILL)
	editorPanel.Paint = function(_, width, height)
		draw.RoundedBox(7, 0, 0, width, height, C.surface)
	end

	local editorHeader = vgui.Create("DPanel", editorPanel)
	editorHeader:Dock(TOP)
	editorHeader:DockMargin(14, 10, 14, 6)
	editorHeader:SetTall(40)
	editorHeader.Paint = nil

	local fileLabel = vgui.Create("DLabel", editorHeader)
	fileLabel:Dock(FILL)
	fileLabel:SetText("Choose a readable file")
	fileLabel:SetFont("Foxpeek.Body")
	SetThemeTextColor(fileLabel, "text")
	fileLabel:SetContentAlignment(4)

	resetButton = MakeButton(editorHeader, "Reset", function()
		if not IsValid(editor) or originalText == nil then return end
		SendEditorText(originalText)
		SetStatus(status, "Editor reset to the mounted file contents.", C.muted)
	end)
	resetButton:Dock(RIGHT)
	resetButton:SetEnabled(false)

	runButton = MakeButton(editorHeader, "Run Live", function()
		if not IsValid(editor) or not selectedPath or not IsLuaFile(selectedPath) then return end
		if editorReady then editor:QueueJavascript("window.foxpeekRunLive();") end
	end, true)
	runButton:Dock(RIGHT)
	runButton:SetEnabled(false)
	runButton:DockMargin(0, 0, 0, 0)

	status = vgui.Create("DLabel", editorPanel)
	status:Dock(BOTTOM)
	status:DockMargin(14, 0, 14, 10)
	status:SetTall(20)
	status:SetFont("Foxpeek.Small")
	status:SetText("Read-only mounted files. Live runs affect only this client session.")
	SetThemeTextColor(status, "muted")

	local warning = vgui.Create("DLabel", editorPanel)
	warning:Dock(BOTTOM)
	warning:DockMargin(14, 0, 14, 4)
	warning:SetTall(32)
	warning:SetWrap(true)
	warning:SetText("Run Live executes Lua on your client. Run only code you trust; unsafe code can affect or freeze your game.")
	warning:SetFont("Foxpeek.Small")
	SetThemeTextColor(warning, "warning")

	local editorWrap = vgui.Create("DPanel", editorPanel)
	editorWrap:Dock(FILL)
	editorWrap:DockMargin(14, 0, 14, 10)
	editorWrap.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end

	editor = vgui.Create("DHTML", editorWrap)
	editor:Dock(FILL)
	editor:SetAllowLua(false)
	imagePreview = vgui.Create("DHTML", editorWrap)
	imagePreview:Dock(FILL)
	imagePreview:SetAllowLua(false)
	imagePreview:SetVisible(false)
	local function UpdateEditorTheme()
		if not editorReady or not IsValid(editor) then return end
		local theme = util.TableToJSON({
			background = CssColor(C.background),
			surface = CssColor(C.surface),
			border = CssColor(C.border),
			text = CssColor(C.text),
			muted = CssColor(C.muted),
			accent = CssColor(C.accent),
			success = CssColor(C.success),
			warning = CssColor(C.warning),
			selection = CssColorAlpha(C.accent, 0.35)
		})
		if not theme then
			ErrorNoHalt("[foxpeek] Could not update the editor theme.\n")
			return
		end
		editor:QueueJavascript("window.foxpeekSetTheme(" .. theme .. ");")
	end
	local function UpdateImagePreview()
		if not imagePreviewSource or not IsValid(imagePreview) then return end
		imagePreview:SetHTML([[
<!doctype html>
<html><head><meta charset="utf-8"><style>
* { box-sizing: border-box; }
html, body { width:100%; height:100%; margin:0; overflow:hidden; background:]] .. CssColor(C.background) .. [[; }
body { display:flex; align-items:center; justify-content:center; }
img { display:block; max-width:100%; max-height:100%; object-fit:contain; }
</style></head>
<body><img alt="Mounted image" src="]] .. imagePreviewSource .. [["></body></html>
]])
	end
	editor.OnDocumentReady = function(self)
		editorReady = true
		self:AddFunction("foxpeek", "runLive", function(source)
			if not selectedPath or not IsLuaFile(selectedPath) then return end
			RunClientCode(source, selectedPath, status)
		end)
		UpdateEditorTheme()
		if originalText ~= nil then SendEditorText(originalText) end
		runButton:SetEnabled(selectedPath ~= nil and IsLuaFile(selectedPath))
		resetButton:SetEnabled(originalText ~= nil)
	end
	editor:SetHTML([[
<!doctype html>
<html><head><meta charset="utf-8"><style>
* { box-sizing: border-box; }
:root {
	--editor-background:#0e1117; --editor-surface:#151a22; --editor-border:#394555;
	--editor-text:#e2e8f0; --editor-muted:#8e99aa; --editor-accent:#64aaff;
	--editor-success:#a5d6a7; --editor-warning:#e7b879; --editor-selection:rgba(100, 170, 255, .35);
}
html, body { width:100%; height:100%; margin:0; overflow:hidden; background:var(--editor-background); }
body { color:var(--editor-text); font:14px/19px "Roboto Mono","Courier New",monospace; }
#layout { display:flex; width:100%; height:100%; overflow:hidden; }
#gutter { position:relative; flex:0 0 52px; overflow:hidden; background:var(--editor-surface); color:var(--editor-muted); text-align:right; }
#numbers { position:absolute; top:0; right:0; margin:0; padding:8px 10px 8px 0; white-space:pre; font:inherit; line-height:19px; }
#code { position:relative; flex:1; min-width:0; height:100%; overflow:hidden; }
#highlight, #source { position:absolute; top:0; right:0; bottom:0; left:0; width:100%; height:100%; margin:0; border:0; padding:8px 12px; font:inherit; line-height:19px; tab-size:4; white-space:pre; overflow-wrap:normal; }
#highlight { color:var(--editor-text); pointer-events:none; overflow:visible; }
#source { resize:none; outline:none; background:transparent; color:transparent; -webkit-text-fill-color:transparent; caret-color:var(--editor-text); overflow:auto; }
#source::selection { background:var(--editor-selection); }
.comment { color:var(--editor-muted); } .string { color:var(--editor-success); } .keyword { color:var(--editor-accent); }
.number { color:var(--editor-warning); }
::-webkit-scrollbar { width:9px; height:9px; }
::-webkit-scrollbar-track { background:var(--editor-surface); }
::-webkit-scrollbar-thumb { background:var(--editor-border); border-radius:5px; }
::-webkit-scrollbar-thumb:hover { background:var(--editor-accent); }
</style></head>
<body><div id="layout">
<div id="gutter"><pre id="numbers">1</pre></div>
<div id="code"><pre id="highlight"></pre><textarea id="source" spellcheck="false" wrap="off"></textarea></div>
</div><script>
(function() {
	var source = document.getElementById("source");
	var highlight = document.getElementById("highlight");
	var numbers = document.getElementById("numbers");
	window.foxpeekSetTheme = function(theme) {
		var root = document.documentElement.style;
		root.setProperty("--editor-background", theme.background);
		root.setProperty("--editor-surface", theme.surface);
		root.setProperty("--editor-border", theme.border);
		root.setProperty("--editor-text", theme.text);
		root.setProperty("--editor-muted", theme.muted);
		root.setProperty("--editor-accent", theme.accent);
		root.setProperty("--editor-success", theme.success);
		root.setProperty("--editor-warning", theme.warning);
		root.setProperty("--editor-selection", theme.selection);
	};
	var tokenPattern = /(--[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\b(?:and|break|continue|do|else|elseif|end|false|for|function|if|in|local|nil|not|or|repeat|return|then|true|until|while)\b|\b\d+(?:\.\d+)?\b)/g;
	var keywords = /^(and|break|continue|do|else|elseif|end|false|for|function|if|in|local|nil|not|or|repeat|return|then|true|until|while)$/;

	function escapeHtml(value) {
		return value.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
	}

	function paintCode(value) {
		var output = "";
		var offset = 0;
		var match;
		tokenPattern.lastIndex = 0;
		while ((match = tokenPattern.exec(value)) !== null) {
			output += escapeHtml(value.slice(offset, match.index));
			var token = match[0];
			var kind = token.indexOf("--") === 0 ? "comment"
				: token.charAt(0) === "'" || token.charAt(0) === '"' ? "string"
				: keywords.test(token) ? "keyword" : "number";
			output += '<span class="' + kind + '">' + escapeHtml(token) + '</span>';
			offset = match.index + token.length;
		}
		output += escapeHtml(value.slice(offset));
		highlight.innerHTML = output + (value.charAt(value.length - 1) === "\n" ? " " : "");
	}

	function update() {
		var value = source.value;
		var count = value.split("\n").length;
		var lines = [];
		for (var i = 1; i <= count; i++) lines.push(i);
		numbers.textContent = lines.join("\n");
		paintCode(value);
		syncScroll();
	}

	function syncScroll() {
		highlight.style.transform = "translate(" + (-source.scrollLeft) + "px," + (-source.scrollTop) + "px)";
		numbers.style.transform = "translateY(" + (-source.scrollTop) + "px)";
	}

	source.addEventListener("input", update);
	source.addEventListener("scroll", syncScroll);
	window.foxpeekSetText = function(value) {
		source.value = value || "";
		source.scrollTop = 0;
		source.scrollLeft = 0;
		update();
	};
	window.foxpeekRunLive = function() {
		foxpeek.runLive(source.value);
	};
	update();
})();
</script></body></html>
]])

	local nextbotHeading = vgui.Create("DLabel", nextbotPage)
	nextbotHeading:Dock(TOP)
	nextbotHeading:DockMargin(14, 12, 14, 4)
	nextbotHeading:SetTall(24)
	nextbotHeading:SetText("SERVER NEXTBOT TUNING")
	nextbotHeading:SetFont("Foxpeek.Small")
	SetThemeTextColor(nextbotHeading, "text")

	local nextbotInfo = vgui.Create("DLabel", nextbotPage)
	nextbotInfo:Dock(TOP)
	nextbotInfo:DockMargin(14, 0, 14, 8)
	nextbotInfo:SetTall(44)
	nextbotInfo:SetWrap(true)
	nextbotInfo:SetText("For servers you control; requires Foxpeek installed server-side and admin access. Speed changes the NextBot locomotor; hull scale changes physical collision bounds. Attack reach and damage hitboxes are bot-specific and are not changed here.")
	nextbotInfo:SetFont("Foxpeek.Small")
	SetThemeTextColor(nextbotInfo, "text")

	local nextbotStatus = vgui.Create("DLabel", nextbotPage)
	nextbotStatus:Dock(BOTTOM)
	nextbotStatus:DockMargin(14, 4, 14, 12)
	nextbotStatus:SetTall(20)
	nextbotStatus:SetFont("Foxpeek.Small")
	nextbotStatus:SetText("Open this page to request the server's NextBot list.")
	SetThemeTextColor(nextbotStatus, "text")

	local nextbotList = vgui.Create("DListView", nextbotPage)
	nextbotList:Dock(LEFT)
	nextbotList:DockMargin(12, 0, 10, 8)
	nextbotList:SetWide(390)
	nextbotList.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end
	nextbotList:AddColumn("ID"):SetFixedWidth(48)
	nextbotList:AddColumn("Class")
	nextbotList:AddColumn("Model")

	local nextbotControls = vgui.Create("DPanel", nextbotPage)
	nextbotControls:Dock(FILL)
	nextbotControls:DockMargin(0, 0, 14, 8)
	nextbotControls.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end

	local selectedBotLabel = vgui.Create("DLabel", nextbotControls)
	selectedBotLabel:Dock(TOP)
	selectedBotLabel:DockMargin(12, 10, 12, 8)
	selectedBotLabel:SetTall(24)
	selectedBotLabel:SetText("Select a NextBot")
	selectedBotLabel:SetFont("Foxpeek.Body")
	SetThemeTextColor(selectedBotLabel, "text")

	local speedSlider = vgui.Create("DNumSlider", nextbotControls)
	speedSlider:Dock(TOP)
	speedSlider:DockMargin(10, 0, 10, 0)
	speedSlider:SetText("Movement speed")
	speedSlider:SetMin(0)
	speedSlider:SetMax(1500)
	speedSlider:SetDecimals(0)
	speedSlider:SetValue(300)
	StyleNumberSlider(speedSlider)

	local hullSlider = vgui.Create("DNumSlider", nextbotControls)
	hullSlider:Dock(TOP)
	hullSlider:DockMargin(10, 0, 10, 0)
	hullSlider:SetText("Collision hull scale")
	hullSlider:SetMin(0.1)
	hullSlider:SetMax(5)
	hullSlider:SetDecimals(1)
	hullSlider:SetValue(1)
	StyleNumberSlider(hullSlider)

	local nextbotButtons = vgui.Create("DPanel", nextbotControls)
	nextbotButtons:Dock(TOP)
	nextbotButtons:DockMargin(12, 6, 4, 6)
	nextbotButtons:SetTall(34)
	nextbotButtons.Paint = nil

	local selectedBot
	local function SendNextBotMessage(action, botIndex, speed, hullScale)
		if (util.NetworkStringToID(NEXTBOT_NET_MESSAGE) or 0) == 0 then
			SetStatus(nextbotStatus, "Foxpeek NextBot support is not installed on this server.", C.error)
			return false
		end
		net.Start(NEXTBOT_NET_MESSAGE)
		net.WriteUInt(action, 3)
		if botIndex then
			net.WriteUInt(botIndex, 16)
		end
		if speed ~= nil and hullScale ~= nil then
			net.WriteFloat(speed)
			net.WriteFloat(hullScale)
		end
		SendTrackedPacket(NEXTBOT_NET_MESSAGE)
		return true
	end

	local function RefreshNextBots()
		SetStatus(nextbotStatus, "Requesting NextBots from the server...", C.muted)
		SendNextBotMessage(0)
	end

	MakeButton(nextbotButtons, "Refresh", RefreshNextBots):Dock(LEFT)
	local applyBotButton = MakeButton(nextbotButtons, "Apply", function()
		if not selectedBot then
			SetStatus(nextbotStatus, "Select a NextBot first.", C.warning)
			return
		end
		if SendNextBotMessage(1, selectedBot.index, speedSlider:GetValue(), hullSlider:GetValue()) then
			SetStatus(nextbotStatus, "Sending settings to the server...", C.muted)
		end
	end, true)
	applyBotButton:Dock(LEFT)
	local resetBotButton = MakeButton(nextbotButtons, "Reset", function()
		if not selectedBot then
			SetStatus(nextbotStatus, "Select a NextBot first.", C.warning)
			return
		end
		if SendNextBotMessage(2, selectedBot.index) then
			SetStatus(nextbotStatus, "Resetting this NextBot...", C.muted)
		end
	end)
	resetBotButton:Dock(LEFT)

	local botRows = {}
	nextbotList.OnRowSelected = function(_, _, row)
		local bot = botRows[tonumber(row:GetColumnText(1))]
		if not bot then return end
		selectedBot = bot
		selectedBotLabel:SetText(bot.class .. "  (ID " .. bot.index .. ")")
		speedSlider:SetValue(bot.speed)
		hullSlider:SetValue(bot.hullScale)
	end

	local swepHeading = vgui.Create("DLabel", swepPage)
	swepHeading:Dock(TOP)
	swepHeading:DockMargin(14, 12, 14, 4)
	swepHeading:SetTall(24)
	swepHeading:SetText("SERVER SWEP TUNING")
	swepHeading:SetFont("Foxpeek.Small")
	SetThemeTextColor(swepHeading, "text")

	local swepInfo = vgui.Create("DLabel", swepPage)
	swepInfo:Dock(TOP)
	swepInfo:DockMargin(14, 0, 14, 8)
	swepInfo:SetTall(44)
	swepInfo:SetWrap(true)
	swepInfo:SetText("For servers you control; admin-only and session-only. Changes apply to all players' copies. Supports standard Primary damage, delay, recoil, and clip fields; reload time only affects weapon bases that use Primary.ReloadTime.")
	swepInfo:SetFont("Foxpeek.Small")
	SetThemeTextColor(swepInfo, "text")

	local swepStatus = vgui.Create("DLabel", swepPage)
	swepStatus:Dock(BOTTOM)
	swepStatus:DockMargin(14, 4, 14, 12)
	swepStatus:SetTall(20)
	swepStatus:SetFont("Foxpeek.Small")
	swepStatus:SetText("Open this page to request the server's SWEP list.")
	SetThemeTextColor(swepStatus, "text")

	local swepList = vgui.Create("DListView", swepPage)
	swepList:Dock(LEFT)
	swepList:DockMargin(12, 0, 10, 8)
	swepList:SetWide(390)
	swepList.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end
	swepList:AddColumn("Class"):SetFixedWidth(190)
	swepList:AddColumn("Name")

	local swepControls = vgui.Create("DPanel", swepPage)
	swepControls:Dock(FILL)
	swepControls:DockMargin(0, 0, 14, 8)
	swepControls.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end

	local selectedSWEPLabel = vgui.Create("DLabel", swepControls)
	selectedSWEPLabel:Dock(TOP)
	selectedSWEPLabel:DockMargin(12, 10, 12, 8)
	selectedSWEPLabel:SetTall(24)
	selectedSWEPLabel:SetText("Select a SWEP")
	selectedSWEPLabel:SetFont("Foxpeek.Body")
	SetThemeTextColor(selectedSWEPLabel, "text")

	local damageSlider = vgui.Create("DNumSlider", swepControls)
	damageSlider:Dock(TOP)
	damageSlider:DockMargin(10, 0, 10, 0)
	damageSlider:SetText("Damage")
	damageSlider:SetMin(0)
	damageSlider:SetMax(1000)
	damageSlider:SetDecimals(1)
	damageSlider:SetValue(25)
	StyleNumberSlider(damageSlider)

	local rpmSlider = vgui.Create("DNumSlider", swepControls)
	rpmSlider:Dock(TOP)
	rpmSlider:DockMargin(10, 0, 10, 0)
	rpmSlider:SetText("Fire rate (rounds/minute)")
	rpmSlider:SetMin(1)
	rpmSlider:SetMax(6000)
	rpmSlider:SetDecimals(0)
	rpmSlider:SetValue(600)
	StyleNumberSlider(rpmSlider)

	local recoilSlider = vgui.Create("DNumSlider", swepControls)
	recoilSlider:Dock(TOP)
	recoilSlider:DockMargin(10, 0, 10, 0)
	recoilSlider:SetText("Recoil")
	recoilSlider:SetMin(0)
	recoilSlider:SetMax(100)
	recoilSlider:SetDecimals(2)
	recoilSlider:SetValue(1)
	StyleNumberSlider(recoilSlider)

	local magazineSlider = vgui.Create("DNumSlider", swepControls)
	magazineSlider:Dock(TOP)
	magazineSlider:DockMargin(10, 0, 10, 0)
	magazineSlider:SetText("Magazine size")
	magazineSlider:SetMin(-1)
	magazineSlider:SetMax(250)
	magazineSlider:SetDecimals(0)
	magazineSlider:SetValue(30)
	StyleNumberSlider(magazineSlider)

	local reloadSlider = vgui.Create("DNumSlider", swepControls)
	reloadSlider:Dock(TOP)
	reloadSlider:DockMargin(10, 0, 10, 0)
	reloadSlider:SetText("Reload time (seconds)")
	reloadSlider:SetMin(0.1)
	reloadSlider:SetMax(60)
	reloadSlider:SetDecimals(1)
	reloadSlider:SetValue(2)
	StyleNumberSlider(reloadSlider)

	local swepButtons = vgui.Create("DPanel", swepControls)
	swepButtons:Dock(TOP)
	swepButtons:DockMargin(12, 6, 4, 6)
	swepButtons:SetTall(34)
	swepButtons.Paint = nil

	local selectedSWEP
	local function SetSWEPValue(slider, label, value, supported)
		slider:SetText(supported and label or (label .. " (unsupported)"))
		slider:SetEnabled(supported)
		if supported then slider:SetValue(value) end
	end

	local function SetSWEPSelection(swep)
		selectedSWEP = swep
		if not swep then
			selectedSWEPLabel:SetText("Select a SWEP")
			SetSWEPValue(damageSlider, "Damage", 0, false)
			SetSWEPValue(rpmSlider, "Fire rate (rounds/minute)", 0, false)
			SetSWEPValue(recoilSlider, "Recoil", 0, false)
			SetSWEPValue(magazineSlider, "Magazine size", 0, false)
			SetSWEPValue(reloadSlider, "Reload time (seconds)", 0, false)
			return
		end
		selectedSWEPLabel:SetText(swep.name .. "  (" .. swep.class .. ")")
		SetSWEPValue(damageSlider, "Damage", swep.damage, swep.supportsDamage)
		SetSWEPValue(rpmSlider, "Fire rate (rounds/minute)", swep.rpm, swep.supportsRPM)
		SetSWEPValue(recoilSlider, "Recoil", swep.recoil, swep.supportsRecoil)
		SetSWEPValue(magazineSlider, "Magazine size", swep.magazine, swep.supportsMagazine)
		SetSWEPValue(reloadSlider, "Reload time (seconds)", swep.reload, swep.supportsReload)
	end

	local swepRows = {}
	swepList.OnRowSelected = function(_, _, row)
		SetSWEPSelection(swepRows[row:GetColumnText(1)])
	end

	local function SendSWEPMessage(action, swep)
		if (util.NetworkStringToID(SWEP_NET_MESSAGE) or 0) == 0 then
			SetStatus(swepStatus, "Foxpeek SWEP support is not installed on this server.", C.error)
			return false
		end
		net.Start(SWEP_NET_MESSAGE)
		net.WriteUInt(action, 3)
		if swep then
			net.WriteString(swep.class)
			if action == 1 then
				net.WriteFloat(damageSlider:GetValue())
				net.WriteFloat(rpmSlider:GetValue())
				net.WriteFloat(recoilSlider:GetValue())
				net.WriteInt(math.floor(magazineSlider:GetValue()), 16)
				net.WriteFloat(reloadSlider:GetValue())
			end
		end
		SendTrackedPacket(SWEP_NET_MESSAGE)
		return true
	end

	local function RefreshSWEPs()
		SetStatus(swepStatus, "Requesting SWEPs from the server...", C.muted)
		SendSWEPMessage(0)
	end

	MakeButton(swepButtons, "Refresh", RefreshSWEPs):Dock(LEFT)
	local applySWEPButton = MakeButton(swepButtons, "Apply", function()
		if not selectedSWEP then
			SetStatus(swepStatus, "Select a SWEP first.", C.warning)
			return
		end
		if SendSWEPMessage(1, selectedSWEP) then
			SetStatus(swepStatus, "Sending server-wide settings...", C.muted)
		end
	end, true)
	applySWEPButton:Dock(LEFT)
	local resetSWEPButton = MakeButton(swepButtons, "Reset", function()
		if not selectedSWEP then
			SetStatus(swepStatus, "Select a SWEP first.", C.warning)
			return
		end
		if SendSWEPMessage(2, selectedSWEP) then
			SetStatus(swepStatus, "Resetting this SWEP class...", C.muted)
		end
	end)
	resetSWEPButton:Dock(LEFT)

	local modelScaleHeading = vgui.Create("DLabel", modelScalePage)
	modelScaleHeading:Dock(TOP)
	modelScaleHeading:DockMargin(14, 12, 14, 4)
	modelScaleHeading:SetTall(24)
	modelScaleHeading:SetText("SERVER MODEL SCALE")
	modelScaleHeading:SetFont("Foxpeek.Small")
	SetThemeTextColor(modelScaleHeading, "muted")

	local modelScaleInfo = vgui.Create("DLabel", modelScalePage)
	modelScaleInfo:Dock(TOP)
	modelScaleInfo:DockMargin(14, 0, 14, 8)
	modelScaleInfo:SetTall(44)
	modelScaleInfo:SetWrap(true)
	modelScaleInfo:SetText("Scale visible models and collision bounds where supported, including players. Some physics meshes may retain their original shape. Any connected player can use this.")
	modelScaleInfo:SetFont("Foxpeek.Small")
	SetThemeTextColor(modelScaleInfo, "warning")

	local modelScaleStatus = vgui.Create("DLabel", modelScalePage)
	modelScaleStatus:Dock(BOTTOM)
	modelScaleStatus:DockMargin(14, 4, 14, 12)
	modelScaleStatus:SetTall(20)
	modelScaleStatus:SetFont("Foxpeek.Small")
	modelScaleStatus:SetText("Open this page to request the server's model entity list.")
	SetThemeTextColor(modelScaleStatus, "muted")

	local modelScaleList = vgui.Create("DListView", modelScalePage)
	modelScaleList:Dock(LEFT)
	modelScaleList:DockMargin(12, 0, 10, 8)
	modelScaleList:SetWide(390)
	modelScaleList.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end
	modelScaleList:AddColumn("ID"):SetFixedWidth(48)
	modelScaleList:AddColumn("Entity")
	modelScaleList:AddColumn("Model")

	local modelScaleControls = vgui.Create("DPanel", modelScalePage)
	modelScaleControls:Dock(FILL)
	modelScaleControls:DockMargin(0, 0, 14, 8)
	modelScaleControls.Paint = function(_, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
	end

	local selectedModelLabel = vgui.Create("DLabel", modelScaleControls)
	selectedModelLabel:Dock(TOP)
	selectedModelLabel:DockMargin(12, 10, 12, 8)
	selectedModelLabel:SetTall(36)
	selectedModelLabel:SetWrap(true)
	selectedModelLabel:SetText("Select a model entity")
	selectedModelLabel:SetFont("Foxpeek.Body")
	SetThemeTextColor(selectedModelLabel, "text")

	local modelScaleSlider = vgui.Create("DNumSlider", modelScaleControls)
	modelScaleSlider:Dock(TOP)
	modelScaleSlider:DockMargin(10, 0, 10, 0)
	modelScaleSlider:SetText("Model and hitbox scale")
	modelScaleSlider:SetMin(0.1)
	modelScaleSlider:SetMax(5)
	modelScaleSlider:SetDecimals(2)
	modelScaleSlider:SetValue(1)
	StyleNumberSlider(modelScaleSlider)

	local modelScaleButtons = vgui.Create("DPanel", modelScaleControls)
	modelScaleButtons:Dock(TOP)
	modelScaleButtons:DockMargin(12, 6, 4, 6)
	modelScaleButtons:SetTall(34)
	modelScaleButtons.Paint = nil

	local selectedModel
	local function SendModelScaleMessage(action, entityIndex, scale)
		if (util.NetworkStringToID(MODEL_SCALE_NET_MESSAGE) or 0) == 0 then
			SetStatus(modelScaleStatus, "Foxpeek model scaling is not installed on this server.", C.error)
			return false
		end
		net.Start(MODEL_SCALE_NET_MESSAGE)
		net.WriteUInt(action, 3)
		if entityIndex then
			net.WriteUInt(entityIndex, 16)
		end
		if scale ~= nil then
			net.WriteFloat(scale)
		end
		SendTrackedPacket(MODEL_SCALE_NET_MESSAGE)
		return true
	end

	local function RefreshModelEntities()
		SetStatus(modelScaleStatus, "Requesting model entities from the server...", C.muted)
		SendModelScaleMessage(0)
	end

	MakeButton(modelScaleButtons, "Refresh", RefreshModelEntities):Dock(LEFT)
	local applyModelScaleButton = MakeButton(modelScaleButtons, "Apply", function()
		if not selectedModel then
			SetStatus(modelScaleStatus, "Select a model entity first.", C.warning)
			return
		end
		if SendModelScaleMessage(1, selectedModel.index, modelScaleSlider:GetValue()) then
			SetStatus(modelScaleStatus, "Sending model scale to the server...", C.muted)
		end
	end, true)
	applyModelScaleButton:Dock(LEFT)
	local resetModelScaleButton = MakeButton(modelScaleButtons, "Reset", function()
		if not selectedModel then
			SetStatus(modelScaleStatus, "Select a model entity first.", C.warning)
			return
		end
		if SendModelScaleMessage(2, selectedModel.index) then
			SetStatus(modelScaleStatus, "Restoring the original model scale...", C.muted)
		end
	end)
	resetModelScaleButton:Dock(LEFT)
	applyModelScaleButton:SetEnabled(false)
	resetModelScaleButton:SetEnabled(false)

	local modelEntityRows = {}
	modelScaleList.OnRowSelected = function(_, _, row)
		local modelEntity = modelEntityRows[tonumber(row:GetColumnText(1))]
		if not modelEntity then return end
		selectedModel = modelEntity
		selectedModelLabel:SetText(modelEntity.name .. "  (ID " .. modelEntity.index .. ")")
		modelScaleSlider:SetValue(modelEntity.scale)
		applyModelScaleButton:SetEnabled(true)
		resetModelScaleButton:SetEnabled(true)
	end

	net.Receive(MODEL_SCALE_NET_MESSAGE, function(length)
		RecordPacket("Server -> Client", MODEL_SCALE_NET_MESSAGE, length / 8)
		if not IsValid(modelScaleList) then return end
		local response = net.ReadUInt(3)
		if response == 3 then
			local count = net.ReadUInt(8)
			local truncated = net.ReadBool()
			modelScaleList:Clear()
			modelEntityRows = {}
			selectedModel = nil
			selectedModelLabel:SetText("Select a model entity")
			applyModelScaleButton:SetEnabled(false)
			resetModelScaleButton:SetEnabled(false)
			for _ = 1, count do
				local modelEntity = {
					index = net.ReadUInt(16),
					class = net.ReadString(),
					name = net.ReadString(),
					model = net.ReadString()
				}
				modelEntity.isPlayer = net.ReadBool()
				modelEntity.scale = net.ReadFloat()
				modelEntityRows[modelEntity.index] = modelEntity
				local row = modelScaleList:AddLine(
					modelEntity.index,
					modelEntity.isPlayer and (modelEntity.name .. " (player)") or modelEntity.name,
					modelEntity.model
				)
				row.Paint = function(self, width, height)
					local color = self:IsLineSelected() and C.selectedSurface
						or self:IsHovered() and C.surfaceRaised
						or C.background
					draw.RoundedBox(3, 0, 0, width, height, color)
				end
			end
			local message = count == 0 and "No model entities were found."
				or truncated and "Showing the first 255 model entities."
				or "Select an entity to adjust its visual scale."
			SetStatus(modelScaleStatus, message, C.muted)
		elseif response == 4 then
			local success = net.ReadBool()
			local message = net.ReadString()
			SetStatus(modelScaleStatus, message, success and C.success or C.error)
			if success then RefreshModelEntities() end
		end
	end)

	net.Receive(SWEP_NET_MESSAGE, function(length)
		RecordPacket("Server -> Client", SWEP_NET_MESSAGE, length / 8)
		if not IsValid(swepList) then return end
		local response = net.ReadUInt(3)
		if response == 3 then
			local count = net.ReadUInt(8)
			local truncated = net.ReadBool()
			swepList:Clear()
			swepRows = {}
			SetSWEPSelection(nil)
			for _ = 1, count do
				local swep = {
					class = net.ReadString(),
					name = net.ReadString(),
					supportsDamage = net.ReadBool()
				}
				if swep.supportsDamage then swep.damage = net.ReadFloat() end
				swep.supportsRPM = net.ReadBool()
				if swep.supportsRPM then swep.rpm = net.ReadFloat() end
				swep.supportsRecoil = net.ReadBool()
				if swep.supportsRecoil then swep.recoil = net.ReadFloat() end
				swep.supportsMagazine = net.ReadBool()
				if swep.supportsMagazine then swep.magazine = net.ReadInt(16) end
				swep.supportsReload = net.ReadBool()
				if swep.supportsReload then swep.reload = net.ReadFloat() end
				swepRows[swep.class] = swep
				local row = swepList:AddLine(swep.class, swep.name)
				row.Paint = function(self, width, height)
					local color = self:IsLineSelected() and C.selectedSurface
						or self:IsHovered() and C.surfaceRaised
						or C.background
					draw.RoundedBox(3, 0, 0, width, height, color)
				end
				ApplyThemeColors(row)
			end
			local message = count == 0 and "No compatible SWEPs were found."
				or truncated and "Showing the first 255 compatible SWEPs."
				or "Select a SWEP to edit supported settings."
			SetStatus(swepStatus, message, C.muted)
		elseif response == 4 then
			local success = net.ReadBool()
			local message = net.ReadString()
			SetStatus(swepStatus, message, success and C.success or C.error)
			if success then RefreshSWEPs() end
		end
	end)

	local function SetPage(page)
		if page == activePage then return end
		activePage = page
		filesPage:SetVisible(page == "files")
		nextbotPage:SetVisible(page == "nextbots")
		swepPage:SetVisible(page == "sweps")
		modelScalePage:SetVisible(page == "modelscale")
		activityPage:SetVisible(page == "activity")
		packetsPage:SetVisible(page == "packets")
		settingsPage:SetVisible(page == "settings")
		AnimatePanelIn(page == "files" and filesPage
			or page == "nextbots" and nextbotPage
			or page == "sweps" and swepPage
			or page == "modelscale" and modelScalePage
			or page == "activity" and activityPage
			or page == "packets" and packetsPage
			or settingsPage)
		if page == "nextbots" then RefreshNextBots() end
		if page == "sweps" then RefreshSWEPs() end
		if page == "modelscale" then RefreshModelEntities() end
		if page == "activity" then RefreshActivity() end
		if page == "packets" then RenderPacketLog() end
	end
	for page, button in pairs(tabButtons) do
		local currentPage = page
		button.DoClick = function() SetPage(currentPage) end
	end

	ApplyOpenTheme = function()
		if not IsValid(frame) then return end
		ApplyThemeColors(frame)
		if IsValid(search) then search:SetCursorColor(C.accent) end
		UpdateEditorTheme()
		UpdateImagePreview()
	end
	ApplyOpenTheme()

	local function AddActivityPlaceholder(list, message)
		local row = list:AddLine(message, "")
		ApplyThemeColors(row)
	end

	net.Receive(ACTIVITY_NET_MESSAGE, function(length)
		RecordPacket("Server -> Client", ACTIVITY_NET_MESSAGE, length / 8)
		if not IsValid(activityPage) then return end
		local response = net.ReadUInt(2)
		local list = response == 1 and addonActivityList
			or response == 2 and entityActivityList
			or response == 3 and soundActivityList
		if not IsValid(list) then return end

		list:Clear()
		local count = net.ReadUInt(8)
		local truncated = net.ReadBool()
		if response == 1 then
			for _ = 1, count do
				local title = net.ReadString()
				local workshopID = net.ReadString()
				local row = list:AddLine(title, workshopID)
				ApplyThemeColors(row)
			end
			if count == 0 then
				AddActivityPlaceholder(list, "No mounted Workshop addons.")
			end
			if truncated then
				AddActivityPlaceholder(list, "Additional addons omitted.")
			end
		elseif response == 2 then
			for _ = 1, count do
				local index = net.ReadUInt(16)
				local kind = net.ReadString()
				local class = net.ReadString()
				local model = net.ReadString()
				local description = class .. " (#" .. index .. ")"
				if model ~= "" then description = description .. " " .. model end
				local row = list:AddLine(kind, description)
				ApplyThemeColors(row)
			end
			if count == 0 then
				AddActivityPlaceholder(list, "No spawned entities tracked.")
			end
			if truncated then
				AddActivityPlaceholder(list, "Additional entities omitted.")
			end
		elseif response == 3 then
			for _ = 1, count do
				local name = net.ReadString()
				local sourceIndex = net.ReadUInt(16)
				local sourceClass = net.ReadString()
				local age = net.ReadFloat()
				local source = sourceClass == "" and "Unknown source"
					or sourceClass .. " (#" .. sourceIndex .. ")"
				local row = list:AddLine(name .. " (" .. string.format("%.1fs ago", age) .. ")", source)
				ApplyThemeColors(row)
			end
			if count == 0 then
				AddActivityPlaceholder(list, "No recent sound events.")
			end
			if truncated then
				AddActivityPlaceholder(list, "Older sound events omitted.")
			end
		end
		SetStatus(activityStatus, "Server activity snapshot updated.", C.text)
	end)

	net.Receive(NEXTBOT_NET_MESSAGE, function(length)
		RecordPacket("Server -> Client", NEXTBOT_NET_MESSAGE, length / 8)
		if not IsValid(nextbotList) then return end
		local response = net.ReadUInt(3)
		if response == 3 then
			local count = net.ReadUInt(8)
			local truncated = net.ReadBool()
			nextbotList:Clear()
			botRows = {}
			selectedBot = nil
			selectedBotLabel:SetText("Select a NextBot")
			for _ = 1, count do
				local bot = {
					index = net.ReadUInt(16),
					class = net.ReadString(),
					model = net.ReadString(),
					speed = net.ReadFloat(),
					hullScale = net.ReadFloat()
				}
				botRows[bot.index] = bot
				local row = nextbotList:AddLine(bot.index, bot.class, bot.model)
				row.Paint = function(self, width, height)
					local color = self:IsLineSelected() and C.selectedSurface
						or self:IsHovered() and C.surfaceRaised
						or C.background
					draw.RoundedBox(3, 0, 0, width, height, color)
				end
				ApplyThemeColors(row)
			end
			local message = count == 0 and "No NextBots were found on the server."
				or truncated and "Showing the first 255 NextBots."
				or "Select a NextBot to edit its settings."
			SetStatus(nextbotStatus, message, C.muted)
		elseif response == 4 then
			local success = net.ReadBool()
			local message = net.ReadString()
			SetStatus(nextbotStatus, message, success and C.success or C.error)
			if success then RefreshNextBots() end
		end
	end)

	local function FilterEntries(query)
		query = string.Trim(string.lower(query or ""))
		if query == "" then return entries end
		local filtered = {}
		for _, entry in ipairs(entries) do
			if string.find(string.lower(entry.name), query, 1, true) then
				filtered[#filtered + 1] = entry
			end
		end
		return filtered
	end

	local function RenderEntries()
		if not IsValid(list) then return end
		list:Clear()
		local visibleEntries = FilterEntries(IsValid(search) and search:GetValue() or "")
		if #visibleEntries == 0 then
			local empty = vgui.Create("DLabel", list)
			empty:Dock(TOP)
			empty:DockMargin(8, 10, 8, 0)
			empty:SetTall(28)
			empty:SetText(#entries == 0 and "No mounted files in this folder." or "No matches.")
			empty:SetFont("Foxpeek.Small")
			SetThemeTextColor(empty, "muted")
			return
		end

		for _, entry in ipairs(visibleEntries) do
			local currentEntry = entry
			local row = vgui.Create("DButton", list)
			row:Dock(TOP)
			row:DockMargin(2, 1, 2, 2)
			row:SetTall(34)
			row:SetText("")
			row:SetCursor("hand")
			row.Paint = function(self, width, height)
				local background = self:IsHovered() and C.surfaceRaised or C.surface
				if selectedPath == currentEntry.path then background = C.selectedSurface end
				draw.RoundedBox(5, 0, 0, width, height, background)
				if not currentEntry.thumbnail then
					local marker = currentEntry.directory and ">" or "-"
					local markerColor = currentEntry.directory and C.accent or C.muted
					draw.SimpleText(marker, "Foxpeek.Body", 10, height / 2, markerColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				end
				local textOffset = currentEntry.thumbnail and 42 or 28
				draw.SimpleText(currentEntry.name, "Foxpeek.Body", textOffset, height / 2, C.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end
			if currentEntry.thumbnail then
				local thumbnail = vgui.Create("DImage", row)
				thumbnail:SetMaterial(currentEntry.thumbnail)
				thumbnail:SetSize(28, 28)
				thumbnail:SetPos(3, 3)
				thumbnail:SetMouseInputEnabled(false)
				thumbnail:SetKeyboardInputEnabled(false)
				thumbnail:SetTooltip(currentEntry.name)
			end
			row.DoClick = function()
				if currentEntry.directory then
					Navigate(currentEntry.path)
				else
					openFile(currentEntry)
				end
			end
		end
	end

	refreshList = function()
		pathLabel:SetText(path == "" and "GAME /" or "GAME /" .. path)
		local files, folders = file.Find((path == "" and "*" or path .. "/*"), "GAME")
		entries = {}
		for _, folder in ipairs(folders or {}) do
			local childPath = NormalizePath(JoinPath(path, folder))
			if childPath then
				entries[#entries + 1] = { name = folder, path = childPath, directory = true }
			end
		end
		for _, name in ipairs(files or {}) do
			local childPath = NormalizePath(JoinPath(path, name))
			if childPath then
				entries[#entries + 1] = {
					name = name,
					path = childPath,
					directory = false,
					thumbnail = GetImageThumbnail(childPath)
				}
			end
		end
		table.sort(entries, function(left, right)
			if left.directory ~= right.directory then return left.directory end
			return string.lower(left.name) < string.lower(right.name)
		end)
		RenderEntries()
	end

	openFile = function(entry)
		local extension = string.lower(string.GetExtensionFromFilename(entry.path) or "")
		local imageMimeType = IMAGE_MIME_TYPES[extension]
		local isTextFile = IsReadableTextFile(entry.path)
		if not isTextFile and not imageMimeType then
			SetStatus(status, "This file type is not enabled for preview.", C.warning)
			return
		end

		local size = file.Size(entry.path, "GAME")
		local sizeLimit = imageMimeType and MAX_IMAGE_SIZE or MAX_FILE_SIZE
		if size and size > sizeLimit then
			SetStatus(status, imageMimeType
				and "Image is larger than the 8 MiB preview limit."
				or "File is larger than the 512 KiB text preview limit.", C.warning)
			return
		end

		local contents = file.Read(entry.path, "GAME")
		if contents == nil then
			SetStatus(status, "Could not read this mounted file.", C.error)
			return
		end

		if imageMimeType then
			local encodedImage = util.Base64Encode(contents, true)
			if not encodedImage then
				SetStatus(status, "Could not prepare this image for preview.", C.error)
				return
			end

			selectedPath = entry.path
			originalText = nil
			imagePreviewSource = "data:" .. imageMimeType .. ";base64," .. encodedImage
			fileLabel:SetText(entry.path)
			runButton:SetEnabled(false)
			resetButton:SetEnabled(false)
			warning:SetVisible(false)
			editor:SetVisible(false)
			AnimatePanelIn(editorWrap)
			UpdateImagePreview()
			imagePreview:SetVisible(true)
			SetStatus(status, "Viewing a mounted image. It is not modified on disk.", C.muted)
			RenderEntries()
			return
		end

		imagePreview:SetVisible(false)
		imagePreviewSource = nil
		editor:SetVisible(true)
		AnimatePanelIn(editorWrap)
		warning:SetVisible(true)
		selectedPath = entry.path
		originalText = contents
		fileLabel:SetText(entry.path)
		SendEditorText(contents)
		runButton:SetEnabled(editorReady and IsLuaFile(entry.path))
		resetButton:SetEnabled(editorReady)
		SetStatus(status, IsLuaFile(entry.path)
			and "Mounted source is unchanged; Run Live executes only in this client session."
			or "Viewing a mounted text file. It is not modified on disk.", C.muted)
		RenderEntries()
	end

	search.OnChange = RenderEntries
	refreshList()

	resizeGrip = vgui.Create("DPanel", frame)
	resizeGrip:SetSize(22, 22)
	resizeGrip:SetPos(frame:GetWide() - 22, frame:GetTall() - 22)
	resizeGrip:SetCursor("sizenwse")
	resizeGrip:SetTooltip("Drag to resize")
	resizeGrip:SetMouseInputEnabled(true)
	resizeGrip:SetKeyboardInputEnabled(false)
	resizeGrip.Paint = function(self, width, height)
		draw.RoundedBox(4, 0, 0, width, height, C.surface)
		surface.SetDrawColor(self:IsHovered() and C.accent or C.muted)
		for offset = 0, 2 do
			surface.DrawLine(width - 4 - offset * 5, height - 2, width - 2, height - 4 - offset * 5)
		end
	end
	resizeGrip.OnMousePressed = function(self, mouseCode)
		if mouseCode ~= MOUSE_LEFT then return end
		local frameX, frameY = frame:GetPos()
		self.ResizeRightOffset = frameX + frame:GetWide() - gui.MouseX()
		self.ResizeBottomOffset = frameY + frame:GetTall() - gui.MouseY()
		self.Resizing = true
		self:MouseCapture(true)
	end
	resizeGrip.OnMouseReleased = function(self)
		self.Resizing = false
		self.ResizeRightOffset = nil
		self.ResizeBottomOffset = nil
		self:MouseCapture(false)
	end
	resizeGrip.Think = function(self)
		if not self.Resizing then return end
		if not input.IsMouseDown(MOUSE_LEFT) then
			self.Resizing = false
			self.ResizeRightOffset = nil
			self.ResizeBottomOffset = nil
			self:MouseCapture(false)
			return
		end

		local frameX, frameY = frame:GetPos()
		local maxWidth = math.max(minWidth, ScrW() - frameX)
		local maxHeight = math.max(minHeight, ScrH() - frameY)
		frame:SetSize(
			math.Clamp(gui.MouseX() - frameX + self.ResizeRightOffset, minWidth, maxWidth),
			math.Clamp(gui.MouseY() - frameY + self.ResizeBottomOffset, minHeight, maxHeight)
		)
	end

end

function Foxpeek.Toggle()
	if IsValid(Foxpeek.Frame) then
		Foxpeek.Close()
	else
		Foxpeek.Open()
	end
end

concommand.Add("foxpeek_toggle", Foxpeek.Toggle)

local function AddContextMenuButton()
	local contextMenu = g_ContextMenu
	if not IsValid(contextMenu) then
		ErrorNoHalt("[foxpeek] Could not add the Context Menu button: g_ContextMenu is unavailable.\n")
		return
	end

	local button = Foxpeek.ContextMenuButton
	if not IsValid(button) or button:GetParent() ~= contextMenu then
		button = vgui.Create("DButton", contextMenu)
		Foxpeek.ContextMenuButton = button
		button:SetText("")
		button:SetCursor("hand")
		button:SetTooltip("Toggle FoxPeek")
		button.DoClick = Foxpeek.Toggle
		button.Paint = function(self, width, height)
			local color = self:IsHovered() and C.hoverSurface or C.surfaceRaised
			draw.RoundedBox(6, 0, 0, width, height, color)
			surface.SetDrawColor(C.border)
			surface.DrawOutlinedRect(0, 0, width, height, 1)
			surface.SetMaterial(self.LogoMaterial)
			surface.SetDrawColor(255, 255, 255)
			surface.DrawTexturedRect(5, 5, width - 10, height - 10)
		end
	end

	button.LogoMaterial = Material(GetLogoMaterialPath(), "smooth")
	button:SetSize(48, 48)
	button:SetPos(
		math.max(8, contextMenu:GetWide() - 56),
		math.max(8, contextMenu:GetTall() - 56)
	)
end

hook.Add("OnContextMenuOpen", "Foxpeek.ContextMenuButton", function()
	timer.Simple(0, AddContextMenuButton)
end)

local spawnmenuContentPanel
local spawnmenuListNode

local function AddSpawnmenuEntry(contentPanel, spawnlistRoot)
	if not IsValid(contentPanel) or not IsValid(spawnlistRoot) then return end

	local addonsNode
	local addonsPhrase = "#spawnmenu.category.addons"
	local addonsLabel = language.GetPhrase(addonsPhrase)
	for _, child in pairs(spawnlistRoot:GetChildNodes()) do
		if IsValid(child) then
			local childText = child:GetText()
			if childText == addonsLabel or childText == addonsPhrase then
				addonsNode = child
				break
			end
		end
	end

	if not IsValid(addonsNode) then
		ErrorNoHalt("[foxpeek] Could not add the Spawnmenu entry: Addons category was not found.\n")
		return
	end

	if IsValid(addonsNode.FoxpeekNode) then return end

	local entry = addonsNode:AddNode("FoxPeek", GetLogoMaterialPath())
	addonsNode.FoxpeekNode = entry
	entry.DoClick = Foxpeek.Open
end

local function ScheduleSpawnmenuEntry(contentPanel, spawnlistRoot)
	timer.Simple(0, function()
		AddSpawnmenuEntry(contentPanel, spawnlistRoot)
	end)
end

hook.Add("PopulateContent", "Foxpeek.SpawnmenuAddon", function(contentPanel, _, spawnlistRoot)
	spawnmenuContentPanel = contentPanel
	spawnmenuListNode = spawnlistRoot
	ScheduleSpawnmenuEntry(contentPanel, spawnlistRoot)
end)

hook.Add("GameContentChanged", "Foxpeek.RefreshSpawnmenuAddon", function()
	ScheduleSpawnmenuEntry(spawnmenuContentPanel, spawnmenuListNode)
end)

hook.Add("PreGamemodeLoaded", "Foxpeek.CloseOnMapChange", Foxpeek.Close)
hook.Add("ShutDown", "Foxpeek.CloseOnShutdown", Foxpeek.Close)
