defmodule JobQueue.WorkerPoolTest do
  use ExUnit.Case, async: false

  import JobQueue.TestHelpers

  test "starts 3 workers by default" do
    start_supervised!({JobQueue.Supervisor, []})
    assert Supervisor.count_children(JobQueue.WorkerPool).active == 3
  end

  test "every pool child is a JobQueue.Worker" do
    start_supervised!({JobQueue.Supervisor, []})

    modules =
      for {_id, _pid, _type, mods} <- Supervisor.which_children(JobQueue.WorkerPool), do: mods

    assert modules != []
    assert Enum.all?(modules, &(&1 == [JobQueue.Worker]))
  end

  test "pool children have unique ids" do
    start_supervised!({JobQueue.Supervisor, []})

    ids = for {id, _pid, _type, _mods} <- Supervisor.which_children(JobQueue.WorkerPool), do: id
    assert ids != [], "the pool has no workers"
    assert length(ids) == length(Enum.uniq(ids))
  end

  test "pool size is configurable via workers:" do
    start_supervised!({JobQueue.Supervisor, [workers: 5]})
    assert Supervisor.count_children(JobQueue.WorkerPool).active == 5

    # And 5 blocking jobs can all run at once.
    for _ <- 1..5, do: JobQueue.submit(blocking_job(self()))
    pids = for _ <- 1..5, do: (receive do: ({:started, pid} -> pid))
    assert length(Enum.uniq(pids)) == 5
    Enum.each(pids, &send(&1, :go))
  end

  test "a killed worker is replaced by the supervisor" do
    start_supervised!({JobQueue.Supervisor, []})

    [victim | _] =
      for {_id, pid, _type, _mods} <- Supervisor.which_children(JobQueue.WorkerPool), do: pid

    Process.exit(victim, :kill)

    eventually(fn -> Supervisor.count_children(JobQueue.WorkerPool).active == 3 end)

    survivors =
      for {_id, pid, _type, _mods} <- Supervisor.which_children(JobQueue.WorkerPool), do: pid

    refute victim in survivors
  end
end
