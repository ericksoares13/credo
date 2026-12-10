defmodule Credo.Smell.Predicate.CompileTimeContext do
  @moduledoc """
  **CT – Compile-Time context** (new; widens the group's "value of `@attr`").

  The call runs when the module is compiled: in the value of a module
  attribute, in the module body outside any function, or in a `defmacro`
  outside its `quote` (which runs when the caller is compiled). It is false
  inside the body of a `def`/`defp`, inside a `quote`, and in configuration
  files (`config/`, `mix.exs`), where reading the environment is the point.
  """
  use Credo.Smell.Predicate,
    key: :ct,
    acronym: "CT",
    name: "Compile-Time context",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    anc = unit.ancestors

    cond do
      config_file?(Unit.filename(unit)) -> false
      AST.inside?(anc, &match?({:quote, _, _}, &1)) -> false
      AST.in_def_body?(anc, [:def, :defp]) -> false
      AST.in_def_body?(anc, [:defmacro, :defmacrop]) -> true
      true -> AST.inside?(anc, &match?({:defmodule, _, _}, &1))
    end
  end

  @doc "`true` for `mix.exs` and files under a `config/` directory."
  def config_file?(nil), do: false

  def config_file?(filename) do
    Path.basename(filename) == "mix.exs" or "config" in Enum.drop(Path.split(filename), -1)
  end
end
