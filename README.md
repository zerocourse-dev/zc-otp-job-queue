# OTP Job Queue

**ZeroCourse — Elixir & Phoenix, Course 3: OTP — The Superpower**

Build a job processing system from OTP primitives: a supervision tree,
GenServer workers, an ETS cache, and Task-based fan-out. No Redis, no
gems — this is Sidekiq's skeleton, and you are building it from the
bones out.

```
JobQueue.Supervisor (one_for_one)
├── JobQueue.Registry        job state — the source of truth
├── JobQueue.Cache           ETS-backed result cache
├── Task.Supervisor          runs JobQueue.Pipeline tasks
└── JobQueue.WorkerPool (Supervisor, one_for_one)
    ├── JobQueue.Worker
    ├── JobQueue.Worker
    └── JobQueue.Worker
```

The tree above already boots (that part is provided). What it *does* is
up to you.

## What you implement

| Module | What it teaches |
|--------|-----------------|
| `JobQueue` | The public API: `submit/2`, `status/1`, `stats/0` |
| `JobQueue.Registry` | One GenServer owning all job state; dispatch; monitors |
| `JobQueue.WorkerPool` | A Supervisor of N identical children with unique ids |
| `JobQueue.Worker` | Run the job, report back, **no rescue** |
| `JobQueue.Cache` | ETS: reads from any process, writes through the server |
| `JobQueue.Pipeline` | `Task.Supervisor.async_stream_nolink/4` with tagged results |

Suggested order: Registry bookkeeping → WorkerPool + Worker (happy path)
→ crash handling (monitors + `:DOWN`) → Cache → Pipeline. The moduledocs
carry the contracts; the tests are the spec.

## The let-it-crash contract

A job that raises must **crash its worker**. No `try/rescue` in the
worker. The WorkerPool supervisor replaces the corpse; the Registry —
which monitors every worker — receives `:DOWN` and marks the job
`{:failed, reason}`. Recovery belongs to the supervisor, bookkeeping to
the monitor, and the worker stays ten lines long. The crash-recovery
tests kill workers on purpose; that is the module working as designed.

## Getting started

```bash
mix deps.get
mix test
```

Every graded test fails at first — stubs raise `NotImplementedError`
until you implement them. Run one area at a time while you work:

```bash
mix test test/cache_test.exs
mix test test/job_queue_test.exs
```

Or poke at it in IEx:

```bash
iex -S mix
iex> JobQueue.submit(fn -> :hello end)
```

## Tips

- The Registry should **monitor** workers (`Process.monitor/1`), not link
  to them — it must outlive their crashes.
- Give each WorkerPool child a unique id: `Supervisor.child_spec({JobQueue.Worker, []}, id: {:worker, i})`.
- Be generous with `max_restarts` in the pool — the tests crash workers in bursts.
- `Cache.get/1` must NOT be a GenServer call. There is a test that
  suspends the server and reads anyway.
- `Pipeline.map_async/3` is `Task.Supervisor.async_stream_nolink/4` plus
  result tagging: `{:ok, val}`, `{:exit, :timeout}` → `{:error, :timeout}`,
  `{:exit, reason}` → `{:error, reason}`. Pass `on_timeout: :kill_task`.
- Jobs run **inside** the worker process — the tests rely on it (that is
  what makes let-it-crash work here).

## How this is graded

Push and CI runs the suite. Mentor review looks at correctness, tree
design (unique child ids, restart strategy, monitor vs link choices),
state hygiene in the Registry, and whether your worker stayed honest —
a `rescue` in the worker defeats the entire module.
