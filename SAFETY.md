# Safety review

For Workshop reviewers and anyone checking the pack before subscribing.

## What ships

One zip holding only GDScript, JSON and one text file, the same files as `mods-unpacked/` in this repository. No DLLs, programs, native code or packed resources.

The pack does not use the network, start programs, open links, call Steam, or run code built from text or read from a saved file.

It is a set of small interface fixes, each with its own switch in Options › QOL Pack. `mods-unpacked/RustyCabbage-QOLPack/mod_main.gd` lists every fix and every game script it extends (`MODULES`).

## What it writes on the PC

All under the game's own user folder (`%APPDATA%\Brotato` on Windows).

| Path | What it holds |
|---|---|
| `user://configs/RustyCabbage-QOLPack/user.json` | the pack's settings (`.bad` copy if unreadable) |
| `user://qol_run_history/` | finished runs, for the Run History screen |
| `user://qol_run_history.json`, `user://qol_run_history_tips/` | Run History from older versions, converted once, then renamed `user://qol_run_history.v1.json` or `user://qol_run_history.v1-tmp.json` |
| the game's run save | damage, healing and material totals and mutations of the current run |
| `user://qol_debug.log`, `user://qol_debug.old.log`, `user://qol_debug.1.log` | Debug mode trace; not in the Workshop build |

It also checks whether `user://smoke/spec.json` exists, a marker left by the developer's in-game tests.

It removes and renames only its own files listed above.

## Checking a copy against this source

Each upload is one commit here, tagged `vX.Y.Z`, with the zip's SHA-256 in the commit message.

The subscribed zip is under `steamapps\workshop\content\1942280\3850693608\`. Unzip it and compare its `mods-unpacked` folder with this repository at that tag.

## Automatic check

Before each upload a script searches the files for network calls, program launches, native libraries and similar, and stops the upload on any finding. It searches by name, so it catches mistakes and plain cases and does not replace reading the code.
