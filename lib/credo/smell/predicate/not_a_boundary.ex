defmodule Credo.Smell.Predicate.NotABoundary do
  @moduledoc """
  **NBD – Not a BounDary** (new; exclusion).

  The public function is a callback (preceded by `@impl`), so its arguments
  come from a framework, not from a client of the module.
  """
  use Credo.Smell.Predicate,
    key: :nbd,
    acronym: "NBD",
    name: "Not a BounDary",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    # the clause sits in the module's block; look at the expressions before it
    case unit.ancestors do
      [{{:__block__, _, exprs}, {:arg, i}} | _] ->
        exprs
        |> Enum.take(i)
        |> Enum.reverse()
        |> Enum.take_while(&(not AST.def?(&1)))
        |> Enum.any?(&match?({:@, _, [{:impl, _, _}]}, &1))

      _ ->
        false
    end
  end
end
