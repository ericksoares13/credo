defmodule Credo.Smell.ProjectTest do
  use Credo.Test.Case

  alias Credo.Smell.Project

  test "reads app, namespace and LIB from mix.exs" do
    {:ok, ast} =
      Code.string_to_quoted(~S'''
      defmodule DashSplitter.MixProject do
        use Mix.Project
        def project do
          [app: :dash_splitter, version: "0.1.0", package: package(), deps: deps()]
        end
      end
      ''')

    assert %Project{app: :dash_splitter, namespace: "DashSplitter", library?: true} =
             Project.from_mix_ast(ast)
  end

  test "an application without package: is not a library" do
    {:ok, ast} =
      Code.string_to_quoted(~S'''
      defmodule MyApp.MixProject do
        use Mix.Project
        def project, do: [app: :my_app, deps: deps()]
      end
      ''')

    assert %Project{namespace: "MyApp", library?: false} = Project.from_mix_ast(ast)
  end

  test "indexes modules (nesting resolved) and guard calls across files" do
    {:ok, a} =
      Code.string_to_quoted(
        "defmodule A do\n defmodule B, do: nil\n def f(x) when is_even(x), do: x\nend"
      )

    {:ok, b} = Code.string_to_quoted("defmodule A.B, do: nil")

    index = Project.build_index([{"a.ex", a}, {"b.ex", b}])

    assert [%{filename: "a.ex"}, %{filename: "b.ex"}] = index.modules[[:A, :B]]
    assert [%{filename: "a.ex"}] = index.modules[[:A]]
    assert MapSet.member?(index.guard_calls, :is_even)
  end
end
