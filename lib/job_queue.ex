defmodule JobQueue do
  @moduledoc """
  A job processing system built on OTP — your Sidekiq, minus Redis, minus
  the gem, built from supervisors, GenServers, ETS, and tasks.

  Public API (this module) — all three functions talk to
  `JobQueue.Registry`, which owns all job state:

    * `submit/2` — hand a job to the queue, get `{:ok, job_id}` back
    * `status/1` — `:queued | :running | {:done, result} | {:failed, reason} | :not_found`
    * `stats/0`  — counts by status plus the worker count

  A job is either a zero-arity function or an `{module, function, args}`
  tuple. Workers run jobs WITHOUT rescuing — if a job raises, the worker
  process crashes, the supervisor replaces it, and the Registry (which
  monitors every worker) marks the job `{:failed, reason}`. That is
  let-it-crash: no defensive try/rescue in the worker, recovery is the
  supervisor's job, bookkeeping is the monitor's job.

  Suggested implementation order:

    1. `JobQueue.Registry` — submit/status/stats with jobs held in state
       (nothing runs yet; everything stays `:queued`)
    2. `JobQueue.WorkerPool` + `JobQueue.Worker` — dispatch, `:running`,
       `{:done, result}`
    3. Crash handling — monitors, `{:failed, reason}`, worker replacement
    4. `JobQueue.Cache` — ETS reads from any process, writes through the server
    5. `JobQueue.Pipeline` — Task.Supervisor fan-out
  """

  @type job :: (-> term()) | {module(), atom(), [term()]}
  @type job_id :: pos_integer()
  @type status ::
          :queued
          | :running
          | {:done, term()}
          | {:failed, term()}
          | :not_found

  @doc """
  Submit a job for asynchronous execution.

      {:ok, id} = JobQueue.submit(fn -> 1 + 1 end)
      {:ok, id} = JobQueue.submit({Enum, :sum, [[1, 2, 3]]})

  Returns `{:ok, job_id}`. The job starts `:queued`; a free worker picks
  it up immediately if one is idle.
  """
  @spec submit(job(), keyword()) :: {:ok, job_id()}
  def submit(_job, _opts \\ []) do
    raise "NotImplementedError: implement submit/2"
  end

  @doc """
  The current status of a job.

      JobQueue.status(id)
      #=> :queued | :running | {:done, result} | {:failed, reason} | :not_found
  """
  @spec status(job_id()) :: status()
  def status(_job_id) do
    raise "NotImplementedError: implement status/1"
  end

  @doc """
  Aggregate counts: `%{queued: n, running: n, done: n, failed: n, workers: n}`.
  """
  @spec stats() :: map()
  def stats do
    raise "NotImplementedError: implement stats/0"
  end
end
