# The bank the client paid from, asked for on transfers and card swipes.
class AddClientBankToReceipts < ActiveRecord::Migration[7.1]
  def change
    add_column :receipts, :client_bank, :string
  end
end
