defmodule Credo.Smell.Predicate.CallerContextCall do
  @moduledoc """
  **CTX – Caller-context call** (new; exclusion, found on ExSmell-Gold).

  The quote makes an unqualified call that is resolved in the *caller's*
  context: the name is neither a `Kernel`/`Kernel.SpecialForms` function or
  macro nor a function defined in the macro's own module – typically a DSL
  imported by the caller, such as `field/3` inside an `Ecto.Schema`
  (`quote do: field(unquote(name), MyType, unquote(opts))`). A function
  cannot do that, so the macro is needed.
  """
  use Credo.Smell.Predicate,
    key: :ctx,
    acronym: "CTX",
    name: "Caller-context call",
    origin: :new,
    granularity: :macro

  alias Credo.Smell.{AST, MacroFacts}

  @kernel (Kernel.__info__(:functions) ++
             Kernel.__info__(:macros) ++
             Kernel.SpecialForms.__info__(:macros))
          |> Enum.map(&elem(&1, 0))
          |> MapSet.new()

  @impl true
  def compute(unit) do
    own = own_functions(unit.ancestors)

    unit.node
    |> MacroFacts.quotes()
    |> Enum.any?(fn {_, _, block} ->
      block
      |> AST.collect(fn node, anc -> caller_call?(node, anc, own) end)
      |> Enum.any?()
    end)
  end

  defp caller_call?({name, _, args} = node, ancestors, own)
       when is_atom(name) and is_list(args) do
    AST.local_call(node) != nil and not MapSet.member?(@kernel, name) and
      not MapSet.member?(own, name) and not String.starts_with?(Atom.to_string(name), "__") and
      not pipe_target_or_capture?(ancestors)
  end

  defp caller_call?(_, _, _), do: false

  # `x |> foo()` and `&foo/1` are still local calls, but keep the rule simple:
  # only direct calls count
  defp pipe_target_or_capture?([{{:/, _, _}, _} | _]), do: true
  defp pipe_target_or_capture?(_), do: false

  defp own_functions(ancestors) do
    case AST.nearest(ancestors, &match?({:defmodule, _, _}, &1)) do
      {module, _, _} ->
        module
        |> AST.collect(fn n, _ -> AST.def?(n) end)
        |> Enum.map(fn {d, _} -> AST.def_name(d) end)
        |> MapSet.new()

      nil ->
        MapSet.new()
    end
  end
end
