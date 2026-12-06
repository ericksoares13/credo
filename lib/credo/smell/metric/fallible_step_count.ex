defmodule Credo.Smell.Metric.FallibleStepCount do
  @moduledoc """
  **NFS – Number of Fallible Steps** (new).

  Number of `<-` clauses of a `with` whose left-hand pattern can fail to
  match, i.e. it is neither a plain variable nor `_` (a guard also makes a
  clause fallible).
  """
  use Credo.Smell.Metric,
    key: :nfs,
    acronym: "NFS",
    name: "Number of Fallible Steps",
    origin: :new,
    granularity: :with

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    {clauses, _, _} = AST.with_parts(unit.node)
    Enum.count(clauses, &fallible?/1)
  end

  def fallible?({:<-, _, [{:when, _, _}, _]}), do: true
  def fallible?({:<-, _, [pattern, _]}), do: not AST.var?(pattern)
  def fallible?(_), do: false
end
