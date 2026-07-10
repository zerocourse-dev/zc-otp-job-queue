defmodule JobQueueTest do
  use ExUnit.Case, async: false

  import JobQueue.TestHelpers

  setup do
    start_supervised!({JobQueue.Supervisor, []})
    :ok
  end

  describe "submit/2 and status/1" do
    test "submit returns {:ok, job_id}" do
      assert {:ok, job_id} = JobQueue.submit(fn -> :done end)
      assert is_integer(job_id)
    end

    test "job ids are unique" do
      {:ok, a} = JobQueue.submit(fn -> 1 end)
      {:ok, b} = JobQueue.submit(fn -> 2 end)
      refute a == b
    end

    test "status of an unknown id is :not_found" do
      assert JobQueue.status(999_999) == :not_found
    end

    test "a submitted job eventually completes with its result" do
      {:ok, id} = JobQueue.submit(fn -> 6 * 7 end)
      eventually(fn -> JobQueue.status(id) == {:done, 42} end)
    end

    test "accepts {module, function, args} jobs" do
      {:ok, id} = JobQueue.submit({Enum, :sum, [[1, 2, 3]]})
      eventually(fn -> JobQueue.status(id) == {:done, 6} end)
    end

    test "each job keeps its own result" do
      {:ok, a} = JobQueue.submit(fn -> :alpha end)
      {:ok, b} = JobQueue.submit(fn -> :beta end)
      eventually(fn -> JobQueue.status(a) == {:done, :alpha} end)
      eventually(fn -> JobQueue.status(b) == {:done, :beta} end)
    end

    test "a job is :running while it executes" do
      {:ok, id} = JobQueue.submit(blocking_job(self()))
      assert_receive {:started, job_pid}, 1_000
      assert JobQueue.status(id) == :running
      send(job_pid, :go)
      eventually(fn -> JobQueue.status(id) == {:done, :finished} end)
    end

    test "jobs beyond the worker count wait as :queued" do
      # Occupy all 3 workers.
      blockers =
        for _ <- 1..3 do
          {:ok, id} = JobQueue.submit(blocking_job(self()))
          id
        end

      pids = for _ <- 1..3, do: (receive do: ({:started, pid} -> pid))

      {:ok, waiting} = JobQueue.submit(fn -> :late end)
      assert JobQueue.status(waiting) == :queued

      # Release the herd; the queued job must then run and finish.
      Enum.each(pids, &send(&1, :go))
      eventually(fn -> JobQueue.status(waiting) == {:done, :late} end)
      Enum.each(blockers, fn id -> eventually(fn -> JobQueue.status(id) == {:done, :finished} end) end)
    end
  end

  describe "crash recovery (let it crash)" do
    test "a raising job is marked {:failed, reason}" do
      {:ok, id} = JobQueue.submit(fn -> raise "boom" end)
      eventually(fn -> match?({:failed, _}, JobQueue.status(id)) end)
    end

    test "the worker that ran a raising job is replaced, not resurrected" do
      {:ok, id} = JobQueue.submit(blocking_job(self()))
      assert_receive {:started, job_pid}, 1_000

      # The job's process IS the worker (jobs run in the worker process).
      worker_pid = worker_of(job_pid)
      Process.exit(worker_pid, :kill)

      eventually(fn -> match?({:failed, _}, JobQueue.status(id)) end)
      eventually(fn -> not Process.alive?(worker_pid) end)
      eventually(fn -> worker_count() == 3 end)
    end

    test "the queue keeps working after a crash" do
      {:ok, bad} = JobQueue.submit(fn -> raise "boom" end)
      {:ok, good} = JobQueue.submit(fn -> :survived end)

      eventually(fn -> match?({:failed, _}, JobQueue.status(bad)) end)
      eventually(fn -> JobQueue.status(good) == {:done, :survived} end)
    end

    test "a burst of crashing jobs does not take the pool down" do
      ids = for _ <- 1..6, do: elem(JobQueue.submit(fn -> raise "boom" end), 1)

      Enum.each(ids, fn id ->
        eventually(fn -> match?({:failed, _}, JobQueue.status(id)) end)
      end)

      eventually(fn -> worker_count() == 3 end)
      {:ok, id} = JobQueue.submit(fn -> :still_alive end)
      eventually(fn -> JobQueue.status(id) == {:done, :still_alive} end)
    end

    test "the Registry itself survives worker crashes" do
      registry_pid = Process.whereis(JobQueue.Registry)
      {:ok, id} = JobQueue.submit(fn -> raise "boom" end)
      eventually(fn -> match?({:failed, _}, JobQueue.status(id)) end)
      assert Process.whereis(JobQueue.Registry) == registry_pid
    end
  end

  describe "stats/0" do
    test "a fresh tree reports zero jobs and three workers" do
      assert JobQueue.stats() == %{queued: 0, running: 0, done: 0, failed: 0, workers: 3}
    end

    test "counts jobs by status" do
      {:ok, _} = JobQueue.submit(fn -> :ok end)
      {:ok, _} = JobQueue.submit(fn -> :ok end)
      {:ok, _} = JobQueue.submit(fn -> raise "boom" end)

      eventually(fn ->
        JobQueue.stats() == %{queued: 0, running: 0, done: 2, failed: 1, workers: 3}
      end)
    end
  end

  describe "supervision tree shape" do
    test "the top supervisor runs Registry, Cache, TaskSupervisor and a 3-worker pool" do
      ids =
        JobQueue.Supervisor
        |> Supervisor.which_children()
        |> Enum.map(fn {id, _pid, _type, _mods} -> id end)

      assert JobQueue.Registry in ids
      assert JobQueue.Cache in ids
      assert JobQueue.WorkerPool in ids
      assert Enum.any?(ids, fn id -> id == Task.Supervisor or id == JobQueue.TaskSupervisor end)
      assert worker_count() == 3
    end
  end

  defp worker_count do
    Supervisor.count_children(JobQueue.WorkerPool).active
  end

  # Jobs run inside the worker process, so the job pid IS a pool child.
  defp worker_of(job_pid) do
    children = for {_, pid, _, _} <- Supervisor.which_children(JobQueue.WorkerPool), do: pid
    assert job_pid in children, "expected jobs to run in a JobQueue.Worker process"
    job_pid
  end
end
