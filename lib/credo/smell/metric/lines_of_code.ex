defmodule Credo.Smell.Metric.LinesOfCode do
  @moduledoc """
  **LOC – Lines of Code** (traditional).

  Effective lines spanned by the unit: blank lines and comment-only lines are
  not counted. The span uses every line found in the node metadata (Credo
  parses with `token_metadata: true`), so a clause that ends in a multi-line
  literal is measured up to its last line.
  """
  use Credo.Smell.Metric,
    key: :loc,
    acronym: "LOC",
    name: "Lines of Code",
    origin: :traditional,
    granularity: :any

  alias Credo.Smell.AST

  @impl true
  def compute(unit), do: AST.loc(unit.node, unit.lines)
end
