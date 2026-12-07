class AddZimraCreditNotesAndFiscalDayLog < ActiveRecord::Migration[7.1]
  def change
    # Same fiscal fields as invoices: what RevMax returns when a credit note is sent to ZIMRA.
    change_table :credit_notes, bulk: true do |t|
      t.string   :fiscal_qr_url
      t.string   :fiscal_verification_code
      t.string   :fdms_invoice_no
      t.string   :fiscal_day_no
      t.string   :fiscal_device_id
      t.datetime :fiscalised_at
    end

    # Who opened or closed the ZIMRA fiscal day, when, and what RevMax answered.
    create_table :fiscal_day_events do |t|
      t.string   :action, null: false        # open or close
      t.string   :fiscal_day_no
      t.boolean  :success, null: false, default: false
      t.string   :message
      t.bigint   :user_id                     # nil when the scheduled task did it
      t.bigint   :tenant_id
      t.datetime :created_at, null: false
    end
    add_index :fiscal_day_events, :created_at
  end
end
