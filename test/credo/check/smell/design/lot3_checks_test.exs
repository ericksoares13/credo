defmodule Credo.Check.Smell.Design.Lot3ChecksTest do
  use Credo.Test.Case

  alias Credo.Check.Smell.Design.{
    CodeOrganizationByProcess,
    ComplexExtractionsInClauses,
    LargeCodeGenerationByMacros,
    UnsupervisedProcess,
    UntestedPolymorphicBehaviors
  }

  describe "ComplexExtractionsInClauses" do
    test "reports clauses that select on the head and extract many body-only values" do
      clause = fn status ->
        """
        def process(%Invoice{id: id, customer: customer, amount: amount, currency: currency, status: #{status}, due: due})
            when due < 10 do
          notify(customer, id, amount, currency)
        end
        """
      end

      ("defmodule M do\n" <>
         Enum.map_join([":pending", ":paid", ":void"], "\n", clause) <> "\nend")
      |> to_source_file()
      |> run_check(ComplexExtractionsInClauses)
      |> assert_issue(fn issue -> assert issue.trigger == "process" end)
    end

    test "does not report dispatch on the head with extraction in the body" do
      ~S'''
      defmodule M do
        def process(%Invoice{status: :pending} = invoice), do: notify(invoice.customer, invoice.amount)
        def process(%Invoice{status: :paid} = invoice), do: archive(invoice.id)
      end
      '''
      |> to_source_file()
      |> run_check(ComplexExtractionsInClauses)
      |> refute_issues()
    end
  end

  describe "CodeOrganizationByProcess" do
    test "reports a GenServer whose calls only compute over the message" do
      ~S'''
      defmodule Tax do
        use GenServer
        def start_link(opts), do: GenServer.start_link(__MODULE__, opts)
        def vat(pid, amount), do: GenServer.call(pid, {:vat, amount})
        def init(rate), do: {:ok, rate}
        def handle_call({:vat, amount}, _from, rate), do: {:reply, amount * rate, rate}
        def handle_call({:net, amount}, _from, rate), do: {:reply, amount * (1 - rate), rate}
      end
      '''
      |> to_source_file()
      |> run_check(CodeOrganizationByProcess)
      |> assert_issue()
    end

    test "does not report a process that keeps changing state or uses runtime properties" do
      ~S'''
      defmodule Counter do
        use GenServer
        def init(n), do: {:ok, n}
        def handle_call(:get, _from, n), do: {:reply, n, n}
        def handle_cast(:inc, n), do: {:noreply, n + 1}
      end

      defmodule Poller do
        use GenServer
        def init(s), do: {:ok, s}
        def handle_call(:get, _from, s), do: {:reply, s, s}
        def handle_info(:poll, s), do: {:noreply, s}
      end
      '''
      |> to_source_file()
      |> run_check(CodeOrganizationByProcess)
      |> refute_issues()
    end
  end

  describe "UnsupervisedProcess" do
    test "reports a GenServer started without link outside a supervisor" do
      ~S'''
      defmodule RateLimiter do
        use GenServer
        def start(customer_id), do: GenServer.start(__MODULE__, customer_id, name: via(customer_id))
      end
      '''
      |> to_source_file()
      |> run_check(UnsupervisedProcess)
      |> assert_issue(fn issue -> assert issue.trigger == "start" end)
    end

    test "does not report start_link from use GenServer, dynamic supervisors or short tasks" do
      ~S'''
      defmodule Worker do
        use GenServer
        def start_link(arg), do: GenServer.start_link(__MODULE__, arg)
        def start_child(arg), do: DynamicSupervisor.start_child(Sup, {Worker, arg})
        def fire(msg), do: Task.start(fn -> deliver(msg) end)
      end
      '''
      |> to_source_file()
      |> run_check(UnsupervisedProcess)
      |> refute_issues()
    end
  end

  describe "LargeCodeGenerationByMacros" do
    test "reports a large quote with inline validation logic" do
      checks =
        Enum.map_join(1..12, "\n", fn i ->
          "      unless is_binary(Keyword.get(opts, :f#{i})), do: raise(ArgumentError, \"f#{i} must be a binary\")"
        end)

      """
      defmodule Dsl do
        defmacro define(name, opts) do
          quote do
            opts = unquote(opts)
      #{checks}
            def unquote(name)(), do: opts
          end
        end
      end
      """
      |> to_source_file()
      |> run_check(LargeCodeGenerationByMacros)
      |> assert_issue(fn issue -> assert issue.trigger == "define" end)
    end

    test "does not report a quote that delegates to a function" do
      ~S'''
      defmodule Dsl do
        defmacro define(name, opts) do
          quote do
            Dsl.__define__(__MODULE__, unquote(name), unquote(opts))
          end
        end
      end
      '''
      |> to_source_file()
      |> run_check(LargeCodeGenerationByMacros)
      |> refute_issues()
    end
  end

  describe "UntestedPolymorphicBehaviors" do
    test "reports coercion of an untyped argument followed by string operations" do
      ~S'''
      def format_recipient(recipient) do
        recipient
        |> to_string()
        |> String.trim()
      end

      def serialize(value) do
        str = to_string(value)
        String.replace(str, "\"", "\"\"")
      end
      '''
      |> to_source_file()
      |> run_check(UntestedPolymorphicBehaviors)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "does not report guarded arguments or plain coercion" do
      ~S'''
      def a(name) when is_binary(name), do: name |> to_string() |> String.trim()
      def b(value), do: to_string(value)
      def c(items), do: Enum.map(items, &(&1 * 2))
      '''
      |> to_source_file()
      |> run_check(UntestedPolymorphicBehaviors)
      |> refute_issues()
    end
  end
end
