defmodule JobQueue.Application do
  @moduledoc """
  Boots the supervision tree. Provided — you do not need to change this file,
  but you should read it: the tree it starts is the whole architecture.

      JobQueue.Supervisor (one_for_one)
      ├── JobQueue.Registry        job state — the source of truth
      ├── JobQueue.Cache           ETS-backed result cache
      ├── Task.Supervisor          runs JobQueue.Pipeline tasks
      └── JobQueue.WorkerPool (Supervisor, one_for_one)
          ├── JobQueue.Worker (worker 1)
          ├── JobQueue.Worker (worker 2)
          └── JobQueue.Worker (worker 3)

  Start order matters: workers check in with the Registry when they boot,
  so the Registry must already be running.
  """
  use Application

  @impl true
  def start(_type, _args) do
    JobQueue.Supervisor.start_link([])
  end
end

defmodule JobQueue.Supervisor do
  @moduledoc """
  The top-level supervisor. Provided.

  Accepts `workers: n` to size the pool (default 3) — the tests use this.
  """
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    children = [
      JobQueue.Registry,
      JobQueue.Cache,
      {Task.Supervisor, name: JobQueue.TaskSupervisor},
      {JobQueue.WorkerPool, workers: Keyword.get(opts, :workers, 3)}
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 50, max_seconds: 5)
  end
end
