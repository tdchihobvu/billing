require "test_helper"

class FiscaliseCreditNoteTest < ActiveSupport::TestCase
  setup do
    @invoice = invoices(:two)
    License.where(invoice_id: @invoice.id).delete_all
    @invoice.update_columns(license: false, discount: 0, deleted: false, is_proforma: false, fiscalised_at: 1.day.ago,
                            invoice_number: "DAPINV0300")
    vat_types(:two).update_columns(rate: 15)
    invoice_items(:two).update_columns(quantity: 2, unit_price: 10, net_price: 10, line_total: 23, line_vat: 3, vat: 1.5, deleted: false)
    @credit_note = credit_notes(:two)
    @credit_note.update_columns(document_number: "CRN00099", reason: "Wrong goods", invoice_amount: @invoice.total)
    @device = FiscaliseInvoiceTest::FakeDevice.new
  end

  test "sends the invoice's lines as a credit note referencing the invoice, and saves ZIMRA's result" do
    FiscaliseCreditNote.call(@credit_note, client: @device)

    assert_equal "CreditNote", @device.sent[:receipt_type]
    assert_equal "DAPINV0300", @device.sent[:reference]
    assert_equal "CRN00099", @device.sent[:invoice_no]
    assert_equal "Wrong goods", @device.sent[:notes]
    assert_equal BigDecimal("11.5"), @device.sent[:lines].first[:price] # RevmaxClient negates it
    assert_equal "AAAA-BBBB", @credit_note.reload.fiscal_verification_code
    assert @credit_note.fiscalised_at
  end

  test "refuses while the invoice itself isn't at ZIMRA" do
    @invoice.update_columns(fiscalised_at: nil)
    error = assert_raises(RevmaxClient::Error) { FiscaliseCreditNote.call(@credit_note, client: @device) }
    assert_match "Send invoice DAPINV0300 to ZIMRA first", error.message
    assert_nil @device.sent
  end

  test "refuses when the invoice total changed since the credit note was raised" do
    @credit_note.update_columns(invoice_amount: 5)
    assert_raises(RevmaxClient::Error) { FiscaliseCreditNote.call(@credit_note, client: @device) }
    assert_nil @device.sent
  end

  test "never sends twice" do
    @credit_note.update_columns(fiscalised_at: Time.current)
    FiscaliseCreditNote.call(@credit_note, client: @device)
    assert_nil @device.sent
  end
end
