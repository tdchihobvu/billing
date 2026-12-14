require "test_helper"

class InvoicesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @invoice = invoices(:one)
  end

  test "should get index" do
    get invoices_url
    assert_response :success
  end

  test "should get new" do
    get new_invoice_url
    assert_response :success
  end

  test "should create invoice" do
    assert_difference("Invoice.count") do
      post invoices_url, params: { invoice: fresh_attributes(@invoice).merge("invoice_date" => Date.today + 1) }
    end

    assert_redirected_to invoice_url(Invoice.last)
  end

  test "vehicles are kept only on a Vehicle License" do
    license = @invoice.license
    vehicle = Vehicle.create!(tenant_id: @invoice.tenant_id, client_id: @invoice.client_id, registration_number: "ABX 8409")
    vehicles_cat = LicenseCategory.create!(name: "Vehicle License")
    music_cat = license_categories(:one)
    send_with = ->(category) {
      patch invoice_url(@invoice), params: { vehicle_ids: [vehicle.id],
        invoice: { client_id: @invoice.client_id, license_attributes: { id: license.id, license_category_id: category.id, amount: 100 } } }
    }

    send_with.(vehicles_cat)
    assert_equal [vehicle.id], license.reload.vehicle_ids

    send_with.(music_cat)
    assert_empty license.reload.vehicle_ids
    assert vehicles_cat.vehicle?
    assert_not music_cat.vehicle?
  end

  test "should show invoice" do
    get invoice_url(@invoice)
    assert_response :success
  end

  test "should get edit" do
    get edit_invoice_url(@invoice)
    assert_response :success
  end

  test "should update invoice" do
    patch invoice_url(@invoice), params: { invoice: { bank_id: @invoice.bank_id, client_id: @invoice.client_id, currency_id: @invoice.currency_id, deleted: @invoice.deleted, invoice_date: @invoice.invoice_date, invoice_number: @invoice.invoice_number, is_proforma: @invoice.is_proforma, paid: @invoice.paid, sent: @invoice.sent, user_id: @invoice.user_id } }
    assert_redirected_to invoice_url(@invoice)
  end

  test "should soft delete invoice" do
    assert_no_difference("Invoice.count") do
      delete invoice_url(@invoice)
    end

    assert_equal true, @invoice.reload.deleted
    assert_redirected_to invoices_url
  end

  test "should page invoices as json" do
    invoices(:one).update_columns(invoice_date: Date.today, deleted: false)
    get invoices_url(format: :json), params: { draw: 1, order: { "0" => { column: 1, dir: "desc" } } }

    assert_response :success
    assert_equal 9, response.parsed_body["data"].first.size
  end
end
