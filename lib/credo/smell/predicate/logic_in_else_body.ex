defmodule Credo.Smell.Predicate.LogicInElseBody do
  @moduledoc """
  **LEB – Logic in Else Body** (new).

  True when the body of some `else` clause of a `with` has more than one
  expression, i.e. the error is handled inline instead of just being mapped.
  """
  use Credo.Smell.Predicate,
    key: :leb,
    acronym: "LEB",
    name: "Logic in Else Body",
    origin: :new,
    granularity: :with

  alias Credo.Smell.AST

  @impl true
  def compute(unit) do
    {_, _, else_arms} = AST.with_parts(unit.node)
    Enum.any?(else_arms, fn {:->, _, [_, body]} -> length(AST.block_exprs(body)) > 1 end)
  end
end
