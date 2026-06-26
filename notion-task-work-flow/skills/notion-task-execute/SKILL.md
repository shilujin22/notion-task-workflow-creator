---
name: notion-task-execute
description: Project-local task execution skill. Resolve the current project context from environment variables, skills/project-task-context.json, and the current Git remote, then execute an already registered Notion Task Card only when it belongs to the resolved project and repository. Use when the user asks an agent to execute a project task by Task Number, Notion Task Card link, or exact Task Name. Prefer this local skill over global task skills when working in a repository that contains this skill. After execution, ask whether to use notion-task-report to summarize and update the task.
---

# Notion Task Execute

Execute work from a Notion Task Card. Treat the Task Card as the execution contract.

## Project Routing

Prefer the project-local copy of this skill over any global skill with the same or similar name.

Before execution, resolve the current project context by running:

```powershell
skills/notion-task-work-flow/skills/notion-task-register/scripts/resolve-project-context.ps1
```

The resolver reads environment variables first, then the repository root `.env` file, then `skills/project-task-context.json`, then the current Git repository root and `origin` remote. If the config file does not exist, it creates it on first run.

Use the resolved values as the active repository, GitHub, Notion, domain, and registry targets.

Before execution, confirm that the fetched Task Card belongs to the resolved project domain and that the implementation belongs in the resolved repository root.

If the Task Card describes external-project ownership, do not implement that responsibility inside the resolved repository. Ask for the correct repository or create/execute only a coordination/API-consumption task when the Task Card explicitly says so.

When locating Notion, search for the exact Task Number or Task Name and verify that the result belongs to the resolved `notionTaskBoard`. If multiple tasks match, ask the user to choose.

## Boundaries

- Execute the task described by the Task Card only after a preflight review.
- Do not create new tasks or generate new Task Numbers.
- Do not revise Task Card scope unless the user explicitly asks.
- Do not mark the task `Done`.
- Do not create an Execution Report automatically; ask whether to use `notion-task-report` after execution.
- Respect repository and system instructions for code edits, tests, Git, and approvals.

## Related Skills

- Use `notion-task-work-flow` for user-facing orchestration.
- Use nested `notion-task-register` before this skill when no Task Card exists.
- Ask whether to use nested `notion-task-report` after this skill finishes execution, unless `notion-task-work-flow` has selected Auto Closed-Loop Mode.

## Notion MCP Tool Policy

The current workspace does not have Notion AI access. Avoid MCP tools that require Notion AI or higher-tier plans.

Never use:

- `notion-query-data-sources`
- `notion-query-database-view`
- `_notion_query_data_sources`, `query_data_sources`, or similar aliases

Use:

- `notion-search` / `search` with `content_search_mode: "workspace_search"` only.
- `notion-fetch` / `fetch` to read Task Cards and Task Board schema.

Do not use AI search, connected-source search, cross-data-source queries, SQL mode, or database-view query mode.

## Workflow

### 1. Locate the Task Card

Accept any of:

- Task Number, such as `2026-06-T7`
- Notion Task Card URL
- exact Task Name

If only a Task Number or title is provided:

1. Read `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` when useful to map Task Number to Task Name or current local Status.
2. Search Notion with workspace search using the exact Task Number or exact Task Name.
3. Fetch the matching Task Card.
4. Confirm the fetched page belongs to the Task Board data source when the ancestor path is available.
5. If multiple plausible pages match, ask the user to choose.

If the Task Card cannot be found, stop and ask the user for a link or registration step.

### 2. Extract the Execution Contract

From the Task Card, identify:

- Task Number
- Task Name
- Status and Approval
- objective
- current state
- included scope
- excluded scope
- functional requirements
- technical constraints
- acceptance criteria
- verification method
- risks and questions
- related tasks or decisions

Do not rely on the Task Card title alone.

### 3. Preflight Review

`Status` and `Approval` extracted in the previous step are **informational references only**. They are not execution gates. In Collaborative Mode the user provides direction; in Auto Closed-Loop Mode the task was just registered and is inherently ready. Do not block execution based on Status or Approval value alone.

Before editing files or running implementation commands, review the task and report a concise execution judgment.

Check for:

- missing or ambiguous requirements
- contradictions inside the Task Card
- impossible or unsafe instructions
- required credentials, network access, approvals, or unavailable tools
- likely files or systems affected
- verification commands likely to be needed
- scope that overlaps another task or exceeds the Task Card

If there are material questions, blockers, or contradictions:

1. Stop before implementation.
2. Ask the user for the minimum necessary clarification.
3. Resume only after the answer makes the task executable.

If there are no material issues:

1. State that the task is executable.
2. Briefly state the intended execution approach.
3. Proceed without asking for extra approval.

### 4. Execute the Task

Execute only the approved Task Card scope.

During execution:

- Follow existing project patterns.
- Keep edits scoped to the task.
- Preserve unrelated user changes.
- Run relevant verification based on the Task Card and codebase.
- If implementation reveals new blockers, pause and ask the user rather than inventing scope.

### 5. Completion Summary

After execution, summarize:

- Task Number and Task Name
- what changed
- verification performed
- deviations from the Task Card
- unresolved items or risks
- files changed, when applicable

Do not update Task Board status yourself unless the user explicitly asks. Do not mark `Done`.

### 6. Offer Reporting

End by asking whether to use `notion-task-report` to create an Execution Report and update the Task Board.

Use this wording shape:

```text
是否要我接着使用 `notion-task-report` 为该任务生成 Execution Report，并把 Task Board 状态更新到 Review / Test？
```

If the user says yes, use `notion-task-report` and pass the execution evidence from this run.
