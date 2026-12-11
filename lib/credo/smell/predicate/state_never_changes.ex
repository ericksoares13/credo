defmodule Credo.Smell.Predicate.StateNeverChanges do
  @moduledoc """
  **SNC – State Never Changes** (group).

  Every `handle_call`/`handle_cast` clause returns the state it received,
  unchanged (`{:reply, value, state}`, `{:noreply, state}`). The group's
  preliminary criterion for *Code Organization by Process*.
  """
  use Credo.Smell.Predicate,
    key: :snc,
    acronym: "SNC",
    name: "State Never Changes",
    origin: :group,
    granularity: :module

  alias Credo.Smell.{AST, Flow, GenServerFacts}

  @impl true
  def compute(unit) do
    clauses =
      GenServerFacts.clauses(unit.node, :handle_call) ++
        GenServerFacts.clauses(unit.node, :handle_cast)

    clauses != [] and Enum.all?(clauses, &unchanged?/1)
  end

  defp unchanged?(clause) do
    state = GenServerFacts.state_var(clause)

    clause
    |> AST.def_body()
    |> Flow.returns()
    |> Enum.all?(fn {expr, _} -> state != nil and returned_state(expr) == state end)
  end

  defp returned_state({:{}, _, [:reply, _value, s | _]}), do: var(s)
  defp returned_state({:noreply, s}), do: var(s)
  defp returned_state({:{}, _, [:noreply, s | _]}), do: var(s)
  defp returned_state(_), do: :other

  defp var(s), do: if(AST.var?(s), do: AST.var_name(s), else: :other)
end
