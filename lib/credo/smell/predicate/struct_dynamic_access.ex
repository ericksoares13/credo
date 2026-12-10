defmodule Credo.Smell.Predicate.StructDynamicAccess do
  @moduledoc """
  **DAA₀ – group rule of Accessing Non-Existent Map/Struct Fields** (group).

  Interpretation of the preliminary rule "`struct[:atom]` on a variable with
  fixed fields": the variable accessed with `var[:key]` is matched against a
  struct pattern (`%Mod{} = var`, also in the function head).
  """
  use Credo.Smell.Predicate,
    key: :daa0,
    acronym: "DAA₀",
    name: "struct[:atom] on a struct variable",
    origin: :group,
    granularity: :access

  alias Credo.Smell.{MapAccess, Unit}

  @impl true
  def compute(unit) do
    {var, _key} = Unit.get(unit, :access)

    MapAccess.matched_with?(MapAccess.scope(unit.ancestors), var, &match?({:%, _, _}, &1))
  end
end
