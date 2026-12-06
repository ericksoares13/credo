defmodule Credo.Smell.AtomCreation do
  @moduledoc """
  Shared facts for the *Dynamic Atom Creation* measures: which calls create
  atoms, and what their effective argument is (including the pipe form
  `id |> String.to_atom()`, whose call node has zero arguments in the AST).
  """

  alias Credo.Smell.AST

  # {module path, function, arities, index of the argument the atom comes from}
  @calls [
    {[:String], :to_atom, [1], 0},
    {[:List], :to_atom, [1], 0},
    {[:erlang], :binary_to_atom, [1, 2], 0},
    {[:erlang], :list_to_atom, [1], 0},
    {[:Module], :concat, [1, 2], :all},
    {[:Jason], :decode, [2], 0},
    {[:Jason], :decode!, [2], 0},
    {[:Poison], :decode, [2], 0},
    {[:Poison], :decode!, [2], 0}
  ]

  @doc """
  If `node` (at `ancestors`) is an atom-creating call, returns
  `%{mod, fun, args, source}` where `args` are the effective arguments (the
  piped value included) and `source` the arguments the atom is made from.
  """
  def call({:&, _, [{:/, _, [{{:., _, _}, _, []} = target, arity]}]}, _ancestors)
      when is_integer(arity) do
    # capture: `Enum.map(list, &String.to_atom/1)` – the argument is whatever the
    # higher-order function passes, never a literal
    with {mod, fun, []} <- AST.remote_call(target),
         {_, _, _, src} when src != :all <-
           Enum.find(@calls, fn {m, f, arities, _} ->
             m == mod and f == fun and arity in arities
           end),
         false <- mod in [[:Jason], [:Poison]] do
      %{
        mod: mod,
        fun: fun,
        args: [],
        explicit: [],
        source: [{:captured_argument, [], nil}],
        interpolated: false,
        capture: true
      }
    else
      _ -> nil
    end
  end

  def call(node, ancestors) do
    with {mod, fun, explicit} <- AST.remote_call(node),
         args = effective_args(explicit, ancestors),
         {_, _, _, src} <-
           Enum.find(@calls, fn {m, f, arities, _} ->
             m == mod and f == fun and length(args) in arities
           end),
         true <- decoder_with_atom_keys?(mod, args) do
      source = if src == :all, do: module_concat_parts(args), else: [Enum.at(args, src)]

      %{
        mod: mod,
        fun: fun,
        args: args,
        explicit: explicit,
        source: source,
        interpolated: interpolated?(node),
        capture: false
      }
    else
      _ -> nil
    end
  end

  defp effective_args(explicit, [{{:|>, _, [lhs, _]}, {:arg, 1}} | _]), do: [lhs | explicit]
  defp effective_args(explicit, _), do: explicit

  # Jason/Poison only create atoms with `keys: :atoms` (`:atoms!` reuses existing atoms)
  defp decoder_with_atom_keys?(mod, [_data, opts]) when mod in [[:Jason], [:Poison]],
    do: Keyword.keyword?(opts) and Keyword.get(opts, :keys) == :atoms

  defp decoder_with_atom_keys?(_, _), do: true

  defp module_concat_parts([list]) when is_list(list), do: list
  defp module_concat_parts(args), do: args

  defp interpolated?({{:., _, [:erlang, :binary_to_atom]}, meta, _}),
    do: Keyword.has_key?(meta, :delimiter)

  defp interpolated?(_), do: false

  @doc """
  `true` if `ast` is fixed at compile time: literals, aliases, `__MODULE__`,
  module attributes, and interpolations / `<>` / calls to pure standard-library
  modules made only of those.
  """
  def static?(ast) do
    cond do
      AST.literal?(ast) -> true
      AST.attr_read?(ast) -> true
      match?({:__aliases__, _, _}, ast) -> true
      match?({:__MODULE__, _, ctx} when is_atom(ctx), ast) -> true
      true -> static_compound?(ast)
    end
  end

  @pure [[:String], [:Atom], [:Integer], [:Kernel], [:Macro], [:Enum], [:List], [:Module]]

  @doc """
  `true` if the value is derived from an atom that already exists – it goes
  through `Module.split/1`, `Atom.to_string/1` or `inspect/1` (e.g.
  `module |> Module.split() |> List.last() |> String.to_atom()`): the set of
  atoms it can produce is bounded by atoms already in the table.
  """
  def derived_from_existing_atom?(ast) do
    AST.any?(ast, fn n ->
      AST.remote_call?(n, [:Module], :split) or AST.remote_call?(n, [:Atom], :to_string) or
        match?({:inspect, _, [_ | _]}, n)
    end)
  end

  defp static_compound?({:<<>>, _, parts}) when is_list(parts) do
    Enum.all?(parts, fn
      b when is_binary(b) -> true
      {:"::", _, [{{:., _, [Kernel, :to_string]}, _, [inner]}, _]} -> static?(inner)
      {:"::", _, [inner, _]} -> static?(inner)
      _ -> false
    end)
  end

  defp static_compound?({:<>, _, [a, b]}), do: static?(a) and static?(b)
  defp static_compound?(list) when is_list(list), do: Enum.all?(list, &static?/1)
  defp static_compound?({:{}, _, elems}), do: Enum.all?(elems, &static?/1)
  defp static_compound?({a, b}), do: static?(a) and static?(b)

  defp static_compound?(node) do
    case AST.remote_call(node) do
      {mod, _fun, [_ | _] = args} when mod in @pure -> Enum.all?(args, &static?/1)
      _ -> false
    end
  end
end
