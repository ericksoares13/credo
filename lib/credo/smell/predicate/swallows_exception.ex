defmodule Credo.Smell.Predicate.SwallowsException do
  @moduledoc """
  **SWL – SWaLlows the exception** (group).

  Some clause of the `rescue` (of a `try` or of a `def` with an implicit
  `try`) does not re-raise: the exception becomes a return value.
  """
  use Credo.Smell.Predicate,
    key: :swl,
    acronym: "SWL",
    name: "SWaLlows the exception",
    origin: :group,
    granularity: :rescue

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    unit
    |> Unit.get(:rescue)
    |> AST.arms()
    |> Enum.any?(fn {:->, _, [_, body]} ->
      not AST.any?(body, &match?({op, _, [_ | _]} when op in [:raise, :reraise], &1))
    end)
  end
end
