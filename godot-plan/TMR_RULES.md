# tmr-branch rules (read this first)

Branch: `tmr-branch` (made from `godot-rewrite`). Never touch `main` or `godot-rewrite` directly.

## Continue prompt (paste into any AI)
Repo: asaddamorche365-eng/ROXSLRB
Branch: tmr-branch
GitHub token: <user gives it in chat; never write it to any file>
Task: clone, checkout `tmr-branch`, read godot-plan/TMR_RULES.md and godot-plan/CITY_PLAN.md, then continue from the first unchecked sub-task.

## Rules
1. Small steps only. One sub-task = test -> commit -> push. Never commit a step that did not pass its test.
2. Commit message says clearly what changed (e.g. `city 1.2: ring road around downtown (tested)`).
3. After every push: tick the sub-task in CITY_PLAN.md and add one line to CITY_PROGRESS.md (done / not tested / next).
4. Everything lives on tmr-branch: code, assets, notes. No file left only on a local disk.
5. If the limit may end soon: stop at the last finished sub-task, push, update CITY_PROGRESS.md. Another AI continues from the last commit.
6. Surgical edits. Do not rewrite whole files, do not break old work.
7. No secrets in the repo. Never print or store the token.
8. UI text in English, no emoji on buttons/toasts/menus (emoji only in emotes).
9. User writes Banglish, wants short honest replies (say what is untested).
10. No [build] in a commit unless the user asks for a phone build.
