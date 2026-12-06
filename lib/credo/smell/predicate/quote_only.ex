defmodule Credo.Smell.Predicate.QuoteOnly do
  @moduledoc """
  **QO – Quote Only** (new).

  The macro body returns a `quote` and nothing outside the quote uses the
  parameters (values passed with `bind_quoted:` are not "outside": they are
  only handed to the quote).
  """
  use Credo.Smell.Predicate,
    key: :qo,
    acronym: "QO",
    name: "Quote Only",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @impl true
  def compute(unit) do
    node = unit.node
    params = MapSet.new(MacroFacts.params(node))
    body = AST.def_body(node)

    MacroFacts.quotes(node) != [] and
      body |> strip_quotes() |> AST.vars() |> MapSet.disjoint?(params)
  end

  defp strip_quotes(body) do
    Macro.prewalk(body, fn node -> if MacroFacts.quote?(node), do: nil, else: node end)
  end
end
