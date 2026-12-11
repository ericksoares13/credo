defmodule Credo.Smell.Predicate.VolumeProducer do
  @moduledoc """
  **VOL – VOLume producer** (group, list revised).

  A value carried by the message is (or is bound in the same clause to, or to
  a local function whose body builds) a collection: an `Enum`/`Stream` function that returns a collection, a
  comprehension, `Map.new`, `List.duplicate` or `Repo.all`. Binary producers
  and `Enum` functions that return scalars (`count`, `sum`) are left out.
  """
  use Credo.Smell.Predicate,
    key: :vol,
    acronym: "VOL",
    name: "VOLume producer",
    origin: :group,
    granularity: :call

  alias Credo.Smell.{MessageSend, Unit}

  @impl true
  def compute(unit), do: carried_from?(unit, &MessageSend.collection_producer?/1)

  @doc false
  def carried_from?(unit, test, one_hop? \\ true) do
    msg = Unit.get(unit, :message)
    bindings = Unit.get(unit, :bindings) || %{}
    file_ast = if one_hop?, do: Credo.SourceFile.ast(unit.source_file), else: nil

    expand = fn expr ->
      if one_hop?, do: MessageSend.with_local_bodies(expr, file_ast), else: [expr]
    end

    test.(msg) or
      msg
      |> MessageSend.carried_vars()
      |> Enum.any?(fn v ->
        case Map.fetch(bindings, v) do
          {:ok, expr} -> Enum.any?(expand.(expr), test)
          :error -> false
        end
      end)
  end
end
