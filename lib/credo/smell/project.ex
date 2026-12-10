defmodule Credo.Smell.Project do
  @moduledoc """
  Project-level facts used by relational predicates.

    * from the nearest `mix.exs`: the `app:` name, the project namespace
      (`app` camelized) and whether the project is a **library** (it declares
      `package:` metadata for hex.pm) – predicate `LIB` of the review;
    * a cross-file **module index** (module name → definitions), built from
      all source files analysed by a project-wide check (`run_on_all: true`).

  When the source file has no `mix.exs` above it (e.g. benchmark snippets), the
  mix facts are `nil`/`false` and the index covers only that file.
  """

  alias Credo.Smell.AST

  defstruct root: nil, app: nil, namespace: nil, library?: false, index: nil

  @type t :: %__MODULE__{}

  # ── mix.exs ─────────────────────────────────────────────────────────────

  @doc "Project facts for a source file (looks for the nearest `mix.exs` above it)."
  def for_file(filename) when is_binary(filename) do
    case find_root(Path.dirname(Path.expand(filename))) do
      nil -> %__MODULE__{}
      root -> cached_mix_facts(root)
    end
  end

  def for_file(_), do: %__MODULE__{}

  defp find_root(dir) do
    cond do
      File.regular?(Path.join(dir, "mix.exs")) -> dir
      Path.dirname(dir) == dir -> nil
      true -> find_root(Path.dirname(dir))
    end
  end

  defp cached_mix_facts(root) do
    key = {__MODULE__, root}

    case :persistent_term.get(key, nil) do
      nil ->
        facts = parse_mix_file(root)
        :persistent_term.put(key, facts)
        facts

      facts ->
        facts
    end
  end

  @doc false
  def parse_mix_file(root) do
    with {:ok, source} <- File.read(Path.join(root, "mix.exs")),
         {:ok, ast} <- Code.string_to_quoted(source) do
      from_mix_ast(ast, root)
    else
      _ -> %__MODULE__{root: root}
    end
  end

  @doc false
  def from_mix_ast(ast, root \\ nil) do
    project_kw =
      ast
      |> AST.collect(fn node, _ -> match?({:def, _, [{:project, _, _} | _]}, node) end)
      |> Enum.find_value([], fn {node, _} ->
        case AST.def_body(node) do
          kw when is_list(kw) -> kw
          {:++, _, [kw, _]} when is_list(kw) -> kw
          _ -> nil
        end
      end)

    app = if Keyword.keyword?(project_kw), do: Keyword.get(project_kw, :app), else: nil
    app = if is_atom(app) and app not in [nil, true, false], do: app, else: nil

    %__MODULE__{
      root: root,
      app: app,
      namespace: app && Macro.camelize(Atom.to_string(app)),
      library?: Keyword.keyword?(project_kw) and Keyword.has_key?(project_kw, :package)
    }
  end

  # ── Cross-file index ────────────────────────────────────────────────────

  @doc """
  Builds the cross-file index from `[{filename, ast}]`:

    * `:modules` – each full module name (alias list) → its
      `%{filename, line, branch}` definitions;
    * `:raisers` – `{module, function}` pairs whose body contains `raise`.
  """
  def build_index(files) do
    modules =
      Enum.reduce(files, %{}, fn {filename, ast}, acc ->
        ast
        |> AST.modules()
        |> Enum.reduce(acc, fn m, acc ->
          def_info = %{filename: filename, line: m.line, branch: m.branch}
          Map.update(acc, m.name, [def_info], &(&1 ++ [def_info]))
        end)
      end)

    raisers = files |> Enum.flat_map(fn {_f, ast} -> raisers(ast) end) |> MapSet.new()

    %{modules: modules, raisers: raisers}
  end

  @doc "`{module, function}` pairs of `ast` whose clause bodies contain `raise`."
  def raisers(ast) do
    ast
    |> AST.modules()
    |> Enum.flat_map(fn m ->
      {:defmodule, _, [_, [{:do, body} | _]]} = m.node

      body
      |> Macro.prewalk(fn
        {:defmodule, _, _} -> nil
        n -> n
      end)
      |> AST.collect(fn n, _ -> AST.def?(n, [:def, :defp]) end)
      |> Enum.filter(fn {d, _} ->
        AST.any?(AST.def_body(d), &match?({:raise, _, [_ | _]}, &1))
      end)
      |> Enum.map(fn {d, _} -> {m.name, AST.def_name(d)} end)
    end)
  end
end
