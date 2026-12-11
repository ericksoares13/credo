defmodule Credo.Check.Smell.Design.CodeOrganizationByProcess do
  use Credo.Smell.Check,
    id: "EXS2006",
    smell: "Code Organization by Process",
    catalog: :design_related,
    gold: "code_organization_by_process",
    granularity: :module,
    default_strategy: :refined,
    # initial suggestion
    thresholds: [phr: [high: 0.8]],
    explanations: [
      check: """
      A GenServer is used only to organize code: its calls compute over the
      message, without using the state, side effects or any runtime property
      of processes, and every call is serialized for nothing. Use plain
      functions.

      Strategies:

          base    = GS ∧ ¬RTP ∧ SNC                (research group: state never changes)
          refined = GS ∧ ¬RTP ∧ PHR ≥ HIGH

      `RTP` – the process uses a runtime property (`handle_info`, timers,
      monitors...); `PHR` – fraction of `handle_call`/`handle_cast` clauses
      that keep the state unchanged and have no side effect.
      """
    ]

  alias Credo.Smell.Metric.PureHandlerRatio

  alias Credo.Smell.Metric.PureHandlerRatio
  alias Credo.Smell.Predicate.{GenServerModule, RuntimeProperty, StateNeverChanges}

  @impl Credo.Smell.Check
  def strategies do
    gs_rtp = [pred(GenServerModule), negate(pred(RuntimeProperty))]

    [
      base: all(gs_rtp ++ [pred(StateNeverChanges)]),
      refined: all(gs_rtp ++ [metric(PureHandlerRatio, :>=, :high)])
    ]
  end

  @impl Credo.Smell.Check
  def units(source_file, project, _params) do
    lines = Credo.SourceFile.lines(source_file)

    source_file
    |> Credo.SourceFile.ast()
    |> AST.modules()
    |> Enum.map(fn m ->
      body =
        Macro.prewalk(m.node, fn
          {:defmodule, _, _} = n when n == m.node -> n
          {:defmodule, _, _} -> nil
          n -> n
        end)

      Credo.Smell.Check.unit(source_file, project, :module, body, [],
        lines: lines,
        trigger: Enum.map_join(m.written, ".", &Atom.to_string/1),
        line_no: m.line
      )
    end)
  end

  @impl Credo.Smell.Check
  def message(unit, _strategy, _values) do
    "#{unit.trigger} is a GenServer whose calls only compute over the message. " <>
      "Use plain functions: the process serializes every call and models no runtime property."
  end
end
