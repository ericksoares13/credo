defmodule Credo.Smell.MacroFacts do
  @moduledoc """
  Shared facts about a `defmacro` for the *Unnecessary Macros* and
  *Large Code Generation by Macros* measures: parameters, `quote` blocks and
  every `unquote` inside them with its position.
  """

  alias Credo.Smell.AST

  @doc "Names of the macro parameters (defaults `\\\\` resolved, `_` ignored)."
  def params(macro_node) do
    macro_node
    |> AST.def_params()
    |> Enum.map(fn
      {:\\, _, [p, _default]} -> p
      p -> p
    end)
    |> Enum.flat_map(fn p -> p |> AST.vars() |> MapSet.to_list() end)
    |> Enum.reject(&String.starts_with?(Atom.to_string(&1), "_"))
  end

  @doc "`quote` nodes in the macro body (outermost only), as `{quote_node, opts, block}`."
  def quotes(macro_node) do
    macro_node
    |> AST.def_body()
    |> AST.collect(fn node, anc -> quote?(node) and not AST.inside?(anc, &quote?/1) end)
    |> Enum.map(fn {{:quote, _, args} = q, _} ->
      {opts, block} =
        case args do
          [opts, [do: block]] -> {opts, block}
          [[do: block]] -> {[], block}
          [kw] when is_list(kw) -> {Keyword.delete(kw, :do), Keyword.get(kw, :do)}
          _ -> {[], nil}
        end

      {q, opts, block}
    end)
  end

  def quote?({:quote, _, args}) when is_list(args), do: true
  def quote?(_), do: false

  @doc "Parameter names bound with `bind_quoted:` (they are used as values)."
  def bind_quoted_params(macro_node) do
    params = params(macro_node)

    macro_node
    |> quotes()
    |> Enum.flat_map(fn {_, opts, _} ->
      if Keyword.keyword?(opts), do: Keyword.get(opts, :bind_quoted, []), else: []
    end)
    |> List.wrap()
    |> Enum.flat_map(fn
      {_k, v} -> v |> AST.vars() |> MapSet.to_list()
      _ -> []
    end)
    |> Enum.filter(&(&1 in params))
  end

  @doc """
  Every `unquote(expr)`/`unquote_splicing(expr)` inside the quote blocks, as
  `%{node, expr, ancestors, splicing}`; `ancestors` stop at the quote block.
  """
  def unquotes(macro_node) do
    macro_node
    |> quotes()
    |> Enum.flat_map(fn {_, _, block} ->
      block
      |> AST.collect(fn node, _ ->
        match?({op, _, [_]} when op in [:unquote, :unquote_splicing], node)
      end)
      |> Enum.map(fn {{op, _, [expr]} = node, anc} ->
        %{node: node, expr: expr, ancestors: anc, splicing: op == :unquote_splicing}
      end)
    end)
  end

  @doc "Unquotes whose expression references some macro parameter."
  def param_unquotes(macro_node) do
    params = MapSet.new(params(macro_node))
    Enum.filter(unquotes(macro_node), fn u -> not MapSet.disjoint?(AST.vars(u.expr), params) end)
  end

  @doc "`true` if `unquote(param)` is the bare parameter (not `unquote(f(param))`)."
  def bare?(%{expr: expr}, params), do: AST.var?(expr) and AST.var_name(expr) in params

  @doc """
  `true` when the unquote is in *value* position: not a function name, not a
  call target, not inside a pattern (`=` left side, `->` head, `<-` left side,
  a definition head) and not a splice.
  """
  def value_position?(%{splicing: true}), do: false

  def value_position?(%{ancestors: anc}) do
    not Enum.any?(anc, fn
      {{op, _, _}, {:arg, 0}}
      when op in [:def, :defp, :defmacro, :defmacrop, :defguard, :defguardp, :=, :<-, :->] ->
        true

      {_call, :target} ->
        true

      {{:., _, _}, {:arg, 1}} ->
        true

      {{:var!, _, _}, _} ->
        true

      {{:@, _, _}, _} ->
        true

      _ ->
        false
    end)
  end

  @doc """
  `true` when the unquote is evaluated conditionally or lazily: inside the
  branches of `if`/`unless`/`case`/`cond`/`receive`/`with`/`try`/`for`, inside
  `fn` or `&`, or on the right of `&&`, `||`, `and`, `or`. The condition of an
  `if` and the subject of a `case` are evaluated eagerly and do not count.
  """
  def lazy_position?(%{ancestors: anc}) do
    Enum.any?(anc, fn
      {{op, _, args}, {:arg, i}} when op in [:if, :unless, :case] -> i == length(args) - 1
      {{op, _, _}, _} when op in [:cond, :receive, :try, :for, :fn, :&] -> true
      {{:with, _, args}, {:arg, i}} -> i > 0 or i == length(args) - 1
      {{op, _, [_, _]}, {:arg, 1}} when op in [:&&, :||, :and, :or] -> true
      _ -> false
    end)
  end
end
