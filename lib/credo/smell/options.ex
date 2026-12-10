defmodule Credo.Smell.Options do
  @moduledoc """
  Shared facts for *Alternative Return Types*: which parameters of a function
  clause are options or flags, and which local variables are read from them.
  """

  alias Credo.Smell.AST

  @doc """
  Names of the option parameters of a clause: a parameter with default
  `\\\\ []`, `\\\\ %{}`, `\\\\ false` or `\\\\ true`, restricted by an
  `is_list/1` or `is_boolean/1` guard, or passed as the first argument of a
  `Keyword.*` function in the body.
  """
  def params(def_node) do
    params = AST.def_params(def_node)
    guard = AST.def_guard(def_node)
    body = AST.def_body(def_node)

    Enum.flat_map(params, fn
      {:\\, _, [p, default]} when default in [[], false, true] -> var(p)
      {:\\, _, [p, {:%{}, _, []}]} -> var(p)
      p -> if guarded?(guard, p) or keyword_arg?(body, p), do: var(p), else: []
    end)
  end

  defp var(p), do: if(AST.var?(p) and not AST.underscore_var?(p), do: [AST.var_name(p)], else: [])

  defp guarded?(nil, _), do: false

  defp guarded?(guard, p) do
    AST.var?(p) and
      AST.any?(guard, fn
        {g, _, [v]} when g in [:is_list, :is_boolean] ->
          AST.var?(v) and AST.var_name(v) == AST.var_name(p)

        _ ->
          false
      end)
  end

  defp keyword_arg?(body, p) do
    AST.var?(p) and
      AST.any?(body, fn n ->
        case AST.remote_call(n) do
          {[:Keyword], _, [first | _]} ->
            AST.var?(first) and AST.var_name(first) == AST.var_name(p)

          _ ->
            false
        end
      end)
  end

  @doc """
  Option parameters plus the variables bound to a direct read of them in the
  body: `x = Keyword.get(opts, ...)`, `x = Map.get(opts, ...)`, `x = opts[:k]`.
  """
  def vars(def_node) do
    opts = MapSet.new(params(def_node))

    def_node
    |> AST.def_body()
    |> AST.collect(fn n, _ -> match?({:=, _, [_, _]}, n) end)
    |> Enum.reduce(opts, fn {{:=, _, [left, right]}, _}, acc ->
      if AST.var?(left) and option_read?(right, acc),
        do: MapSet.put(acc, AST.var_name(left)),
        else: acc
    end)
  end

  # a direct read of an option: Keyword.get/fetch(opts, ...), Map.get(opts, ...), opts[:k]
  defp option_read?({{:., _, [Access, :get]}, _, [v, _]}, opts),
    do: AST.var?(v) and AST.var_name(v) in opts

  defp option_read?(node, opts) do
    case AST.remote_call(node) do
      {[mod], fun, [v | _]}
      when mod in [:Keyword, :Map] and fun in [:get, :fetch, :fetch!, :get_lazy] ->
        AST.var?(v) and AST.var_name(v) in opts

      _ ->
        false
    end
  end

  @doc "`true` if `expr` reads one of the option variables in `opts`."
  def reads?(expr, opts) do
    not MapSet.disjoint?(AST.vars(expr), opts)
  end
end
