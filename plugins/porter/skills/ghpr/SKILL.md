---
name: ghpr
description: Create a GitHub pull request with auto-generated title and body from commits. Use when the user wants to create a PR, open a pull request, or says "ghpr".
---

# Create Pull Request

Create a pull request with auto-generated title and body from commits.

**Arguments**: `$ARGUMENTS` (optional base branch, defaults to `main`)

## Instructions

1. Parse the base branch:
   - If `$ARGUMENTS` is provided, use it as the base branch
   - Otherwise, default to `main`

2. Gather information about the current branch:
   - Run `git branch --show-current` to get the current branch name
   - Run `git log <base>..HEAD --oneline` to see commits not in base
   - Run `git diff <base>...HEAD --stat` to see changed files summary

3. Look for a PR template in the repository (the PR's target repo, so the upstream checkout if this is a fork). Match case-insensitively:
   - `.github/pull_request_template.md`
   - `pull_request_template.md` (repo root)
   - `docs/pull_request_template.md`
   - `.github/PULL_REQUEST_TEMPLATE/*.md` — if there are several, pick the one that fits the change; ask the user only if none clearly fits. Read the top-level template and each candidate's leading comment first: they often say what each type covers. Classify by what the change does to existing behavior, not by whether it adds code:
     - **fix**: existing behavior was wrong or broke in some case (a command failed, left stale state, needed a manual workaround), even if the fix adds new logic or options
     - **feat**: a capability that did not exist before, where the old behavior was not wrong
     - **refactor** / **chore**: no behavior change
   - A template may ask for evidence (e.g. "a repro test that fails before the fix"). Provide it by actually running it, e.g. the new test against the base branch, or say it was not done; never claim it unverified

4. Analyze the commits to generate:
   - **Title**: A clear, descriptive summary of what the PR does (follow the repo's title convention if the template or recent PRs show one)
   - **Body**:
     - **Template found** → fill the template. Keep its headings, order and checklists; replace the guidance comments (`<!-- ... -->`) and placeholders with content, but keep a leading comment that only names the template type (e.g. `<!-- fix / perf: ... -->`) if the repo's earlier PRs keep it. Check checklist items only when they are actually true; leave the rest unchecked. If a section does not apply, write `N/A` rather than deleting it. Do not add sections the template lacks. Add the `Assisted-By` footer only if the template has no section for the AI agent or model (e.g. `## AI`); if it has one, fill that instead.
     - **No template** → use the fallback body in step 6.

5. Check if branch needs to be pushed:
   - Run `git status` to check if ahead of remote
   - Push with `git push -u origin <branch>` if needed

6. Write the body (the filled template, or this fallback body when there is no template) to a temporary file with your file-writing tool, then create the PR with `gh pr create --base <base-branch> --title "..." --body-file <file>`. Do not pass the body inline as `--body "$(cat <<'EOF' ... EOF)"`: macOS's default bash 3.2 fails to parse that when the body contains an apostrophe.
```bash
gh pr create --base <base-branch> --title "the pr title" --body-file /tmp/pr-body.md
```
Fallback body:
```markdown
## Summary
<2-3 sentence summary explaining what changed and why>

## Why

- <reason 1>
  - <detail or example for reason 1>
- <reason 2>
  - <detail or example for reason 2>
- ...

## Before and After (if applicable)

| Before | After |
|--------|-------|
| <screenshot or description> | <screenshot or description> |
| <screenshot or description> | <screenshot or description> |
....

## Commit History
- <commit message 1> (<commit link 1>) : <commit description>
- <commit message 2> : <commit description or link>
...

## Test Plan
- [ ] <plan for testing the changes, e.g., "Run unit tests", "Test manually on staging", etc.>
- [ ] <additional test steps>
- [ ] ...


---
Assisted-By: <agenting tool name>(<model name>)
```

The `Assisted-By` footer credits the AI agent that assisted in creating the PR. Use the actual tool name and model you are running as (e.g., `Assisted-By: Claude Code(claude-opus-4-6)`). Always add it to the fallback body; in a template body, add it only when the template has no AI section (step 4).

In the fallback, drop any section that does not apply (e.g. Before and After for a change with no visible difference) instead of filling it with filler.

7. Return the PR URL to the user.

## Writing Style (template or fallback)
Keep every section concise. A reviewer should grasp the PR in under a minute.
- Summary: 1-3 sentences on what changed and why. No file-by-file narration.
- Bullets: one line each; a sub-bullet only when a detail is really needed.
- Say each thing once. Don't repeat the summary in Why, or the commits in the summary.
- Describe intent and effect, not the diff; reviewers can read the code.
- Commit history: the commit subject and link, plus a short note only when the subject is unclear.
- Test plan: concrete steps actually run or needed, not generic ones ("run tests") unless that is all there is.
- No filler: no "This PR..." preambles, marketing language, or restated headings.

## Examples
- `/ghpr` - Create PR against main
- `/ghpr develop` - Create PR against develop branch

## Important
- Compare against the specified base branch (default: main)
- If there is upstream remote repository, please ensure that Pull Requests target is the upstream repository, not the forked repository
- If there are no commits ahead of base, inform the user
- Don't push to the base branch directly - warn if on base branch
