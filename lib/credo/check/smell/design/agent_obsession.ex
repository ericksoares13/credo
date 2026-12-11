defmodule Credo.Check.Smell.Design.AgentObsession do
  use Credo.Smell.Check,
    id: "EXS2011",
    smell: "Agent Obsession",
    catalog: :design_related,
    gold: "agent_obsession",
    granularity: :module,
    default_strategy: :refined,
    project_wide: true,
    thresholds: [ada: [mid: 2], aof: [mid: 2]],
    explanations: [
      check: """
      The state of an Agent is read and written directly by several modules
      instead of being wrapped by one: its format is spread across the code.
      Wrap the Agent in a module that exposes a small API.

      Strategies:

          base    = AOF ≥ MID        (research group: modules accessing the same registered Agent)
          refined = ADA ≥ MID        (modules accessing an Agent they do not own)

      The unit is a module that calls `Agent.get/update/...` without owning
      the Agent; the check runs on all source files.
      """
    ]

  alias Credo.Smell.Metric.{AgentDirectAccessors, AgentNameFanOut}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: metric(AgentNameFanOut, :>=, :mid),
      refined: metric(AgentDirectAccessors, :>=, :mid)
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)
    ast = Credo.SourceFile.ast(source_file)
    modules = Map.new(AST.modules(ast), &{&1.name, &1})

    ast
    |> Credo.Smell.Project.agent_access(source_file.filename)
    |> Enum.reject(&(&1.owner or &1.test))
    |> Enum.map(fn access ->
      m = modules[access.module]

      Credo.Smell.Check.unit(source_file, project, :module, m.node, [],
        lines: lines,
        trigger: Enum.map_join(m.written, ".", &Atom.to_string/1),
        data: %{module: access.module}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, values) do
    "#{unit.trigger} reads or writes an Agent it does not own; #{values[AgentDirectAccessors]} modules access Agents directly. " <>
      "Wrap the Agent in one module with a small API."
  end
end
