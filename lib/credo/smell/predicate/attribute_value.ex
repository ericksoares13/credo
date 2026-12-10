defmodule Credo.Smell.Predicate.AttributeValue do
  @moduledoc """
  **ATTR – read in a module attribute value** (group).

  The call is inside the value of a module attribute definition
  (`@timeout Application.get_env(:app, :timeout)`). This is the research
  group's rule for *Compile-time Global Configuration*.
  """
  use Credo.Smell.Predicate,
    key: :attr,
    acronym: "ATTR",
    name: "Module attribute value",
    origin: :group,
    granularity: :call

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    AST.inside?(unit.ancestors, fn
      {:@, _, [{name, _, [_value]}]} when is_atom(name) -> true
      _ -> false
    end)
  end
end
