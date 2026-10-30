# 0001: Godot 4 and a light AI workflow

Date: 2026-10-30

## Decision
- Engine: Godot 4.5 with GDScript, Compatibility renderer.
- All work happens in the cloud. GitHub Actions tests every change and builds a Windows .exe. Pushes to `main` refresh the "Latest alpha" release.
- Workflow: a short `CLAUDE.md` that points to design docs, plus decision records in `docs/decisions/`. Ideas borrowed from [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios): CLAUDE.md as an index of docs, design docs kept in the repo, small decision records. We left out its 49-agent hierarchy; its own README reports that the heavier process wrote 30 documents in about an hour without producing a better game.

## Why
- Godot is free, exports Windows builds from Linux, and its text-based files suit AI editing.
- The player builds and plays on Windows but should not need any tools installed.
- The game is small and has one main developer (Claude), so process overhead costs more than it saves.

## Rejected
- [cc-godot](https://github.com/Zate/cc-godot/wiki): needs a Godot MCP server running locally.
- [godogen](https://github.com/hellowind777/godogen): too new to rely on.
