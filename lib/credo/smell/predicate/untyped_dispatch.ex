defmodule Credo.Smell.Predicate.UntypedDispatch do
  @moduledoc """
  **PDISP – an untyped parameter reaches a Protocol DISPatch** (group, list
  revised).

  An untyped parameter (a plain variable with no guard; see
  `Credo.Smell.Polymorphic.untyped_params/1`) is dispatched through a
  protocol: `to_string/1`, interpolation, `to_charlist/1`, `Enum.*`,
  `Stream.*`, `Enum.into/2`, `Jason.encode*`. `inspect/1` is left out: the
  `Inspect` protocol has an implementation for every term.
  """
  use Credo.Smell.Predicate,
    key: :pdisp,
    acronym: "PDISP",
    name: "untyped parameter reaches Protocol DISPatch",
    origin: :group,
    granularity: :function_clause

  alias Credo.Smell.{AST, Polymorphic}

  @impl true
  def compute(unit), do: dispatches?(unit.node, [])

  @doc false
  def dispatches?(clause, opts) do
    params = Polymorphic.untyped_params(clause)

    params != [] and
      clause
      |> AST.def_body()
      |> AST.walk(false, fn node, anc, acc ->
        acc or
          Enum.any?(
            Polymorphic.dispatched(node, anc, opts),
            &Polymorphic.from_params?(&1, params)
          )
      end)
  end
end
