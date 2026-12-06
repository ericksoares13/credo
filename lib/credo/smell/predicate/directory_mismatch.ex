defmodule Credo.Smell.Predicate.DirectoryMismatch do
  @moduledoc """
  **DIR – Directory mismatch** (group criterion, reformulated; weak signal).

  True when the path of the file does not end with the underscored module
  name (`Billing.Invoice` → `billing/invoice.ex`). The path is taken relative
  to `lib/` when the file is under it. Only top-level modules are considered.

  Elixir does not require names to mirror folders, so this is only reported as
  extra information in the refined strategy.
  """
  use Credo.Smell.Predicate,
    key: :dir,
    acronym: "DIR",
    name: "Directory mismatch",
    origin: :group,
    granularity: :module

  alias Credo.Smell.Unit

  @impl true
  def compute(unit) do
    %{name: name, written: written} = Unit.get(unit, :module)
    filename = Unit.filename(unit)

    if is_nil(filename) or name != written do
      false
    else
      expected = name |> Enum.map(&Macro.underscore(Atom.to_string(&1)))
      actual = filename |> Path.rootname() |> Path.split() |> after_lib()
      not List.ends_with?(actual, expected)
    end
  end

  defp after_lib(parts) do
    case Enum.find_index(parts, &(&1 == "lib")) do
      nil -> parts
      i -> Enum.drop(parts, i + 1)
    end
  end
end
