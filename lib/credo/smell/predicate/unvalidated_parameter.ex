defmodule Credo.Smell.Predicate.UnvalidatedParameter do
  @moduledoc """
  **WID₀ – group rule of Working with Invalid Data** (group).

  The public function has a parameter that is a plain variable with no guard
  and no type check in the body.
  """
  use Credo.Smell.Predicate,
    key: :wid0,
    acronym: "WID₀",
    name: "Unvalidated parameter",
    origin: :group,
    granularity: :function_clause

  @impl true
  def compute(unit), do: Credo.Smell.Metric.UnvalidatedSinkParams.unvalidated(unit.node) != []
end
