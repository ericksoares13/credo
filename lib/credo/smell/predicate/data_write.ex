defmodule Credo.Smell.Predicate.DataWrite do
  @moduledoc """
  **WRT – WRiTe of data** (group, widened).

  The migration writes data, directly in `change/0`/`up/0`/`down/0` or in a
  private function they call (transitively): `Repo.insert*`, `update*`,
  `delete*` or `query!`/`query` on any `*Repo` module or on `repo()` (the
  `Ecto.Migration` idiom), `Ecto.Adapters.SQL.query!/3`, or `execute`/`query`
  with SQL whose first keyword is `INSERT`, `UPDATE` or `DELETE`, and
  `execute/1` given an anonymous function. The pipe form is handled because
  the function name is checked, not the arity.

  The group's rule looked only at the callbacks themselves; that is `WRT₀`
  (`Credo.Smell.Predicate.DataWriteDirect`).
  """
  use Credo.Smell.Predicate,
    key: :wrt,
    acronym: "WRT",
    name: "WRiTe of data",
    origin: :group,
    granularity: :module

  alias Credo.Smell.{AST, Migration}

  @writes ~w(insert insert! insert_all update update! update_all delete delete! delete_all insert_or_update insert_or_update!)a

  @impl true
  def compute(unit), do: writes?(Migration.reachable_bodies(unit.node))

  @doc "`true` if some of `bodies` writes data."
  def writes?(bodies), do: Enum.any?(bodies, &AST.any?(&1, fn n -> write?(n) end))

  defp write?({{:., _, [target, fun]}, _, args}) when is_atom(fun) and is_list(args) do
    cond do
      repo?(target) and fun in @writes ->
        true

      repo?(target) and fun in [:query, :query!] ->
        dml?(List.first(args))

      match?({:__aliases__, _, [:Ecto, :Adapters, :SQL]}, target) and fun in [:query, :query!] ->
        dml?(Enum.at(args, 1))

      true ->
        false
    end
  end

  defp write?({:execute, _, [{:fn, _, _} | _]}), do: true
  defp write?({:execute, _, [sql | _]}), do: dml?(sql)
  defp write?(_), do: false

  defp repo?({:__aliases__, _, parts}),
    do: parts |> List.last() |> Atom.to_string() |> String.ends_with?("Repo")

  defp repo?({:repo, _, args}) when args in [[], nil], do: true
  defp repo?(_), do: false

  defp dml?(sql),
    do:
      Enum.any?(
        Migration.sql_keywords(Migration.sql_text(sql)),
        &(&1 in ~w(INSERT UPDATE DELETE))
      )
end
