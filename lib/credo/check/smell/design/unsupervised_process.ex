defmodule Credo.Check.Smell.Design.UnsupervisedProcess do
  use Credo.Smell.Check,
    id: "EXS2007",
    smell: "Unsupervised Process",
    catalog: :design_related,
    gold: "unsupervised_process",
    granularity: :call,
    default_strategy: :refined,
    explanations: [
      check: """
      A long-running process is started outside any supervision tree: if it
      crashes it is never restarted, and nothing tracks how many are running.

      Strategies:

          base    = PST ∧ ¬CHL₀                    (research group: module not in a children list)
          refined = PST ∧ LONG ∧ ¬SUP

      `PST` is the unit: a call that starts a process (`GenServer.start*`,
      `Agent.start*`, `Task.start*`, `spawn*`).
      """
    ]

  alias Credo.Smell.ProcessStart
  alias Credo.Smell.Predicate.{LongRunningProcess, ModuleInChildren, SupervisorReachable}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: negate(pred(ModuleInChildren)),
      refined: all([pred(LongRunningProcess), negate(pred(SupervisorReachable))])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> ProcessStart.call(node) != nil end)
    |> Enum.map(fn {node, anc} ->
      start = ProcessStart.call(node)

      Credo.Smell.Check.unit(source_file, project, :call, node, anc,
        lines: lines,
        trigger: Atom.to_string(start.fun),
        data: %{start: start}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(_unit, _strategy, _values) do
    "This long-running process is started outside a supervision tree. " <>
      "Start it with start_link from a supervisor (or a DynamicSupervisor) so it is restarted and tracked."
  end
end
