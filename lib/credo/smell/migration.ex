defmodule Credo.Smell.Migration do
  @moduledoc """
  Shared facts about Ecto migrations for *Data Manipulation by Migration*:
  the migration callbacks, the private functions they reach and how SQL
  strings are classified (by the first keyword of each statement, after
  removing comments, so `CREATE TRIGGER ... AFTER UPDATE` is structural).
  """

  alias Credo.Smell.AST

  @callbacks [:change, :up, :down]

  @doc "`true` if the module body has `use Ecto.Migration`."
  def migration?(module_node) do
    AST.any?(module_node, &match?({:use, _, [{:__aliases__, _, [:Ecto, :Migration]} | _]}, &1))
  end

  @doc "Bodies of `change/0`, `up/0` and `down/0`."
  def callback_bodies(module_node) do
    module_node
    |> AST.collect(fn n, _ -> AST.def?(n, [:def]) and AST.def_name(n) in @callbacks end)
    |> Enum.map(fn {d, _} -> AST.def_body(d) end)
  end

  @doc """
  Bodies of the callbacks plus the bodies of the private functions of the
  module they call, transitively.
  """
  def reachable_bodies(module_node) do
    privates =
      module_node
      |> AST.collect(fn n, _ -> AST.def?(n, [:defp]) end)
      |> Enum.group_by(fn {d, _} -> AST.def_name(d) end, fn {d, _} -> AST.def_body(d) end)

    reach(callback_bodies(module_node), privates, MapSet.new(), [])
  end

  defp reach([], _privates, _seen, acc), do: acc

  defp reach([body | rest], privates, seen, acc) do
    called =
      body
      |> AST.collect(fn n, _ -> AST.local_call(n) != nil end)
      |> Enum.map(fn {{name, _, _}, _} -> name end)
      |> Enum.filter(&(Map.has_key?(privates, &1) and not MapSet.member?(seen, &1)))
      |> Enum.uniq()

    seen = Enum.reduce(called, seen, &MapSet.put(&2, &1))
    reach(rest ++ Enum.flat_map(called, &privates[&1]), privates, seen, [body | acc])
  end

  @doc "First keyword of each SQL statement of a string (upcased)."
  def sql_keywords(sql) when is_binary(sql) do
    sql
    |> String.replace(~r/--[^\n]*/, "")
    |> String.replace(~r{/\*.*?\*/}s, "")
    |> String.split(";")
    |> Enum.map(
      &(&1
        |> String.trim()
        |> String.split(~r/\s+/, parts: 2)
        |> hd()
        |> String.upcase())
    )
    |> Enum.reject(&(&1 == ""))
  end

  def sql_keywords(_), do: []

  @doc "SQL text of a string literal or heredoc (`nil` with interpolation)."
  def sql_text(b) when is_binary(b), do: b

  def sql_text({:<<>>, _, parts}),
    do:
      if(Enum.all?(parts, &is_binary/1),
        do: Enum.join(parts),
        else: Enum.join(Enum.filter(parts, &is_binary/1))
      )

  def sql_text(_), do: nil
end
