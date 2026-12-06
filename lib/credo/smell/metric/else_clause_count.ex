defmodule Credo.Smell.Metric.ElseClauseCount do
  @moduledoc """
  **CEC – Complex Else Clauses** (group).

  Number of clauses in the `else` block of a `with` expression.
  """
  use Credo.Smell.Metric,
    key: :cec,
    acronym: "CEC",
    name: "Complex Else Clauses",
    origin: :group,
    granularity: :with

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    {_, _, else_arms} = AST.with_parts(unit.node)
    length(else_arms)
  end
end
