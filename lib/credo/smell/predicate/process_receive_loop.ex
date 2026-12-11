defmodule Credo.Smell.Predicate.ProcessReceiveLoop do
  @moduledoc """
  **PRL – Process Receive Loop** (new; widens the group's "Task + loop
  reimplements send/receive").

  A `Task` or `spawn*` starts a function that loops on `receive` – the
  function (or a local function it names) has a `receive` and calls itself:
  a hand-written server, which is what `GenServer` already provides.
  """
  use Credo.Smell.Predicate,
    key: :prl,
    acronym: "PRL",
    name: "Process Receive Loop",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    case Unit.get(unit, :start) do
      %{kind: kind, node: node} when kind in [:Task, :spawn] -> loops?(node, unit)
      _ -> false
    end
  end

  defp loops?(node, unit) do
    named =
      node
      |> AST.collect(fn n, _ ->
        AST.local_call(n) != nil or (is_atom(n) and n not in [nil, true, false])
      end)
      |> Enum.map(fn
        {{name, _, _}, _} -> name
        {atom, _} -> atom
      end)
      |> MapSet.new()

    unit.source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn n, _ ->
      AST.def?(n, [:def, :defp]) and MapSet.member?(named, AST.def_name(n))
    end)
    |> Enum.any?(fn {d, _} ->
      name = AST.def_name(d)

      AST.any?(d, &match?({:receive, _, _}, &1)) and
        AST.any?(AST.def_body(d), &match?({^name, _, args} when is_list(args), &1))
    end)
  end
end
