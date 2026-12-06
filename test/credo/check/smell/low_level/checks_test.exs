defmodule Credo.Check.Smell.LowLevel.ChecksTest do
  use Credo.Test.Case

  alias Credo.Check.Smell.LowLevel.{
    ComplexBranching,
    ComplexElseClausesInWith,
    DynamicAtomCreation,
    ModulesWithIdenticalNames,
    UnnecessaryMacros
  }

  test "all smell checks are in the :smell category and describe their strategies" do
    for check <- [
          ComplexBranching,
          ComplexElseClausesInWith,
          DynamicAtomCreation,
          ModulesWithIdenticalNames,
          UnnecessaryMacros
        ] do
      assert check.category() == :smell
      assert :smell in check.tags()
      assert Keyword.has_key?(check.strategies(), check.param_defaults()[:strategy])
    end
  end

  describe "ComplexBranching" do
    defp long_dispatch(arms) do
      body =
        Enum.map_join(1..arms, "\n", fn i ->
          """
              {:error, :reason_#{i}} ->
                Logger.warning("failed #{i}")
                notify(:reason_#{i})
                {:error, :reason_#{i}}
          """
        end)

      "def handle(resp) do\n  case resp do\n    {:ok, v} -> v\n#{body}\n  end\nend\n"
    end

    test "reports a long function that dispatches on result shapes inline" do
      long_dispatch(9) |> to_source_file() |> run_check(ComplexBranching) |> assert_issue()
    end

    test "does not report the same dispatch when it is short" do
      long_dispatch(2) |> to_source_file() |> run_check(ComplexBranching) |> refute_issues()
    end

    test "base reports long functions with scattered ifs; refined requires a concentrated dispatch" do
      ifs =
        Enum.map_join(1..9, "\n", fn i ->
          "  x = if x > #{i} do\n    log(x)\n    x - #{i}\n  else\n    x\n  end"
        end)

      code = "def algorithm(x) do\n#{ifs}\n  x\nend\n"

      code |> to_source_file() |> run_check(ComplexBranching, strategy: :base) |> assert_issue()
      code |> to_source_file() |> run_check(ComplexBranching) |> refute_issues()
    end
  end

  describe "ComplexElseClausesInWith" do
    test "reports the catalog example (2 else clauses of different shapes with logic)" do
      ~S'''
      def open_decoded_file(path) do
        with {:ok, encoded} <- File.read(path),
             {:ok, decoded} <- Base.decode64(encoded) do
          {:ok, String.trim(decoded)}
        else
          {:error, _} ->
            Logger.error("cannot read")
            :badfile
          :error -> :badencoding
        end
      end
      '''
      |> to_source_file()
      |> run_check(ComplexElseClausesInWith)
      |> assert_issue(fn issue -> assert issue.trigger == "with" end)
    end

    test "does not report a single mapped error shape" do
      ~S'''
      def run(id) do
        with {:ok, a} <- fetch(id), {:ok, b} <- check(a) do
          b
        else
          {:error, :not_found} ->
            Logger.info("missing")
            :ok
          {:error, reason} -> {:error, reason}
        end
      end
      '''
      |> to_source_file()
      |> run_check(ComplexElseClausesInWith)
      |> refute_issues()
    end
  end

  describe "DynamicAtomCreation" do
    test "reports runtime conversion of a parameter" do
      "defmodule M do\n def f(name), do: String.to_atom(name)\nend"
      |> to_source_file()
      |> run_check(DynamicAtomCreation)
      |> assert_issue(fn issue -> assert issue.trigger == "to_atom" end)
    end

    test "does not report compile-time generation or bounded input" do
      ~S'''
      defmodule M do
        for name <- ~w(get post) do
          def unquote(String.to_atom(name))(), do: :ok
        end

        def kind(k) when k in ~w(a b), do: String.to_atom(k)
        def fixed, do: String.to_atom("#{@prefix}_id")
      end
      '''
      |> to_source_file()
      |> run_check(DynamicAtomCreation)
      |> refute_issues()
    end
  end

  describe "ModulesWithIdenticalNames" do
    test "reports a module defined in two files" do
      [
        "defmodule Billing.Invoice do\n def a, do: 1\nend"
        |> to_source_file("/no_project/lib/billing/invoice.ex"),
        "defmodule Billing.Invoice do\n def b, do: 2\nend"
        |> to_source_file("/no_project/lib/legacy/invoice.ex")
      ]
      |> run_check(ModulesWithIdenticalNames)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "in a library, reports a short name outside the project namespace" do
      # this test runs inside Credo's own project, which is a library (`package:`)
      "defmodule Utils do\n def a, do: 1\nend"
      |> to_source_file("lib/utils.ex")
      |> run_check(ModulesWithIdenticalNames)
      |> assert_issue()

      "defmodule Credo.Utils do\n def a, do: 1\nend"
      |> to_source_file("lib/credo/utils.ex")
      |> run_check(ModulesWithIdenticalNames)
      |> refute_issues()
    end

    test "resolves nesting and ignores alternative definitions under if" do
      ~S'''
      defmodule A do
        defmodule B, do: nil
      end

      if Code.ensure_loaded?(Jason) do
        defmodule Enc, do: def(e(x), do: Jason.encode!(x))
      else
        defmodule Enc, do: def(e(x), do: inspect(x))
      end
      '''
      # an absolute path outside any Mix project: no mix.exs, so LIB is false
      |> to_source_file("/no_project/lib/a.ex")
      |> run_check(ModulesWithIdenticalNames)
      |> refute_issues()

      "defmodule A do\n defmodule B, do: nil\nend\ndefmodule A.B, do: nil"
      |> to_source_file("/no_project/lib/a.ex")
      |> run_check(ModulesWithIdenticalNames)
      |> assert_issues()
    end
  end

  describe "UnnecessaryMacros" do
    test "reports the catalog example" do
      ~S'''
      defmodule MyMath do
        defmacro sum(v1, v2) do
          quote do
            unquote(v1) + unquote(v2)
          end
        end
      end
      '''
      |> to_source_file()
      |> run_check(UnnecessaryMacros)
      |> assert_issue(fn issue -> assert issue.trigger == "sum" end)
    end

    test "does not report macros that need to be macros" do
      ~S'''
      defmodule Needed do
        defmacro __using__(_), do: quote(do: import(Needed))
        defmacro unless_(c, x), do: quote(do: if(unquote(c), do: nil, else: unquote(x)))
        defmacro defget(name), do: quote(do: def(unquote(name)(), do: 1))
        defmacro is_even(x), do: quote(do: rem(unquote(x), 2) == 0)
        defmacro schema_field(n), do: quote(do: field(unquote(n), :string))

        def f(x) when is_even(x), do: x
      end
      '''
      |> to_source_file()
      |> run_check(UnnecessaryMacros)
      |> refute_issues()
    end
  end
end
