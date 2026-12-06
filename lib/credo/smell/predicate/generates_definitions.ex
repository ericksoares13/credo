defmodule Credo.Smell.Predicate.GeneratesDefinitions do
  @moduledoc """
  **GEN – GENerates definitions** (new; exclusion).

  The quote injects definitions or directives into the caller: `def`, `defp`,
  `defmacro(p)`, `defguard(p)`, `defdelegate`, `defstruct`, `defexception`,
  `defimpl`, `defprotocol`, `defmodule`, `import`, `alias`, `require`, `use`,
  or a module attribute.
  """
  use Credo.Smell.Predicate,
    key: :gen,
    acronym: "GEN",
    name: "GENerates definitions",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @gen ~w(def defp defmacro defmacrop defguard defguardp defdelegate defstruct defexception
          defimpl defprotocol defmodule defoverridable import alias require use @)a

  @impl true
  def compute(unit) do
    unit.node
    |> MacroFacts.quotes()
    |> Enum.any?(fn {_, _, block} -> AST.any?(block, &match?({op, _, args} when op in @gen and is_list(args), &1)) end)
  end
end
