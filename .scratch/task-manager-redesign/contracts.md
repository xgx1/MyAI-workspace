# dsh-task-manager v0.8.0 Frozen Wire & Module Contracts

Single source of truth for Rust Core (`rust/src/`), TS Host Boundary (`src/`), and React Client (`src/client/`).
Every JSON field uses `camelCase`.

## 1. Domain Models (JSON)

- `Status`: `'queued' | 'running' | 'waiting' | 'done' | 'failed'`
- `RunMode`: `'cwd' | 'worktree'`
- `ToolRole`: `'global' | 'project' | 'exec' | 'general'`

```ts
interface TaskQuestion {
  id: string; text: string; recommendation?: string; at: number;
  answer?: { text: string; at: number };
}
interface TaskReport { text: string; at: number; evidence?: string[]; }
interface TaskRecord {
  id: string; title: string; content: string; status: Status;
  project: string; directory: string; runMode: RunMode;
  worktreeBranch?: string; worktreePath?: string;
  globalSessionId?: string; projectSessionId?: string; execSessionId?: string;
  source?: string; needsReview: boolean; acknowledged: boolean;
  autoRetries: number;
  questions: TaskQuestion[]; report?: TaskReport;
  createdAt: number; updatedAt: number;
}
interface ManagerEntry { sessionId: string; cwd: string; preset: string; createdAt: number; updatedAt: number; }
interface ConsoleState { global?: ManagerEntry; projects: Record<string, ManagerEntry>; }
interface ProjectSummary { project: string; total: number; running: number; waiting: number; unreadDone: number; }
interface StateSnapshot { tasks: TaskRecord[]; projects: ProjectSummary[]; console: ConsoleState; }
interface WorkspaceBrief { title: string; path: string; }
interface ContextInfo { defaultDirectory: string; workspaces: WorkspaceBrief[]; }
interface SidebarDoneState { shown: string[]; unread: string[]; }
```

## 2. Preset IDs (aligned with `cordis.patch.toml`)

- `GLOBAL_MANAGER_PRESET = 'task-console-global'` (`role = 'global'`)
- `PROJECT_MANAGER_PRESET = 'task-console-project'` (`role = 'project'`)
- `EXEC_PRESET = 'task-exec'` (`role = 'exec'`)
- General user preset `'all'` mounts `dsh-task-manager/tools` with `role = 'general'`.

## 3. 6 LLM Tools (`tool.specs` / `tool.call`)

`tool.specs` params: `{ role?: 'global' | 'project' | 'exec' | 'general' }` -> returns `ToolSpec[]` filtered for that role.
`tool.call` params: `{ name: string, args: object, callerSessionId?: string, role?: string }` -> returns `{ data: { text: string, ... } }`.

| Tool | Roles allowed | Key Args |
|---|---|---|
| `task_dispatch` | `global`, `general` | `{ project, text, title?, source?, runMode?, needsReview? }` |
| `task_create` | `project`, `general` | `{ project, text, title?, runMode?, needsReview? }` |
| `task_start` | `project`, `general` | `{ taskId, runMode? }` |
| `task_question` | `project`, `exec`, `global`, `general` | `{ taskId, text, recommendation? }` |
| `task_report` | `exec`, `project`, `general` | `{ taskId, status: 'done' | 'failed', text, evidence? }` |
| `task_list` | `global`, `project`, `exec`, `general` | `{ project?, status?, taskId? }` |

## 4. 10 HTTP Routes (base `/plugins/dsh-task-manager`)

All responses include `Cache-Control: no-store`. Unsupported methods return `405` with `Allow`. Body > 512 KiB returns `413`. Non-JSON explicit `Content-Type` on POST/PUT returns `415`. Bad JSON/fields return `400`.

1. `GET /state` -> `200 StateSnapshot`
2. `GET /context` -> `200 ContextInfo`
3. `POST /dispatch` `{ text, project?, source? }` -> `200 { managerSessionId, delivered }`
4. `POST /tasks` `{ title?, content, project, runMode?, needsReview?, startNow? }` -> `201 TaskRecord`
5. `POST /start` `{ taskId, runMode? }` -> `200 { task: TaskRecord, sessionId, delivered, reused }`
6. `POST /answer` `{ taskId, questionId, text }` -> `200 { task: TaskRecord, delivered: 'live' | 'resumed' | 'none' }`
7. `POST /status` `{ taskId, action: 'acknowledge' | 'done' | 'fail' | 'retry' | 'delete', reason? }` -> `200 { ok: true, task?: TaskRecord, deletedId?: string }` (`delete` on `running` -> `409 TASK_RUNNING`)
8. `GET /sidebar-done` -> `200 SidebarDoneState`; `PUT /sidebar-done` `{ shown, unread }` -> `200 { ok: true }`
9. `POST /trigger` `{ text, project?, source? }` -> `200 { managerSessionId, delivered }`
10. `POST /reconcile` `{ idleMs?, limit? }` -> `200 { scanned, retried, failed, inboxProcessed, inboxFailed }`

## 5. NDJSON-RPC Methods (Node -> Rust)

- `engine.ping` `{}` -> `{ ok: true, version: '0.8.0' }`
- `tool.specs` `{ role? }` -> `ToolSpec[]`
- `tool.call` `{ name, args, callerSessionId?, role? }` -> `{ data: { text, ... } }`
- `http.routes` `{}` -> `{ routes: string[] }` (the 10 full paths)
- `http.handle` `{ method, path, query, body, contentType?, bodyTooLarge? }` -> `{ status, headers, body }`
- `resume.event` `{ sessionId, origin?, eventType, reason? }` -> `{ decision: 'kept' | 'dropped' | 'ignored' }`
- `resume.sweep_select` `{ headers: Array<{ id, origin? }>, archivedIds: string[], liveAgents: Array<{ id, status? }> }` -> `{ resume: string[], drop: string[], live: string[] }`
- `resume.drop` `{ sessionId }` -> `{ ok: true }`
- `resume.classify_error` `{ code?, name?, message? }` -> `{ writerHeld: boolean }`
- `resume.check_goal` `{ phase? }` -> `{ blocks: boolean }`
- `resume.check_live` `{ status? }` -> `{ needsResume: boolean }`

## 6. 8 Host Callbacks (Rust -> Node `host_req`)

1. `createSession` `{ cwd, agentPreset }` -> `{ sessionId }`
2. `deliverMessage` `{ sessionId, text, source: 'task-manager' | 'user' }` -> `{ transport: 'live' | 'resumed' }`
3. `probeSession` `{ sessionId }` -> `{ live: boolean, status?: string, lastActivityMs?: number | null }`
4. `listWorkspaces` `{}` -> `{ workspaces: Array<{ path: string | null, title: string | null }> }`
5. `ensureWorkspaceSeat` `{ path, title?, sessionIds: string[] }` -> `{}`
6. `listStoredSessions` `{}` -> `{ sessions: Array<{ id: string, origin?: string }> }`
7. `listArchivedSessions` `{}` -> `{ ids: string[] }`
8. `getGoalPhase` `{ sessionId }` -> `{ phase?: string }`

## 7. v0.9 Addendum (2026-12-06)

- `Status` adds `'paused'`; `TaskQuestion` adds `blocking?: boolean`; `TaskRecord` adds `goalId?`, `batch?`, `dependsOn?`, `pauseReason?`, `model?`, `escalationIndex`, `modelHistory?`.
- `StateSnapshot` adds `graphs: ProjectGraph[]`, `timeline: Record<string, TimelineSessionSummary>`, `routing: ModelRoutingConfig`, `availableModels: ModelCatalogEntry[]`.
- 7th tool: `task_refactor` (`project`, `general`) — atomic multi-batch graph/task refactoring.
- 11th & 12th HTTP routes: `POST /graph/action`, `GET|PUT /routing` (`http.routes` returns 12 paths; `POST /status` adds `'pause' | 'resume' | 'rework'`).
- 3 extra optional host callbacks: `readTimelineProgress` (`{ sessionIds }` -> `{ summaries }`), `selectModel` (`{ sessionId, provider, model }` -> `{}`), `listModelCatalog` (`{}` -> `{ models }`).
