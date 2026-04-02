#!/usr/bin/env bash
# calendar-to-md.sh — Query macOS Calendar.app and output today's events as markdown.
# Uses Calendar.app (not Fantastical directly) since Fantastical syncs with the
# system calendar store and Calendar.app has proper AppleScript query support.
#
# Usage:
#   ./scripts/calendar-to-md.sh              # Print today's events as markdown
#   ./scripts/calendar-to-md.sh --tomorrow   # Include tomorrow's events too
#   ./scripts/calendar-to-md.sh --append     # Append to today's Obsidian daily note
#
# Reads settings from config.json in the repo root (see config.example.json).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="$REPO_DIR/config.json"

# ── Defaults (overridden by config.json) ─────────────────────────────────────

EXCLUDED_CALENDARS='["Birthdays"]'
TIME_FORMAT="12h"
LOOKAHEAD_DAYS=0
VAULT_PATH=""
DAILY_NOTES_FOLDER="__DailyNotes"
DAILY_NOTE_FORMAT="YYYY.MM.DD"
CALENDAR_HEADING="### Calendar"

# ── Load config ──────────────────────────────────────────────────────────────

if [[ -f "$CONFIG_FILE" ]]; then
  EXCLUDED_CALENDARS=$(python3 -c "
import json, sys
cfg = json.load(open('$CONFIG_FILE'))
print(json.dumps(cfg.get('calendar', {}).get('excluded_calendars', ['Birthdays'])))
" 2>/dev/null || echo "$EXCLUDED_CALENDARS")

  TIME_FORMAT=$(python3 -c "
import json
cfg = json.load(open('$CONFIG_FILE'))
print(cfg.get('calendar', {}).get('time_format', '12h'))
" 2>/dev/null || echo "$TIME_FORMAT")

  LOOKAHEAD_DAYS=$(python3 -c "
import json
cfg = json.load(open('$CONFIG_FILE'))
print(cfg.get('calendar', {}).get('lookahead_days', 0))
" 2>/dev/null || echo "$LOOKAHEAD_DAYS")

  VAULT_PATH=$(python3 -c "
import json
cfg = json.load(open('$CONFIG_FILE'))
print(cfg.get('obsidian', {}).get('vault_path', ''))
" 2>/dev/null || echo "")

  DAILY_NOTES_FOLDER=$(python3 -c "
import json
cfg = json.load(open('$CONFIG_FILE'))
print(cfg.get('obsidian', {}).get('daily_notes_folder', '__DailyNotes'))
" 2>/dev/null || echo "$DAILY_NOTES_FOLDER")

  DAILY_NOTE_FORMAT=$(python3 -c "
import json
cfg = json.load(open('$CONFIG_FILE'))
print(cfg.get('obsidian', {}).get('daily_note_format', 'YYYY.MM.DD'))
" 2>/dev/null || echo "$DAILY_NOTE_FORMAT")

  CALENDAR_HEADING=$(python3 -c "
import json
cfg = json.load(open('$CONFIG_FILE'))
print(cfg.get('obsidian', {}).get('calendar_heading', '### Calendar'))
" 2>/dev/null || echo "$CALENDAR_HEADING")
fi

# ── Parse flags ──────────────────────────────────────────────────────────────

INCLUDE_TOMORROW=false
APPEND_MODE=false

for arg in "$@"; do
  case "$arg" in
    --tomorrow) INCLUDE_TOMORROW=true ;;
    --append)   APPEND_MODE=true ;;
    --help|-h)
      echo "Usage: calendar-to-md.sh [--tomorrow] [--append]"
      echo "  --tomorrow   Include tomorrow's events in a separate section"
      echo "  --append     Append output under '$CALENDAR_HEADING' in today's daily note"
      exit 0
      ;;
  esac
done

if [[ "$INCLUDE_TOMORROW" == "true" ]] && [[ "$LOOKAHEAD_DAYS" -lt 1 ]]; then
  LOOKAHEAD_DAYS=1
fi

# ── JXA: Query Calendar.app ─────────────────────────────────────────────────

MARKDOWN=$(osascript -l JavaScript <<JXAEOF
'use strict';

const excludedCalendars = $EXCLUDED_CALENDARS;
const timeFormat = "$TIME_FORMAT";
const lookaheadDays = $LOOKAHEAD_DAYS;

const Calendar = Application("Calendar");

// ── Helpers ───────────────────────────────────────────────────────────────

function pad(n) { return String(n).padStart(2, '0'); }

function formatTime(date) {
  const h = date.getHours();
  const m = date.getMinutes();
  if (timeFormat === "24h") {
    return pad(h) + ':' + pad(m);
  }
  const period = h >= 12 ? 'PM' : 'AM';
  const h12 = h % 12 || 12;
  return h12 + ':' + pad(m) + ' ' + period;
}

function formatDate(date) {
  const days = ['Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'];
  const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  return days[date.getDay()] + ' ' + months[date.getMonth()] + ' ' + date.getDate();
}

function dayStart(date) {
  const d = new Date(date);
  d.setHours(0, 0, 0, 0);
  return d;
}

function dayEnd(date) {
  const d = new Date(date);
  d.setHours(23, 59, 59, 999);
  return d;
}

function isAllDay(evt) {
  try { return evt.alldayEvent(); }
  catch(e) { return false; }
}

// ── Collect events ────────────────────────────────────────────────────────

const now = new Date();
const today = dayStart(now);

// Build date ranges: today, then each lookahead day
const ranges = [];
for (let i = 0; i <= lookaheadDays; i++) {
  const d = new Date(today);
  d.setDate(d.getDate() + i);
  ranges.push({ start: dayStart(d), end: dayEnd(d), date: new Date(d) });
}

const calendars = Calendar.calendars().filter(c => !excludedCalendars.includes(c.name()));

const sections = [];

for (const range of ranges) {
  const events = [];

  for (const cal of calendars) {
    let calEvents;
    try {
      calEvents = cal.events.whose({
        _and: [
          { startDate: { _greaterThan: new Date(range.start.getTime() - 86400000) } },
          { startDate: { _lessThan: new Date(range.end.getTime() + 86400000) } }
        ]
      })();
    } catch(e) { continue; }

    for (const evt of calEvents) {
      try {
        const start = evt.startDate();
        const end = evt.endDate();

        // Filter: event must overlap with this day
        if (end < range.start || start > range.end) continue;

        const allDay = isAllDay(evt);
        const summary = evt.summary() || '(No title)';
        const location = evt.location() || '';

        events.push({
          summary: summary,
          start: start,
          end: end,
          allDay: allDay,
          location: location,
          calendar: cal.name()
        });
      } catch(e) { continue; }
    }
  }

  // Sort: all-day first, then by start time
  events.sort((a, b) => {
    if (a.allDay && !b.allDay) return -1;
    if (!a.allDay && b.allDay) return 1;
    return a.start - b.start;
  });

  // Format markdown
  const lines = [];
  const isToday = range.date.toDateString() === today.toDateString();
  const label = isToday ? 'Today' : formatDate(range.date);

  if (!isToday) {
    lines.push('');
    lines.push('**' + label + ':**');
    lines.push('');
  }

  if (events.length === 0) {
    lines.push(isToday ? 'No events scheduled.' : '- No events scheduled.');
  } else {
    for (const evt of events) {
      let line = '- ';
      if (evt.allDay) {
        line += '**' + evt.summary + '** — all day';
      } else {
        const timeStr = formatTime(evt.start) + ' – ' + formatTime(evt.end);
        line += '**' + timeStr + '** — ' + evt.summary;
      }
      if (evt.location) {
        line += ' (' + evt.location + ')';
      }
      lines.push(line);
    }
  }

  sections.push(lines.join('\n'));
}

sections.join('\n');
JXAEOF
)

# ── Output ───────────────────────────────────────────────────────────────────

if [[ "$APPEND_MODE" == "true" ]]; then
  if [[ -z "$VAULT_PATH" ]]; then
    echo "Error: obsidian.vault_path not set in config.json. Cannot append." >&2
    exit 1
  fi

  # Build today's filename from format
  TODAY_FILE=$(python3 -c "
from datetime import date
fmt = '$DAILY_NOTE_FORMAT'
today = date.today()
result = fmt.replace('YYYY', str(today.year)).replace('MM', f'{today.month:02d}').replace('DD', f'{today.day:02d}')
print(result + '.md')
")

  NOTE_PATH="$VAULT_PATH/$DAILY_NOTES_FOLDER/$TODAY_FILE"

  if [[ ! -f "$NOTE_PATH" ]]; then
    echo "Warning: Daily note not found at $NOTE_PATH. Printing to stdout instead." >&2
    echo "$MARKDOWN"
    exit 0
  fi

  # Find the calendar heading and replace/insert content after it
  python3 - "$NOTE_PATH" "$CALENDAR_HEADING" "$MARKDOWN" <<'PYEOF'
import sys, re

note_path = sys.argv[1]
heading = sys.argv[2]
new_content = sys.argv[3]

with open(note_path, 'r') as f:
    content = f.read()

# Find the heading
heading_pattern = re.escape(heading)
match = re.search(r'^(' + heading_pattern + r')[ \t]*\n', content, re.MULTILINE)

if not match:
    # Heading not found — append at end
    content = content.rstrip() + '\n\n' + heading + '\n\n' + new_content + '\n'
else:
    # Find the next heading of same or higher level
    heading_level = len(heading) - len(heading.lstrip('#'))
    after_heading = match.end()
    next_heading = re.search(
        r'^#{1,' + str(heading_level) + r'} ',
        content[after_heading:],
        re.MULTILINE
    )
    if next_heading:
        insert_end = after_heading + next_heading.start()
    else:
        insert_end = len(content)

    content = content[:after_heading] + '\n' + new_content + '\n\n' + content[insert_end:].lstrip()

with open(note_path, 'w') as f:
    f.write(content)

print(f"Updated {note_path}", file=sys.stderr)
PYEOF

  echo "$MARKDOWN"
else
  echo "$MARKDOWN"
fi
