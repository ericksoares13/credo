defmodule Credo.Smell.MessageSend do
  @moduledoc """
  Shared facts for *Large Messages*: calls that copy a value to another
  process, the message they send and where its values come from.
  """

  alias Credo.Smell.AST

  @doc """
  If `node` sends a message, returns its message expression: `send/2`,
  `Process.send/3`, `Process.send_after/3`, `GenServer.call/2,3`,
  `GenServer.cast/2`.
  """
  def message(node) do
    case node do
      {:send, _, [_dest, msg]} ->
        msg

      _ ->
        case AST.remote_call(node) do
          {[:Kernel], :send, [_, msg]} -> msg
          {[:Process], fun, [_, msg | _]} when fun in [:send, :send_after] -> msg
          {[:GenServer], fun, [_, msg | _]} when fun in [:call, :cast] -> msg
          _ -> nil
        end
    end
  end

  @doc "Variables carried by the message (the tag atoms and literals are not values)."
  def carried_vars(msg), do: msg |> AST.vars() |> MapSet.to_list()

  @doc "Last expression bound to each variable in a clause body (`var = expr`)."
  def bindings(clause), do: Credo.Smell.Flow.bindings(AST.def_body(clause))

  @list_funs ~w(map filter reject flat_map sort sort_by to_list concat zip chunk_every uniq take drop into with_index group_by)a

  @doc "`true` if `expr` produces a collection: `Enum`/`Stream` collection functions, `for`, `Map.new`, `List.duplicate`, `Repo.all`."
  def collection_producer?(expr) do
    AST.any?(expr, fn n ->
      match?({:for, _, _}, n) or
        case AST.remote_call(n) do
          {[mod], fun, _} when mod in [:Enum, :Stream] -> fun in @list_funs
          {[:Map], :new, _} -> true
          {[:List], :duplicate, _} -> true
          {mods, :all, _} -> repo?(mods)
          _ -> false
        end
    end)
  end

  @binary_mods [[:File], [:crypto], [:String], [:Base], [:Jason]]

  @doc "`true` if `expr` produces a binary (`File.read!`, `:crypto.*`, `String.*`): large binaries are shared, not copied."
  def binary_producer?(expr) do
    case AST.remote_call(unpipe(expr)) do
      {mod, _, _} -> mod in @binary_mods
      nil -> false
    end
  end

  @data ~w(Map Enum List Keyword MapSet String Integer Float Kernel Date DateTime NaiveDateTime Time Access Tuple Stream Logger IO Process)a

  @doc """
  `true` if `expr` loads data from another module of the application (a call
  to a module outside the standard library, such as `SubscriberRepo.list_by_segment/1`).
  """
  def loaded?(expr) do
    case AST.remote_call(unpipe(expr)) do
      {[mod | _], _, _} when is_atom(mod) ->
        mod not in @data and not String.match?(Atom.to_string(mod), ~r/^[a-z]/)

      _ ->
        false
    end
  end

  @doc """
  `expr` plus, one hop away, the bodies of the local functions of the file it
  calls (`snapshot = load_snapshot(id)` → the body of `load_snapshot/1`).
  """
  def with_local_bodies(expr, file_ast) do
    called =
      expr
      |> AST.collect(fn n, _ -> AST.local_call(n) != nil end)
      |> Enum.map(fn {{name, _, args}, _} -> {name, length(args)} end)
      |> MapSet.new()

    bodies =
      if MapSet.size(called) == 0 do
        []
      else
        file_ast
        |> AST.collect(fn n, _ ->
          AST.def?(n, [:def, :defp]) and
            MapSet.member?(called, {AST.def_name(n), AST.def_arity(n)})
        end)
        |> Enum.map(fn {d, _} -> AST.def_body(d) end)
      end

    [expr | bodies]
  end

  defp unpipe({:|>, _, [_, call]}), do: unpipe(call)
  defp unpipe(expr), do: expr

  defp repo?(mods),
    do: mods != [] and mods |> List.last() |> Atom.to_string() |> String.ends_with?("Repo")
end
