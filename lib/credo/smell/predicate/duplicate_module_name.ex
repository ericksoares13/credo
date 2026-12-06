defmodule Credo.Smell.Predicate.DuplicateModuleName do
  @moduledoc """
  **DUP – Duplicate module name** (new).

  True when the same fully qualified module name (nesting resolved:
  `defmodule A do defmodule B` is `A.B`) is defined two or more times in the
  project. Definitions placed in different branches of an `if`/`case`/`cond`
  (e.g. `if Code.ensure_loaded?(Jason) do defmodule X ... else defmodule X`)
  are alternatives, not duplicates.

  Relational: needs the cross-file index (`Credo.Smell.Project`); the check
  runs on all source files.
  """
  use Credo.Smell.Predicate,
    key: :dup,
    acronym: "DUP",
    name: "Duplicate module name",
    origin: :new,
    granularity: :module

  alias Credo.Smell.Unit

  @impl true
  def compute(unit) do
    %{name: name} = Unit.get(unit, :module)
    defs = get_in(unit.project.index || %{}, [:modules, name]) || []
    duplicated?(defs)
  end

  @doc "`true` if two of the definitions are not mutually exclusive alternatives."
  def duplicated?(defs) do
    pairs =
      for {a, i} <- Enum.with_index(defs), {b, j} <- Enum.with_index(defs), i < j, do: {a, b}

    Enum.any?(pairs, fn {a, b} -> not alternatives?(a, b) end)
  end

  defp alternatives?(%{filename: f, branch: ba}, %{filename: f, branch: bb}),
    do: ba != [] and bb != [] and ba != bb

  defp alternatives?(_, _), do: false
end
