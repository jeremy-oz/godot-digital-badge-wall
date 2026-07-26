# edbase integration

What this app needs from edbase, what it will never do, and what is still open.
Written against Hunter's audit of the live edbase source and database.

## The seam: one read-only endpoint

edbase has no general HTTP API — three lesson-telemetry JSON routes exist, and
everything else is server-rendered HTML behind a session cookie. Nothing today
returns students, results or awards, so nothing is pollable.

What is needed is **one** new read-only route, shaped like the existing
`/api/*` handlers:

```
GET /api/badges?class_id=<id>
->  {
      "badges": [ {badge_key, tier, name, emoji, blurb, hint, group, award_mode, ord}, ... ],
      "awards": [ {badge_key, student_id, class_id, student_name, evidence, awarded_by, ts}, ... ]
    }
```

Both halves in one response, because the catalogue is small and the wall needs
them together anyway.

**Auth:** a shared token in a header, read from `/etc/edbase.env`, is the simplest
thing that works for a desktop app. The alternative — a teacher-PIN session — means
cookie handling in Godot for no gain, since this app is not a browser.

**CORS is not a problem.** Godot's `HTTPRequest` is a native HTTP client, not a
browser, so same-origin policy does not apply. edbase can keep its no-CORS stance.

**Reachability is fine.** edbase is at `https://edbase.eduspace.cc` (Hetzner, Caddy,
public). No VPN, no school network dependency. Direct SQLite access is *not*
available and should not be — the DB is at `/var/lib/edbase/edbase.db` on tsrv,
firewalled.

## What this app will never do

**Write an award.** edbase owns the records, the award logic, the teacher award UI
and the uniqueness constraint. If the wall detected a condition and wrote it, two
systems would race on `unique(badge_key, student_id, class_id)` — and the index
lives in edbase.

The one exception worth allowing later: if the wall itself becomes an *activity*
students do, then it is a results **source** and should POST events for edbase to
interpret — exactly as the MkDocs lessons do. That is a different integration and
should copy the lessons' shape rather than invent a second one.

## Data shape

`data/awards.csv` mirrors edbase's proposed `badge_awards` table so the endpoint's
JSON maps field-for-field with no translation layer. The CSV stays as the offline
cache and the dev fixture — the app should keep working with edbase unreachable,
which is also what makes it demonstrable in a classroom with no network.

## Still undecided

These block nothing in the app today but will change the schema if they land the
other way.

1. **Identity scope.** This app assumes class-scoped, matching edbase. A wall that
   follows a student across classes or years needs `external_ref` populated at
   roster import — currently 0 of 43 student rows have one. That is a data-entry
   change, not a code change, but it has to start before there is history worth
   following.

2. **Badge definitions: code or data?** edbase's `BADGES.md` puts them in code to
   avoid migration churn. This app has them in CSV so a teacher can add one without
   a deploy. Both can be true — edbase stays authoritative, the CSV is a cache —
   but if they diverge, edbase wins and the CSV should be generated from it.

3. **The three open questions in `BADGES.md` §7** are still awaiting a decision and
   affect the catalogue: the all-abilities threshold, badge reset scope (per term
   vs forever-per-class), and whether guests can be awarded.

4. **Auto-awarding depends on signals that partly do not exist.** Buzz runs
   in-memory and persists nothing per question, so any badge keyed to buzz
   behaviour is blocked on instrumentation in edbase, not on this app.

## Not read

`edbase/BADGES.md` is the pre-existing design for all of this and I have **not**
read it — it lives on `git.jeremychen.au`, which is not reachable from here. The
schema above follows Hunter's quotes from it, but the details should be checked
against the real document before anything is built on edbase's side.
