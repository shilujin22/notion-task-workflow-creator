---
name: notion-task-report
description: Project-local task reporting and accepted GitHub submission skill. Resolve the current project context from environment variables, skills/project-task-context.json, and the current Git remote, then document the actual outcome of an already executed project task in the resolved Notion Task Board by creating an Execution Report, updating result fields, and syncing the local Task Number Registry status. Also use after human review when the user explicitly approves the current task and asks to submit it to the resolved GitHub repository. Prefer this local skill over global task skills when working in a repository that contains this skill. Do not use this skill to execute the task, change project files except the registry, run tests, or mark a task Done unless the user explicitly provides human acceptance and requests GitHub submission.
---

# Notion Task Report

Create the post-execution record in Notion. Report what actually happened, including failure, partial completion, and deviations from the Task Card. Treat Notion as the source of truth for the Task Card and Execution Report. Treat `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` as the local status index for Task Number, Task Name, and Status.

## Project Routing

Prefer the project-local copy of this skill over any global skill with the same or similar name.

Before reporting or submitting, resolve the current project context by running:

```powershell
skills/notion-task-work-flow/skills/notion-task-register/scripts/resolve-project-context.ps1
```

The resolver reads, in order:

1. Environment variables such as `CODEX_PROJECT_DOMAIN`, `CODEX_PROJECT_GITHUB_URL`, `CODEX_NOTION_TASK_BOARD`, and `CODEX_TASK_REGISTRY`.
2. The repository root `.env` file, using the same variable names.
3. The cached project file `skills/project-task-context.json`.
4. The current Git repository root and `origin` remote.

If `skills/project-task-context.json` does not exist, the resolver creates it. This makes the first run in a copied project initialize the domain, GitHub target, Notion Task Board name, and registry path without hardcoding them in the skill body.

Use the resolved values as the active targets:

- `repositoryRoot`
- `githubUrl`
- `githubRepository`
- `projectDomain`
- `notionTaskBoard`
- `taskRegistry`

Before reporting or submitting, confirm that the task belongs to the resolved project domain and that any Git operation targets the resolved repository and GitHub URL.

If the task belongs to an external project or module, do not report it into the resolved Task Board and do not commit it to the resolved repository unless the user explicitly says this is a coordination task for the resolved project. Ask for the correct repository and Notion location when unclear.

When locating Notion, search for the exact Task Number or Task Name and verify that the result belongs to the resolved `notionTaskBoard`. If multiple tasks match, ask the user to choose.

## Boundaries

- Generate and update Notion documentation, plus the local Task Number Registry status.
- Never execute or continue the underlying task.
- Do not modify project files except `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt`, which may be updated after successful Task Board status updates.
- Never run tests or perform Git operations during normal reporting.
- Git operations are allowed only in the explicit Human Acceptance GitHub Submission mode below.
- Do not store the Execution Report locally.
- Do not mark the task `Done` during normal reporting; human acceptance is required.
- Do not claim validation, commits, pushes, or pull requests that are not evidenced by the available execution context.

## Current Sync Requirements

Keep these facts synchronized with `notion-task-register`:

- The local registry path is `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt`.
- Registry format is exactly `Task Number | Task Name | Status`.
- The registry stores only Task Number, Task Name, and Status.
- Task Number generation belongs to `notion-task-register`; this skill must not create new Task Numbers.
- After this skill successfully updates a Task Board row's `Status`, update the matching registry row's Status.
- If the Notion update fails, do not update the registry.
- If the registry update fails after a successful Notion update, report the exact registry row that still needs manual correction.
- Do not perform slow Notion-to-registry synchronization unless the user explicitly asks for it.

## Notion MCP Tool Policy

The current workspace does not have Notion AI access. Avoid MCP tools that require Notion AI or higher-tier plans.

Never use these tools in this skill:

- `notion-query-data-sources`: requires Enterprise plan with Notion AI and may fail as `MCP error -32602: Tool notion-query-data-sources not found`.
- `notion-query-database-view`: requires Business plan or higher with Notion AI.

Use these tools instead:

- `notion-search` / `search` with `content_search_mode: "workspace_search"` only.
- `notion-fetch` / `fetch` to read Task Cards, databases, schemas, created reports, and updated records.
- `notion-create-pages` to create Execution Reports.
- `notion-update-page` to update Task Board properties.

Do not use AI search, connected-source search, cross-data-source queries, SQL mode, or database-view query mode. If a future client exposes a tool named `_notion_query_data_sources`, `query_data_sources`, or similar, still treat it as unavailable for this workspace and do not call it.

## Workflow

### Mode decision

Before following any workflow, classify the user's intent.

Use normal reporting mode when the user asks to report, summarize, update the Task Board after execution, or record a failed, partial, successful, or blocked run.

Use Human Acceptance GitHub Submission mode only when all of these are true:

- The task has already been executed.
- The user clearly states that human review passed, using wording such as `当前任务执行没有问题`, `审阅通过`, `验收通过`, `可以提交`, or equivalent.
- The user explicitly asks to submit to GitHub, using wording such as `提交 GitHub`, `提交到 GitHub`, `push 到 GitHub`, or equivalent.

If the user only says the task looks good but does not ask to submit to GitHub, record acceptance in Notion only when requested and do not run Git commands. If the user asks to submit GitHub but does not clearly state human acceptance, ask for confirmation before Git operations.

### Execution order

Always perform the reporting sequence in this order:

1. Locate and fetch the registered Task Card.
2. Fetch the Task Board database or data source schema.
3. Collect execution evidence from the current run.
4. Create the Execution Report page.
5. Update the Task Board record with report metadata and result fields.
6. Update the local registry only after the Task Board update succeeds.
7. Fetch the Task Card and Execution Report again to verify the final record.

If any Notion write step fails, stop at that step and do not update later records that would imply success.

## Human Acceptance GitHub Submission Mode

This mode is for the second call after human review, for example:

```text
当前任务执行没有问题，提交 GitHub。
```

In this mode, the skill may create a Git commit and push it to GitHub, then update Notion with the resulting Git evidence.

### Submission order

Always perform the submission sequence in this order:

1. Locate and fetch the registered Task Card.
2. Confirm the user explicitly provided human acceptance and GitHub submission intent.
3. Inspect the local Git state.
4. Identify the exact task-related files to submit.
5. Stop and ask the user if unrelated, ambiguous, or pre-existing changes are present.
6. Stage only the task-related files.
7. Create one commit for the task.
8. Push the current branch to its tracked GitHub remote.
9. Update the Task Board Git fields and acceptance status.
10. Update the local registry only after the Task Board update succeeds.
11. Fetch the Task Card again to verify the final record.

Do not create a new branch unless the user explicitly asks. Do not create a pull request unless the user explicitly asks. Do not run destructive Git commands such as reset, clean, checkout discard, rebase, force push, or amend unless the user explicitly asks and the command is necessary.

### Git preflight

Run read-only Git checks first:

- `git status --short --branch`
- `git diff --name-status`
- `git diff --cached --name-status`
- `git log --oneline --decorate -5`

Determine:

- current branch
- upstream branch
- changed files
- staged files
- whether the branch is ahead, behind, or diverged
- whether the changed files match the Task Card scope and execution evidence

Confirm the Git remote matches the resolver's `githubUrl` or `githubRepository` before committing or pushing. If the current repository or remote does not match the resolved target, stop and ask the user to confirm the intended repository.

If there are no local changes to commit, do not create an empty commit unless the user explicitly asks. Instead, update Notion with the existing commit or state that there was nothing new to submit.

If there are staged changes before this mode starts, treat them as user-owned unless they clearly belong to the current task. Ask before unstaging, replacing, or committing them.

### File selection

Stage only files that are clearly part of the accepted task. Use task evidence, changed file paths, and the current conversation to decide. If a file is ambiguous, ask the user before staging it.

The registry file `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` may be updated after the Task Board update succeeds, but should not be mixed into the task implementation commit unless it is part of the accepted task's local changes. Prefer a separate documentation/status commit only when the user explicitly wants registry changes committed.

### Commit message

Use one commit message in this format:

```text
<Task Number>: <Task Name>
```

If the Task Number is unknown, stop and locate the registered task before committing.

### Push behavior

Push the current branch to its configured upstream. If the branch has no upstream, ask before setting one. If the remote is not GitHub, stop and report the remote URL instead of pushing.

If push fails, do not update Notion as submitted. Report the failure and leave the Task Board status unchanged unless the user asks to record the failure.

### Notion update after successful push

After a successful commit and push, update only properties that exist in the current schema:

- `Status = Done`, when the status option exists and human acceptance was explicit.
- `Result = Success`
- `FeedBack`: concise acceptance and submission summary.
- `Git Branch`: current branch.
- `Git Commit`: new commit hash.
- `Pull Request`: only when a PR was explicitly created or already exists and is known.

If the Task Board does not have `Done`, keep `Status = Review / Test` and write the acceptance/submission result to `FeedBack`.

After the Task Board update succeeds, update the matching line in `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` to the same Status written to the Task Board.

### Submission completion response

Return:

- task number and title
- human acceptance result
- branch
- commit hash
- push target
- Task Board status
- unresolved or follow-up items

Do not continue with implementation work.

## Normal Reporting Mode

### 1. Locate the registered task

1. Ask for or extract the Task Number, Task Card link, or exact task title.
2. Read `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` to confirm the Task Number, Task Name, and current local Status when possible.
3. Search Notion with workspace search and fetch the matching Task Card.
4. Fetch the Task Board database to obtain its current schema and exact property names.
5. If multiple tasks match, ask the user to select one.
6. If no registered task exists, stop and recommend using `notion-task-register` first.

Do not use database query tools to locate the task. Use the registry, exact Task Number searches, exact title searches, and fetch.

### 2. Collect execution evidence

Use the current conversation and available artifacts to identify:

- execution summary
- Task Card used as the basis
- actual completed work
- modified files or Notion artifacts
- database or configuration changes
- tests and verification actually performed
- deviations from the Task Card
- unfinished items
- blockers and risks
- Git branch, commit, remote branch, and pull request when available
- final result: Success, Partial, Failed, or Blocked

Ask for missing information only when it affects report accuracy. Unknown values must be written as unknown or left empty, not inferred.

### 3. Create the Execution Report

Create a Notion page under the Task Card when supported. Otherwise create it under the Task Board's project-management parent page. Use this structure:

```markdown
## 执行摘要

## 执行依据

- Task Number:
- Task Card:
- Execution ID:
- Git Branch:

## 实际完成内容

## 修改文件或文档

## 数据库或配置变化

## 验证结果

## 与 Task Card 的偏差

## 未完成事项

## 风险与后续建议

## Git 信息

- Commit:
- Remote Branch:
- Pull Request:

## 最终结果
```

Use an execution ID only when useful for distinguishing multiple runs. A recommended format is `EXEC-YYYY-MM-DD-NNN`.

Result-specific guidance:

- `Success`: state the completed scope, verification evidence, and any remaining human review needs.
- `Partial`: separate completed items from unfinished items, and explain why the task should not be treated as fully complete.
- `Failed`: state what was attempted, where it failed, and whether any local or Notion changes were left behind.
- `Blocked`: state the blocking condition, the exact user or external action needed, and why execution could not continue.

### 4. Update the Task Board record

After the report is created, update only properties that exist in the current schema:

- `Status = Review / Test`
- `Result = Success | Partial | Failed | Blocked`
- `FeedBack`: concise outcome summary
- `Execution ID`: when assigned
- `Git Branch`: when known
- `Git Commit`: when known
- `Pull Request`: when known
- `Execution Report`: URL of the created Notion report

Do not change `Approval` unless the user explicitly requests it. Do not set `Status = Done`.

If the final result is `Blocked`, set `Status = Blocked` instead of `Review / Test` when that status option exists.

### 5. Update the local registry

After the Task Board update succeeds, update the matching line in `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt`.

Registry update rules:

- Match by exact Task Number.
- Preserve Task Number and Task Name unless the Notion Task Name was explicitly changed as part of the report.
- Set Status to the same status written to the Task Board, usually `Review / Test` or `Blocked`.
- Do not update the registry if the Notion Task Board update failed.
- If the Task Number is missing from the registry, append nothing automatically; report the exact line that the user should add or ask whether to repair the registry.

### 6. Verify the record

Fetch the Task Card and Execution Report after writing. Confirm that:

- the report exists in Notion
- the report link is recorded when the field exists
- result and status match the actual execution outcome
- the local registry status matches the Task Board status when the registry row exists
- unsupported or unknown claims were not added

## Completion response

Return:

- task number and title
- final result
- Task Board status
- Execution Report link
- unresolved or follow-up items

Do not continue with implementation work.
