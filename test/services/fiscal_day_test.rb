require "test_helper"

class FiscalDayTest < ActiveSupport::TestCase
  # A RevmaxClient whose HTTP answers are canned: { "GetStatus" => {...}, ... }.
  class CannedClient < RevmaxClient
    attr_reader :asked

    def initialize(answers)
      super(base_url: "http://revmax.test")
      @answers = answers
      @asked = []
    end

    def request(endpoint, _payload = nil)
      @asked << endpoint
      @answers.fetch(endpoint)
    end
  end

  CLOSE_FAILED = { "Code" => "0", "Message" => '{"fiscalDayStatus":"FiscalDayCloseFailed","lastFiscalDayNo":472,' \
                                                '"fiscalDayClosingErrorCode":"ReceiptsWithValidationErrors"}' }.freeze

  test "status reads the close-failed state RevMax reports as an error" do
    status = CannedClient.new("GetStatus" => CLOSE_FAILED).status
    assert_equal "FiscalDayCloseFailed", status["fiscalDayStatus"]
    assert_equal 472, status["lastFiscalDayNo"]
  end

  test "a real status error still raises" do
    client = CannedClient.new("GetStatus" => { "Code" => "0", "Message" => "Failed to get Device Status" })
    assert_raises(RevmaxClient::Error) { client.status }
  end

  test "sending a receipt never opens a closed day by itself" do
    client = CannedClient.new("GetStatus" => { "Code" => "1", "Data" => { "fiscalDayStatus" => "FiscalDayClosed" } })
    error = assert_raises(RevmaxClient::Error) { client.fiscalise(invoice_no: "X", lines: [{ name: "S", qty: 1, price: 1 }]) }
    assert_equal RevmaxClient::DAY_CLOSED_MESSAGE, error.message
    assert_equal ["GetStatus"], client.asked
  end

  test "opening the day is recorded with who did it and the day number" do
    client = CannedClient.new("OpenFiscalDay" => { "Code" => "1", "Message" => "Fiscal Day Opened", "Data" => { "fiscalDayNo" => 473 } })
    event = FiscalDayEvent.perform("open", user: users(:one), client: client)

    assert event.success
    assert_equal "473", event.fiscal_day_no
    assert_equal users(:one).id, event.user_id
    assert_equal event, FiscalDayEvent.last_opened
  end

  test "a refused close is recorded too, with ZIMRA's reason" do
    client = CannedClient.new("CloseFiscalDay" => { "Code" => "0", "Message" => "Failed to close Fiscal Day" },
                              "GetStatus" => CLOSE_FAILED)
    event = FiscalDayEvent.perform("close", client: client)

    assert_not event.success
    assert_match "Failed to close Fiscal Day", event.message
    assert_equal "472", event.fiscal_day_no
    assert_equal "Scheduled task", event.by
  end
end
