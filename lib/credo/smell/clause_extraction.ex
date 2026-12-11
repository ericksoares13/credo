defmodule Credo.Smell.ClauseExtraction do
  @moduledoc """
  Shared facts for *Complex Extractions in Clauses*: the clauses of a
  multi-clause function and how the variables bound in each head are used.

    * a **selector** is a head variable used in the guard;
    * a **body-only extraction** is a variable bound *inside a pattern* of the
      head (map, struct, tuple, list – not a plain parameter), not used in the
      guard, used in the body. Variables starting with `_` do not count.
  """

  alias Credo.Smell.AST

  @doc "Clauses (`def`/`defp` nodes) grouped by `{kind, name, arity}`, in source order."
  def functions(ast) do
    ast
    |> AST.collect(fn n, _ -> AST.def?(n, [:def, :defp]) and AST.def_name(n) != nil end)
    |> Enum.map(fn {d, _} -> d end)
    |> Enum.group_by(fn {op, _, _} = d -> {op, AST.def_name(d), AST.def_arity(d)} end)
    |> Enum.sort_by(fn {_, [{_, meta, _} | _]} -> meta[:line] || 0 end)
  end

  @doc "Names of the body-only extractions of a clause."
  def body_only(clause) do
    guard_vars = guard_vars(clause)
    body_vars = clause |> AST.def_body() |> AST.vars()

    clause
    |> extracted_vars()
    |> Enum.filter(&(MapSet.member?(body_vars, &1) and not MapSet.member?(guard_vars, &1)))
  end

  @doc "`true` if the clause selects on something in its head: a guard variable or a literal inside a pattern."
  def selects?(clause) do
    MapSet.size(guard_vars(clause)) > 0 or
      clause |> AST.def_params() |> Enum.any?(&literal_inside_pattern?/1)
  end

  defp guard_vars(clause) do
    case AST.def_guard(clause) do
      nil -> MapSet.new()
      guard -> AST.vars(guard)
    end
  end

  # variables bound inside a destructuring pattern (not a plain parameter, not `x = pattern`'s x)
  defp extracted_vars(clause) do
    clause
    |> AST.def_params()
    |> Enum.flat_map(fn
      {:\\, _, [p, _]} -> pattern_vars(p)
      p -> pattern_vars(p)
    end)
    |> Enum.reject(&String.starts_with?(Atom.to_string(&1), "_"))
    |> Enum.uniq()
  end

  defp pattern_vars({:=, _, [a, b]}), do: pattern_vars(a) ++ pattern_vars(b)

  defp pattern_vars(p) do
    if AST.var?(p), do: [], else: p |> AST.vars() |> MapSet.to_list()
  end

  # a literal somewhere inside a destructuring pattern (map/struct keys are not literals that select)
  defp literal_inside_pattern?(p), do: not AST.var?(p) and selector_literal?(p)

  defp selector_literal?(v) when is_atom(v) or is_binary(v) or is_number(v), do: true
  defp selector_literal?({:=, _, [a, b]}), do: selector_literal?(a) or selector_literal?(b)
  defp selector_literal?({:%, _, [_struct, map]}), do: selector_literal?(map)

  defp selector_literal?({:%{}, _, pairs}),
    do:
      Enum.any?(pairs, fn
        {_k, v} -> selector_literal?(v)
        _ -> false
      end)

  defp selector_literal?({:{}, _, elems}), do: Enum.any?(elems, &selector_literal?/1)
  defp selector_literal?({:<<>>, _, _} = b), do: AST.literal?(b)
  defp selector_literal?({:^, _, _}), do: true
  defp selector_literal?({a, b}), do: selector_literal?(a) or selector_literal?(b)
  defp selector_literal?(list) when is_list(list), do: Enum.any?(list, &selector_literal?/1)
  defp selector_literal?(_), do: false
end
