require "test_helper"

# ZIMURA feedback: on a transfer or swipe the cashier asks the client which bank they paid from.
class ReceiptBankTest < ActiveSupport::TestCase
  setup do
    @receipt = receipts(:one)
    @receipt.update_columns(device_id: nil, client_bank: nil)
    @transfer = payment_forms(:two).tap { |f| f.update!(name: "Transfer") }
  end

  test "a transfer without the client's bank is refused" do
    @receipt.payment_form = @transfer
    @receipt.client_bank = "  "

    assert_not @receipt.valid?
    assert_match "must be given for a transfer", @receipt.errors[:client_bank].join
  end

  test "a transfer with the client's bank is accepted and shown with the method" do
    @receipt.payment_form = @transfer
    @receipt.client_bank = " CBZ  Bank "

    @receipt.valid?
    assert_empty @receipt.errors[:client_bank]
    assert_equal "Transfer from CBZ Bank", @receipt.payment_method_with_bank
  end

  test "cash needs no bank, and a leftover bank is dropped" do
    @receipt.payment_form = payment_forms(:one).tap { |f| f.update!(name: "Cash") }
    @receipt.client_bank = "CBZ"

    @receipt.valid?
    assert_empty @receipt.errors[:client_bank]
    assert_nil @receipt.client_bank
  end

  test "Payment of is taken from the invoice when left blank, and kept when typed" do
    invoice = invoices(:one)
    @receipt.update_columns(client_id: invoice.client_id)
    @receipt.invoice = invoice
    @receipt.description = ""

    @receipt.valid?
    assert_equal invoice.payment_of, @receipt.description
    assert_match(/invoice #{invoice.invoice_number}\z/, invoice.payment_of)
    assert_match(/#{invoice.license.license_category.name} licence/, invoice.payment_of)

    @receipt.description = "Part payment, cash at office"
    @receipt.valid?
    assert_equal "Part payment, cash at office", @receipt.description
  end

  test "phone receipts are not held to it" do
    @receipt.device_id = 1
    @receipt.payment_form = @transfer

    @receipt.valid?
    assert_empty @receipt.errors[:client_bank]
  end
end
