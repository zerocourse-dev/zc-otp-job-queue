defmodule JobQueue.WorkerPool do
  @moduledoc """
  A plain Supervisor over N identical `JobQueue.Worker` children.

  Two things to get right:

    * Each child needs a UNIQUE id in its child spec (`Supervisor.child_spec/2`
      with an `id:` override) — N children of the same module cannot share
      the default id.
    * Restart limits: the crash-recovery tests kill workers on purpose, so
      be generous (`max_restarts: 100`) — the default 3-in-5-seconds gives
      up during a burst of crashing jobs.
  """
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # TODO: build one child spec per worker (opts[:workers], default 3),
    # each with a unique id, then Supervisor.init(children, ...).
    #
    # Until you do, the pool starts EMPTY — the tree boots, but nothing
    # can run a job.
    Supervisor.init([], strategy: :one_for_one, max_restarts: 100, max_seconds: 5)
  end
end
