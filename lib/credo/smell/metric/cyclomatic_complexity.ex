defmodule Credo.Smell.Metric.CyclomaticComplexity do
  @moduledoc """
  **CC – Cyclomatic Complexity** (traditional, McCabe).

  Uses Credo's own count (`Credo.Check.Refactor.CyclomaticComplexity`):
  `def` +1; `if`, `unless`, `for`, `try`, `and`, `or`, `&&`, `||` +1 each;
  `case`/`cond` +1 per clause. This module only exposes that number as a
  metric, so it can be combined with others in a strategy.
  """
  use Credo.Smell.Metric,
    key: :cc,
    acronym: "CC",
    name: "Cyclomatic Complexity",
    origin: :traditional,
    granularity: :function_clause

  @impl true
  def compute(unit) do
    round(Credo.Check.Refactor.CyclomaticComplexity.complexity_for(unit.node))
  end
end
