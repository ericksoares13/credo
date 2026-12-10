defmodule Credo.Check.Smell.LowLevel.ModulesWithIdenticalNames do
  use Credo.Smell.Check,
    id: "EXS1004",
    smell: "Modules with Identical Names",
    catalog: :low_level_concerns,
    gold: "modules_with_identical_names",
    granularity: :module,
    default_strategy: :refined,
    project_wide: true,
    thresholds: [ncl: [mid: 2]],
    explanations: [
      check: """
      Two modules with the same name cannot be loaded together: one silently
      replaces the other.

      Strategies:

          base    = NCL ≤ MID ∧ DIR      (research group criteria)
          refined = DUP

      `DUP` is the smell itself: the same fully qualified name (nesting
      resolved) defined twice in the project; alternative definitions under
      `if`/`case` are not duplicates. This check runs on all source files to
      build the module index.
      """
    ]

  alias Credo.Smell.Metric.NameComponentLength
  alias Credo.Smell.Predicate.{DirectoryMismatch, DuplicateModuleName}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: all([metric(NameComponentLength, :<=, :mid), pred(DirectoryMismatch)]),
      refined: pred(DuplicateModuleName)
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.modules()
    |> Enum.map(fn m ->
      Credo.Smell.Check.unit(source_file, project, :module, m.node, [],
        lines: lines,
        trigger: Enum.map_join(m.written, ".", &Atom.to_string/1),
        data: %{module: m}
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, values) do
    name = Enum.map_join(unit.data.module.name, ".", &Atom.to_string/1)

    if values[DuplicateModuleName] do
      where =
        unit.project.index.modules[unit.data.module.name]
        |> Enum.map_join(", ", &"#{&1.filename}:#{&1.line}")

      "Module #{name} is defined more than once (#{where})."
    else
      "Module #{name} has a short name and its file does not follow the module name."
    end
  end
end
