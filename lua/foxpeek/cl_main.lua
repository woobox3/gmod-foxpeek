if SERVER then return end

local Foxpeek = {}
local C = {
	background = Color(14, 17, 23),
	surface = Color(21, 26, 34),
	surfaceRaised = Color(28, 34, 44),
	border = Color(47, 57, 70),
	text = Color(226, 232, 240),
	muted = Color(142, 153, 170),
	accent = Color(100, 170, 255),
	success = Color(113, 211, 160),
	warning = Color(241, 190, 101),
	error = Color(255, 120, 120)
}

local MAX_FILE_SIZE = 512 * 1024
local MAX_IMAGE_SIZE = 8 * 1024 * 1024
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
		label:SetTextColor(color or C.muted)
	end
end

local function MakeButton(parent, text, onClick, accent)
	local button = vgui.Create("DButton", parent)
	button:SetText(text)
	button:SetFont("Foxpeek.Body")
	button:SetTextColor(accent and C.background or C.text)
	button:SetCursor("hand")
	button:SetTall(34)
	button:DockMargin(0, 0, 8, 0)
	button.Paint = function(self, width, height)
		local color = accent and C.accent or C.surfaceRaised
		if not self:IsEnabled() then
			color = C.border
		elseif self:IsHovered() then
			color = accent and Color(127, 188, 255) or Color(39, 48, 61)
		end
		draw.RoundedBox(6, 0, 0, width, height, color)
	end
	button.DoClick = onClick
	return button
end

local function StyleScrollPanel(panel)
	local bar = panel:GetVBar()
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
	frame:SetSize(math.min(1180, ScrW() - 48), math.min(780, ScrH() - 48))
	frame:Center()
	frame:MakePopup()
	frame.Paint = function(_, width, height)
		draw.RoundedBox(10, 0, 0, width, height, C.background)
		surface.SetDrawColor(C.border)
		surface.DrawOutlinedRect(0, 0, width, height, 1)
	end
	frame.OnClose = function(self)
		if Foxpeek.Frame == self then Foxpeek.Frame = nil end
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
	title:SetText("foxpeek")
	title:SetFont("Foxpeek.Title")
	title:SetTextColor(C.text)

	local subtitle = vgui.Create("DLabel", header)
	subtitle:Dock(FILL)
	subtitle:SetText("Mounted file browser  /  client-side live editor")
	subtitle:SetFont("Foxpeek.Small")
	subtitle:SetTextColor(C.muted)

	local closeButton = vgui.Create("DButton", header)
	closeButton:Dock(RIGHT)
	closeButton:DockMargin(0, 14, 14, 14)
	closeButton:SetWide(36)
	closeButton:SetText("X")
	closeButton:SetFont("Foxpeek.Title")
	closeButton:SetTextColor(C.muted)
	closeButton.Paint = function(self, width, height)
		draw.RoundedBox(6, 0, 0, width, height, self:IsHovered() and C.surfaceRaised or C.surface)
	end
	closeButton.DoClick = function() Foxpeek.Close() end

	local content = vgui.Create("DPanel", frame)
	content:Dock(FILL)
	content:DockMargin(16, 0, 16, 12)
	content.Paint = nil

	local browser = vgui.Create("DPanel", content)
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
	browserHeading:SetTextColor(C.muted)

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
		button:SetTextColor(C.text)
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
	backButton:SetTextColor(C.text)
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
	pathLabel:SetTextColor(C.muted)
	pathLabel:SetContentAlignment(4)

	search = vgui.Create("DTextEntry", browser)
	search:Dock(TOP)
	search:DockMargin(12, 0, 12, 8)
	search:SetTall(32)
	search:SetFont("Foxpeek.Body")
	search:SetPlaceholderText("Filter this folder...")
	search:SetUpdateOnType(true)
	search:SetTextColor(C.text)
	search:SetPlaceholderColor(C.muted)
	search:SetCursorColor(C.accent)
	search.Paint = function(self, width, height)
		draw.RoundedBox(5, 0, 0, width, height, C.background)
		self:DrawTextEntryText(C.text, C.accent, C.text)
	end

	list = vgui.Create("DScrollPanel", browser)
	list:Dock(FILL)
	list:DockMargin(8, 0, 8, 8)
	StyleScrollPanel(list)

	local editorPanel = vgui.Create("DPanel", content)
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
	fileLabel:SetTextColor(C.text)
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
	status:SetTextColor(C.muted)

	local warning = vgui.Create("DLabel", editorPanel)
	warning:Dock(BOTTOM)
	warning:DockMargin(14, 0, 14, 4)
	warning:SetTall(32)
	warning:SetWrap(true)
	warning:SetText("Run Live executes trusted client Lua. Errors are reported, but an infinite loop can still hang the game.")
	warning:SetFont("Foxpeek.Small")
	warning:SetTextColor(C.warning)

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
	editor.OnDocumentReady = function(self)
		editorReady = true
		self:AddFunction("foxpeek", "runLive", function(source)
			if not selectedPath or not IsLuaFile(selectedPath) then return end
			RunClientCode(source, selectedPath, status)
		end)
		if originalText ~= nil then SendEditorText(originalText) end
		runButton:SetEnabled(selectedPath ~= nil and IsLuaFile(selectedPath))
		resetButton:SetEnabled(originalText ~= nil)
	end
	editor:SetHTML([[
<!doctype html>
<html><head><meta charset="utf-8"><style>
* { box-sizing: border-box; }
html, body { width:100%; height:100%; margin:0; overflow:hidden; background:#0e1117; }
body { color:#e2e8f0; font:14px/19px "Roboto Mono","Courier New",monospace; }
#layout { display:flex; width:100%; height:100%; overflow:hidden; }
#gutter { position:relative; flex:0 0 52px; overflow:hidden; background:#151a22; color:#8e99aa; text-align:right; }
#numbers { position:absolute; top:0; right:0; margin:0; padding:8px 10px 8px 0; white-space:pre; font:inherit; line-height:19px; }
#code { position:relative; flex:1; min-width:0; height:100%; overflow:hidden; }
#highlight, #source { position:absolute; top:0; right:0; bottom:0; left:0; width:100%; height:100%; margin:0; border:0; padding:8px 12px; font:inherit; line-height:19px; tab-size:4; white-space:pre; overflow-wrap:normal; }
#highlight { color:#e2e8f0; pointer-events:none; overflow:visible; }
#source { resize:none; outline:none; background:transparent; color:transparent; -webkit-text-fill-color:transparent; caret-color:#e2e8f0; overflow:auto; }
#source::selection { background:rgba(100,170,255,.35); }
.comment { color:#7f8c9f; } .string { color:#a5d6a7; } .keyword { color:#8bbcff; }
.number { color:#e7b879; }
::-webkit-scrollbar { width:9px; height:9px; }
::-webkit-scrollbar-track { background:#151a22; }
::-webkit-scrollbar-thumb { background:#394555; border-radius:5px; }
::-webkit-scrollbar-thumb:hover { background:#64aaff; }
</style></head>
<body><div id="layout">
<div id="gutter"><pre id="numbers">1</pre></div>
<div id="code"><pre id="highlight"></pre><textarea id="source" spellcheck="false" wrap="off"></textarea></div>
</div><script>
(function() {
	var source = document.getElementById("source");
	var highlight = document.getElementById("highlight");
	var numbers = document.getElementById("numbers");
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
			empty:SetTextColor(C.muted)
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
				if selectedPath == currentEntry.path then background = Color(35, 54, 76) end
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
			fileLabel:SetText(entry.path)
			runButton:SetEnabled(false)
			resetButton:SetEnabled(false)
			warning:SetVisible(false)
			editor:SetVisible(false)
			imagePreview:SetHTML([[
<!doctype html>
<html><head><meta charset="utf-8"><style>
* { box-sizing: border-box; }
html, body { width:100%; height:100%; margin:0; overflow:hidden; background:#0e1117; }
body { display:flex; align-items:center; justify-content:center; }
img { display:block; max-width:100%; max-height:100%; object-fit:contain; }
</style></head>
<body><img alt="Mounted image" src="data:]] .. imageMimeType .. [[;base64,]] .. encodedImage .. [["></body></html>
]])
			imagePreview:SetVisible(true)
			SetStatus(status, "Viewing a mounted image. It is not modified on disk.", C.muted)
			RenderEntries()
			return
		end

		imagePreview:SetVisible(false)
		editor:SetVisible(true)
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
			local color = self:IsHovered() and Color(39, 48, 61) or C.surfaceRaised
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
