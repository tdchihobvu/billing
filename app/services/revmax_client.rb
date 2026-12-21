require "net/http"
require "json"
require "bigdecimal"
require "timeout"
require "socket"

# Client for the Axis Solutions RevMax virtual fiscal device web service (ZIMRA FDMS).
#
#   RevmaxClient.new.fiscalise(
#     invoice_no: "INV-1001", currency: "USD",
#     lines: [{ name: "Bread", qty: 2, price: 1.20, tax_code: "A" }],
#     buyer: { name: "...", tin: "...", vat: "..." }   # mandatory if buyer is VAT registered
#   )
#   # => { "FDMSInvoiceNo"=>..., "FiscalDayNo"=>..., "VerificationCode"=>..., "QRCode"=>..., ... }
#
# Store the returned values on the invoice and print QRCode + VerificationCode on it.
class RevmaxClient
  class Error < StandardError; end
  # What a down or misbehaving RevMax host raises; callers rescue these with Error.
  NETWORK_ERRORS = [SystemCallError, Timeout::Error, JSON::ParserError, SocketError, IOError].freeze

  DEFAULT_URL = "http://140.82.25.196:10005" # Axis dev host; set REVMAX_URL for production
  # A vatable, B zero-rated. shortcut: hardcoded rate; if ZIMRA changes it again, read applicableTaxes from GetConfig.
  VAT_RATES = { "A" => BigDecimal("15.5"), "B" => BigDecimal("0") }.freeze
  RESULT_KEYS = %w[FDMSInvoiceNo FiscalDayNo VerificationCode QRCode DeviceID Message].freeze

  def initialize(base_url: ENV.fetch("REVMAX_URL", DEFAULT_URL))
    @base = "#{base_url.chomp('/')}/api/VirtualDevice/"
  end

  DAY_CLOSED_MESSAGE = "The ZIMRA fiscal day is closed. Open it on Invoices > ZIMRA fiscal day first.".freeze

  # The device's fiscal day: fiscalDayStatus, lastFiscalDayNo, fiscalDayClosed, fiscalDayClosingErrorCode...
  # States like FiscalDayCloseFailed come back as Code 0 with this JSON in Message, so both are read.
  def status
    res = request("GetStatus")
    data = res["Data"].presence || (JSON.parse(res["Message"].to_s) rescue nil)
    raise Error, "RevMax GetStatus failed: #{res['Message']}" unless data.is_a?(Hash) && data["fiscalDayStatus"]
    data
  end

  def config
    call("GetConfig")
  end

  def license
    call("GetLicense")
  end

  def open_day
    call("OpenFiscalDay")
  end

  def close_day
    call("CloseFiscalDay")
  end

  # receipt_type: "FiscalInvoice", "CreditNote" (pass reference: original invoice no) or "DebitNote".
  # The fiscal day is never opened here: a person opens it (FiscalDayEvent), so every day is on record.
  def fiscalise(receipt_type: "FiscalInvoice", reference: "", **invoice)
    day = begin
      status["fiscalDayStatus"]
    rescue Error, *NETWORK_ERRORS
      nil
    end

    raise Error, DAY_CLOSED_MESSAGE if day == "FiscalDayClosed"

    res = call(
      "SubmitReceipt",
      self.class.build_receipt(
        receipt_type: receipt_type,
        reference: reference,
        **invoice
      )
    )

    # receiptTaxes = ZIMRA's own VAT per tax group.
    # Local records must match these figures.
    res.slice(*RESULT_KEYS).merge(
      "receiptTaxes" => res.dig("Data", "receipt", "receiptTaxes") || []
    )
  end

  # Splits ZIMRA's VAT for one tax group across its line totals (largest remainder),
  # so the line VATs sum exactly to ZIMRA's figure. Works for negative (credit note) amounts.
  def self.allocate_vat(line_totals, rate, target)
    rate = BigDecimal(rate.to_s)
    target = BigDecimal(target.to_s)
    raw = line_totals.map { |t| BigDecimal(t.to_s) * rate / (100 + rate) }
    shares = raw.map { |r| r.round(2, :down) } # :down truncates toward zero
    cents = ((target - shares.sum) * 100).round.to_i
    raise Error, "ZIMRA VAT #{target.to_s('F')} too far from lines (#{cents} cents)" if cents.abs > shares.size

    step = BigDecimal(cents.negative? ? "-0.01" : "0.01")
    raw.each_index.sort_by { |i| -(raw[i] - shares[i]).abs }.first(cents.abs).each { |i| shares[i] += step }
    shares
  end

  # Prices are tax-inclusive. Pass positive amounts for credit notes; they are negated here.
  def self.build_receipt(invoice_no:, lines:, receipt_type: "FiscalInvoice", reference: "", currency: "USD",
                         buyer: {}, notes: "Invoice", payment: "Cash", print_form: "InvoiceA4")
    sign = receipt_type == "CreditNote" ? -1 : 1
    total = tax = BigDecimal("0")

    receipt_lines = lines.each_with_index.map do |l, i|
      code = l.fetch(:tax_code, "A")
      rate = VAT_RATES.fetch(code)
      price = BigDecimal(l[:price].to_s) * sign
      qty = BigDecimal(l[:qty].to_s)
      line_total = (price * qty).round(2, :half_up)
      total += line_total
      tax += line_total * rate / (100 + rate) # VAT inside the price; FDMS rejects a mismatch

      { receiptLineType: "Sale", receiptLineNo: i + 1, receiptLineHSCode: l.fetch(:hs_code, "99001000"),
        receiptLineName: l[:name], receiptLinePrice: price.to_f, receiptLineQuantity: qty.to_f,
        receiptLineTotal: line_total.to_f, taxCode: code, taxPercent: rate.to_f }
    end

    { receiptType: receipt_type, receiptCurrency: currency, invoiceNo: invoice_no, referenceNumber: reference,
      invoiceAmount: total.to_f, invoiceTaxAmount: tax.round(2, :half_up).to_f, receiptNotes: notes,
      receiptLinesTaxInclusive: true, moneyTypeCode: payment, receiptPrintForm: print_form,
      buyerRegisterName: buyer[:name].to_s, buyerTradeName: buyer[:trade_name].to_s,
      vatNumber: buyer[:vat].to_s, buyerTIN: buyer[:tin].to_s, buyerPhoneNo: buyer[:phone].to_s,
      buyerEmail: buyer[:email].to_s, buyerProvince: buyer[:province].to_s, buyerStreet: buyer[:street].to_s,
      buyerHouseNo: buyer[:house_no].to_s, buyerCity: buyer[:city].to_s, receiptLines: receipt_lines }
  end

  private

  def call(endpoint, payload = nil)
    res = request(endpoint, payload)
    raise Error, "RevMax #{endpoint} failed: #{res['Message']}" unless res["Code"].to_s == "1"
    res
  end

  def request(endpoint, payload = nil)
    uri = URI(@base + endpoint)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.open_timeout = 10
    http.read_timeout = 60
    req = payload ? Net::HTTP::Post.new(uri, "Content-Type" => "application/json") : Net::HTTP::Get.new(uri)
    req.body = payload.to_json if payload
    JSON.parse(http.request(req).body)
  end
end
