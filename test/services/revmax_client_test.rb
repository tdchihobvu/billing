require "test_helper"

class RevmaxClientTest < ActiveSupport::TestCase
  LINE = [{ name: "Test Item", qty: 6000, price: 0.2, tax_code: "A" }].freeze

  test "VAT at 15.5% matches FDMS (dev server returned 13.42 on 100.00)" do
    r = RevmaxClient.build_receipt(invoice_no: "X", lines: [{ name: "S", qty: 2, price: 50, tax_code: "A" }])
    assert_equal 100.0, r[:invoiceAmount]
    assert_equal 13.42, r[:invoiceTaxAmount]
  end

  test "credit note negates amounts and keeps reference" do
    r = RevmaxClient.build_receipt(invoice_no: "TEST-CRN-A001", lines: LINE,
                                   receipt_type: "CreditNote", reference: "TEST-INV-A001")
    assert_equal(-1200.0, r[:invoiceAmount])
    assert_equal(-161.04, r[:invoiceTaxAmount])
    assert_equal "TEST-INV-A001", r[:referenceNumber]
  end

  test "allocate_vat sums exactly to ZIMRA's figure (invoice 661 case)" do
    shares = RevmaxClient.allocate_vat([664.13, 258.24], 15.5, 123.78)
    assert_equal [BigDecimal("89.13"), BigDecimal("34.65")], shares
    assert_equal BigDecimal("123.78"), shares.sum
  end

  test "allocate_vat handles credit notes" do
    assert_equal BigDecimal("-123.78"), RevmaxClient.allocate_vat([-664.13, -258.24], 15.5, -123.78).sum
  end

  test "zero-rated line adds no tax" do
    r = RevmaxClient.build_receipt(invoice_no: "X", lines: [{ name: "Bread", qty: 3, price: 1.2, tax_code: "B" }])
    assert_equal 3.6, r[:invoiceAmount]
    assert_equal 0.0, r[:invoiceTaxAmount]
  end
end
