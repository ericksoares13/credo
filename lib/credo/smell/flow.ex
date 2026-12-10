defmodule Credo.Smell.Flow do
  @moduledoc """
  Shared facts about values flowing through a function body: which
  expressions are in *return position* and what *shape* a value has.
  """

  alias Credo.Smell.AST

  @branching [:case, :cond, :if, :unless, :with, :receive, :try]

  @doc """
  Expressions in return position of `body`: the last expression of a block;
  through `case`/`cond`/`if`/`unless`/`with`/`receive`/`try`, the last
  expression of each branch. Each result is `{expr, branchings}`, where
  `branchings` is the chain of branching nodes (outermost first) it went through.
  """
  def returns(body), do: returns(body, [])

  defp returns(body, chain) do
    case List.last(AST.block_exprs(body)) do
      {op, _, args} = node when op in @branching and is_list(args) ->
        node |> branch_bodies() |> Enum.flat_map(&returns(&1, chain ++ [node]))

      nil ->
        []

      expr ->
        [{expr, chain}]
    end
  end

  @doc "Bodies of the branches of a branching node."
  def branch_bodies({op, _, args}) when op in [:if, :unless] do
    opts = AST.block_opts(args)
    [Keyword.get(opts, :do), Keyword.get(opts, :else)]
  end

  def branch_bodies({:with, _, _} = node) do
    {_, do_body, else_arms} = AST.with_parts(node)
    [do_body | Enum.map(else_arms, &arm_body/1)]
  end

  def branch_bodies({op, _, args}) do
    opts = AST.block_opts(args)

    [:do, :else, :after, :rescue, :catch]
    |> Enum.flat_map(fn key ->
      case Keyword.get(opts, key) do
        nil ->
          []

        clauses when is_list(clauses) ->
          if op == :try and key == :do,
            do: [clauses],
            else: Enum.map(AST.arms(clauses), &arm_body/1)

        body ->
          [body]
      end
    end)
  end

  defp arm_body({:->, _, [_, body]}), do: body

  @doc "The subject or condition of a branching node (`nil` for `cond`/`receive`)."
  def condition({op, _, [cond | _]}) when op in [:case, :if, :unless], do: cond
  def condition(_), do: nil

  @list_funs ~w(map filter reject sort sort_by to_list concat zip flat_map take drop uniq reverse chunk_every into with_index)a
  @map_funs ~w(new put merge from_struct take drop update!)a

  @doc """
  Shape of a returned value: `{:ok, payload}` (`{:ok_tuple, shape of payload}`), other tagged tuples
  (`{:status, tag}`: `{:error, _}`, `{:stop, _}`...), other tuples, list, map,
  struct, binary, number, boolean, `nil`, atom (a bare `:ok` is an atom, not
  `{:ok, _}`); `:unknown` when it cannot be inferred. A variable takes the shape of the expression bound to it in
  `bindings` (see `bindings/1`).
  """
  def shape(expr, bindings) do
    case expr do
      {:ok, payload} ->
        {:ok_tuple, shape(payload, bindings)}

      {name, _, ctx} when is_atom(name) and is_atom(ctx) ->
        case Map.fetch(bindings, name) do
          {:ok, bound} -> shape(bound, Map.delete(bindings, name))
          :error -> :unknown
        end

      other ->
        shape(other)
    end
  end

  @doc "Last expression bound to each variable in `body` (`var = expr`)."
  def bindings(body) do
    body
    |> AST.collect(fn n, _ -> match?({:=, _, [{_, _, ctx}, _]} when is_atom(ctx), n) end)
    |> Enum.reduce(%{}, fn {{:=, _, [var, expr]}, _}, acc ->
      if AST.var?(var), do: Map.put(acc, AST.var_name(var), expr), else: acc
    end)
  end

  def shape({:__block__, _, [e]}), do: shape(e)
  def shape({:ok, payload}), do: {:ok_tuple, shape(payload)}
  def shape({:{}, _, [:ok | _]}), do: {:ok_tuple, :unknown}
  def shape({tag, _}) when is_atom(tag), do: {:status, tag}
  def shape({:{}, _, [tag | _]}) when is_atom(tag), do: {:status, tag}
  def shape({_, _}), do: {:tuple, 2}
  def shape({:{}, _, elems}) when is_list(elems), do: {:tuple, length(elems)}
  def shape({:%, _, [struct, _]}), do: {:struct, Macro.to_string(struct)}
  def shape({:%{}, _, _}), do: :map
  def shape({:<<>>, _, _}), do: :binary
  def shape(list) when is_list(list), do: :list
  def shape(b) when is_binary(b), do: :binary
  def shape(n) when is_number(n), do: :number
  def shape(b) when is_boolean(b), do: :boolean
  def shape(nil), do: nil
  def shape(a) when is_atom(a), do: {:atom, a}
  def shape({:|>, _, [_, call]}), do: shape(call)
  def shape({:++, _, [_, _]}), do: :list

  def shape(node) do
    case AST.remote_call(node) do
      {[mod], fun, _} when mod in [:Enum, :Stream, :List] and fun in @list_funs ->
        :list

      {[:Enum], fun, _} when fun in [:sum, :count, :reduce] ->
        :number

      {[:Enum], fun, _} when fun in [:group_by, :frequencies] ->
        :map

      {[:Decimal], fun, _} when fun in [:to_integer, :to_float] ->
        :number

      {[:Decimal], _, _} ->
        {:struct, "Decimal"}

      {mods, fun, _} when fun in [:all, :preload] ->
        if(repo?(mods), do: :list, else: :unknown)

      {[:Map], fun, _} when fun in @map_funs ->
        :map

      {[:String], fun, _}
      when fun not in [:split, :graphemes, :codepoints, :to_integer, :to_float, :to_atom] ->
        :binary

      _ ->
        :unknown
    end
  end

  defp repo?(mods),
    do: mods != [] and mods |> List.last() |> Atom.to_string() |> String.ends_with?("Repo")
end
