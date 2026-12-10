defmodule Credo.Smell.Predicate.OptionsParameter do
  @moduledoc """
  **OPT – OPTions parameter** (group, formalized).

  The function receives options or a flag (see `Credo.Smell.Options.params/1`).
  """
  use Credo.Smell.Predicate,
    key: :opt,
    acronym: "OPT",
    name: "OPTions parameter",
    origin: :group,
    granularity: :function_clause

  @impl true
  def compute(unit), do: Credo.Smell.Options.params(unit.node) != []
end
