THIS IS A TINKERING DEVELOPERS TOY NOT A SERIOUS TOOL! (yet)
DO NOT USE THIS FOR MALICIOUS PURPOSES
# foxpeek

> **Developer warning — experimental v0.3.3 build.** Run Live executes Lua
> directly on your client; only run code you trust. NextBot tuning changes
> server entities, so use it only on servers you control.

<p align="center">
  <img src="./foxpeek%20banner" alt="foxpeek logo" width="100%">
</p>

foxpeek v0.3.3 is a Garry's Mod addon for browsing mounted game files and
testing small GLua edits in a customizable light or dark Derma window. It also
includes optional server-side controls for NextBot movement speed and physical
collision bounds.

## Install

foxpeek installs as a standard Garry's Mod addon; no separate installer or
Workshop subscription is required. Its file browser runs client-side. To use
NextBot tuning on a multiplayer server, the server must also have this addon
installed.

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
- Use the header's **Theme** button to switch between light and dark mode. The
  selected theme is saved in the client's Garry's Mod settings.
- Resize the Foxpeek window by dragging its bottom-right corner. Its size is
  remembered while the game session is running.
- Select **NextBot Tuning** in the Foxpeek window to view NextBots on the
  server and adjust a selected bot's locomotion speed (0-1500) or physical
  collision-hull scale (0.1x-5x). This requires Foxpeek to be installed on the
  server, and only server admins can apply or reset settings. Changes last for
  the current server session. Generic attack reach and bullet damage hitboxes
  are not exposed because those behaviors vary by NextBot addon.

Mounted files are opened read-only: foxpeek never changes mounted game content.
A live run changes only the running client session; it does not update packed
workshop (`.gma`) content or execute on the server.
Live code is not sandboxed, so only run code you trust. Errors are reported,
but `pcall` cannot protect the game from an infinite loop running on the client
thread.
