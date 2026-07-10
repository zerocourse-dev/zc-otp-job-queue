defmodule JobQueue.Cache do
  @moduledoc """
  An ETS-backed result cache.

  The table (created in `init/1`, provided) is `:protected` with
  `read_concurrency: true`: ANY process may read it directly, only this
  GenServer writes. That split is the whole lesson —

    * `get/1` should read the table straight from the calling process
      (`:ets.lookup/2`), no GenServer round-trip, no serialization.
    * `put/2` and `fetch/2` must go through the server, so writes are
      serialized and `fetch/2` computes a missing value exactly once even
      under concurrent callers.

  Contract:

      get(key)        #=> {:ok, value} | :error
      put(key, value) #=> :ok
      fetch(key, fun) #=> value  (cached, or computed-once-then-cached)
  """
  use GenServer

  @table __MODULE__

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, :ok, name: __MODULE__)
  end

  @impl true
  def init(:ok) do
    :ets.new(@table, [:named_table, :protected, :set, read_concurrency: true])
    {:ok, nil}
  end

  @doc "Read a cached value — from the calling process, not the server."
  @spec get(term()) :: {:ok, term()} | :error
  def get(_key) do
    raise "NotImplementedError: implement get/1 with :ets.lookup/2 (no GenServer call)"
  end

  @doc "Store a value (write through the server)."
  @spec put(term(), term()) :: :ok
  def put(_key, _value) do
    raise "NotImplementedError: implement put/2 (GenServer call + :ets.insert/2 in the server)"
  end

  @doc "Return the cached value, or compute it with `fun`, cache it, and return it."
  @spec fetch(term(), (-> term())) :: term()
  def fetch(_key, _fun) do
    raise "NotImplementedError: implement fetch/2 — fast path reads the table, slow path computes in the server"
  end
end
