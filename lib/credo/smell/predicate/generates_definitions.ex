defmodule Credo.Smell.Predicate.GeneratesDefinitions do
  @moduledoc """
  **GEN – GENerates definitions** (new; exclusion).

  The quote injects definitions or directives into the caller: `def`, `defp`,
  `defmacro(p)`, `defguard(p)`, `defdelegate`, `defstruct`, `defexception`,
  `defimpl`, `defprotocol`, `defmodule`, `import`, `alias`, `require`, `use`,
  or a module attribute *definition* (`@name value`).

  Reading an attribute (`@name`) inside the quote does not count: on
  ExSmell-Gold, 17 positives read an attribute in the quote, and reading does
  not inject anything into the caller.
  """
  use Credo.Smell.Predicate,
    key: :gen,
    acronym: "GEN",
    name: "GENerates definitions",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @gen ~w(def defp defmacro defmacrop defguard defguardp defdelegate defstruct defexception
          defimpl defprotocol defmodule defoverridable import alias require use)a

  @impl true
  def compute(unit) do
    unit.node
    |> MacroFacts.quotes()
    |> Enum.any?(fn {_, _, block} -> AST.any?(block, &generates?/1) end)
  end

  defp generates?({op, _, args}) when op in @gen and is_list(args), do: true
  defp generates?({:@, _, [{name, _, [_value]}]}) when is_atom(name), do: true
  defp generates?(_), do: false
end
