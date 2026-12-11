defmodule Credo.Smell.Metric.InlineLogicInQuote do
  @moduledoc """
  **ILQ – Inline Logic in Quote** (new).

  Control structures and validations inside the `quote` blocks that are not
  inside a generated `def` (logic that runs in every expansion, instead of
  being moved to a helper function): `if`, `unless`, `case`, `cond`, `with`,
  `raise` and `Enum.*` calls.
  """
  use Credo.Smell.Metric,
    key: :ilq,
    acronym: "ILQ",
    name: "Inline Logic in Quote",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @control [:if, :unless, :case, :cond, :with, :raise]

  @impl true
  def compute(unit) do
    unit.node
    |> MacroFacts.quotes()
    |> Enum.map(fn {_, _, block} ->
      block
      |> AST.collect(fn n, anc -> logic?(n) and not AST.inside?(anc, &AST.def?/1) end)
      |> length()
    end)
    |> Enum.sum()
  end

  defp logic?({op, _, args}) when op in @control and is_list(args), do: true
  defp logic?(n), do: match?({[:Enum], _, _}, AST.remote_call(n))
end
