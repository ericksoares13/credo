defmodule Credo.Smell.Metric.MeanClauseSize do
  @moduledoc """
  **MCS – Mean Clause Size** (new; found on ExSmell-Gold).

  Mean effective lines of code of the clauses of the function. Unrelated
  clauses each carry business logic of their own; clauses of a
  type-dispatched function that does the same operation for each type
  (`to_json(%User{})`, `to_json(%Post{})`) are usually one or two lines.
  """
  use Credo.Smell.Metric,
    key: :mcs,
    acronym: "MCS",
    name: "Mean Clause Size",
    origin: :new,
    granularity: :function

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    clauses = Unit.get(unit, :clauses)
    clauses |> Enum.map(&AST.loc(&1, unit.lines)) |> Enum.sum() |> Kernel./(length(clauses))
  end
end
