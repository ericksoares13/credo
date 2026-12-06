defmodule Credo.Smell.Predicate.SimpleUnquoteBody do
  @moduledoc """
  **UM₀ – group rule of Unnecessary Macros: "only simple unquotes"** (group).

  Interpretation used for the base strategy (to be replaced by the group's
  exact rule): the quote holds a single expression – a call or an operator –
  whose arguments are all bare `unquote(param)`, e.g.
  `quote do: MyMod.f(unquote(a), unquote(b))` or `unquote(a) + unquote(b)`.
  """
  use Credo.Smell.Predicate,
    key: :um0,
    acronym: "UM₀",
    name: "Only simple unquotes",
    origin: :group,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @impl true
  def compute(unit) do
    params = MacroFacts.params(unit.node)

    case MacroFacts.quotes(unit.node) do
      [{_, _, block}] ->
        case AST.block_exprs(block) do
          [{_target, _, [_ | _] = args}] -> Enum.all?(args, &bare_unquote?(&1, params))
          _ -> false
        end

      _ ->
        false
    end
  end

  defp bare_unquote?({:unquote, _, [v]}, params), do: AST.var?(v) and AST.var_name(v) in params
  defp bare_unquote?(_, _), do: false
end
