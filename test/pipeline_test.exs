defmodule JobQueue.PipelineTest do
  use ExUnit.Case, async: false

  alias JobQueue.Pipeline

  setup do
    start_supervised!({JobQueue.Supervisor, []})
    :ok
  end

  test "maps every element and tags successes" do
    assert Pipeline.map_async([1, 2, 3], &(&1 * &1)) == [{:ok, 1}, {:ok, 4}, {:ok, 9}]
  end

  test "preserves input order even when later elements finish first" do
    results =
      Pipeline.map_async([50, 0], fn ms ->
        Process.sleep(ms)
        ms
      end)

    assert results == [{:ok, 50}, {:ok, 0}]
  end

  test "an empty enumerable maps to an empty list" do
    assert Pipeline.map_async([], &(&1 * 2)) == []
  end

  test "runs elements concurrently up to max_concurrency" do
    test_pid = self()

    task =
      Task.async(fn ->
        Pipeline.map_async(
          [1, 2, 3],
          fn i ->
            send(test_pid, {:started, i, self()})

            receive do
              :go -> i
            end
          end,
          max_concurrency: 3,
          timeout: 5_000
        )
      end)

    # All three must be in flight at once.
    pids =
      for _ <- 1..3 do
        assert_receive {:started, _i, pid}, 1_000
        pid
      end

    Enum.each(pids, &send(&1, :go))
    assert Task.await(task) == [{:ok, 1}, {:ok, 2}, {:ok, 3}]
  end

  test "never exceeds max_concurrency" do
    test_pid = self()

    task =
      Task.async(fn ->
        Pipeline.map_async(
          [:a, :b],
          fn tag ->
            send(test_pid, {:started, tag, self()})

            receive do
              :go -> tag
            end
          end,
          max_concurrency: 1,
          timeout: 5_000
        )
      end)

    assert_receive {:started, :a, first_pid}, 1_000
    # With max_concurrency: 1 the second element must NOT start yet.
    refute_receive {:started, :b, _}, 100

    send(first_pid, :go)
    assert_receive {:started, :b, second_pid}, 1_000
    send(second_pid, :go)

    assert Task.await(task) == [{:ok, :a}, {:ok, :b}]
  end

  test "a slow element times out as {:error, :timeout} without hurting the others" do
    results =
      Pipeline.map_async(
        [10, :forever, 20],
        fn
          :forever -> Process.sleep(:infinity)
          ms -> ms
        end,
        timeout: 200
      )

    assert results == [{:ok, 10}, {:error, :timeout}, {:ok, 20}]
  end

  test "a crashing element is tagged {:error, reason}, not raised" do
    results =
      Pipeline.map_async([1, :bad, 3], fn
        :bad -> raise "element exploded"
        n -> n
      end)

    assert [{:ok, 1}, {:error, _reason}, {:ok, 3}] = results
  end

  test "the caller survives crashing elements (tasks are not linked)" do
    Pipeline.map_async([:boom], fn _ -> raise "not linked" end)
    assert Process.alive?(self())
  end
end
