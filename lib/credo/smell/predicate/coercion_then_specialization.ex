defmodule Credo.Smell.Predicate.CoercionThenSpecialization do
  @moduledoc """
  **COE – COErcion then specialization** (new).

  An untyped parameter is coerced by a protocol (`to_string/1`,
  `to_charlist/1` or interpolation) and the result feeds an operation of a
  concrete type: a `String.*` call or `<>` – directly
  (`to_string(x) |> String.replace(...)`) or through a variable
  (`str = to_string(x)`, then `String.replace(str, ...)`), or through one
  local function whose parameter is used as a string. The function assumes
  text but silently accepts anything `String.Chars` accepts.
  """
  use Credo.Smell.Predicate,
    key: :coe,
    acronym: "COE",
    name: "COErcion then specialization",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.{AST, Polymorphic}

  @impl true
  def compute(unit) do
    clause = unit.node
    params = Polymorphic.untyped_params(clause)
    body = AST.def_body(clause)

    coercions =
      AST.collect(body, fn node, anc ->
        coercion?(node) and
          Enum.any?(Polymorphic.dispatched(node, anc), &Polymorphic.from_params?(&1, params))
      end)

    coerced_vars =
      body
      |> AST.collect(fn n, _ -> match?({:=, _, [_, _]}, n) end)
      |> Enum.flat_map(fn {{:=, _, [left, right]}, _} ->
        if AST.var?(left) and
             Enum.any?(coercions, fn {c, _} -> c == right or AST.any?(right, &(&1 == c)) end),
           do: [AST.var_name(left)],
           else: []
      end)

    string_params = string_params_by_function(unit)

    Enum.any?(coercions, fn {_node, anc} ->
      specialized?(anc) or passed_to_string_param?(anc, string_params)
    end) or
      Enum.any?(
        coerced_vars,
        &(used_as_string?(body, &1) or var_passed_to_string_param?(body, &1, string_params))
      )
  end

  # one hop: the coerced value is an argument of a local function whose
  # corresponding parameter is used as a string (String.* or <>) in its body
  defp string_params_by_function(unit) do
    unit.source_file
    |> Credo.SourceFile.ast()
    |> AST.collect(fn n, _ -> AST.def?(n, [:def, :defp]) and AST.def_name(n) != nil end)
    |> Enum.flat_map(fn {d, _} ->
      body = AST.def_body(d)

      d
      |> AST.def_params()
      |> Enum.with_index()
      |> Enum.filter(fn {p, _} -> AST.var?(p) and used_as_string?(body, AST.var_name(p)) end)
      |> Enum.map(fn {_, i} -> {AST.def_name(d), i} end)
    end)
    |> MapSet.new()
  end

  defp passed_to_string_param?([{{name, _, args}, {:arg, i}} | _], string_params)
       when is_atom(name) and is_list(args),
       do: MapSet.member?(string_params, {name, i})

  defp passed_to_string_param?([{{:|>, _, [_, {name, _, args}]}, {:arg, 0}} | _], string_params)
       when is_atom(name) and is_list(args),
       do: MapSet.member?(string_params, {name, 0})

  defp passed_to_string_param?([{{:|>, _, _}, {:arg, 1}} | rest], string_params),
    do: passed_to_string_param?(rest, string_params)

  defp passed_to_string_param?(_, _), do: false

  defp var_passed_to_string_param?(body, name, string_params) do
    AST.any?(body, fn
      {fun, _, args} when is_atom(fun) and is_list(args) ->
        args
        |> Enum.with_index()
        |> Enum.any?(fn {a, i} ->
          var_named?(a, name) and MapSet.member?(string_params, {fun, i})
        end)

      _ ->
        false
    end)
  end

  defp coercion?({fun, _, args}) when fun in [:to_string, :to_charlist] and is_list(args),
    do: true

  defp coercion?({:<<>>, _, _}), do: true
  defp coercion?(_), do: false

  # the coercion's value goes straight into String.* or <>, also along a pipe
  # chain: in `x |> to_string() |> String.trim()` the coercion is the right
  # side of the inner pipe, whose value is the left side of the outer one
  defp specialized?([{{:|>, _, _}, {:arg, 1}} | rest]), do: specialized?(rest)
  defp specialized?([{{:|>, _, [_, next]}, {:arg, 0}} | _]), do: string_op?(next)
  defp specialized?([{parent, {:arg, _}} | _]), do: string_op?(parent)
  defp specialized?(_), do: false

  defp used_as_string?(body, name) do
    AST.any?(body, fn
      {:|>, _, [lhs, next]} ->
        var_named?(lhs, name) and string_op?(next)

      n ->
        string_op?(n) and Enum.any?(args(n), &var_named?(&1, name))
    end)
  end

  defp var_named?(node, name), do: AST.var?(node) and AST.var_name(node) == name

  defp string_op?({:<>, _, [_, _]}), do: true
  defp string_op?(n), do: match?({[:String], _, _}, AST.remote_call(n))

  defp args({_, _, args}) when is_list(args), do: args
  defp args(_), do: []
end
