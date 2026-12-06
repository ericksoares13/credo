defmodule Credo.Smell.Project do
  @moduledoc """
  Project-level facts used by relational predicates.

    * from the nearest `mix.exs`: the `app:` name, the project namespace
      (`app` camelized) and whether the project is a **library** (it declares
      `package:` metadata for hex.pm) – predicate `LIB` of the review;
    * a cross-file **module index** (module name → definitions) and the set of
      names called inside guards, built from all source files analysed by a
      project-wide check (`run_on_all: true`).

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

    * `:modules` – full module name (alias list) → list of
      `%{filename, line, branch}` definitions;
    * `:guard_calls` – local/remote function names called inside `when` guards.
  """
  def build_index(files) do
    Enum.reduce(files, %{modules: %{}, guard_calls: MapSet.new()}, fn {filename, ast}, idx ->
      modules =
        ast
        |> AST.modules()
        |> Enum.reduce(idx.modules, fn m, acc ->
          def_info = %{filename: filename, line: m.line, branch: m.branch}
          Map.update(acc, m.name, [def_info], &(&1 ++ [def_info]))
        end)

      %{idx | modules: modules, guard_calls: MapSet.union(idx.guard_calls, guard_calls(ast))}
    end)
  end

  defp guard_calls(ast) do
    ast
    |> AST.collect(fn node, _ -> match?({:when, _, [_, _]}, node) end)
    |> Enum.reduce(MapSet.new(), fn {{:when, _, [_head, guard]}, _}, acc ->
      {_, acc} =
        Macro.prewalk(guard, acc, fn node, acc ->
          case node do
            {name, _, args} when is_atom(name) and is_list(args) ->
              {node, MapSet.put(acc, name)}

            {{:., _, [_, name]}, _, args} when is_atom(name) and is_list(args) ->
              {node, MapSet.put(acc, name)}

            _ ->
              {node, acc}
          end
        end)

      acc
    end)
  end
end
