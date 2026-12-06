defmodule Credo.Smell.Predicate.RuntimeContext do
  @moduledoc """
  **RT – Runtime context** (new).

  True when the unit runs at runtime: it is inside the *body* of a `def` or
  `defp` (not in the head, as in `def unquote(String.to_atom(name))()`), not
  inside `quote`/`unquote`, not in the module body or a `defmacro` outside a
  quote, and not in a configuration file (`config/`, `mix.exs`).
  """
  use Credo.Smell.Predicate,
    key: :rt,
    acronym: "RT",
    name: "Runtime context",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    anc = unit.ancestors

    AST.in_def_body?(anc) and
      AST.enclosing_def(anc) |> AST.def?([:def, :defp]) and
      not AST.inside?(
        anc,
        &match?({op, _, _} when op in [:quote, :unquote, :unquote_splicing], &1)
      ) and
      not config_file?(Unit.filename(unit))
  end

  @doc "`true` for `mix.exs` and files under a `config/` directory."
  def config_file?(nil), do: false

  def config_file?(filename) do
    parts = Path.split(filename)
    Path.basename(filename) == "mix.exs" or "config" in Enum.drop(parts, -1)
  end
end
