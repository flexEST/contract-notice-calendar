# Contract Notice Calendar

Preview a renewal or supplier notice calendar from explicit, locally supplied rules. The output includes the unadjusted date, rolled date, and number of calendar days rolled so that someone reviewing a decision can reproduce it. It does not read contracts, choose rules, send messages, or give legal advice.

## Run

Requires Perl with the core JSON::PP and Time::Local modules (Time::Local 1.27+, 64-bit Perl recommended). No installation of external packages or network access is required.

```sh
perl notice.pl example/renewal.json
prove -v t
```

The demo yields December 24 for five business days before January 4, skipping two holidays; December 31 for a calendar offset landing on New Year's Day and rolled backwards; and January 4 for an uncounted Sunday rolled forward.

## Input and rules

- Specify `weekend` as a list of closed weekdays from `sun mon tue wed thu fri sat`. Use `[]` if none; leave at least one weekday open.
- Supply your date-only closures in `holidays`, including observed dates if applicable. Saturday/Sunday are not assumed unless listed.
- For each `notices` entry give an `id`, `event` date, signed integer `offset` (±10,000), `unit` (`calendar` or `business`), and `roll` (`none`, `previous`, or `next`).
- The event date is never counted; positive offsets advance, negative offsets retreat, and zero starts at the event date. After counting, roll only if the calculated date is closed. Dates are Gregorian from 1901 to 2099 and have no times or time zones.
- Output is JSON ordered by notice date then ID. Exit 0 means a report was produced, not that the rules are legally correct. Exit 2 means invalid input or an I/O error; no partial report is emitted.

Check your supplied rules and holidays before relying on results, particularly if your agreement uses cutoff times, receipt dates, or special calendars. Those are outside this tool's scope.
