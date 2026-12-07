# ZIMRA requires the fiscal QR and verification code on a printed invoice or credit note.
# Drawn in the page-1 header gap between the logo (ends x 154) and the title/address (starts x 377),
# above the rule. Call it last so it doesn't move the cursor of the content above.
module FiscalQr
  def self.draw(pdf, record)
    return if record.fiscal_qr_url.blank?

    pdf.go_to_page(1)
    pdf.render_qr_code(RQRCode::QRCode.new(record.fiscal_qr_url, level: :m), pos: [224, pdf.bounds.top - 4], extent: 82, stroke: false)
    pdf.text_box "Verification code: #{record.fiscal_verification_code}\n" \
                 "Fiscal day #{record.fiscal_day_no} | Receipt #{record.fdms_invoice_no} | Device #{record.fiscal_device_id}\n" \
                 "Verify at #{record.fiscal_qr_url[%r{\Ahttps?://[^/]+}]}",
                 at: [165, pdf.bounds.top - 89], width: 200, size: 6.5, align: :center
  end
end
