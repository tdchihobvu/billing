class PaymentForm < ApplicationRecord
  # Transfers and card swipes come from the client's bank, so the receipt names it.
  def needs_bank?
    name.to_s.match?(/transfer|swipe/i)
  end
end
