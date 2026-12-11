defmodule Credo.Smell.Predicate.SupervisorReachable do
  @moduledoc """
  **SUP – SUPervisor-reachable** (new; replaces the group's "module not in a
  children list"; exclusion).

  The process can be started by a supervisor:

    * the call is `start_link` inside `start_link` of a module with
      `use GenServer`/`use Agent`/`use Task` (their default `child_spec/1`
      calls it), or
    * the enclosing function is named in a child spec of the module
      (`%{start: {M, :fun, args}}` or a custom `child_spec/1`), or
    * the call is an argument of `DynamicSupervisor.start_child/2` or
      `Task.Supervisor.*`.

  Also true in test files and `.exs` scripts, which start processes outside a
  supervision tree on purpose.
  """
  use Credo.Smell.Predicate,
    key: :sup,
    acronym: "SUP",
    name: "SUPervisor-reachable",
    origin: :new,
    granularity: :call

  alias Credo.Smell.{AST, Unit}

  @impl true
  def compute(unit) do
    start = Unit.get(unit, :start)
    def_node = AST.enclosing_def(unit.ancestors, [:def, :defp])
    fun = def_node && AST.def_name(def_node)
    module = module_of(unit.ancestors)

    test_or_script?(Unit.filename(unit)) or
      (start.linked and fun == :start_link and uses_otp?(module)) or
      (fun != nil and named_in_child_spec?(module, fun)) or
      under_dynamic_supervisor?(unit.ancestors)
  end

  defp module_of(ancestors) do
    case AST.nearest(ancestors, &match?({:defmodule, _, _}, &1)) do
      {m, _, _} -> m
      nil -> nil
    end
  end

  defp uses_otp?(nil), do: false

  defp uses_otp?(module) do
    AST.any?(
      module,
      &match?({:use, _, [{:__aliases__, _, [m]} | _]} when m in [:GenServer, :Agent, :Task], &1)
    )
  end

  defp named_in_child_spec?(nil, _), do: false

  defp named_in_child_spec?(module, fun) do
    AST.any?(module, fn
      {:start, {:{}, _, [_mod, ^fun, _args]}} -> true
      _ -> false
    end)
  end

  defp under_dynamic_supervisor?(ancestors) do
    AST.inside?(ancestors, fn n ->
      AST.remote_call?(n, [:DynamicSupervisor], :start_child) or
        match?({{:., _, [{:__aliases__, _, [:Task, :Supervisor]}, _]}, _, _}, n)
    end)
  end

  defp test_or_script?(nil), do: false
  defp test_or_script?(f), do: String.ends_with?(f, ".exs") or "test" in Path.split(f)
end
