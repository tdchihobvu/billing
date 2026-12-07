namespace :revmax do
  def revmax_dummy_invoice
    { invoice_no: "DUMMY-#{Time.now.strftime('%Y%m%d%H%M%S')}", # must be unique per receipt
      currency: "USD", notes: "Dummy invoice from core system",
      lines: [{ name: "Consulting Service", qty: 2, price: 50.00, tax_code: "A" },
              { name: "Bread", qty: 3, price: 1.20, tax_code: "B" }] }
  end

  desc "Print the dummy invoice payload without sending it"
  task dry_run: :environment do
    puts JSON.pretty_generate(RevmaxClient.build_receipt(**revmax_dummy_invoice))
  end

  desc "Send a dummy invoice to RevMax (the fiscal day must be open)"
  task dummy_invoice: :environment do
    puts JSON.pretty_generate(RevmaxClient.new.fiscalise(**revmax_dummy_invoice))
  end

  desc "Credit note reversing an invoice: rake revmax:credit_note[INV-NO]"
  task :credit_note, [:original] => :environment do |_, args|
    inv = revmax_dummy_invoice.merge(invoice_no: "CRN-#{Time.now.strftime('%Y%m%d%H%M%S')}")
    puts JSON.pretty_generate(RevmaxClient.new.fiscalise(receipt_type: "CreditNote", reference: args[:original], **inv))
  end

  %w[status config license].each do |m|
    desc "RevMax #{m}"
    task m => :environment do
      puts JSON.pretty_generate(RevmaxClient.new.public_send(m))
    end
  end

  # Recorded on Invoices > ZIMRA fiscal day like a person's open or close. Schedule close_day nightly
  # (cron / Task Scheduler) so a forgotten day never passes ZIMRA's 24-hour limit.
  { open_day: "open", close_day: "close" }.each do |task_name, action|
    desc "#{action.capitalize} the ZIMRA fiscal day (recorded as the scheduled task)"
    task task_name => :environment do
      event = FiscalDayEvent.perform(action)
      puts "#{event.success ? 'OK' : 'REFUSED'} day #{event.fiscal_day_no}: #{event.message}"
      exit 1 unless event.success
    end
  end
end
