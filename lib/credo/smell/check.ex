defmodule Credo.Smell.Check do
  @moduledoc """
  Builds a Credo check (category `:smell`) out of a detection strategy.

      defmodule Credo.Check.Smell.LowLevel.ComplexBranching do
        use Credo.Smell.Check,
          id: "EXS1001",
          smell: "Complex Branching",
          catalog: :low_level_concerns,
          gold: "complex_branching",
          granularity: :function_clause,
          default_strategy: :refined,
          thresholds: [loc: [high: 33], cc: [high: 8]],
          explanations: [check: "..."]

        @impl Credo.Smell.Check
        def strategies, do: [base: ..., refined: ...]

        @impl Credo.Smell.Check
        def units(source_file, project, params), do: [...]
      end

  The check gets three parameters for free:

    * `:strategy` – which entry of `strategies/0` is used (the review asks to
      compare a base rule with a refined one; both stay available);
    * `:thresholds` – `LOW/MID/HIGH` values per metric key, merged over the
      check's defaults;
    * `:debug_values` – when `true`, the issue message lists every measure.

  With `project_wide: true` the check runs once over all source files
  (`run_on_all`) and gets a cross-file index in `project.index`
  (see `Credo.Smell.Project.build_index/1`).
  """

  alias Credo.Smell.{Project, Strategy, Unit}

  @callback strategies() :: keyword(Strategy.t())
  @callback units(Credo.SourceFile.t(), Project.t(), Keyword.t()) :: [Unit.t()]
  @callback message(Unit.t(), atom(), map()) :: String.t()
  @optional_callbacks message: 3

  @smell_opts [
    :smell,
    :catalog,
    :gold,
    :granularity,
    :default_strategy,
    :thresholds,
    :project_wide
  ]

  defmacro __using__(opts) do
    smell = Keyword.fetch!(opts, :smell)
    catalog = Keyword.fetch!(opts, :catalog)
    gold = Keyword.get(opts, :gold)
    granularity = Keyword.fetch!(opts, :granularity)
    default_strategy = Keyword.fetch!(opts, :default_strategy)
    thresholds = Keyword.get(opts, :thresholds, [])
    project_wide = Keyword.get(opts, :project_wide, false)

    credo_opts =
      opts
      |> Keyword.drop(@smell_opts)
      |> Keyword.put(:category, :smell)
      |> Keyword.put_new(:base_priority, :normal)
      |> Keyword.update(:tags, [:smell, catalog], &([:smell, catalog] ++ &1))
      |> Keyword.update(
        :param_defaults,
        [strategy: default_strategy, thresholds: thresholds, debug_values: false],
        &([strategy: default_strategy, thresholds: thresholds, debug_values: false] ++ &1)
      )
      |> Keyword.put(:run_on_all, project_wide)
      |> Keyword.update(:explanations, [], fn ex ->
        Keyword.update(ex, :params, [], fn p ->
          [
            strategy: "Which detection strategy to use (see `strategies/0`).",
            thresholds: "LOW/MID/HIGH thresholds per metric key, e.g. `[loc: [high: 33]]`.",
            debug_values: "List the value of every metric and predicate in the issue message."
          ] ++ p
        end)
      end)

    quote do
      use Credo.Check, unquote(credo_opts)
      @behaviour Credo.Smell.Check

      alias Credo.Smell.{AST, Project, Strategy, Unit}
      import Credo.Smell.Strategy, only: [all: 1, any: 1, negate: 1, metric: 3, pred: 1]

      @doc false
      def smell, do: unquote(smell)
      @doc false
      def catalog, do: unquote(catalog)
      @doc false
      def gold_dir, do: unquote(gold)
      @doc false
      def granularity, do: unquote(granularity)
      @doc false
      def project_wide?, do: unquote(project_wide)

      @impl Credo.Check
      def run(%Credo.SourceFile{} = source_file, params) do
        Credo.Smell.Check.run(__MODULE__, source_file, params)
      end

      if unquote(project_wide) do
        @impl Credo.Check
        def run_on_all_source_files(exec, source_files, params) do
          index = Credo.Smell.Check.index_for(source_files)
          params = Keyword.put(params, :__smell_index__, index)
          Enum.each(source_files, &run_on_source_file(exec, &1, params))
          :ok
        end
      end
    end
  end

  # ── Runtime ─────────────────────────────────────────────────────────────

  @doc false
  def run(check, source_file, params) do
    issue_meta = Credo.IssueMeta.for(source_file, params)
    strategy_name = Credo.Check.Params.get(params, :strategy, check)
    debug? = Credo.Check.Params.get(params, :debug_values, check)

    source_file
    |> analyze(check, params, strategy_name)
    |> Enum.filter(& &1.verdict)
    |> Enum.map(fn %{unit: unit, values: values} ->
      message =
        if function_exported?(check, :message, 3),
          do: check.message(unit, strategy_name, values),
          else: default_message(check, strategy_name)

      message =
        if debug?,
          do:
            message <>
              " [#{strategy_label(check, strategy_name)}: #{Strategy.format_values(strategy(check, strategy_name), values)}]",
          else: message

      check.format_issue(issue_meta,
        message: message,
        trigger: unit.trigger,
        line_no: unit.line_no
      )
    end)
  end

  @doc """
  Evaluates a strategy of `check` on every unit of `source_file`. Returns one
  map per unit with `:unit`, `:verdict` and `:values` (every measure of the
  strategy). Used by `run/3` and by `mix credo.smells.eval`.
  """
  def analyze(source_file, check, params, strategy_name) do
    thresholds = thresholds(check, params)
    expr = strategy(check, strategy_name)

    index =
      Keyword.get_lazy(params, :__smell_index__, fn ->
        if check.project_wide?(), do: index_for([source_file]), else: nil
      end)

    project = %{Project.for_file(source_file.filename) | index: index}

    source_file
    |> check.units(project, params)
    |> Enum.map(fn unit ->
      {verdict, values} = Strategy.evaluate(expr, unit, thresholds)
      %{unit: unit, verdict: verdict, values: values}
    end)
  end

  @doc false
  def index_for(source_files) do
    source_files
    |> Enum.map(fn sf -> {sf.filename, Credo.SourceFile.ast(sf)} end)
    |> Project.build_index()
  end

  @doc "Thresholds in use: the check's defaults deep-merged with the `:thresholds` param."
  def thresholds(check, params) do
    defaults = Keyword.get(check.param_defaults(), :thresholds, [])
    given = Keyword.get(params, :thresholds, [])

    Keyword.merge(defaults, given, fn _key, d, g -> Keyword.merge(d, g) end)
  end

  def strategy(check, name) do
    Keyword.get(check.strategies(), name) ||
      raise ArgumentError,
            "#{inspect(check)} has no strategy #{inspect(name)}; available: #{inspect(Keyword.keys(check.strategies()))}"
  end

  def strategy_label(check, name), do: "#{check.smell()} / #{name}"

  defp default_message(check, strategy_name) do
    "#{check.smell()} (#{Strategy.to_string(strategy(check, strategy_name))})."
  end

  # ── Helpers for checks ──────────────────────────────────────────────────

  @doc "Builds a unit for `node`."
  def unit(source_file, project, granularity, node, ancestors, attrs \\ []) do
    struct!(
      Unit,
      [
        granularity: granularity,
        node: node,
        ancestors: ancestors,
        source_file: source_file,
        lines: Credo.SourceFile.lines(source_file),
        project: project,
        line_no: line_of(node)
      ] ++ attrs
    )
  end

  @doc "Trigger text for an issue (`Credo.Issue.no_trigger/0` when there is none)."
  def trigger(nil), do: Credo.Issue.no_trigger()
  def trigger(""), do: Credo.Issue.no_trigger()
  def trigger(text), do: to_string(text)

  defp line_of({_, meta, _}) when is_list(meta), do: meta[:line]
  defp line_of(_), do: nil
end
