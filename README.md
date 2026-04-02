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

## Scripts

### `scripts/calendar-to-md.sh`

Queries macOS Calendar.app for today's events and outputs them as markdown. Works with any calendar client that syncs to the system calendar store (Fantastical, BusyCal, the default Calendar app, etc.).

**Why Calendar.app instead of Fantastical directly?** Fantastical's AppleScript dictionary is limited to event *creation* via natural language. It doesn't expose event *querying*. Since Fantastical syncs with the system calendar store, we query Calendar.app which has full AppleScript support for reading events.

#### Usage

```bash
# Print today's events as markdown to stdout
./scripts/calendar-to-md.sh

# Include tomorrow's events in a separate section
./scripts/calendar-to-md.sh --tomorrow

# Append the output under your calendar heading in today's Obsidian daily note
./scripts/calendar-to-md.sh --append

# Both
./scripts/calendar-to-md.sh --tomorrow --append
```

#### Example output

```markdown
- **Sprint review** — all day
- **9:00 AM – 9:30 AM** — Standup (Zoom)
- **1:00 PM – 2:00 PM** — Client sync (123 Main St, Portland)

**Tomorrow (Friday Apr 4):**

- **8:30 AM – 9:00 AM** — 1:1 with David (Google Meet)
- **5:00 PM – 7:00 PM** — First Friday @ the UpStart (111 SW 5th Ave, Portland)
```

#### Configuration

All personal settings live in `config.json` (see `config.example.json` for the template):

| Key | Default | Description |
|-----|---------|-------------|
| `calendar.excluded_calendars` | `["Birthdays"]` | Calendar names to skip |
| `calendar.time_format` | `"12h"` | `"12h"` or `"24h"` |
| `calendar.lookahead_days` | `0` | Extra days to include (0 = today only) |
| `obsidian.vault_path` | `""` | Absolute path to your Obsidian vault |
| `obsidian.daily_notes_folder` | `"__DailyNotes"` | Folder inside the vault for daily notes |
| `obsidian.daily_note_format` | `"YYYY.MM.DD"` | Filename format for daily notes |
| `obsidian.calendar_heading` | `"### Calendar"` | Heading to insert events under in `--append` mode |

## Requirements

- macOS (uses JXA via `osascript`)
- Python 3 (ships with macOS or via Homebrew — used for config parsing and note editing)
- Calendar.app must have access to your calendars (System Settings > Privacy > Calendars)

## License

MIT
