THIS IS A TINKERING DEVELOPERS TOY NOT A SERIOUS TOOL! (yet)
DO NOT USE THIS FOR MALICIOUS PURPOSES
# foxpeek

<p align="center">
  <img src="foxpeek banner" alt="foxpeek logo" width="100%">
</p>
# foxpeek

A client-side Garry's Mod (`GLua`) tool for browsing readable addon/game files in-game and testing client Lua snippets live during a session.

## What It Does
- **In-Game File Browser:** Browse mounted paths/folders and read text or Lua files using `file.Find` and `file.Read` inside a dark Derma UI.
- **Live Client Lua Execution:** Edit client-side Lua snippets in the editor and run them in memory during the current session via `RunString` (wrapped safely so syntax or runtime mistakes don't lock up the UI).
- **Spawnmenu Integration:** Adds a **FoxPeek** entry to the Spawnmenu (`Q` menu) content sidebar/list alongside a toggle command so you can open it easily without cluttering your screen when closed.

## Important Limitations (How GMod Works)
- **Session-only in memory:** Live edits run in client memory for the current session—they do not permanently rewrite packed `.gma` Workshop addons on disk.
- **Client vs. Server:** Client-side `RunString` only affects what runs on your client. Server-side logic, entities, and server rules are controlled by the server.
- **Hot-reloading quirks:** Re-running scripts mid-session can duplicate hooks or leave previous values/state in memory; restarting the map or reloading is often cleaner when testing bigger changes.
- **Multiplayer rules:** Always follow server rules and permissions when playing on multiplayer servers.

## Installation
1. Place the addon folder (e.g., `foxpeek/`) inside `garrysmod/addons/`.
2. Add your square icon image under `materials/` (if using a custom icon) and include a safe fallback so missing materials don't cause errors.
3. Launch Garry's Mod (testing in single-player or a local listen server is recommended first).

## Usage
- Open **FoxPeek** from the Spawnmenu (`Q` menu) content list or via its console/chat command (such as `foxpeek_toggle`).
- Pick a readable file to inspect, make tweaks in the editor, and test carefully.
foxpeek is a client-side Garry's Mod addon for browsing mounted game files and
testing small GLua edits in a dark Derma window.

## Install

foxpeek is a standard, client-side Garry's Mod addon. No separate installer or
Workshop subscription is required.

### Windows (manual install)

1. On the GitHub repository page, select **Code** > **Download ZIP**.
2. Extract the ZIP. Open the extracted `gmod-foxpeek-main` folder (the name may
   vary if you downloaded a different branch).
3. Rename that folder to `foxpeek`. Make sure this folder directly contains the
   `lua` folder.
4. In Steam, right-click **Garry's Mod** > **Manage** > **Browse local files**.
   Open `garrysmod`, then `addons`. Copy the `foxpeek` folder here. The final
   location should look like:

   ```text
   ...\Steam\steamapps\common\GarrysMod\garrysmod\addons\foxpeek\
   ```

   If Garry's Mod is installed in a different Steam library, use that library's
   path. The important part is `GarrysMod\garrysmod\addons\foxpeek`.
5. Check that these files exist at these exact relative paths:

   ```text
   garrysmod\addons\foxpeek\lua\autorun\client\cl_foxpeek.lua
   garrysmod\addons\foxpeek\lua\foxpeek\cl_main.lua
   garrysmod\addons\foxpeek\materials\foxpeek\icon.png
   ```

   Avoid an extra nested folder such as
   `addons\foxpeek\gmod-foxpeek-main\lua`; the `lua` directory must be directly
   inside `addons\foxpeek`. The square FoxPeek icon belongs at
   `materials\foxpeek\icon.png`. When making a ZIP or Workshop `.gma`, include
   the `materials` folder alongside `lua` so Garry's Mod mounts the icon.
6. Start or restart Garry's Mod. Hold **C** to open the Context Menu, then
   click the FoxPeek logo button. You can also open the developer console with
   `~` and run:

   ```text
   foxpeek_toggle
   ```

To uninstall, close the game and delete
`garrysmod\addons\foxpeek`. On Linux or macOS, use Steam's **Browse local
files** option to find the game folder, then follow the same `garrysmod/addons`
folder layout.

For GLua editing support while developing the addon in VS Code, install the
recommended **GLua Enhanced** extension. It is not needed to use foxpeek in
the game.

## Use

- Open the **Q** Spawnmenu, select **Content** > **Addons**, then click
  **FoxPeek** to open the browser. The provided square icon appears beside the
  entry. If the icon is missing or not mounted, the entry uses Garry's Mod's
  built-in application icon instead.
- Hold **C** to open the Context Menu and click the FoxPeek logo button.
  Alternatively, run `foxpeek_toggle` in the client console to open or close
  the browser.
- Browse `addons`, `lua`, or `gamemodes`. FoxPeek previews readable text files,
  including `.vdf`, up to 512 KiB, and PNG, JPG/JPEG, GIF, BMP, and WebP images
  up to 8 MiB. Images in mounted `materials/` folders show thumbnails in the
  list; click a supported image to view it large in the preview pane. Search
  filters the current folder.
- Edit a Lua file in the editor and select **Run Live** to execute the buffer
  on your client.
- The editor has a synchronized line-number gutter and lightweight Lua syntax
  coloring.

Mounted files are opened read-only: foxpeek never writes them or creates
persistent data files. A live run changes only the running client session; it
does not update packed workshop (`.gma`) content or execute on the server.
Live code is not sandboxed, so only run code you trust. Errors are reported,
but `pcall` cannot protect the game from an infinite loop running on the client
thread.
