defmodule Credo.Smell.Predicate.UntypedDispatchGroup do
  @moduledoc """
  **UPB₀ – group rule of Untested Polymorphic Behaviors** (group).

  Like `PDISP`, with the group's original list of dispatch points, which
  includes `inspect/1`.
  """
  use Credo.Smell.Predicate,
    key: :upb0,
    acronym: "UPB₀",
    name: "untyped parameter reaches dispatch (group list)",
    origin: :group,
    granularity: :function_clause

  @impl true
  def compute(unit),
    do: Credo.Smell.Predicate.UntypedDispatch.dispatches?(unit.node, inspect: true)
end
