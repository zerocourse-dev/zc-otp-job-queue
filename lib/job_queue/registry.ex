defmodule JobQueue.Registry do
  @moduledoc """
  The source of truth for job state, and the dispatcher.

  One GenServer owns: the job table (id → status/result), the queue of
  waiting jobs, which workers are idle, and which worker is running which
  job. Workers check in with `worker_ready/1` when they boot (and after
  every job); the Registry monitors each worker so a crash arrives as a
  `:DOWN` message — that is how a crashed job gets marked failed without
  the worker cooperating.

  You implement every callback. The state struct is given so the tests,
  the docs, and your code agree on vocabulary.
  """
  use GenServer

  defstruct jobs: %{},
            queue: :queue.new(),
            idle: [],
            busy: %{},
            monitors: %{},
            counter: 0

  ## Client API (used by JobQueue and by workers)

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, :ok, name: __MODULE__)
  end

  @doc "Called by JobQueue.submit/2."
  def submit(job), do: GenServer.call(__MODULE__, {:submit, job})

  @doc "Called by JobQueue.status/1."
  def status(job_id), do: GenServer.call(__MODULE__, {:status, job_id})

  @doc "Called by JobQueue.stats/0."
  def stats, do: GenServer.call(__MODULE__, :stats)

  @doc "Workers check in when idle (on boot and after finishing a job)."
  def worker_ready(worker_pid), do: GenServer.cast(__MODULE__, {:worker_ready, worker_pid})

  @doc "Workers report a completed job."
  def job_finished(job_id, result, worker_pid),
    do: GenServer.cast(__MODULE__, {:job_finished, job_id, result, worker_pid})

  ## Server callbacks

  @impl true
  def init(:ok) do
    {:ok, %__MODULE__{}}
  end

  @impl true
  def handle_call({:submit, _job}, _from, _state) do
    raise "NotImplementedError: implement handle_call({:submit, job}, ...) — store the job, dispatch if a worker is idle"
  end

  def handle_call({:status, _job_id}, _from, _state) do
    raise "NotImplementedError: implement handle_call({:status, job_id}, ...)"
  end

  def handle_call(:stats, _from, _state) do
    raise "NotImplementedError: implement handle_call(:stats, ...)"
  end

  @impl true
  def handle_cast({:worker_ready, _worker_pid}, _state) do
    raise "NotImplementedError: implement handle_cast({:worker_ready, pid}, ...) — monitor new workers, mark idle, dispatch queued work"
  end

  def handle_cast({:job_finished, _job_id, _result, _worker_pid}, _state) do
    raise "NotImplementedError: implement handle_cast({:job_finished, ...}, ...) — record {:done, result}, free the worker, dispatch"
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _worker_pid, _reason}, _state) do
    raise "NotImplementedError: implement handle_info({:DOWN, ...}, ...) — a worker died; fail its job, forget the worker"
  end
end
