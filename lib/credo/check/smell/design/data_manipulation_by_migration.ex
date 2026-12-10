defmodule Credo.Check.Smell.Design.DataManipulationByMigration do
  use Credo.Smell.Check,
    id: "EXS2003",
    smell: "Data Manipulation by Migration",
    catalog: :design_related,
    gold: "data_manipulation_by_migration",
    granularity: :module,
    default_strategy: :refined,
    explanations: [
      check: """
      A migration both changes the schema and manipulates data, mixing two
      responsibilities: the data changes depend on application code that keeps
      evolving and are hard to roll back.

      Strategies:

          base    = MIG ∧ STR ∧ WRT₀     (research group: write in change/up/down)
          refined = MIG ∧ STR ∧ WRT      (write also through private functions, repo(), SQL)
      """
    ]

  alias Credo.Smell.Predicate.{DataWrite, DataWriteDirect, MigrationModule, StructuralChange}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: all([pred(MigrationModule), pred(StructuralChange), pred(DataWriteDirect)]),
      refined: all([pred(MigrationModule), pred(StructuralChange), pred(DataWrite)])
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
        trigger: Enum.map_join(m.written, ".", &Atom.to_string/1)
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(_unit, _strategy, _values) do
    "This migration changes the schema and also manipulates data. " <>
      "Keep migrations for the schema and move data changes to a separate task or script."
  end
end
