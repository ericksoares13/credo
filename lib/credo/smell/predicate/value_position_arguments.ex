defmodule Credo.Smell.Predicate.ValuePositionArguments do
  @moduledoc """
  **VAL – Value-position arguments** (new; replaces the group's "simple
  unquote" criterion).

  Every `unquote` that touches a parameter is a bare `unquote(param)` in value
  position (see `Credo.Smell.MacroFacts.value_position?/1`), and every
  parameter is unquoted (or passed with `bind_quoted:`) at least once. The
  arguments are then used exactly like function arguments.
  """
  use Credo.Smell.Predicate,
    key: :val,
    acronym: "VAL",
    name: "Value-position arguments",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @impl true
  def compute(unit) do
    node = unit.node
    params = MacroFacts.params(node)
    unquotes = MacroFacts.param_unquotes(node)
    bound = MacroFacts.bind_quoted_params(node)

    used =
      unquotes
      |> Enum.filter(&MacroFacts.bare?(&1, params))
      |> Enum.map(&AST.var_name(&1.expr))

    Enum.all?(unquotes, &(MacroFacts.bare?(&1, params) and MacroFacts.value_position?(&1))) and
      Enum.all?(params, &(&1 in used or &1 in bound))
  end
end
