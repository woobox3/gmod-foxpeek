# foxpeek

foxpeek is a client-side Garry's Mod addon for browsing mounted game files and
testing small GLua edits in a dark Derma window.

## Install

Copy this repository's `lua/` directory into an addon folder, for example
`garrysmod/addons/foxpeek/lua/`. In this Codespace, install the recommended
`GLua Enhanced` extension when prompted to get GLua syntax support for `.lua`
files.

## Use

- Run `foxpeek_toggle` in the client console to open or close the browser.
- Browse `addons`, `lua`, or `gamemodes`, then select a readable text file.
  Search filters the current folder. Files larger than 512 KiB are not opened.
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
