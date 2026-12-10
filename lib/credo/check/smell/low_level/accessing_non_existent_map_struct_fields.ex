defmodule Credo.Check.Smell.LowLevel.AccessingNonExistentMapStructFields do
  use Credo.Smell.Check,
    id: "EXS1006",
    smell: "Accessing Non-Existent Map/Struct Fields",
    catalog: :low_level_concerns,
    gold: "accessing_non_existent_map_struct_fields",
    granularity: :access,
    default_strategy: :refined,
    thresholds: [ndk: [mid: 2]],
    explanations: [
      check: """
      A map with a known, fixed shape is read with dynamic access
      (`point[:z]`, `Map.get(point, :z)`): a missing key silently becomes
      `nil` instead of failing where the mistake is.

      Strategies:

          base    = DAA₀                 (research group: struct[:atom] on a struct variable)
          refined = NDK ≥ MID ∧ BRK ∧ ¬NIL

      `NDK` – several distinct keys of the same variable are read with dynamic
      access, treating it as a record; `BRK` – the access uses brackets
      (`var[:key]`, the catalog's form; `Map.get/2` is often used on purpose
      for optional keys); `NIL` – the access is the left side of `||`, so its
      absence is handled.
      """
    ]

  alias Credo.Smell.MapAccess
  alias Credo.Smell.Metric.DynamicKeyCount

  alias Credo.Smell.Predicate.{BracketAccess, NilHandled, StructDynamicAccess}

  @impl Credo.Smell.Check
  def strategies do
    [
      base: pred(StructDynamicAccess),
      refined:
        all([metric(DynamicKeyCount, :>=, :mid), pred(BracketAccess), negate(pred(NilHandled))])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.walk([], fn node, anc, acc ->
      case MapAccess.dynamic_access(node) do
        nil ->
          acc

        {var, key} = access ->
          unit =
            Credo.Smell.Check.unit(source_file, project, :access, node, anc,
              lines: lines,
              trigger: Credo.Smell.Check.trigger("#{var}"),
              data: %{access: access, key: key}
            )

          [unit | acc]
      end
    end)
    |> Enum.reverse()
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    {var, key} = unit.data.access

    "#{var} is read with dynamic access (#{var}[#{inspect(key)}]) although its keys are known; " <>
      "a missing key silently becomes nil. Use #{var}.#{key} or pattern matching."
  end
end
