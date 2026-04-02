# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

macOS automation scripts for Obsidian-based productivity workflows. Scripts query macOS system APIs (Calendar.app via JXA/AppleScript) and output markdown for use in Obsidian daily notes.

## Architecture

- **Shell scripts** (`scripts/`) are the entry points. They parse config, handle CLI flags, call `osascript` for macOS integration, and use inline Python for config parsing and file manipulation.
- **JXA (JavaScript for Automation)** is embedded in shell scripts via heredoc passed to `osascript -l JavaScript`. This is how we query Calendar.app — Fantastical and other calendar clients sync to the system store but don't expose read APIs.
- **Inline Python 3** handles JSON config parsing and Obsidian note file editing (finding headings, inserting content). No external Python packages are required.
- **`config.json`** (gitignored) holds all user-specific settings. `config.example.json` is the template. Scripts read config at runtime via Python's `json` module.

## Running

```bash
# Print today's calendar events as markdown
./scripts/calendar-to-md.sh

# Include tomorrow's events
./scripts/calendar-to-md.sh --tomorrow

# Append to today's Obsidian daily note (requires obsidian.vault_path in config.json)
./scripts/calendar-to-md.sh --append
```

## Key Constraints

- macOS only — depends on `osascript` and Calendar.app's JXA interface.
- No package manager or build step. Scripts are self-contained bash + embedded JXA + embedded Python.
- Calendar.app must have calendar access (System Settings > Privacy > Calendars).
- `config.json` must never be committed (contains user paths). `config.example.json` is the tracked template.
