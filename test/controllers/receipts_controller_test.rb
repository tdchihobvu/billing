require "test_helper"

class ReceiptsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @receipt = receipts(:one)
  end

  test "should get index" do
    get receipts_url
    assert_response :success
  end

  test "should get new" do
    get new_receipt_url
    assert_response :success
  end

  test "should create receipt" do
    assert_difference("Receipt.count") do
      post receipts_url, params: { receipt: fresh_attributes(@receipt) }
    end

    assert_redirected_to receipt_url(Receipt.last)
  end

  test "the receipt form asks for the client's bank on transfers and swipes" do
    payment_forms(:two).update!(name: "Transfer")
    get edit_receipt_url(@receipt)

    assert_select "[data-controller=receipt-form]"
    assert_select "option[data-needs-bank=true]", text: "Transfer"
    assert_select "[data-receipt-form-target=field] input[name='receipt[client_bank]'][list=client-banks]"
  end

  test "should show receipt" do
    get receipt_url(@receipt)
    assert_response :success
  end

  test "should get edit" do
    get edit_receipt_url(@receipt)
    assert_response :success
  end

  test "should update receipt" do
    patch receipt_url(@receipt), params: { receipt: { amount: @receipt.amount, client_id: @receipt.client_id, currency_id: @receipt.currency_id, deleted: @receipt.deleted, description: @receipt.description, invoice_id: @receipt.invoice_id, payment_form_id: @receipt.payment_form_id, rate: @receipt.rate, reference_number: @receipt.reference_number, transaction_date: @receipt.transaction_date, user_id: @receipt.user_id } }
    assert_redirected_to receipt_url(@receipt)
  end

  test "should soft delete receipt" do
    assert_no_difference("Receipt.count") do
      delete receipt_url(@receipt)
    end

    assert_equal true, @receipt.reload.deleted
    assert_redirected_to receipts_url
  end
end
