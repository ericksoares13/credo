defmodule Credo.Smell.Predicate.OptionCase do
  @moduledoc """
  **ART₀ – group rule of Alternative Return Types** (group).

  The body has a `case opts[:atom] do` whose subject is a dynamic access with
  an atom key on an option parameter.
  """
  use Credo.Smell.Predicate,
    key: :art0,
    acronym: "ART₀",
    name: "case opts[:atom]",
    origin: :group,
    granularity: :function_clause

  alias Credo.Smell.{AST, Options}

  @impl true
  def compute(unit) do
    opts = Options.params(unit.node)

    unit.node
    |> AST.def_body()
    |> AST.any?(fn
      {:case, _, [{{:., _, [Access, :get]}, _, [v, key]} | _]} when is_atom(key) ->
        AST.var?(v) and AST.var_name(v) in opts

      _ ->
        false
    end)
  end
end
