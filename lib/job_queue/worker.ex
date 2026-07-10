defmodule JobQueue.Worker do
  @moduledoc """
  A worker executes one job at a time. It is deliberately dumb: it checks
  in with the Registry, waits to be handed a job, runs it, reports the
  result, and checks in again.

  The one rule: **no rescue**. If the job raises, the worker crashes.
  The WorkerPool supervisor replaces it; the Registry's monitor marks the
  job failed. Resilience lives in the tree, not in a try block.
  """
  use GenServer, restart: :permanent

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, :ok)
  end

  @doc "The Registry hands a job to a specific worker with this."
  def run(worker_pid, job_id, job), do: GenServer.cast(worker_pid, {:run, job_id, job})

  @impl true
  def init(:ok) do
    # Check in as soon as we exist — this is also how a REPLACEMENT worker
    # announces itself after a crash.
    JobQueue.Registry.worker_ready(self())
    {:ok, nil}
  end

  @impl true
  def handle_cast({:run, _job_id, _job}, _state) do
    raise "NotImplementedError: implement handle_cast({:run, job_id, job}, ...) — execute the job (fun or {m, f, a}), report via Registry.job_finished/3"
  end
end
