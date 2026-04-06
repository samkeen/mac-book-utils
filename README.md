# mac-book-utils

A collection of macOS automation scripts for knowledge workers who use Obsidian as a second brain. Built for personal productivity, designed to be portable.

## Setup

1. Clone the repo
2. Copy `config.example.json` to `config.json` and edit it with your paths/preferences
3. `config.json` is gitignored — your personal settings stay local

```bash
cp config.example.json config.json
# Edit config.json with your vault path, calendar preferences, etc.
```

## Requirements

- macOS (uses JXA via `osascript`)
- Python 3 (ships with macOS or via Homebrew — used for config parsing and note editing)
- Calendar.app must have access to your calendars (System Settings > Privacy > Calendars)

## License

MIT
