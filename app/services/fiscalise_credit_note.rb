# Sends a credit note to RevMax (ZIMRA FDMS) and saves the result on it. A credit note here credits its
# whole invoice, so ZIMRA gets the invoice's lines (negated by RevmaxClient) with the invoice as reference.
#
#   FiscaliseCreditNote.call(credit_note)
class FiscaliseCreditNote < FiscaliseInvoice
  def self.call(credit_note, client: RevmaxClient.new)
    new(credit_note, client).call
  end

  def initialize(credit_note, client)
    super(credit_note.invoice, client)
    @credit_note = credit_note
  end

  def call
    return @credit_note if @credit_note.fiscalised_at.present? # never submit twice
    # ZIMRA only accepts a credit note against an invoice it already has.
    raise RevmaxClient::Error, "Send invoice #{@invoice.invoice_number} to ZIMRA first" if @invoice.fiscalised_at.blank?
    unless @credit_note.invoice_amount.to_d.round(2) == @invoice.total.to_d.round(2)
      raise RevmaxClient::Error, "The invoice total changed since this credit note was raised " \
                                 "(#{@credit_note.invoice_amount.to_d.round(2).to_s('F')} then, #{@invoice.total.to_d.round(2).to_s('F')} now)"
    end

    result = @client.fiscalise(receipt_type: "CreditNote", reference: @invoice.invoice_number,
                               invoice_no: @credit_note.document_number, currency: @invoice.currency.name,
                               lines: checked_lines, buyer: buyer, notes: @credit_note.reason.to_s.squish)
    # update_columns: CreditNote's before_validation would re-copy amounts from the invoice.
    @credit_note.update_columns(fiscal_fields(result))
    @credit_note
  end
end
