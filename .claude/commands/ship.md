Format, commit, and push the current changes.

Steps:
1. Run the project formatter if one exists (e.g. `prettier`, `rustfmt`, `black`, etc.). If no formatter is configured, skip this step.
2. Stage all modified and new files with `git add -A`.
3. Review the staged diff and recent commit messages to match the repo's commit style.
4. Create a commit with a concise message summarizing the changes.
5. Push to the current remote tracking branch. If no upstream is set, push with `-u origin <current-branch>`.

If any step fails, stop and report the error — do not continue to the next step.
