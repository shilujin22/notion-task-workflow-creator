---
name: notion-task-register
description: Project-local task registration skill. Resolve the current project context from environment variables, skills/project-task-context.json, and the current Git remote, then register, clarify, create, and revise tasks in the resolved Notion Task Board with a structured Task Card and human approval status. Use when the user wants to turn a discussed project requirement into a Notion task, improve a Task Card before execution, or record approval or rejection. Prefer this local skill over global task skills when working in a repository that contains this skill. Do not use this skill to execute the task, modify project code, run tests, or perform Git operations.
---

# Notion Task Register

Create and maintain the pre-execution task document in Notion. Treat Notion as the source of truth for the Task Board and Task Card. Treat `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` as the source of truth for generating the next Task Number.

## Project Routing

Prefer the project-local copy of this skill over any global skill with the same or similar name.

Before creating or revising a task, resolve the current project context by running:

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

Before creating or revising a task, decide whether the request belongs to the resolved project domain.

If the request belongs to an external project or module, do not create it in the resolved Task Board unless the user explicitly says to track a coordination task there. Ask for the target repository and Notion workspace/location when the destination is unclear.

When locating Notion, search for the resolved `notionTaskBoard` using workspace search and verify that the result belongs to the resolved project domain before writing. If multiple Task Boards match, ask the user which one to use.

## Boundaries

- Generate and update Notion task documentation, plus the local Task Number registry.
- Never execute the task described by the Task Card.
- Do not modify project files except `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt`, which may be updated after successful Notion task creation or status changes.
- Never run tests or perform Git operations as part of this skill.
- Do not create local copies of Task Cards.
- Do not add approval history, approval notes, approval timestamps, or task snapshots.
- If the user says the discussion is not ready for registration, continue clarifying without writing to Notion.

## Notion MCP Tool Policy

The current workspace does not have Notion AI access. Avoid MCP tools that require Notion AI or higher-tier plans.

Never use these tools in this skill:

- `notion-query-data-sources`: requires Enterprise plan with Notion AI and may fail as `MCP error -32602: Tool notion-query-data-sources not found`.
- `notion-query-database-view`: requires Business plan or higher with Notion AI, and is only available when `notion-query-data-sources` is unavailable.

Use these tools instead:

- `notion-search` / `search` with `content_search_mode: "workspace_search"` only.
- `notion-fetch` / `fetch` to read pages, databases, data sources, schemas, templates, and created pages.
- `notion-create-pages` to create Task Board entries.
- `notion-update-page` to revise Task Cards or properties.

Do not use AI search, connected-source search, cross-data-source queries, SQL mode, or database-view query mode. If a future client exposes a tool named `_notion_query_data_sources`, `query_data_sources`, or similar, still treat it as unavailable for this workspace and do not call it.

If a task requires querying many database rows, use the local registry or ask the user to request a manual Notion sync. Do not probe restricted query tools just to see whether they work.

## Workflow

### 1. Locate the Task Board

1. Search Notion for the project's Task Board.
2. Fetch the database before every create or update operation.
3. Use the returned data source ID and exact property names.
4. Do not rely on a locally copied schema.
5. If multiple Task Boards match, ask the user which one to use.

### 2. Clarify the requirement

Extract and confirm:

- task objective
- background and current state
- included scope
- excluded scope
- functional requirements
- technical constraints
- acceptance criteria
- verification method
- risks and unresolved questions
- milestone, module, priority, and type

Ask only questions that materially change scope, acceptance criteria, or execution constraints. Preserve decisions already agreed in the conversation.

### 3. Generate the Task Number

Use `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` before creating a Task Board record.

Registry format:

```text
Task Number | Task Name | Status
2026-06-T1 | Example task | Ready
```

Task Number format:

- Pattern: `YYYY-MM-TN`.
- `YYYY-MM` is the year and month.
- `-` is the segment separator.
- The final segment starts with `T`.
- `N` is an integer from `1` to `9999`.
- Within the same `YYYY-MM` prefix, increment `N` by 1 from the maximum existing registry entry.
- Compare `N` numerically, not lexically.

Rules:

1. Read `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt`.
2. Find all entries matching the current month prefix, such as `2026-06-T`.
3. Parse the integer after `T`.
4. Generate the next number by adding 1 to the maximum integer.
5. If the next integer would exceed `9999`, stop and report that the monthly range is exhausted.
6. Do not query Notion to find the maximum Task Number during normal registration.
7. Use Notion MCP search/fetch only when the user explicitly asks to sync or verify against Notion.

### 4. Create the Task Board record

Create one database page with the available matching properties. Use these defaults unless the user specifies otherwise:

- `Status`: `Ready` when the requirement is ready for review; otherwise `Backlog`.
- `Approval`: `Pending`.
- `Result`: `Pending`, when this property exists.
- `Priority`: infer conservatively and state the inference.
- `Milestone`, `Module`, and `Type`: use the user's project context; ask if materially ambiguous.

Use the generated Task Number from the local registry. Do not infer the next task number from Task Board display order, search result order, or Notion search results.

After the Notion page is created successfully, append one line to `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt`:

```text
<Task Number> | <Task Name> | <Status>
```

If Notion page creation fails, do not update the registry. If registry update fails after Notion page creation, report the Notion page link and the exact registry line that still needs to be added.

### 5. Generate the Task Card

Write this structure into the database page:

```markdown
## 任务目标

## 背景

## 当前状态

## 执行范围

### 包含

### 不包含

## 功能需求

## 技术约束

## 完成标准

## 验证方式

## 风险与注意事项

## 需要人工确认的问题

## 关联信息

- Related Task:
- Related Decision:
- Related Dev Log:
- Related Git Branch:
```

Write concrete, testable statements. Do not invent implementation details the user has not approved. Make exclusions explicit when they prevent scope expansion.

### 6. Revise after review

When the user requests corrections:

1. Fetch the current Task Card.
2. Update only the affected content and properties.
3. Set `Approval` to `Pending` while direction is still under review.
4. If Task Name or Status changes, update the matching row in `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt`.
5. Summarize what changed.

### 7. Record approval

Only change the approval state after an explicit user response.

- Approved: set `Approval = Approved` and `Status = Ready`.
- Rejected: set `Approval = Rejected` and leave the task unexecutable.
- Ambiguous response: do not infer approval.

Approval is only a correction checkpoint. Record the current state only.

If approval changes the task status, update the matching row in `skills/notion-task-work-flow/skills/notion-task-register/Task Number Registry.txt` after the Notion update succeeds.

## Completion response

Return:

- task number and title
- current status and approval
- Notion page link
- unresolved questions, if any

Do not proceed to task execution.
