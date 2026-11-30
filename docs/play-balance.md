# League play balance

This is a manual accountability timer, not League client detection or an operating-system blocker. Start it whenever play begins and pause when play ends. Closing/backgrounding Lock In does not pause an active timer.

The default allowance is **3 hours**. Once used, the app marks play locked and caps play accrual at the exact boundary. **3 new hours of productive work** earn a fresh full allowance. Any of the five study tracks qualifies, including project work and job preparation. Task checkmarks alone do not represent time.

Manual study logs describe an estimated work period ending at their timestamp. Focus sessions retain their actual timed work segments across pause, resume, restart and logging retries; delayed logging keeps the original completion time. Recovery clips work to after the lock boundary and merges overlapping periods, so old focus work, paused time and repeated records cannot become new recovery time. Work before a lock and excess recovery time are not banked for later cycles. This relies on honest manual logs; it is not activity surveillance or tamper-proof enforcement. Legacy focus records without segment metadata remain readable, but unknown historical work is not automatically credited; newly timed segments can qualify.

Settings support **3, 4, or 5 hours**, with one change per Monday-to-Sunday week in the device's local calendar/time zone. Choosing the already selected value does not consume a change. A choice before any play starts applies immediately; after play starts it queues for the next earned window. Raising the allowance cannot unlock an existing recovery obligation. Weekly change history persists, and generic study-progress reset retains the play balance.

Play timing uses saved start timestamps rather than per-second accumulation. Read-only snapshots project elapsed time for display; user actions and logs commit validated state atomically in the main state file. No separate game sidecar is introduced. `AppState.playBalance` is optional additive schema-1 data; legacy state without the key decodes normally. Invalid allowances, nonfinite/out-of-range times, inconsistent play/recovery flags and malformed credit intervals are rejected by StateStore.

Tests use injected clocks/calendars and synthetic logs for thresholds, pause/resume/relaunch, overlap union, no prebanking/carryover, weekly changes, queued limits, reset preservation and legacy decoding. Live game-client blocking is neither implemented nor claimed.
