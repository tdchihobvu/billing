require "test_helper"

class FiscaliseInvoiceTest < ActiveSupport::TestCase
  # Stands in for the RevMax device; records what would have been sent.
  class FakeDevice
    attr_reader :sent

    def fiscalise(**receipt)
      @sent = receipt
      { "QRCode" => "https://fdms.zimra.co.zw/x", "VerificationCode" => "AAAA-BBBB", "FDMSInvoiceNo" => "77",
        "FiscalDayNo" => "5", "DeviceID" => "123",
        "receiptTaxes" => [{ "taxCode" => "A", "taxPercent" => 15.5, "taxAmount" => 3.08 }] }
    end
  end

  setup do
    @invoice = invoices(:two)
    License.where(invoice_id: @invoice.id).delete_all # a sales invoice: totals come from its lines
    @invoice.update_columns(license: false, discount: 0, deleted: false, is_proforma: false, fiscalised_at: nil)
    vat_types(:two).update_columns(rate: 15)
    @item = invoice_items(:two)
    @item.update_columns(quantity: 2, unit_price: 10, net_price: 10, line_total: 23, line_vat: 3, vat: 1.5, deleted: false)
    @device = FakeDevice.new
  end

  test "saves ZIMRA's result and keeps ZIMRA's VAT on the lines" do
    FiscaliseInvoice.call(@invoice, client: @device)

    assert_equal [{ name: "MyString", qty: 2, price: BigDecimal("11.5"), tax_code: "A", hs_code: "99001000" }], @device.sent[:lines]
    assert_equal "AAAA-BBBB", @invoice.reload.fiscal_verification_code
    assert @invoice.fiscalised_at
    assert_equal BigDecimal("3.08"), @item.reload.line_vat # not recomputed by InvoiceItem's before_save
  end

  test "refuses when the lines don't add up to the invoice total" do
    @invoice.update_columns(discount: 5)

    error = assert_raises(RevmaxClient::Error) { FiscaliseInvoice.call(@invoice, client: @device) }
    assert_match "invoice total", error.message
    assert_nil @device.sent
  end

  test "refuses proformas and never sends twice" do
    @invoice.update_columns(is_proforma: true)
    assert_raises(RevmaxClient::Error) { FiscaliseInvoice.call(@invoice, client: @device) }

    @invoice.update_columns(is_proforma: false, fiscalised_at: Time.current)
    FiscaliseInvoice.call(@invoice, client: @device)
    assert_nil @device.sent
  end
end
