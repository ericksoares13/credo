defmodule Credo.Smell.Metric.OptionReturnShapes do
  @moduledoc """
  **NRS – Number of Return Shapes** driven by an option (new; joins the
  review's OBR and NRS).

  Among the branchings in *return position* whose condition reads an option
  (`case detail do` after `detail = Keyword.get(opts, :detail)`, `if opts[:raw]`),
  the largest number of distinct shapes of the values they return (see
  `Credo.Smell.Flow.shape/2`). Error and status tuples (`{:error, _}`,
  `{:stop, _}`) are the conventional alternative of a result and are not
  counted, so `{:ok, _} | {:error, _}` and `:ok | {:error, _}` are one shape,
  while `:ok` and `{:ok, value}` are two. A variable takes the shape of the
  value bound to it; values whose shape cannot be inferred are ignored. 0 when no
  option-driven branching returns.

  Requiring return position leaves out options that only control side
  effects, such as logging.
  """
  use Credo.Smell.Metric,
    key: :nrs,
    acronym: "NRS",
    name: "Number of Return Shapes",
    origin: :new,
    granularity: :function_clause

  alias Credo.Smell.{AST, Flow, Options}

  @impl true
  def compute(unit) do
    opts = Options.vars(unit.node)
    body = AST.def_body(unit.node)
    returns = Flow.returns(body)
    bindings = Flow.bindings(body)

    returns
    |> Enum.flat_map(fn {_expr, chain} -> chain end)
    |> Enum.uniq()
    |> Enum.filter(&option_driven?(&1, opts))
    |> Enum.map(fn branching ->
      returns
      |> Enum.filter(fn {_expr, chain} -> branching in chain end)
      |> Enum.map(fn {expr, _} -> Flow.shape(expr, bindings) end)
      |> Enum.reject(&(&1 == :unknown or match?({:status, _}, &1)))
      |> Enum.uniq()
      |> length()
    end)
    |> Enum.max(fn -> 0 end)
  end

  defp option_driven?({:cond, _, [[do: arms]]}, opts) do
    Enum.any?(AST.arms(arms), fn {:->, _, [[c], _]} -> Options.reads?(c, opts) end)
  end

  defp option_driven?(node, opts) do
    case Flow.condition(node) do
      nil -> false
      c -> Options.reads?(c, opts)
    end
  end
end
