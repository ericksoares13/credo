defmodule Credo.Smell.MapAccess do
  @moduledoc """
  Shared facts for *Accessing Non-Existent Map/Struct Fields*: dynamic access
  with a literal atom key (`var[:key]`, `Map.get(var, :key)`) and the scope it
  happens in (the enclosing function clause).
  """

  alias Credo.Smell.AST

  @doc "If `node` is `var[:key]` or `Map.get(var, :key)`, returns `{var_name, key}`."
  def dynamic_access({{:., _, [Access, :get]}, _, [var, key]}), do: pair(var, key)

  def dynamic_access({{:., _, [{:__aliases__, _, [:Map]}, :get]}, _, [var, key]}),
    do: pair(var, key)

  def dynamic_access(_), do: nil

  defp pair(var, key) when is_atom(key) and not is_nil(key) and not is_boolean(key) do
    if AST.var?(var), do: {AST.var_name(var), key}, else: nil
  end

  defp pair(_, _), do: nil

  @doc "The enclosing function clause (or the whole module/file) of a unit."
  def scope(ancestors) do
    AST.enclosing_def(ancestors) ||
      case List.last(ancestors) do
        {root, _} -> root
        nil -> nil
      end
  end

  @doc "`true` if `node` binds or matches `name` against `pattern_pred` (`p = name`, `name = p`, head params)."
  def matched_with?(scope, name, pattern_pred) do
    in_body =
      AST.any?(scope, fn
        {:=, _, [left, right]} ->
          (var_named?(right, name) and pattern_pred.(left)) or
            (var_named?(left, name) and pattern_pred.(right))

        _ ->
          false
      end)

    in_head =
      AST.def?(scope) and
        scope
        |> AST.def_params()
        |> Enum.any?(fn
          {:=, _, [a, b]} ->
            (var_named?(a, name) and pattern_pred.(b)) or
              (var_named?(b, name) and pattern_pred.(a))

          _ ->
            false
        end)

    in_body or in_head
  end

  def var_named?(node, name), do: AST.var?(node) and AST.var_name(node) == name
end
