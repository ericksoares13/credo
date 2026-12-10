defmodule Credo.Smell.Metric.UnvalidatedSinkParams do
  @moduledoc """
  **NUS – Number of Unvalidated parameters reaching a Sink** (new; joins the
  review's UNV and SNK).

  Parameters of the clause that are plain variables, are not validated –
  no guard mentions them and the body does not test their type (`is_*`,
  `case param do`) – and reach a *type-sensitive sink*: they (or a value read
  from them – `p.field`, `p[:k]`, `Map.get(p, ...)`, `Keyword.get(p, ...)`)
  are an argument of a call to another module or of an operation that demands
  a type (`+`, `-`, `*`, `/`, `<>`). Neutral uses do not count: `Logger`,
  `IO`, `inspect/1`.
  """
  use Credo.Smell.Metric,
    key: :nus,
    acronym: "NUS",
    name: "Number of Unvalidated parameters reaching a Sink",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.AST

  @neutral [[:Logger], [:IO], [:Kernel]]
  @ops [:+, :-, :*, :/, :<>]

  @impl true
  def compute(unit) do
    node = unit.node
    body = AST.def_body(node)
    guard = AST.def_guard(node)

    node
    |> AST.def_params()
    |> Enum.filter(&AST.var?/1)
    |> Enum.reject(&AST.underscore_var?/1)
    |> Enum.map(&AST.var_name/1)
    |> Enum.reject(&validated?(&1, guard, body))
    |> Enum.count(&reaches_sink?(&1, body))
  end

  @doc "Parameters that are plain variables without validation (the group's UNV)."
  def unvalidated(node) do
    body = AST.def_body(node)
    guard = AST.def_guard(node)

    node
    |> AST.def_params()
    |> Enum.filter(&AST.var?/1)
    |> Enum.reject(&AST.underscore_var?/1)
    |> Enum.map(&AST.var_name/1)
    |> Enum.reject(&validated?(&1, guard, body))
  end

  defp validated?(name, guard, body) do
    (guard != nil and MapSet.member?(AST.vars(guard), name)) or
      AST.any?(body, fn
        {check, _, [v | _]} when is_atom(check) ->
          String.starts_with?(Atom.to_string(check), "is_") and var?(v, name)

        _ ->
          false
      end) or
      AST.any?(body, fn
        {:case, _, [v | _]} -> var?(v, name)
        _ -> false
      end)
  end

  defp reaches_sink?(name, body) do
    derived = derived_vars(name, body)

    AST.any?(body, fn n ->
      case sink_args(n) do
        nil -> false
        args -> Enum.any?(args, &from_param?(&1, derived))
      end
    end)
  end

  # arguments of a type-sensitive call or operation (pipe: the left side counts)
  defp sink_args({:|>, _, [lhs, call]}) do
    if sink_args(call) != nil, do: [lhs], else: nil
  end

  defp sink_args({op, _, [a, b]}) when op in @ops, do: [a, b]

  defp sink_args(node) do
    case AST.remote_call(node) do
      {mod, _fun, args} -> if mod in @neutral, do: nil, else: args
      nil -> nil
    end
  end

  # the argument is the parameter itself or a value read directly from it
  defp from_param?(arg, names) do
    var_in?(arg, names) or
      case arg do
        {{:., _, [target, field]}, _, []} when is_atom(field) -> var_in?(target, names)
        {{:., _, [Access, :get]}, _, [target, _]} -> var_in?(target, names)
        _ -> false
      end
  end

  # the parameter plus local variables bound directly from it
  defp derived_vars(name, body) do
    body
    |> AST.collect(fn n, _ -> match?({:=, _, [_, _]}, n) end)
    |> Enum.reduce(MapSet.new([name]), fn {{:=, _, [left, right]}, _}, acc ->
      if (AST.var?(left) and from_param?(right, acc)) or
           (AST.var?(left) and getter_of?(right, acc)),
         do: MapSet.put(acc, AST.var_name(left)),
         else: acc
    end)
  end

  defp getter_of?(node, names) do
    case AST.remote_call(node) do
      {[mod], fun, [first | _]} when mod in [:Map, :Keyword] and fun in [:get, :fetch!] ->
        var_in?(first, names)

      _ ->
        false
    end
  end

  defp var?(node, name), do: AST.var?(node) and AST.var_name(node) == name
  defp var_in?(node, names), do: AST.var?(node) and MapSet.member?(names, AST.var_name(node))
end
