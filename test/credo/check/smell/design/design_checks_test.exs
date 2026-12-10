defmodule Credo.Check.Smell.Design.DesignChecksTest do
  use Credo.Test.Case

  alias Credo.Check.Smell.Design.{
    CompileTimeGlobalConfiguration,
    DataManipulationByMigration,
    UsingAppConfigurationForLibraries,
    UsingExceptionsForControlFlow
  }

  describe "CompileTimeGlobalConfiguration" do
    test "reports reads in an attribute, in the module body and in a macro outside quote" do
      ~S'''
      defmodule DashSplitter do
        @parts Application.fetch_env!(:app, :parts)
        timeout = Application.get_env(:app, :timeout)

        defmacro m do
          value = Application.get_all_env(:app)
          quote do: unquote(value)
        end
      end
      '''
      |> to_source_file()
      |> run_check(CompileTimeGlobalConfiguration)
      |> assert_issues(fn issues -> assert length(issues) == 3 end)
    end

    test "does not report runtime reads, compile_env or config files" do
      ~S'''
      defmodule DashSplitter do
        @parts Application.compile_env(:app, :parts)
        def parts, do: Application.fetch_env!(:app, :parts)
      end
      '''
      |> to_source_file()
      |> run_check(CompileTimeGlobalConfiguration)
      |> refute_issues()

      "import Config\nconfig :app, x: Application.get_env(:other, :x)"
      |> to_source_file("config/config.exs")
      |> run_check(CompileTimeGlobalConfiguration)
      |> refute_issues()
    end
  end

  describe "UsingAppConfigurationForLibraries" do
    test "reports a public function that reads its own library's configuration" do
      ~S'''
      defmodule DashSplitter do
        def split(string), do: String.split(string, "-", parts: Application.fetch_env!(:dash_splitter, :parts))
      end
      '''
      |> to_source_file()
      |> run_check(UsingAppConfigurationForLibraries)
      |> assert_issue(fn issue -> assert issue.trigger == "split" end)
    end

    test "does not report other applications' config or start-up code" do
      ~S'''
      defmodule DashSplitter do
        def level, do: Application.get_env(:logger, :level)
        def start(_type, _args), do: Application.get_env(:dash_splitter, :children)
      end
      '''
      |> to_source_file()
      |> run_check(UsingAppConfigurationForLibraries)
      |> refute_issues()
    end
  end

  describe "DataManipulationByMigration" do
    test "reports a schema change that also writes data through a private function" do
      ~S'''
      defmodule Repo.Migrations.AddStatus do
        use Ecto.Migration

        def change do
          alter table("guitars") do
            add :status, :string
          end

          flush()
          backfill()
        end

        defp backfill, do: repo().update_all("guitars", set: [status: "ok"])
      end
      '''
      |> to_source_file()
      |> run_check(DataManipulationByMigration)
      |> assert_issue()
    end

    test "classifies SQL by its first keyword" do
      ~S'''
      defmodule Repo.Migrations.Trigger do
        use Ecto.Migration

        def up do
          create table("logs") do
            add :msg, :string
          end

          execute "CREATE TRIGGER t AFTER UPDATE ON logs FOR EACH ROW EXECUTE FUNCTION f()"
        end
      end
      '''
      |> to_source_file()
      |> run_check(DataManipulationByMigration)
      |> refute_issues()
    end
  end

  describe "UsingExceptionsForControlFlow" do
    test "reports a rescue that turns a raise of another file into a value" do
      [
        ~S'''
        defmodule Billing.Processor do
          def charge(amount) do
            if amount <= 0, do: raise(ArgumentError, "invalid amount")
            {:charged, amount}
          end
        end
        '''
        |> to_source_file("/no_project/lib/processor.ex"),
        ~S'''
        defmodule Billing.Client do
          def run(amount) do
            try do
              {:ok, Processor.charge(amount)}
            rescue
              e in ArgumentError -> {:error, e.message}
            end
          end
        end
        '''
        |> to_source_file("/no_project/lib/client.ex")
      ]
      |> run_check(UsingExceptionsForControlFlow)
      |> assert_issue()
    end

    test "does not report a rescue that re-raises" do
      ~S'''
      defmodule M do
        def f(x), do: if(x, do: raise("boom"), else: :ok)

        def g(x) do
          M.f(x)
        rescue
          e -> reraise e, __STACKTRACE__
        end
      end
      '''
      |> to_source_file()
      |> run_check(UsingExceptionsForControlFlow)
      |> refute_issues()
    end
  end
end
