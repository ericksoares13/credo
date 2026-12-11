defmodule Credo.Check.Smell.Design.UseInsteadOfImport do
  use Credo.Smell.Check,
    id: "EXS2010",
    smell: ~S("Use" Instead of "Import"),
    catalog: :design_related,
    gold: "use_instead_of_import",
    granularity: :use,
    default_strategy: :refined,
    project_wide: true,
    explanations: [
      check: """
      `use Mod` is used where `import Mod` would do: the `__using__/1` macro
      ignores its options and only propagates dependencies (`import`,
      `require`, `alias`) into the caller, hiding them. Prefer `import`.

      Strategies:

          base    = UII₀                    (research group: module of the same file, import only)
          refined = NOPT ∧ PROP ∧ ¬NEED     (module anywhere in the project)

      The unit is a `use` of a module of the project that defines
      `__using__/1`; the check runs on all source files to find it.
      """
    ]

  alias Credo.Smell.UseFacts

  alias Credo.Smell.Predicate.{
    NeedsUse,
    OptionsIgnored,
    PropagatesDependencies,
    UseInsteadOfImportGroup
  }

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(UseInsteadOfImportGroup),
      refined: all([pred(OptionsIgnored), pred(PropagatesDependencies), negate(pred(NeedsUse))])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)
    usings = (project.index && project.index.usings) || %{}

    source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn node, _ -> UseFacts.used_module(node) != nil end)
    |> Enum.flat_map(fn {node, anc} ->
      used = UseFacts.used_module(node)

      case UseFacts.resolve(used, usings) do
        {_module, using} ->
          [
            Credo.Smell.Check.unit(source_file, project, :use, node, anc,
              lines: lines,
              trigger: "use",
              data: %{used: used, using: using}
            )
          ]

        nil ->
          []
      end
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    "use #{Enum.join(unit.data.used, ".")} only propagates imports/aliases into the caller; use import instead."
  end
end
