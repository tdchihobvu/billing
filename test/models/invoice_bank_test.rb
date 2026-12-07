require "test_helper"

class InvoiceBankTest < ActiveSupport::TestCase
  test "bank is the invoice's own company bank, never another company's" do
    own, other = banks(:one), banks(:two)
    assert_not_equal own.tenant_id, other.tenant_id
    invoice = Invoice.new(tenant_id: own.tenant_id)

    assert_nil invoice.bank
    invoice.bank_id = own.id
    assert_equal own, invoice.bank
    invoice.bank_id = other.id
    assert_nil invoice.bank
  end
end
