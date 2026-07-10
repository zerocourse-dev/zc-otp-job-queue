defmodule JobQueue.CacheTest do
  use ExUnit.Case, async: false

  alias JobQueue.Cache

  setup do
    start_supervised!({JobQueue.Supervisor, []})
    :ok
  end

  test "get on a missing key returns :error" do
    assert Cache.get(:missing) == :error
  end

  test "put then get round-trips" do
    assert Cache.put(:answer, 42) == :ok
    assert Cache.get(:answer) == {:ok, 42}
  end

  test "put overwrites an existing value" do
    Cache.put(:key, :old)
    Cache.put(:key, :new)
    assert Cache.get(:key) == {:ok, :new}
  end

  test "caches nil and false honestly" do
    Cache.put(:nothing, nil)
    Cache.put(:nope, false)
    assert Cache.get(:nothing) == {:ok, nil}
    assert Cache.get(:nope) == {:ok, false}
  end

  test "fetch computes and caches on a miss" do
    assert Cache.fetch(:computed, fn -> :expensive_result end) == :expensive_result
    assert Cache.get(:computed) == {:ok, :expensive_result}
  end

  test "fetch does not recompute on a hit" do
    test_pid = self()

    Cache.fetch(:once, fn ->
      send(test_pid, :computed)
      :value
    end)

    assert Cache.fetch(:once, fn ->
             send(test_pid, :computed)
             :other_value
           end) == :value

    assert_received :computed
    refute_received :computed
  end

  test "values are readable from any process" do
    Cache.put(:shared, :everyone_sees_this)

    task = Task.async(fn -> Cache.get(:shared) end)
    assert Task.await(task) == {:ok, :everyone_sees_this}
  end

  test "reads do not go through the GenServer" do
    Cache.put(:hot, :path)

    # Suspend the server; a direct ETS read must still succeed instantly.
    server = Process.whereis(JobQueue.Cache)
    :sys.suspend(server)

    try do
      task = Task.async(fn -> Cache.get(:hot) end)
      assert Task.await(task, 500) == {:ok, :path}
    after
      :sys.resume(server)
    end
  end
end
