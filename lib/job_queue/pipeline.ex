defmodule JobQueue.Pipeline do
  @moduledoc """
  Bounded-concurrency fan-out built on the `Task.Supervisor` from the
  application tree (`JobQueue.TaskSupervisor`).

  `map_async/3` is your own `Task.Supervisor.async_stream_nolink/4` wrapper:
  run `fun` over every element, at most `:max_concurrency` at a time, each
  with its own `:timeout`, and give back one tagged result per element,
  in the original order:

      map_async([1, 2, 3], &(&1 * &1))
      #=> [{:ok, 1}, {:ok, 4}, {:ok, 9}]

      map_async([10, 5_000], &sleep_ms/1, timeout: 100)
      #=> [{:ok, 10}, {:error, :timeout}]

  Options: `:max_concurrency` (default `System.schedulers_online/0`),
  `:timeout` in ms (default 5000). A task that exceeds its timeout is
  killed and reported as `{:error, :timeout}`; a task that crashes is
  `{:error, reason}`. One bad element must never take down the caller —
  that is why the tasks are NOT linked.
  """

  @spec map_async(Enumerable.t(), (term() -> term()), keyword()) ::
          [{:ok, term()} | {:error, term()}]
  def map_async(_enum, _fun, _opts \\ []) do
    raise "NotImplementedError: implement map_async/3 with Task.Supervisor.async_stream_nolink/4"
  end
end
