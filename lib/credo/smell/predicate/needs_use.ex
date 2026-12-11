defmodule Credo.Smell.Predicate.NeedsUse do
  @moduledoc """
  **NEED – NEEDs `use`** (group, widened; exclusion).

  The `__using__/1` does something an `import` cannot: it injects `use`,
  `@behaviour`, `@before_compile`, `@after_compile`, `@on_definition`,
  `@impl`, `defoverridable` or `Module.register_attribute/3`, or reads
  `__CALLER__`. The group's list had `use`, `@behaviour`, `@before_compile`
  and `defoverridable` (`NEED₀`).
  """
  use Credo.Smell.Predicate,
    key: :need,
    acronym: "NEED",
    name: "NEEDs use",
    origin: :group,
    granularity: :use

  alias Credo.Smell.{AST, Unit, UseFacts}

  @group_attrs [:behaviour, :before_compile]
  @more_attrs [:after_compile, :on_definition, :impl]

  @impl true
  def compute(unit), do: needs?(Unit.get(unit, :using), @group_attrs ++ @more_attrs, true)

  @doc false
  def needs?(using, attrs, widened?) do
    UseFacts.quotes_any?(using, fn
      {:use, _, [_ | _]} -> true
      {:defoverridable, _, [_ | _]} -> true
      {:@, _, [{attr, _, [_]}]} -> attr in attrs
      node -> widened? and AST.remote_call?(node, [:Module], :register_attribute)
    end) or (widened? and AST.any?(using, &match?({:__CALLER__, _, ctx} when is_atom(ctx), &1)))
  end

  def group_attrs, do: @group_attrs
end
