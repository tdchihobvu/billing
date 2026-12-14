# Report columns: each Excel export lists its columns here once, so the Columns picker on the
# report page and the spreadsheet always agree. The picker sends columns[]=key; none sent = all.
module ReportsHelper
  Col = Struct.new(:key, :label, :value, :kind) # kind: :money, :int or nil (text)

  def client_address(client)
    return "" unless client
    [client.address_1, client.address_2, client.location, client.city].compact_blank.join(", ")
  end

  def chosen_columns(all)
    keys = Array(params[:columns]).map(&:to_s)
    picked = all.select { |c| keys.include?(c.key.to_s) }
    picked.presence || all
  end

  def invoice_category_label(invoice)
    (invoice.is_license && invoice.license&.license_category&.name) || invoice.description
  end

  def sales_columns
    [Col.new(:date, "Date", ->(i) { i.invoice_date&.strftime("%d/%m/%Y") }),
     Col.new(:invoice_no, "Invoice No.", ->(i) { i.invoice_number }),
     Col.new(:client, "Client Name", ->(i) { i.client&.name }),
     Col.new(:address, "Client Address", ->(i) { client_address(i.client) }),
     Col.new(:category, "Category", ->(i) { invoice_category_label(i) }),
     Col.new(:user, default_user_title, ->(i) { i.user&.user_fullname }),
     Col.new(:currency, "Currency", ->(i) { i.currency&.name }),
     Col.new(:amount, "Invoice Amount", ->(i) { i.total }, :money)]
  end

  def vat_sales_columns
    [Col.new(:date, "Date", ->(i) { i.invoice_date&.strftime("%d/%m/%Y") }),
     Col.new(:invoice_no, "Invoice No.", ->(i) { i.invoice_number }),
     Col.new(:client, "Client Name", ->(i) { i.client&.name }),
     Col.new(:address, "Client Address", ->(i) { client_address(i.client) }),
     Col.new(:vat_number, "VAT Number", ->(i) { i.client&.vat_number }),
     Col.new(:tin, "TIN Number", ->(i) { i.client&.bp_number }),
     Col.new(:excl, "Price Excl", ->(i) { i.sub_total }, :money),
     Col.new(:vat, "VAT", ->(i) { i.vat }, :money),
     Col.new(:incl, "Price Incl", ->(i) { i.total }, :money),
     Col.new(:category, "Category", ->(i) { invoice_category_label(i) }),
     Col.new(:user, default_user_title, ->(i) { i.user&.user_fullname }),
     Col.new(:currency, "Currency", ->(i) { i.currency&.name })]
  end

  def collections_columns
    [Col.new(:date, "Date", ->(r) { r.transaction_date&.strftime("%d/%m/%Y") }),
     Col.new(:reference, "Receipt No.", ->(r) { r.reference_number }),
     Col.new(:client, "Client Name", ->(r) { r.client&.name }),
     Col.new(:address, "Client Address", ->(r) { client_address(r.client) }),
     Col.new(:invoice_no, "Invoice No.", ->(r) { r.invoice&.invoice_number || r.invoice_reference }),
     Col.new(:payment_of, "Payment Of", ->(r) { r.description }),
     Col.new(:payment_form, "Payment Form", ->(r) { r.payment_method_with_bank }),
     Col.new(:user, default_user_title, ->(r) { r.user&.user_fullname }),
     Col.new(:currency, "Currency", ->(r) { r.currency&.name }),
     Col.new(:amount, "Amount", ->(r) { r.amount }, :money)]
  end

  def overdue_columns
    [Col.new(:client, "Client", ->(i) { i.client&.name }),
     Col.new(:address, "Client Address", ->(i) { client_address(i.client) }),
     Col.new(:phone, "Phone", ->(i) { i.client&.mobile.presence || i.client&.phone }),
     Col.new(:date, "Invoice date", ->(i) { i.invoice_date&.strftime("%d/%m/%Y") }),
     Col.new(:invoice_no, "Invoice No.", ->(i) { i.invoice_number }),
     Col.new(:currency, "Currency", ->(i) { i.currency&.name }),
     Col.new(:total, "Invoice total", ->(i) { i.invoice_total }, :money),
     Col.new(:paid, "Paid", ->(i) { i.amount_paid }, :money),
     Col.new(:balance, "Balance", ->(i) { i.invoice_total.to_d - i.amount_paid.to_d }, :money),
     Col.new(:due, "Due date", ->(i) { i.effective_due_date(invoice_validity)&.strftime("%d/%m/%Y") }),
     Col.new(:days, "Days overdue", ->(i) { i.days_overdue(invoice_validity) }, :int),
     Col.new(:user, default_user_title.presence || "Inspector", ->(i) { i.user&.fullname || i.user_fullname })]
  end

  def renewals_columns
    title = default_user_title.presence || "Inspector"
    [Col.new(:client, "Client name", ->(l) { l.client.name }),
     Col.new(:address, "Client address", ->(l) { client_address(l.client) }),
     Col.new(:phone, "Phone", ->(l) { l.client.mobile.presence || l.client.phone }),
     Col.new(:email, "Email", ->(l) { l.client.email }),
     Col.new(:licence, "Licence", ->(l) { l.license_option&.name }),
     Col.new(:period, "Valid period", ->(l) { l.renewal_date ? l.long_period : "Until #{l.expiry_date.strftime("%d %b %Y")}" }),
     Col.new(:from, "Valid from", ->(l) { l.renewal_date&.strftime("%d/%m/%Y") }),
     Col.new(:expires, "Expires on", ->(l) { l.expiry_date.strftime("%d/%m/%Y") }),
     Col.new(:days, "Days to expiry", ->(l) { (l.expiry_date - Date.current).to_i }, :int),
     Col.new(:amount, "Amount previously invoiced", ->(l) { l.invoice.invoice_total }, :money),
     Col.new(:currency, "Currency", ->(l) { l.invoice.currency.name }),
     Col.new(:invoice_no, "Invoice No.", ->(l) { l.invoice.invoice_number }),
     Col.new(:user, "Responsible #{title.downcase}", ->(l) { l.invoice.user&.fullname || l.invoice.user_fullname }),
     Col.new(:status, "Payment status", ->(l) { l.invoice.status&.humanize })]
  end

  # Writes the heading row and one row per record, numbered, for the chosen columns.
  # Returns the spreadsheet row number of the heading.
  def add_report_rows(sheet, cols, records, head: nil, money: nil)
    sheet.add_row ["#"] + cols.map(&:label), style: head
    header_row = sheet.rows.size
    types = [:integer] + cols.map { |c| { money: :float, int: :integer }.fetch(c.kind, :string) }
    styles = [nil] + cols.map { |c| c.kind == :money ? money : nil }
    records.each_with_index do |record, i|
      values = cols.map { |c| v = c.value.(record); c.kind == :money ? v.to_d.round(2).to_f : v }
      sheet.add_row [i + 1] + values, types: types, style: styles
    end
    header_row
  end

  # One total row per currency: money columns summed, the label under "#".
  def add_report_totals(sheet, cols, groups, style: nil, money: nil)
    groups.sort_by { |currency, _| currency.to_s }.each do |currency, list|
      values = cols.map do |c|
        if c.kind == :money then list.sum { |r| c.value.(r).to_d }.round(2).to_f
        elsif c.key == :currency then currency
        end
      end
      sheet.add_row ["Total (#{list.size})"] + values, style: [style] + cols.map { |c| c.kind == :money ? money : style }
    end
  end

  def report_last_column(cols)
    ("A".ord + cols.size).chr # "#" plus the chosen columns; reports have well under 26
  end
end
