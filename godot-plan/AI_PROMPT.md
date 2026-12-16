Repo: asaddamorche365-eng/ROXSLRB
Branch: godot-rewrite
GitHub token: <TOKEN>

You continue a Godot rewrite of a mobile game. Work only on branch `godot-rewrite`, never touch `main`. Never print or store the token (do not put it in the remote URL or in any file; use only the header below).

1. Setup (replace TOKEN):
   AUTH="Authorization: Basic $(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)"
   git -c http.extraheader="$AUTH" clone --branch godot-rewrite https://github.com/asaddamorche365-eng/ROXSLRB.git && cd ROXSLRB
2. Read godot-plan/PLAN.md (the Rules at the top are mandatory), the last lines of godot-plan/PROGRESS.md and, if the work is about the Snow Base, godot-plan/CITY_PLAN.md.
3. Your task = the FIRST unchecked `- [ ]` sub-task in PLAN.md ([~] means "waits for the user's phone", skip it). Do only that one small sub-task. If it is big, split it in PLAN.md first.
4. Order, every sub-task:
   a. Make the change.
   b. COMMIT + PUSH FIRST (before testing), also tick the item in PLAN.md and add one line to PROGRESS.md:
      git add -A && git commit -m "godot <number>: <what you did>"      (add " [build]" at the end only when the change is user-visible and tested)
      git -c http.extraheader="$AUTH" pull --rebase origin godot-rewrite     (other AIs may have pushed)
      git -c http.extraheader="$AUTH" push origin godot-rewrite
   c. THEN test (godot --headless --import must show no script errors; Xvfb screenshots), and if you find a bug fix it in a NEW commit and push again.
   d. Take the next `- [ ]` sub-task and repeat.
5. If you are about to run out of limit: commit + push what you have and write in PROGRESS.md "stopped in the middle of X, next: ...".
6. Every file of the work goes in the branch. Do not commit big files that are not ours (e.g. someone's .rbxl) because the repo is public.
7. Reply to the user in short Banglish: what you did, what you tested, what is next.
