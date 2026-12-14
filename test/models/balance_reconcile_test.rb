require "test_helper"
require "minitest/mock"

# Invoice balances must agree with the client's statement (issue 7: settled invoices shown as unpaid).
class BalanceReconcileTest < ActiveSupport::TestCase
  setup do
    @invoice = invoices(:one)
    @invoice.update_columns(deleted: false, paid: false, discount: 0, rate: 1, account_credit: 0)
    @client = @invoice.client
    @client.update_columns(currency_id: @invoice.currency_id)
    Transaction.where(client_id: @client.id).delete_all # the fixture's stray statement line
    @receipt = receipts(:one)
    @receipt.update_columns(currency_id: @invoice.currency_id, client_id: @client.id, deleted: false, invoice_id: nil, rate: 1)
    @invoice.license.update_columns(amount: 100, paid: false)
    @invoice.update_balance
  end

  test "a payment on account settles the client's unpaid invoice" do
    @receipt.update!(amount: @invoice.total)

    @invoice.reload
    assert @invoice.paid?
    assert_equal @invoice.total.to_d.round(2), @invoice.account_credit
    assert_equal 0, @invoice.balance
  end

  test "a part payment on account leaves the rest owing" do
    @receipt.update!(amount: 30)

    @invoice.reload
    assert @invoice.partly_paid?
    assert_equal @invoice.total.to_d - 30, @invoice.balance
  end

  test "voiding a payment on account reopens the invoice" do
    @receipt.update!(amount: @invoice.total)
    @receipt.update!(deleted: true)

    @invoice.reload
    assert_not @invoice.paid?
    assert_equal 0, @invoice.account_credit
  end

  test "a receipt cannot be attached to another client's invoice" do
    @receipt.invoice_id = invoices(:two).id

    assert_not @receipt.valid?
    assert_match "belongs to another client", @receipt.errors[:invoice].join
  end

  test "an old receipt attached to another client's invoice does not pay that invoice" do
    other = invoices(:two)
    @receipt.update_columns(client_id: clients(:two).id, invoice_id: @invoice.id, amount: @invoice.total)

    assert_equal 0, @invoice.total_paid
    assert_not_equal other.client_id, @invoice.client_id
  end

  test "an invoice saved with a number already in use gets the next free number" do
    taken = @invoice.invoice_number
    copy = @invoice.dup
    copy.invoice_date = @invoice.invoice_date + 1 # not a same-day duplicate
    copy.save!(validate: false)

    assert_not_equal taken, copy.invoice_number
    assert_equal 1, Invoice.where(tenant_id: @invoice.tenant_id, is_proforma: false, invoice_number: taken).count
  end

  test "an overpayment on one invoice pays off the client's next invoice" do
    nxt = invoices(:two)
    nxt.update_columns(client_id: @client.id, currency_id: @invoice.currency_id, deleted: false, is_proforma: false,
                       paid: false, discount: 0, rate: 1, account_credit: 0, invoice_date: @invoice.invoice_date + 1)
    nxt.update_balance
    extra = 10.to_d

    @receipt.update!(invoice_id: @invoice.id, amount: @invoice.total.to_d + extra)

    assert @invoice.reload.paid?
    assert_equal extra, nxt.reload.account_credit
    assert_equal nxt.total.to_d - extra, nxt.balance
  end

  test "with Attach Invoice to Receipt on, a receipt without an invoice is refused" do
    receipt = Receipt.new(@receipt.attributes.except("id", "reference_number", "source_reference"))
    receipt.reference_number = receipt.source_reference = "TEST-NO-INVOICE"
    receipt.invoice_id = receipt.invoice_reference = nil

    receipt.tenant.stub(:attach_invoice_to_receipt?, true) do
      assert_not receipt.valid?
      assert_match "must be attached", receipt.errors[:invoice].join
    end
  end

  test "a fully paid invoice gets no account credit" do
    @receipt.update!(invoice_id: @invoice.id, amount: @invoice.total)

    @invoice.reload
    assert @invoice.paid?
    assert_equal 0, @invoice.account_credit
  end
end
