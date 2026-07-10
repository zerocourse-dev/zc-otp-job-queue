defmodule JobQueue.TestHelpers do
  @moduledoc """
  Shared test helpers. Provided — do not edit.
  """

  import ExUnit.Assertions

  @doc """
  Polls `fun` (which returns a boolean or a value to assert on) until it
  returns a truthy value or the timeout expires. Deterministic-ish waiting
  without sprinkling Process.sleep guesses through the tests.
  """
  def eventually(fun, timeout \\ 2_000, interval \\ 20) do
    deadline = System.monotonic_time(:millisecond) + timeout
    poll(fun, deadline, interval)
  end

  defp poll(fun, deadline, interval) do
    result =
      try do
        fun.()
      rescue
        _ -> false
      catch
        :exit, _ -> false
      end

    cond do
      result ->
        result

      System.monotonic_time(:millisecond) >= deadline ->
        # One final, non-rescued call so the real failure surfaces.
        assert fun.(), "condition not met within timeout"

      true ->
        Process.sleep(interval)
        poll(fun, deadline, interval)
    end
  end

  @doc """
  A job that announces its own pid to `test_pid` and then blocks until it
  receives `:go`. Lets tests observe a job mid-flight deterministically.
  """
  def blocking_job(test_pid, tag \\ :started) do
    fn ->
      send(test_pid, {tag, self()})

      receive do
        :go -> :finished
      end
    end
  end
end
