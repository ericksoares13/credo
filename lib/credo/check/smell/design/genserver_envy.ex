defmodule Credo.Check.Smell.Design.GenServerEnvy do
  use Credo.Smell.Check,
    id: "EXS2012",
    smell: "GenServer Envy",
    catalog: :design_related,
    gold: "genserver_envy",
    granularity: :call,
    default_strategy: :refined,
    explanations: [
      check: """
      An Agent or a Task is used beyond its purpose: the Agent's function does
      work of its own (I/O, calls to services), or a Task/spawned process
      loops on `receive` exchanging messages. That is a GenServer written by
      hand. Use a GenServer.

      Strategies:

          base    = AIO ∨ PRL        (research group: I/O in the Agent's function; loop with receive)
          refined = AWK ∨ PRL
      """
    ]

  alias Credo.Smell.ProcessStart
  alias Credo.Smell.Predicate.{AgentDoesWork, AgentIO, ProcessReceiveLoop}

  @agent_funs ~w(get update get_and_update cast)a

  @impl Credo.Smell.Check
  def strategies do
    [
      base: any([pred(AgentIO), pred(ProcessReceiveLoop)]),
      refined: any([pred(AgentDoesWork), pred(ProcessReceiveLoop)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> agent_fun(node) != nil or ProcessStart.call(node) != nil end)
    |> Enum.map(fn {node, anc} ->
      {trigger, data} =
        case agent_fun(node) do
          nil -> {ProcessStart.call(node).fun, %{start: ProcessStart.call(node)}}
          fun -> {elem(AST.remote_call(node), 1), %{agent_fun: fun}}
        end

      Credo.Smell.Check.unit(source_file, project, :call, node, anc,
        lines: lines,
        trigger: Atom.to_string(trigger),
        data: data
      )
    end)
  end

  defp agent_fun(node) do
    case AST.remote_call(node) do
      {[:Agent], fun, args} when fun in @agent_funs ->
        Enum.find(args, &match?({op, _, _} when op in [:fn, :&], &1))

      _ ->
        nil
    end
  end

  @impl Credo.Smell.Check
  def message(_unit, _strategy, _values) do
    "This Agent/Task does work of its own or loops on receive: it is a hand-written GenServer. Use a GenServer."
  end
end
