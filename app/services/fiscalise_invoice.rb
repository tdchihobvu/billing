# Sends an Invoice to RevMax (ZIMRA FDMS) and saves the result (QR URL, verification code, ...) on it.
# Line VAT is rewritten from ZIMRA's figures so local VAT never drifts from what ZIMRA recorded.
#
#   FiscaliseInvoice.call(invoice)          # after the invoice and its items are saved
class FiscaliseInvoice
  def self.call(invoice, client: RevmaxClient.new) = new(invoice, client).call

  def initialize(invoice, client)
    @invoice = invoice
    @client = client
  end

  def call
    return @invoice if @invoice.fiscalised_at.present? # never submit twice; FDMS rejects duplicates anyway
    raise RevmaxClient::Error, "Proformas can't be sent to ZIMRA" if @invoice.is_proforma?
    raise RevmaxClient::Error, "This invoice is no longer active" if @invoice.deleted?

    result = @client.fiscalise(invoice_no: @invoice.invoice_number, currency: @invoice.currency.name,
                               lines: checked_lines, buyer: buyer, notes: @invoice.description.presence || "Invoice")

    @invoice.transaction do
      @invoice.update!(fiscal_fields(result))
      sync_vat(result["receiptTaxes"])
    end
    @invoice
  end

  private

  # Discounts and licence amounts live outside the item lines; ZIMRA must get the invoice's real total.
  def checked_lines
    receipt_lines = lines
    sent = receipt_lines.sum { |l| (l[:price] * l[:qty]).round(2) }
    unless sent == @invoice.total.to_d.round(2)
      raise RevmaxClient::Error, "Item lines add up to #{sent.to_s('F')} but the invoice total is " \
                                 "#{@invoice.total.to_d.round(2).to_s('F')}; ZIMRA would record the wrong amount"
    end
    receipt_lines
  end

  def fiscal_fields(result)
    { fiscal_qr_url: result["QRCode"], fiscal_verification_code: result["VerificationCode"],
      fdms_invoice_no: result["FDMSInvoiceNo"], fiscal_day_no: result["FiscalDayNo"],
      fiscal_device_id: result["DeviceID"], fiscalised_at: Time.current }
  end

  def items = @items ||= @invoice.invoice_items.reject(&:deleted)

  def tax_code(item) = item.vat_type&.rate.to_d.zero? ? "B" : "A"

  def lines
    raise RevmaxClient::Error, "The invoice has no item lines" if items.empty?

    items.map do |item|
      total = item.line_total.to_d.round(2) # line_total is VAT-inclusive
      price = (total / item.quantity).round(2)
      # A total that price x qty can't reproduce (e.g. 10.00 / 3) would make ZIMRA's total differ from ours.
      unless (price * item.quantity).round(2) == total
        raise RevmaxClient::Error, "Line '#{item.description}': total #{total.to_s('F')} is not qty x a 2-decimal price"
      end

      { name: item.description.to_s.squish, qty: item.quantity, price: price, tax_code: tax_code(item),
        hs_code: item.item_code.to_s.match?(/\A\d{8}\z/) ? item.item_code : "99001000" }
    end
  end

  # Rewrites line VAT so each tax group sums exactly to ZIMRA's taxAmount.
  # update_columns: InvoiceItem's before_save would recompute VAT from the price and undo this.
  def sync_vat(taxes)
    taxes.each do |tax|
      group = items.select { |i| tax_code(i) == tax["taxCode"] }
      next if group.empty?

      shares = RevmaxClient.allocate_vat(group.map { |i| i.line_total.round(2) }, tax["taxPercent"], tax["taxAmount"])
      group.zip(shares) { |item, vat| item.update_columns(line_vat: vat, vat: vat / item.quantity) }
    end
  end

  # FDMS requires buyer details only for VAT-registered customers.
  def buyer
    c = @invoice.client
    return {} if c.nil? || c.vat_number.blank?

    { name: c.name, trade_name: c.trading_name, vat: c.vat_number, tin: c.bp_number,
      phone: c.mobile.presence || c.phone, email: c.email, street: c.address_1, city: c.city, province: c.city }
  end
end
