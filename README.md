# foxpeek

<p align="center">
  <img src="./foxpeek%20banner" alt="foxpeek logo" width="100%">
</p>

foxpeek v0.4.3 is a Garry's Mod addon for browsing mounted game files, testing
GLua edits, and tuning compatible NextBots and SWEPs through a customizable
Derma interface. It includes a searchable file browser, live Lua editor,
light and dark themes, server activity and packet-metadata views, a resizable
window, and optional server-side tuning controls.

> **Developer warning — heavy development:** FoxPeek is experimental and
> actively changing. Features may be incomplete or unstable; test on a
> non-production server and keep backups. The live Lua runner executes
> unsandboxed client code.

## Install

foxpeek installs as a standard Garry's Mod addon; no separate installer or
Workshop subscription is required. Its file browser runs client-side. To use
NextBot or SWEP tuning on a multiplayer server, the server must also have this
addon installed.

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
  on your client. Run only code you trust; live code is not sandboxed and can
  affect or freeze your game.
- The editor has a synchronized line-number gutter and lightweight Lua syntax
  coloring.
- Use the **Settings** tab to switch between dark and light mode. Your theme
  preference is saved in the client's Garry's Mod settings. The language
  setting is included there; English is currently the only available language.
- Use the **Files**, **NextBots**, **SWEPs**, **Model Scale**, **Activity**,
  **Packets**, and **Settings** tabs to move between pages. Page changes and
  file previews use a subtle fade transition.
- Resize the Foxpeek window by dragging its bottom-right corner. Its size is
  remembered while the game session is running.
- Select **NextBot Tuning** in the Foxpeek window to view NextBots on the
  server and adjust a selected bot's locomotion speed (0-1500) or physical
  collision-hull scale (0.1x-5x). This requires Foxpeek to be installed on the
  server, and only server admins can apply or reset settings. Changes last for
  the current server session. Generic attack reach and bullet damage hitboxes
  are not exposed because those behaviors vary by NextBot addon.
- Select **SWEP Tuning** after the NextBot page to adjust supported weapons'
  damage, fire rate, recoil, and magazine size for all players on the server.
  Reload time is available only for weapon bases that use
  `Primary.ReloadTime`. Changes are admin-only and last for the current server
  session; custom weapon logic may ignore these standard fields.
- Select **Model Scale** to list up to 255 model-bearing entities currently on
  the server, including players. Any connected player can set or reset an
  entity's model and collision bounds from 0.1x to 5x; some physics meshes may
  retain their original shape. Changes last for the entity's current lifetime.
- Select **Activity** to view mounted Workshop addons, entities created after
  map initialization (excluding players and original map entities), and recent
  server-side sound events. FoxPeek must also be installed server-side. Sound
  entries show emitted events, not a guarantee that a sound is still playing;
  only the latest 100 events are retained.
- Select **Packets** to inspect metadata for FoxPeek's own client-server network
  messages: direction, message name, size, and time. Packet contents are not
  recorded; the latest 200 messages are retained locally for the current client
  session.

Mounted files are opened read-only: foxpeek never changes mounted game content.
A live run changes only the running client session; it does not update packed
workshop (`.gma`) content or execute on the server. Errors are reported, but
`pcall` cannot protect the game from an infinite loop running on the client
thread.
