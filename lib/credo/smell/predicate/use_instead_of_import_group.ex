defmodule Credo.Smell.Predicate.UseInsteadOfImportGroup do
  @moduledoc """
  **UII₀ – group rule of "Use" Instead of "Import"** (group).

  The used module is defined in the same file, and its `__using__/1` ignores
  the options, injects `import` and injects none of `use`, `@behaviour`,
  `@before_compile`, `defoverridable`.
  """
  use Credo.Smell.Predicate,
    key: :uii0,
    acronym: "UII₀",
    name: "group rule of Use Instead of Import",
    origin: :group,
    granularity: :use

  alias Credo.Smell.{Project, Unit, UseFacts}
  alias Credo.Smell.Predicate.{NeedsUse, OptionsIgnored, PropagatesDependencies}

  @impl true
  def compute(unit) do
    same_file = unit.source_file |> Credo.SourceFile.ast() |> Project.usings()

    case UseFacts.resolve(Unit.get(unit, :used), same_file) do
      {_module, using} ->
        unit = Unit.put(unit, :using, using)

        OptionsIgnored.compute(unit) and PropagatesDependencies.propagates?(using, [:import]) and
          not NeedsUse.needs?(using, NeedsUse.group_attrs(), false)

      nil ->
        false
    end
  end
end
