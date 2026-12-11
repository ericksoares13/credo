defmodule Credo.Check.Smell.Design.Lot4ChecksTest do
  use Credo.Test.Case

  alias Credo.Check.Smell.Design.{
    AgentObsession,
    GenServerEnvy,
    LargeMessages,
    UnrelatedMultiClauseFunction,
    UseInsteadOfImport
  }

  describe "UseInsteadOfImport" do
    test "reports a use whose __using__ only imports, also across files" do
      [
        ~S'''
        defmodule Billing.Helpers do
          defmacro __using__(_opts) do
            quote do
              import Billing.CurrencyUtils
            end
          end
        end
        '''
        |> to_source_file("/no_project/lib/helpers.ex"),
        "defmodule Billing.Invoice do\n  use Billing.Helpers\nend"
        |> to_source_file("/no_project/lib/invoice.ex")
      ]
      |> run_check(UseInsteadOfImport)
      |> assert_issue(fn issue -> assert issue.trigger == "use" end)
    end

    test "does not report a __using__ that needs use" do
      ~S'''
      defmodule Plugin do
        defmacro __using__(opts) do
          quote do
            @behaviour Plugin
            import Plugin
            @name unquote(opts[:name])
          end
        end
      end

      defmodule MyPlugin do
        use Plugin, name: :mine
      end
      '''
      |> to_source_file()
      |> run_check(UseInsteadOfImport)
      |> refute_issues()
    end
  end

  describe "AgentObsession" do
    test "reports modules that access an Agent they do not own" do
      ~S'''
      defmodule Audit.A do
        def record(pid, e), do: Agent.update(pid, fn es -> [e | es] end)
      end

      defmodule Audit.B do
        def last(pid), do: Agent.get(pid, fn es -> hd(es) end)
      end
      '''
      |> to_source_file()
      |> run_check(AgentObsession)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "does not report the module that owns the Agent" do
      ~S'''
      defmodule Bucket do
        use Agent
        def start_link(_), do: Agent.start_link(fn -> %{} end, name: __MODULE__)
        def get(key), do: Agent.get(__MODULE__, &Map.get(&1, key))
        def put(key, value), do: Agent.update(__MODULE__, &Map.put(&1, key, value))
      end
      '''
      |> to_source_file()
      |> run_check(AgentObsession)
      |> refute_issues()
    end
  end

  describe "GenServerEnvy" do
    test "reports an Agent function that calls a service and a spawned receive loop" do
      ~S'''
      defmodule Charges do
        def charge(id, amount) do
          Agent.get_and_update(__MODULE__, fn state ->
            {PaymentGateway.charge(id, amount), state}
          end)
        end

        def start, do: spawn(fn -> loop(%{}) end)

        defp loop(state) do
          receive do
            {:put, k, v} -> loop(Map.put(state, k, v))
          end
        end
      end
      '''
      |> to_source_file()
      |> run_check(GenServerEnvy)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "does not report an Agent that only reads and updates its state" do
      ~S'''
      defmodule Counter do
        def inc(pid), do: Agent.update(pid, &(&1 + 1))
        def get(pid), do: Agent.get(pid, fn n -> n end)
        def run(f), do: Task.start(fn -> f.() end)
      end
      '''
      |> to_source_file()
      |> run_check(GenServerEnvy)
      |> refute_issues()
    end
  end

  describe "UnrelatedMultiClauseFunction" do
    defp long_clause(type, call) do
      body = Enum.map_join(1..11, "\n", fn i -> "    x#{i} = #{call}(x, #{i})" end)
      "  def process(%#{type}{} = x) do\n#{body}\n    {:ok, x}\n  end\n"
    end

    test "reports long clauses that handle different types" do
      ("defmodule M do\n" <>
         long_clause("Invoice", "Payments.charge") <>
         long_clause("Refund", "Ledger.reverse") <> "end")
      |> to_source_file()
      |> run_check(UnrelatedMultiClauseFunction)
      |> assert_issue(fn issue -> assert issue.trigger == "process" end)
    end

    test "does not report one-line dispatch per type or callbacks" do
      ~S'''
      defmodule M do
        def to_json(%User{} = u), do: %{id: u.id}
        def to_json(%Post{} = p), do: %{id: p.id}

        @impl true
        def handle_call(%Get{} = g, _from, s), do: {:reply, g, s}
        def handle_call(%Put{} = p, _from, s), do: {:reply, :ok, [p | s]}
      end
      '''
      |> to_source_file()
      |> run_check(UnrelatedMultiClauseFunction)
      |> refute_issues()
    end
  end

  describe "LargeMessages" do
    test "reports a message carrying data loaded or built in the function" do
      ~S'''
      defmodule Archiver do
        def enqueue(pid) do
          users = UserRepo.all_inactive(180)
          send(pid, {:archive_users, users})
        end

        def report(pid, account) do
          rows = Enum.map(account.entries, &format/1)
          GenServer.cast(pid, {:report, rows})
        end
      end
      '''
      |> to_source_file()
      |> run_check(LargeMessages)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "does not report small messages or binaries" do
      ~S'''
      defmodule Client do
        def put(pid, key, value), do: GenServer.cast(pid, {:put, key, value})

        def upload(pid, path) do
          data = File.read!(path)
          send(pid, {:upload, data})
        end
      end
      '''
      |> to_source_file()
      |> run_check(LargeMessages)
      |> refute_issues()
    end
  end
end
