defmodule Credo.Smell.Metric.BodyExtractionCount do
  @moduledoc """
  **CXC – Complex eXtraction Count**, summed over the clauses (group; the
  function-level sum is new).

  Body-only extractions (see `Credo.Smell.ClauseExtraction`) summed over all
  the clauses of the function.
  """
  use Credo.Smell.Metric,
    key: :cxc,
    acronym: "CXC",
    name: "Complex eXtraction Count",
    origin: :group,
    granularity: :function

  alias Credo.Smell.{ClauseExtraction, Unit}

  @impl true
  def compute(unit) do
    unit |> Unit.get(:clauses) |> Enum.map(&length(ClauseExtraction.body_only(&1))) |> Enum.sum()
  end
end
