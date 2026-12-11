defmodule Credo.Smell.Metric.ClauseCount do
  @moduledoc "**NC – Number of Clauses** (group): clauses of the function (same name and arity)."
  use Credo.Smell.Metric,
    key: :nc,
    acronym: "NC",
    name: "Number of Clauses",
    origin: :group,
    granularity: :function

  @impl true
  def compute(unit), do: length(Credo.Smell.Unit.get(unit, :clauses))
end
