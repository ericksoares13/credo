defmodule Credo.Smell.Predicate.LongRunningProcess do
  @moduledoc """
  **LONG – LONG-running process** (new; replaces the group's "registered
  name" requirement).

  The started process lives on: a GenServer or an Agent, or a `Task`/`spawn`
  whose function waits for messages (`receive`).
  """
  use Credo.Smell.Predicate,
    key: :long,
    acronym: "LONG",
    name: "LONG-running process",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    case Unit.get(unit, :start) do
      %{kind: kind} when kind in [:GenServer, :Agent] -> true
      %{node: node} -> receives?(node, unit)
    end
  end

  # the function given to Task/spawn has a receive, directly or in a local
  # function it names (`spawn(fn -> loop(state) end)`, `spawn(__MODULE__, :loop, [])`)
  defp receives?(node, unit) do
    called =
      node
      |> AST.collect(fn n, _ -> AST.local_call(n) != nil or is_atom(n) end)
      |> Enum.map(fn
        {{name, _, _}, _} -> name
        {atom, _} -> atom
      end)
      |> MapSet.new()

    AST.any?(node, &match?({:receive, _, _}, &1)) or
      unit.source_file
      |> Credo.SourceFile.ast()
      |> AST.collect(fn n, _ ->
        AST.def?(n, [:def, :defp]) and MapSet.member?(called, AST.def_name(n))
      end)
      |> Enum.any?(fn {d, _} -> AST.any?(d, &match?({:receive, _, _}, &1)) end)
  end
end
