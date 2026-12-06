defmodule Credo.Smell.Predicate.GuardUsage do
  @moduledoc """
  **GRD – GuaRD usage** (new; exclusion, relational).

  The macro is called in some `when` guard of the project; then a macro is
  required (and `defguard` is the recommended form, not `def`). Uses the
  cross-file index of `Credo.Smell.Project`.
  """
  use Credo.Smell.Predicate,
    key: :grd,
    acronym: "GRD",
    name: "GuaRD usage",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    name = AST.def_name(unit.node)
    calls = (unit.project && unit.project.index && unit.project.index.guard_calls) || MapSet.new()
    name != nil and MapSet.member?(calls, name)
  end
end
