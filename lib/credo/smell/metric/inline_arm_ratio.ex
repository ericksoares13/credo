defmodule Credo.Smell.Metric.InlineArmRatio do
  @moduledoc """
  **IAR – Inline Arm Ratio** (new).

  Fraction of the arms of the largest branching structure (see `MBA`) whose
  body handles the case inline instead of delegating to another function: the
  body has more than one expression, or its single expression is itself a
  control structure (`case`, `cond`, `if`, `unless`, `with`, `try`,
  `receive`). This is what the catalog's refactoring removes.

  The second condition is an implementation decision: a one-expression arm made
  of a nested `case` does not delegate either.
  """
  use Credo.Smell.Metric,
    key: :iar,
    acronym: "IAR",
    name: "Inline Arm Ratio",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.AST
  alias Credo.Smell.Metric.MaxBranchArms

  @control [:case, :cond, :if, :unless, :with, :try, :receive]

  @impl true
  def compute(unit) do
    case MaxBranchArms.largest(unit) do
      %{arms: [_ | _] = arms} -> Enum.count(arms, &inline?/1) / length(arms)
      _ -> 0.0
    end
  end

  @doc "`true` if the arm handles its case inline."
  def inline?({:->, _, [_pattern, body]}) do
    case AST.block_exprs(body) do
      [{op, _, _}] when op in @control -> true
      [_single] -> false
      [] -> false
      _many -> true
    end
  end
end
