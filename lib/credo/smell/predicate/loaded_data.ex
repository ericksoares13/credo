defmodule Credo.Smell.Predicate.LoadedData do
  @moduledoc """
  **LOAD – LOADed data** (new; found on ExSmell-Gold).

  A value carried by the message is bound, in the same clause, to the result
  of a call to another module of the application (`users =
  UserRepo.all_inactive(days)`, `entries = AuditBuffer.drain()`): data loaded
  in bulk and forwarded to another process. Also one hop away, through a
  local function that does the loading (`snapshot = load_snapshot(id)`).
  """
  use Credo.Smell.Predicate,
    key: :load,
    acronym: "LOAD",
    name: "LOADed data",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, MessageSend}

  @impl true
  def compute(unit) do
    Credo.Smell.Predicate.VolumeProducer.carried_from?(unit, fn expr ->
      AST.any?(expr, &(MessageSend.loaded?(&1) and not MessageSend.binary_producer?(&1)))
    end)
  end
end
