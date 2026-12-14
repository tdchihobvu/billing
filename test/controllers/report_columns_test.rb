require "test_helper"

# ZIMURA feedback: reports show client addresses, and exports carry only the columns picked.
class ReportColumnsTest < ActionDispatch::IntegrationTest
  setup do
    @invoice = invoices(:one)
    @invoice.update_columns(deleted: false, is_proforma: false, invoice_date: Date.current)
    @invoice.client.update_columns(address_1: "12 Samora Machel Ave", address_2: nil, location: nil, city: "Harare")
  end

  def sheet_rows
    file = Tempfile.new(["report", ".xlsx"], binmode: true)
    file.write(response.body)
    file.close
    sheet = Roo::Excelx.new(file.path)
    (1..sheet.last_row).map { |r| sheet.row(r) }
  end

  test "the sales export has only the columns picked, address included" do
    get sales_reports_url(format: :xlsx), params: { start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month,
                                                    columns: %w[client address amount] }
    assert_response :success

    rows = sheet_rows
    heading = rows.find { |r| r.first == "#" }
    assert_equal ["#", "Client Name", "Client Address", "Invoice Amount"], heading
    assert_includes rows.map { |r| r[2] }, "12 Samora Machel Ave, Harare"
  end

  test "with no columns picked the export has them all" do
    get sales_reports_url(format: :xlsx), params: { start_date: Date.current.beginning_of_month, end_date: Date.current.end_of_month }

    heading = sheet_rows.find { |r| r.first == "#" }
    assert_includes heading, "Client Address"
    assert_includes heading, "Invoice No."
  end

  test "report pages offer the Columns picker" do
    get sales_reports_url
    assert_select "[data-controller=report-columns] input[type=checkbox][value=address]"
    get overdue_invoices_reports_url
    assert_select "[data-controller=report-columns]"
  end

  test "every Excel export still builds" do
    range = { from: "2024-01-01", to: Date.current.to_s }
    [vat_sales_reports_url(format: :xlsx, start_date: range[:from], end_date: range[:to]),
     collections_reports_url(format: :xlsx, **range), overdue_invoices_reports_url(format: :xlsx, columns: %w[client days]),
     upcoming_renewals_reports_url(format: :xlsx, **range, columns: %w[address amount]),
     inspector_report_reports_url(format: :xlsx, **range)].each do |url|
      get url
      assert_response :success, url
    end
  end
end
