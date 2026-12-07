class AddFiscalFieldsToInvoices < ActiveRecord::Migration[7.1]
  def change
    change_table :invoices, bulk: true do |t|
      t.string   :fiscal_qr_url              # RevMax "QRCode" - the ZIMRA verification URL
      t.string   :fiscal_verification_code   # e.g. 2CAC-D408-DF2B-4040
      t.string   :fdms_invoice_no            # ZIMRA receipt global number
      t.string   :fiscal_day_no
      t.string   :fiscal_device_id
      t.datetime :fiscalised_at
    end
    add_index :invoices, :fiscal_verification_code
  end
end
