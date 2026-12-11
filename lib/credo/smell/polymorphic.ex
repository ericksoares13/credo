defmodule Credo.Smell.Polymorphic do
  @moduledoc """
  Shared facts for *Untested Polymorphic Behaviors*: protocol dispatch points
  and the parameters that reach them.
  """

  alias Credo.Smell.AST

  @doc """
  Protocol dispatch on `expr`: `to_string/1` (`String.Chars`), interpolation,
  `to_charlist/1` (`List.Chars`), `Enum.*`/`Stream.*` (`Enumerable`),
  `Enum.into/2` (`Collectable`), `Jason.encode*` (`Jason.Encoder`) and, with
  `inspect: true` (the group's list), `inspect/1`. Returns the dispatched
  arguments of a node (the pipe's left side included), or `[]`.
  """
  def dispatched(node, ancestors, opts \\ []) do
    args =
      case node do
        {fun, _, args} when fun in [:to_string, :to_charlist] and is_list(args) -> args
        {:inspect, _, args} when is_list(args) -> if(opts[:inspect], do: args, else: [])
        {:<<>>, _, parts} when is_list(parts) -> interpolated(parts)
        _ -> remote_dispatch(node)
      end

    case {args, ancestors} do
      {[], _} -> if(piped_dispatch?(node, opts), do: piped(ancestors), else: [])
      {args, _} -> args
    end
  end

  defp remote_dispatch(node) do
    case AST.remote_call(node) do
      {[:Kernel], fun, [a | _]} when fun in [:to_string, :to_charlist] -> [a]
      {[mod], _, [a | _]} when mod in [:Enum, :Stream] -> [a]
      {[:Jason], fun, [a | _]} when fun in [:encode, :encode!] -> [a]
      _ -> []
    end
  end

  # `x |> to_string()` / `x |> Enum.map(...)`: zero (or one) explicit argument
  defp piped_dispatch?({fun, _, []}, _opts) when fun in [:to_string, :to_charlist], do: true
  defp piped_dispatch?({:inspect, _, []}, opts), do: opts[:inspect] == true

  defp piped_dispatch?(node, _opts) do
    case AST.remote_call(node) do
      {[mod], _, _} when mod in [:Enum, :Stream] -> true
      {[:Jason], fun, []} when fun in [:encode, :encode!] -> true
      _ -> false
    end
  end

  defp piped([{{:|>, _, [lhs, _]}, {:arg, 1}} | _]), do: [lhs]
  defp piped(_), do: []

  defp interpolated(parts) do
    Enum.flat_map(parts, fn
      {:"::", _, [{{:., _, [Kernel, :to_string]}, _, [e]}, _]} -> [e]
      _ -> []
    end)
  end

  @doc "Untyped parameters of a clause: plain variables not restricted by a guard."
  def untyped_params(clause) do
    guard_vars =
      case AST.def_guard(clause) do
        nil -> MapSet.new()
        g -> AST.vars(g)
      end

    clause
    |> AST.def_params()
    |> Enum.map(fn
      {:\\, _, [p, _]} -> p
      p -> p
    end)
    |> Enum.filter(&(AST.var?(&1) and not AST.underscore_var?(&1)))
    |> Enum.map(&AST.var_name/1)
    |> Enum.reject(&MapSet.member?(guard_vars, &1))
  end

  @doc "`true` if `expr` is one of the parameters or a value read from one (`p.field`)."
  def from_params?(expr, params) do
    case expr do
      {name, _, ctx} when is_atom(name) and is_atom(ctx) -> name in params
      {{:., _, [target, f]}, _, []} when is_atom(f) -> from_params?(target, params)
      _ -> false
    end
  end
end
