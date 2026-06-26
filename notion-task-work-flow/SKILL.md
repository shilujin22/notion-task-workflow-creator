---
name: notion-task-work-flow
description: Project-local Notion task workflow orchestrator. Use when the user says to register a task, create a task card, execute a task, run a task, report a task, submit an execution report, update the Task Board, or asks for the full task flow. Also use for command-like phrases such as `登记一个任务`, `注册任务`, `执行这个任务`, `报告这个任务`, `走完整流程`, `全流程执行`, `auto task flow`, `task workflow`, `notion-task-register`, `notion-task-execute`, or `notion-task-report`. This skill selects the collaborative or auto closed-loop mode, then delegates to the nested register, execute, and report skills under skills/notion-task-work-flow/skills.
---

# Notion Task Work Flow

Use this skill as the only user-facing entry point for project task work. The nested skills remain single-purpose implementation modules.

## Semantic Interface

Treat these user intents as workflow triggers:

- Register only: `登记任务`, `注册任务`, `创建任务卡`, `记录一个任务`, `把这个需求放到 Notion`, `notion-task-register`.
- Execute only: `执行任务`, `运行这个任务`, `处理这个 Task Number`, `按任务卡实现`, `notion-task-execute`.
- Report only: `报告任务`, `提交执行报告`, `更新 Task Board`, `生成 Execution Report`, `notion-task-report`.
- Full collaborative flow: `登记并执行`, `注册后执行`, `走标准流程`, `我参与中间确认`.
- Full auto closed-loop flow: `全流程执行`, `一条命令完成`, `自动注册执行报告`, `我只负责审核`, `auto task flow`.

When the user explicitly names a nested skill, still enter through this workflow first, then read and apply the named nested skill.

## Skill Layout

Canonical source lives under:

```text
skills/notion-task-work-flow/
  SKILL.md
  skills/notion-task-register/SKILL.md
  skills/notion-task-execute/SKILL.md
  skills/notion-task-report/SKILL.md
```

`.codex/skills` may contain discovery shims only. If a `.codex` shim and this root-level workflow disagree, this root-level workflow is authoritative.

## Mode Decision

Use Collaborative Mode by default when the user wants discussion, review, direction changes, or approval between phases.

Use Auto Closed-Loop Mode when the user clearly asks for one-command completion or says the task is simple enough for the agent to register, execute, and report without intermediate confirmation.

Never submit to GitHub automatically. GitHub submission remains a separate human acceptance action handled by the reporting skill after the user explicitly says review passed and asks to submit.

## Collaborative Mode

Follow this sequence:

1. Read `skills/notion-task-work-flow/skills/notion-task-register/SKILL.md` completely and register or revise the Task Card.
2. Stop after registration unless the user has already asked to continue.
3. Read `skills/notion-task-work-flow/skills/notion-task-execute/SKILL.md` completely and execute the approved registered task.
4. After execution, ask whether to report unless the user has already asked for reporting.
5. Read `skills/notion-task-work-flow/skills/notion-task-report/SKILL.md` completely and create the Execution Report.
6. Leave the Task Board in `Review / Test` or `Blocked` according to the report result. Do not mark `Done` without human acceptance.

## Auto Closed-Loop Mode

Follow this sequence without stopping for intermediate confirmation unless a real blocker appears:

1. Register the Task Card with `notion-task-register`.
2. Execute the registered Task Card with `notion-task-execute`.
3. Report the actual outcome with `notion-task-report`.
4. End with the Task Number, final result, Task Board status, Execution Report link, verification evidence, and remaining risks.

If registration reveals missing scope, execution reveals a blocker, or reporting evidence is insufficient, stop at the failing phase and report the exact missing input. Do not invent approval, credentials, external results, commits, pushes, or test outcomes.

## Nested Skill Boundaries

- `notion-task-register`: create or revise Task Cards and update the local registry after successful Notion writes.
- `notion-task-execute`: implement only the registered Task Card scope and run appropriate verification.
- `notion-task-report`: document the execution result in Notion and update the local registry after successful Task Board updates.

Keep nested skills portable: they must resolve project context from environment variables, root `.env`, `skills/project-task-context.json`, and Git remote rather than hardcoded repository paths.
