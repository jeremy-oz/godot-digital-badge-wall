# Godot Digital Badge Wall

A Godot 4.7 desktop app that displays a student's badges. Teacher-facing.

Three tiers, following the taxonomy in the DBW plan:

| Tier | For | Nature |
|---|---|---|
| **Badges** | teachers | concrete, teachable skills |
| **Credentials** | reporting | well-defined, defensible achievements |
| **Highlights** | teachers | narrative, time-based, "good learner" |

![The wall](docs/wall.png)

## Running it

Open the folder in Godot 4.7 or newer and press <kbd>F5</kbd>.

## Where the data comes from

Right now: two CSV files in `data/`, read at startup and on **Reload data**.

- `data/badges.csv` — the catalogue. What badges exist.
- `data/awards.csv` — the grants. Who earned what, when, and on what evidence.

Definitions and grants are separate on purpose. Definitions change rarely; grants
change constantly. Only grants need to travel when this syncs to edbase, and a
badge can be renamed without rewriting history.

The award columns deliberately mirror edbase's proposed `badge_awards` table
(`badge_key, student_id, class_id, evidence, awarded_by, ts`) so the eventual
sync endpoint can drop straight in with no reshaping.

> [!IMPORTANT]
> Godot treats `.csv` as translation files by default. Each data file has a
> `.import` marking it **Keep File (No Import)**. Add one for any new CSV or it
> will break in an exported build.

## Design decisions this app is built on

**Identity is class-scoped.** edbase has no person-level entity: `students.class_id`
sits on the student row, so the same person in two classes is two students with
two ids. A learner here is a `(student_id, class_id)` pair, not a name. That
matches edbase rather than inventing a parallel identity it could not resolve.

**The wall never awards a badge.** edbase evaluates and records; this app reads and
displays. edbase enforces one award per `(badge_key, student_id, class_id)` with a
unique index — if the wall also decided, two systems would race on that constraint.

**Awards carry their own evidence and are never recomputed.** A teacher pressing
"Redo" on a quiz deletes the attempt, its answers and its results row. Anything
derived from history on demand would silently un-award itself. The `evidence`
column is what makes an award survive its own source data.

**No optimisation.** Tens of students, single-digit classes. The whole dataset fits
in memory many times over, so the app re-reads everything on reload. No caching,
no pagination, no incremental sync.

## Status

Working offline against local CSV. **Not yet connected to edbase** — that needs one
new read-only JSON endpoint on edbase's side, which does not exist yet. See
`docs/integration.md` for what is needed and what is still undecided.
