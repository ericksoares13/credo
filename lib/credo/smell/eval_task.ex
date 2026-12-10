defmodule Mix.Tasks.Credo.Smells.Eval do
  use Mix.Task

  @shortdoc "Evaluates the smell checks on the ExSmell-Gold benchmark"

  @moduledoc """
  Evaluates the detection strategies of the `:smell` checks on ExSmell-Gold.

      mix credo.smells.eval [--dataset DIR] [--check NAME] [--strategy NAME|all] [--out DIR]

    * `--dataset` – ExSmell-Gold converted to `.ex` (default: `$EXSMELL_GOLD_DIR`
      or `../ExSmell-Gold-main`);
    * `--check` – only checks whose module name contains `NAME`
      (e.g. `ComplexBranching`);
    * `--strategy` – a strategy of the check, or `all` (default) to compare them;
    * `--param key=value` – extra check parameter (repeatable), e.g.
      `--param nes_shape=coarse` or `--param cc_variant=extended`;
    * `--markdown FILE` – writes the results table of the default strategy of
      each check (or of every strategy, with `--strategy all`) as Markdown,
      with the date and the commit; overwrite it on each run and compare
      versions with `git diff`;
    * `--history FILE` – appends one CSV line per check and strategy (date,
      commit, counts and rates), to compare runs over time;
    * `--out` – directory where one CSV per check and strategy is written, with
      one line per unit (file, set, line, verdict and the value of every metric
      and predicate). Use it to inspect false negatives and false positives.

  For every check and strategy it reports, at file level:

    * positives – the 50 examples of the smell → TP, FN, **recall**;
    * smell_free – the 1750 clean examples → FP, FP rate;
    * other smells – examples of every other smell → cross-FP (informative:
      an example of another smell may also contain this one);
    * **precision** = TP / (TP + FP on smell_free) and **F1**, as the review
      recommends, plus precision counting cross-FP as well.

  Examples with invalid syntax are skipped (as Credo cannot analyse them).
  """

  @switches [
    dataset: :string,
    check: :string,
    strategy: :string,
    out: :string,
    param: :keep,
    markdown: :string,
    history: :string
  ]

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} = OptionParser.parse(argv, strict: @switches)
    Mix.Task.run("compile")
    {:ok, _} = Application.ensure_all_started(:credo)

    dataset =
      opts[:dataset] || System.get_env("EXSMELL_GOLD_DIR") || Path.expand("../ExSmell-Gold-main")

    unless File.dir?(dataset),
      do: Mix.raise("ExSmell-Gold not found at #{dataset} (use --dataset)")

    checks =
      smell_checks()
      |> Enum.filter(&(&1.gold_dir() != nil))
      |> Enum.filter(fn c ->
        is_nil(opts[:check]) or String.contains?(inspect(c), opts[:check])
      end)

    files = load(dataset)

    Mix.shell().info(
      "ExSmell-Gold: #{map_size(files.by_path)} parseable files (#{files.skipped} with invalid syntax skipped)\n"
    )

    rows =
      for check <- checks,
          strategy <- strategies(check, opts[:strategy]) do
        evaluate(check, strategy, files, opts[:out], extra_params(opts))
      end

    print_table(rows)

    {{y, m, d}, _time} = :calendar.local_time()
    stamp = %{date: Date.new!(y, m, d) |> Date.to_iso8601(), commit: commit()}

    if path = opts[:markdown] do
      selected =
        if opts[:strategy],
          do: rows,
          else: Enum.filter(rows, &(&1.strategy == &1.check.param_defaults()[:strategy]))

      File.write!(path, markdown(selected, stamp, files))
      Mix.shell().info("\nResults written to #{path}")
    end

    if path = opts[:history], do: append_history(path, rows, stamp)
  end

  # short commit hash; "-dirty" when lib/ has uncommitted changes, so results
  # are never attributed to a commit that does not contain the code evaluated
  defp commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {sha, 0} ->
        {status, _} =
          System.cmd("git", ["status", "--porcelain", "--", "lib"], stderr_to_stdout: true)

        String.trim(sha) <> if(String.trim(status) == "", do: "", else: "-dirty")

      _ ->
        "unknown"
    end
  rescue
    _ -> "unknown"
  end

  defp short_name(check),
    do: check |> inspect() |> String.replace_prefix("Credo.Check.Smell.", "")

  defp markdown(rows, stamp, files) do
    header = """
    # Resultados no ExSmell-Gold

    Gerado por `mix credo.smells.eval --markdown` em #{stamp.date}, commit `#{stamp.commit}`.
    #{map_size(files.by_path)} exemplos com sintaxe válida (#{files.skipped} ignorados por sintaxe inválida).

    Contagem por arquivo: **TP** = positivos do smell em que o check dispara; **FP** =
    exemplos `smell_free` em que dispara; **precisão** = TP / (TP + FP); **F1** = média
    harmônica de precisão e recall; **cross-FP** = disparos nos exemplos dos outros
    smells (informativo; **prec(all)** os conta como FP). Ver `SMELLS.md`.

    | Smell | Estratégia | Regra | Recall | FP | Precisão | F1 | Cross-FP | Prec(all) |
    | --- | --- | --- | --- | --- | --- | --- | --- | --- |
    """

    body =
      Enum.map_join(rows, "\n", fn r ->
        "| #{r.check.smell()} | #{r.strategy} | #{r.rule} | #{r.tp}/#{r.tp + r.fn} | #{r.fp}/#{r.sf} | " <>
          "#{pct(r.precision)} | #{pct(r.f1)} | #{r.xfp}/#{r.other} | #{pct(r.precision_all)} |"
      end)

    header <> body <> "\n"
  end

  @history_header "date,commit,check,strategy,tp,positives,fp,smell_free,cross_fp,others,recall,precision,f1,precision_all\n"

  defp append_history(path, rows, stamp) do
    unless File.exists?(path), do: File.write!(path, @history_header)

    lines =
      Enum.map_join(rows, "", fn r ->
        Enum.join(
          [
            stamp.date,
            stamp.commit,
            short_name(r.check),
            r.strategy,
            r.tp,
            r.tp + r.fn,
            r.fp,
            r.sf,
            r.xfp,
            r.other,
            Float.round(r.recall, 4),
            Float.round(r.precision, 4),
            Float.round(r.f1, 4),
            Float.round(r.precision_all, 4)
          ],
          ","
        ) <> "\n"
      end)

    File.write!(path, lines, [:append])
    Mix.shell().info("History appended to #{path}")
  end

  @doc false
  def smell_checks do
    {:ok, mods} = :application.get_key(:credo, :modules)

    mods
    |> Enum.filter(&String.starts_with?(inspect(&1), "Credo.Check.Smell."))
    |> Enum.filter(&(Code.ensure_loaded?(&1) and function_exported?(&1, :strategies, 0)))
    |> Enum.sort_by(& &1.id())
  end

  defp strategies(check, nil), do: Keyword.keys(check.strategies())
  defp strategies(check, "all"), do: Keyword.keys(check.strategies())
  defp strategies(_check, name), do: [String.to_existing_atom(name)]

  defp load(dataset) do
    paths = Path.wildcard(Path.join(dataset, "**/*.ex"))

    {ok, skipped} =
      paths
      |> Task.async_stream(fn path -> {path, Credo.SourceFile.parse(File.read!(path), path)} end,
        timeout: :infinity
      )
      |> Enum.map(fn {:ok, r} -> r end)
      |> Enum.split_with(fn {_, sf} -> sf.status == :valid end)

    %{by_path: Map.new(ok), skipped: length(skipped), dataset: dataset}
  end

  defp set_of(path, dataset, gold) do
    case path |> Path.relative_to(dataset) |> Path.split() do
      ["smell_free" | _] -> :smell_free
      [_category, ^gold | _] -> :positive
      _ -> :other
    end
  end

  defp extra_params(opts) do
    opts
    |> Keyword.get_values(:param)
    |> Enum.map(fn kv ->
      [k, v] = String.split(kv, "=", parts: 2)

      value =
        case {Integer.parse(v), Float.parse(v)} do
          {{i, ""}, _} -> i
          {_, {f, ""}} -> f
          _ when v in ["true", "false"] -> v == "true"
          _ -> String.to_atom(v)
        end

      {String.to_atom(k), value}
    end)
  end

  defp evaluate(check, strategy, files, out, extra) do
    params = [strategy: strategy] ++ extra

    results =
      files.by_path
      |> Task.async_stream(
        fn {path, sf} ->
          # keep only light data: a unit holds its ancestors (the whole AST),
          # which would be copied out of the task once per unit
          units =
            sf
            |> Credo.Smell.Check.analyze(check, params, strategy)
            |> Enum.map(fn %{unit: u, verdict: v, values: values} ->
              %{line_no: u.line_no, trigger: u.trigger, verdict: v, values: values}
            end)

          {path, set_of(path, files.dataset, check.gold_dir()), units}
        end,
        timeout: :infinity
      )
      |> Enum.map(fn {:ok, r} -> r end)
      |> Enum.sort()

    if out, do: write_csv(out, check, strategy, results)

    count = fn set, detected? ->
      Enum.count(results, fn {_, s, units} ->
        s == set and Enum.any?(units, & &1.verdict) == detected?
      end)
    end

    tp = count.(:positive, true)
    fn_ = count.(:positive, false)
    fp = count.(:smell_free, true)
    tn = count.(:smell_free, false)
    xfp = count.(:other, true)
    xtn = count.(:other, false)

    recall = div0(tp, tp + fn_)
    precision = div0(tp, tp + fp)
    precision_all = div0(tp, tp + fp + xfp)

    %{
      check: check,
      strategy: strategy,
      rule: Credo.Smell.Strategy.to_string(Credo.Smell.Check.strategy(check, strategy)),
      tp: tp,
      fn: fn_,
      fp: fp,
      sf: fp + tn,
      xfp: xfp,
      other: xfp + xtn,
      recall: recall,
      precision: precision,
      precision_all: precision_all,
      f1: div0(2 * precision * recall, precision + recall)
    }
  end

  defp div0(_, 0), do: 0.0
  defp div0(_, +0.0), do: 0.0
  defp div0(a, b), do: a / b

  defp write_csv(out, check, strategy, results) do
    File.mkdir_p!(out)
    expr = Credo.Smell.Check.strategy(check, strategy)
    measures = Credo.Smell.Strategy.measures(expr)
    name = check |> inspect() |> String.split(".") |> List.last() |> Macro.underscore()
    file = Path.join(out, "#{name}__#{strategy}.csv")

    header = [
      "file",
      "set",
      "file_detected",
      "line",
      "trigger",
      "verdict" | Enum.map(measures, & &1.acronym())
    ]

    lines =
      Enum.flat_map(results, fn {path, set, units} ->
        detected = Enum.any?(units, & &1.verdict)

        case units do
          [] ->
            [[path, set, detected, "", "", "" | Enum.map(measures, fn _ -> "" end)]]

          _ ->
            Enum.map(units, fn %{verdict: v, values: values} = u ->
              trigger = if is_binary(u.trigger), do: u.trigger, else: ""

              [
                path,
                set,
                detected,
                u.line_no,
                trigger,
                v | Enum.map(measures, &csv_value(values[&1]))
              ]
            end)
        end
      end)

    File.write!(
      file,
      Enum.map_join([header | lines], "\n", fn row -> Enum.map_join(row, ",", &csv_cell/1) end) <>
        "\n"
    )
  end

  defp csv_value(f) when is_float(f), do: Float.round(f, 3)
  defp csv_value(v), do: v

  defp csv_cell(v) do
    s = to_string(v)

    if String.contains?(s, [",", "\"", "\n"]),
      do: "\"" <> String.replace(s, "\"", "\"\"") <> "\"",
      else: s
  end

  defp print_table(rows) do
    header = [
      "check",
      "strategy",
      "TP/pos",
      "FP/smell_free",
      "cross-FP",
      "recall",
      "precision",
      "prec(all)",
      "F1"
    ]

    body =
      Enum.map(rows, fn r ->
        [
          r.check |> inspect() |> String.replace_prefix("Credo.Check.Smell.", ""),
          to_string(r.strategy),
          "#{r.tp}/#{r.tp + r.fn}",
          "#{r.fp}/#{r.sf}",
          "#{r.xfp}/#{r.other}",
          pct(r.recall),
          pct(r.precision),
          pct(r.precision_all),
          pct(r.f1)
        ]
      end)

    widths =
      [header | body]
      |> Enum.zip_with(& &1)
      |> Enum.map(fn col -> col |> Enum.map(&String.length/1) |> Enum.max() end)

    fmt = fn row ->
      row |> Enum.zip(widths) |> Enum.map_join("  ", fn {c, w} -> String.pad_trailing(c, w) end)
    end

    Mix.shell().info(fmt.(header))
    Mix.shell().info(widths |> Enum.map_join("  ", &String.duplicate("─", &1)))
    Enum.each(body, &Mix.shell().info(fmt.(&1)))
    Mix.shell().info("")

    Enum.each(
      rows,
      &Mix.shell().info(
        "  #{inspect(&1.check) |> String.replace_prefix("Credo.Check.Smell.", "")} / #{&1.strategy}: #{&1.rule}"
      )
    )
  end

  defp pct(x), do: "#{:erlang.float_to_binary(x * 100, decimals: 1)}%"
end
