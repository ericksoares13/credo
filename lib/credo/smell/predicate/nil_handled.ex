defmodule Credo.Smell.Predicate.NilHandled do
  @moduledoc """
  **NIL – NIL handled** (new; exclusion).

  The dynamic access is the left operand of `||` (`config[:divisor] || 5000`):
  the author treats the key as optional and handles its absence.
  """
  use Credo.Smell.Predicate,
    key: nil,
    acronym: "NIL",
    name: "NIL handled",
    origin: :new,
    granularity: :access

  @impl true
  def compute(unit) do
    match?([{{:||, _, _}, {:arg, 0}} | _], unit.ancestors)
  end
end
