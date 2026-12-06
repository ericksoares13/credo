defmodule Credo.Smell.AST do
  @moduledoc """
  Generic AST helpers shared by the smell metrics and predicates.

  Nothing here knows about a specific smell. Rules about smells live in the
  metric/predicate modules (`Credo.Smell.Metric.*`, `Credo.Smell.Predicate.*`)
  and in the checks (`Credo.Check.Smell.*`).
  """

  @type ast :: Macro.t()
  @type slot :: {:arg, non_neg_integer()} | :target | {:elem, 0 | 1} | {:list, non_neg_integer()}
  @type ancestors :: [{ast, slot}]

  @def_ops [:def, :defp, :defmacro, :defmacrop]
  @fun_def_ops [:def, :defp]

  def def_ops, do: @def_ops
  def fun_def_ops, do: @fun_def_ops

  # ── Traversal with ancestors ────────────────────────────────────────────

  @doc """
  Walks `ast` depth-first calling `fun.(node, ancestors, acc)` for every node.

  `ancestors` is the path from the node up to the root, nearest parent first,
  as `{parent, slot}` pairs: `slot` says which child of `parent` the walk went
  into (`{:arg, i}`, `:target`, `{:elem, i}` or `{:list, i}`). This is what lets
  predicates tell a function head from its body, or a `case` subject from its
  branches.
  """
  @spec walk(ast, acc, (ast, ancestors, acc -> acc)) :: acc when acc: term()
  def walk(ast, acc, fun), do: do_walk(ast, [], acc, fun)

  defp do_walk(node, ancestors, acc, fun) do
    acc = fun.(node, ancestors, acc)

    node
    |> children()
    |> Enum.reduce(acc, fn {child, slot}, acc ->
      do_walk(child, [{node, slot} | ancestors], acc, fun)
    end)
  end

  @doc "Children of a node, with the slot each one occupies."
  @spec children(ast) :: [{ast, slot}]
  def children({form, _meta, args}) when is_atom(form) and is_list(args),
    do: args |> Enum.with_index() |> Enum.map(fn {a, i} -> {a, {:arg, i}} end)

  def children({form, _meta, args}) when is_list(args),
    do: [{form, :target} | children({:__call__, [], args})]

  def children({form, _meta, _ctx}) when not is_atom(form), do: [{form, :target}]
  def children({a, b}), do: [{a, {:elem, 0}}, {b, {:elem, 1}}]

  def children(list) when is_list(list),
    do: list |> Enum.with_index() |> Enum.map(fn {a, i} -> {a, {:list, i}} end)

  def children(_), do: []

  @doc "Collects every node of `ast` for which `pred.(node, ancestors)` is true, in source order."
  def collect(ast, pred) do
    ast
    |> walk([], fn node, anc, acc -> if pred.(node, anc), do: [{node, anc} | acc], else: acc end)
    |> Enum.reverse()
  end

  @doc "`true` if some node of `ast` satisfies `pred`."
  def any?(ast, pred) when is_function(pred, 1) do
    {_, found?} =
      Macro.prewalk(ast, false, fn
        node, false -> {node, pred.(node)}
        node, true -> {node, true}
      end)

    found?
  end

  @doc "Nearest ancestor matching `pred`, as `{node, slot, rest_of_ancestors}`, or `nil`."
  def nearest(ancestors, pred) do
    Enum.reduce_while(Enum.with_index(ancestors), nil, fn {{node, slot}, i}, _ ->
      if pred.(node), do: {:halt, {node, slot, Enum.drop(ancestors, i + 1)}}, else: {:cont, nil}
    end)
  end

  @doc "`true` if some ancestor matches `pred`."
  def inside?(ancestors, pred), do: Enum.any?(ancestors, fn {node, _} -> pred.(node) end)

  # ── Definitions ─────────────────────────────────────────────────────────

  @doc "`true` if `node` is a `def`/`defp`/`defmacro`/`defmacrop` (or only the given ops)."
  def def?(node, ops \\ @def_ops)
  def def?({op, _, [_ | _]}, ops), do: op in ops
  def def?(_, _), do: false

  @doc "Head of a definition, without the `when` guard."
  def def_head({_op, _, [{:when, _, [head | _]} | _]}), do: head
  def def_head({_op, _, [head | _]}), do: head

  @doc "Guard of a definition (`nil` when there is none)."
  def def_guard({_op, _, [{:when, _, [_head, guard]} | _]}), do: guard
  def def_guard(_), do: nil

  @doc "Name of a definition (atom), or `nil` for dynamic heads like `def unquote(name)()`."
  def def_name(def_node) do
    case def_head(def_node) do
      {name, _, args} when is_atom(name) and (is_list(args) or is_atom(args)) -> name
      _ -> nil
    end
  end

  @doc "Parameters (AST) of a definition."
  def def_params(def_node) do
    case def_head(def_node) do
      {_name, _, args} when is_list(args) -> args
      _ -> []
    end
  end

  def def_arity(def_node), do: length(def_params(def_node))

  @doc "Body of a definition (`nil` for bodiless heads such as `def f(a \\\\ 1)`)."
  def def_body({_op, _, [_head, opts]}) when is_list(opts), do: Keyword.get(opts, :do)
  def def_body(_), do: nil

  @doc "`true` when the nearest enclosing definition was entered through its body (not its head)."
  def in_def_body?(ancestors, ops \\ @def_ops) do
    case nearest(ancestors, &def?(&1, ops)) do
      {_def, {:arg, 1}, _} -> true
      _ -> false
    end
  end

  @doc "Nearest enclosing definition node (or `nil`)."
  def enclosing_def(ancestors, ops \\ @def_ops) do
    case nearest(ancestors, &def?(&1, ops)) do
      {node, _slot, _} -> node
      nil -> nil
    end
  end

  # ── Expressions ─────────────────────────────────────────────────────────

  @doc "Expressions of a body (`__block__` is flattened)."
  def block_exprs({:__block__, _, exprs}), do: exprs
  def block_exprs(nil), do: []
  def block_exprs(expr), do: [expr]

  @doc "Arms (`->` clauses) of a `do`/`else` block."
  def arms(clauses) when is_list(clauses), do: Enum.filter(clauses, &match?({:->, _, _}, &1))
  def arms(_), do: []

  @doc "Keyword options (`do:`, `else:`, ...) at the end of a block construct's arguments."
  def block_opts(args) when is_list(args) do
    case List.last(args) do
      opts when is_list(opts) -> if Keyword.keyword?(opts), do: opts, else: []
      _ -> []
    end
  end

  def block_opts(_), do: []

  @doc "Splits a `with` node into `{clauses, do_body, else_arms}`."
  def with_parts({:with, _, args}) when is_list(args) do
    opts = block_opts(args)
    clauses = if opts == [], do: args, else: Enum.drop(args, -1)
    {clauses, Keyword.get(opts, :do), arms(Keyword.get(opts, :else))}
  end

  @doc """
  If `node` is a remote call `Mod.fun(args)` (or `:erlang_mod.fun(args)`),
  returns `{module_parts, fun, args}`; `module_parts` is the alias path
  (`[:String]`, `[:Ecto, :Migration]`) or `[:erlang]` for an Erlang module.
  """
  def remote_call({{:., _, [{:__aliases__, _, mods}, fun]}, _, args})
      when is_atom(fun) and is_list(args) do
    if Enum.all?(mods, &is_atom/1), do: {mods, fun, args}, else: nil
  end

  def remote_call({{:., _, [mod, fun]}, _, args})
      when is_atom(mod) and is_atom(fun) and is_list(args),
      do: {[mod], fun, args}

  def remote_call(_), do: nil

  @doc "`true` if `node` is a remote call to `mod.fun` (`funs` may be a list)."
  def remote_call?(node, mod, funs) do
    funs = List.wrap(funs)

    case remote_call(node) do
      {^mod, fun, _} -> fun in funs
      _ -> false
    end
  end

  @doc "If `node` is a local call `fun(args)` returns `{fun, args}`."
  def local_call({name, _, args}) when is_atom(name) and is_list(args) do
    if special_form?(name), do: nil, else: {name, args}
  end

  def local_call(_), do: nil

  @special ~w(__block__ __aliases__ __MODULE__ __ENV__ __CALLER__ __DIR__ __STACKTRACE__
              -> = | :: . <<>> {} % %{} & ^ @ fn when quote unquote unquote_splicing
              case cond if unless with for receive try def defp defmacro defmacrop defmodule)a

  defp special_form?(name), do: name in @special

  @doc "`true` if `node` is a variable reference."
  def var?({name, meta, ctx}) when is_atom(name) and is_list(meta) and is_atom(ctx), do: true
  def var?(_), do: false

  def var_name({name, _, ctx}) when is_atom(name) and is_atom(ctx), do: name
  def var_name(_), do: nil

  @doc "`true` for `_` and `_name` variables."
  def underscore_var?({name, _, ctx}) when is_atom(name) and is_atom(ctx),
    do: String.starts_with?(Atom.to_string(name), "_")

  def underscore_var?(_), do: false

  @doc "Names of the variables referenced anywhere in `ast`."
  def vars(ast) do
    {_, acc} =
      Macro.prewalk(ast, MapSet.new(), fn
        # `@attr` is not a variable: do not descend into it
        {:@, _, _}, acc -> {nil, acc}
        node, acc -> if var?(node), do: {node, MapSet.put(acc, var_name(node))}, else: {node, acc}
      end)

    acc
  end

  @doc """
  `true` if `ast` is a compile-time literal: numbers, atoms, strings without
  interpolation, and lists/tuples/maps/keyword lists made only of literals.
  """
  def literal?(ast) when is_number(ast) or is_atom(ast) or is_binary(ast), do: true
  def literal?(list) when is_list(list), do: Enum.all?(list, &literal?/1)
  def literal?({a, b}), do: literal?(a) and literal?(b)
  def literal?({:{}, _, elems}) when is_list(elems), do: Enum.all?(elems, &literal?/1)
  def literal?({:%{}, _, pairs}) when is_list(pairs), do: Enum.all?(pairs, &literal?/1)
  def literal?({:__block__, _, [single]}), do: literal?(single)

  def literal?({sigil, _, [{:<<>>, _, parts}, _mods]}) when is_atom(sigil) do
    String.starts_with?(Atom.to_string(sigil), "sigil_") and Enum.all?(parts, &is_binary/1)
  end

  def literal?({:<<>>, _, parts}) when is_list(parts), do: Enum.all?(parts, &is_binary/1)
  def literal?(_), do: false

  @doc "`true` for a module attribute read (`@name`)."
  def attr_read?({:@, _, [{name, _, ctx}]}) when is_atom(name) and is_atom(ctx), do: true
  def attr_read?(_), do: false

  # ── Modules ─────────────────────────────────────────────────────────────

  @doc """
  Module definitions found in `ast`, in source order, with nesting resolved:
  `defmodule A do defmodule B` yields `[:A]` and `[:A, :B]`.

  Each entry is a map with `:name` (full alias path), `:written` (the alias as
  written), `:node`, `:line` and `:branch` (a term identifying the enclosing
  conditional branch, so alternative definitions under `if`/`case` can be told
  apart). Dynamic names (`defmodule unquote(x)`) are skipped; `__MODULE__.X`
  is resolved against the enclosing module.
  """
  def modules(ast) do
    ast
    |> walk([], fn
      {:defmodule, meta, [alias_ast | _]} = node, anc, acc ->
        enclosing =
          anc
          |> Enum.filter(fn {n, _} -> match?({:defmodule, _, _}, n) end)
          |> Enum.map(fn {n, _} -> n end)

        with written when is_list(written) <- alias_parts(alias_ast, nil),
             {:ok, full} <- full_name(enclosing, written) do
          [
            %{name: full, written: written, node: node, line: meta[:line], branch: branch_of(anc)}
            | acc
          ]
        else
          _ -> acc
        end

      _node, _anc, acc ->
        acc
    end)
    |> Enum.reverse()
  end

  defp full_name(enclosing, written) do
    Enum.reduce_while(Enum.reverse(enclosing), {:ok, []}, fn {:defmodule, _, [a | _]},
                                                             {:ok, prefix} ->
      case alias_parts(a, prefix) do
        parts when is_list(parts) -> {:cont, {:ok, resolve_prefix(prefix, parts)}}
        _ -> {:halt, :dynamic}
      end
    end)
    |> case do
      {:ok, prefix} -> {:ok, resolve_prefix(prefix, written)}
      other -> other
    end
  end

  defp resolve_prefix(prefix, [:__MODULE__ | rest]), do: prefix ++ rest
  defp resolve_prefix(_prefix, [:"Elixir" | rest]), do: rest
  defp resolve_prefix(prefix, parts), do: prefix ++ parts

  @doc "Alias path of an alias AST (`Foo.Bar` → `[:Foo, :Bar]`), or `nil`."
  def alias_parts({:__aliases__, _, [{:__MODULE__, _, _} | rest]}, _prefix) do
    if Enum.all?(rest, &is_atom/1), do: [:__MODULE__ | rest], else: nil
  end

  def alias_parts({:__aliases__, _, parts}, _prefix) do
    if Enum.all?(parts, &is_atom/1), do: parts, else: nil
  end

  def alias_parts(atom, _prefix) when is_atom(atom) and atom not in [nil, true, false] do
    case Atom.to_string(atom) do
      "Elixir." <> rest -> rest |> String.split(".") |> Enum.map(&String.to_atom/1)
      _ -> nil
    end
  end

  def alias_parts(_, _), do: nil

  # A module defined inside `if/unless/case/cond` branches is an alternative
  # definition; we identify the branch by the chain of conditional ancestors and
  # the slot taken in each of them.
  defp branch_of(ancestors) do
    ancestors
    |> Enum.filter(fn
      {{op, _, _}, _} when op in [:if, :unless, :case, :cond] -> true
      {{key, _}, _} when key in [:do, :else] -> true
      {{:->, _, _}, _} -> true
      _ -> false
    end)
    |> Enum.map(fn
      {{op, meta, _}, slot} when is_atom(op) -> {op, meta[:line], meta[:column], slot}
      {{key, _}, _} when is_atom(key) -> key
      {{:->, meta, _}, _} -> {:arm, meta[:line], meta[:column]}
    end)
  end

  # ── Lines ───────────────────────────────────────────────────────────────

  @doc """
  First and last line touched by `ast`, considering every line found in the
  node metadata (`line`, `end:`, `closing:`, `end_of_expression:` ...), which
  Credo provides because it parses with `token_metadata: true`.
  """
  def line_span({_, meta, _} = ast) when is_list(meta) do
    first = Keyword.get(meta, :line, 0)

    {_, last} =
      Macro.prewalk(ast, first, fn
        {_, m, _} = n, max when is_list(m) -> {n, max(max, meta_max_line(m))}
        n, max -> {n, max}
      end)

    {first, max(first, last)}
  end

  def line_span(_), do: {0, 0}

  defp meta_max_line(meta) do
    Enum.reduce(meta, 0, fn
      {:line, n}, max when is_integer(n) ->
        max(max, n)

      {_key, sub}, max when is_list(sub) ->
        if Keyword.keyword?(sub), do: max(max, meta_max_line(sub)), else: max

      _, max ->
        max
    end)
  end

  @doc """
  Effective lines of code of `ast` (blank lines and comment-only lines are not
  counted). `lines` is `Credo.SourceFile.lines/1`.
  """
  def loc(ast, lines) do
    {first, last} = line_span(ast)

    lines
    |> Enum.slice(max(first - 1, 0), max(last - first + 1, 0))
    |> Enum.count(fn {_no, text} ->
      trimmed = String.trim(text)
      trimmed != "" and not String.starts_with?(trimmed, "#")
    end)
  end

  @doc "Approximate size of `ast` in nodes (used where LOC depends on formatting)."
  def node_count(ast) do
    {_, n} = Macro.prewalk(ast, 0, fn node, n -> {node, n + 1} end)
    n
  end
end
