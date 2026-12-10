defmodule Credo.Smell.Predicate.BracketAccess do
  @moduledoc """
  **BRK – BRacKet access** (new).

  The dynamic access uses the bracket syntax `var[:key]` (the catalog's
  example), not `Map.get(var, :key)`, which is often used on purpose for
  optional keys.
  """
  use Credo.Smell.Predicate,
    key: :brk,
    acronym: "BRK",
    name: "BRacKet access",
    origin: :new,
    granularity: :access

  @impl true
  def compute(unit), do: match?({{:., _, [Access, :get]}, _, _}, unit.node)
end
