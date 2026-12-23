---
name: next-task
description: Implement the next unchecked task from PLAN.md, verify it, tick it off and commit
disable-model-invocation: true
---
Work on one task from PLAN.md. If a task ID is given ($ARGUMENTS, e.g. 2.6), do that task; otherwise take the first unchecked task.

0. Model hint first, before any other work. Find the task's line in PLAN.md, pick the model and effort from the table below, and tell the user in one line of simple Russian, e.g. «Задача 2.10: Sonnet 5.6, effort medium». If you are running on another model, stop there and ask the user to switch it in the app; go on once they answer, whatever they choose. If the model matches, go on without waiting.
1. Read PLAN.md: the task, its phase goal and the phase's "Done when" check. Follow the CLAUDE.md rules that apply.
2. If the task touches 2 or more files, show a short plan (files, steps, tests) and wait for my approval.
3. Implement the task. Write tests first for anything in lib/core/.
4. Run `dart format .`, `flutter analyze` and `flutter test`. Fix failures at the root cause; never skip or delete tests to make them pass.
5. Show evidence: test output, command output, or exact steps to try it in the web app.
6. Tick the task's checkbox in PLAN.md and add one line to the Progress log: date, task ID, short note.
7. Commit with `type(scope): summary`.
8. Stop and report in simple English: what changed, how to try it, which task is next, and the model and effort for it (in a new session).

## Which model
Pick the cheapest one that can do the task.

| Model | Effort | Tasks |
| --- | --- | --- |
| Haiku 5.5 | low | Typos, texts, renames, formatting, commits, running checks, finding code |
| Sonnet 5.6 | medium | The default: screens, database, import, tests, `tool/` scripts, licenses |
| Sonnet 5.6 | high | Phase reviews, a task that touches many files |
| Opus 5.6 | high | Architecture, spikes (4.1, 5.1), alarm scheduling and ringing, bugs Sonnet could not fix, the release review (8.6) |
| Opus 5.6 | max | Screen design, the design system, the look of the app |
