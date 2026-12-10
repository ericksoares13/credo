defmodule Credo.Smell.Predicate.StructuralChange do
  @moduledoc """
  **STR – STRuctural change** (group).

  `change/0`, `up/0` or `down/0` changes the schema: `create`, `alter`,
  `drop`, `rename`, `create_if_not_exists`, `drop_if_exists` (tables,
  indexes, constraints), `add`/`remove`/`modify`, or `execute` with SQL whose
  first keyword is `CREATE`, `ALTER` or `DROP`.
  """
  use Credo.Smell.Predicate,
    key: :str,
    acronym: "STR",
    name: "STRuctural change",
    origin: :group,
    granularity: :module

  alias Credo.Smell.{AST, Migration}

  @ddl ~w(create alter drop rename create_if_not_exists drop_if_exists add remove modify add_if_not_exists remove_if_exists)a

  @impl true
  def compute(unit) do
    unit.node
    |> Migration.callback_bodies()
    |> Enum.any?(fn body ->
      AST.any?(body, fn
        {op, _, [_ | _]} when op in @ddl ->
          true

        {:execute, _, [sql | _]} ->
          Enum.any?(
            Migration.sql_keywords(Migration.sql_text(sql)),
            &(&1 in ~w(CREATE ALTER DROP))
          )

        _ ->
          false
      end)
    end)
  end
end
