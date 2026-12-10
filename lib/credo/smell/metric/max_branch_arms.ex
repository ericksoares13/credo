defmodule Credo.Smell.Metric.MaxBranchArms do
  @moduledoc """
  **MBA – Max Branch Arms** (new).

  Largest number of arms of a single branching structure (`case`, `cond`,
  `receive` or the `else` of a `with`) in the function clause. Distinguishes
  "one `case` with 12 arms" from "12 `if`s spread around".
  """
  use Credo.Smell.Metric,
    key: :mba,
    acronym: "MBA",
    name: "Max Branch Arms",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    unit.node
    |> branching_structures()
    |> Enum.map(&length(&1.arms))
    |> Enum.max(fn -> 0 end)
  end

  @doc "Every `case`/`cond`/`receive`/`with-else` in `ast`, as `%{kind, arms}`."
  def branching_structures(ast) do
    {_, acc} =
      Macro.prewalk(ast, [], fn
        {kind, _, args} = n, acc when kind in [:case, :cond, :receive] and is_list(args) ->
          arms = AST.arms(Keyword.get(AST.block_opts(args), :do))
          {n, [%{kind: kind, arms: arms} | acc]}

        {:with, _, _} = n, acc ->
          {_, _, else_arms} = AST.with_parts(n)
          acc = if else_arms == [], do: acc, else: [%{kind: :with_else, arms: else_arms} | acc]
          {n, acc}

        n, acc ->
          {n, acc}
      end)

    Enum.reverse(acc)
  end
end
