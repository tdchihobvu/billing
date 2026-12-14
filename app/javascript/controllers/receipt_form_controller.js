import { Controller } from "@hotwired/stimulus"

// Receipt form:
// - the client's bank is asked for only when the payment form is a transfer or swipe;
// - choosing an invoice fills "Payment of" from it, unless the cashier has typed their own.
export default class extends Controller {
  static targets = ["form", "field", "invoice", "paymentOf"]

  connect() {
    this.toggle()
    this.filled = this.paymentOfTarget.value
    if (!this.filled) this.fillPaymentOf()
  }

  toggle() {
    const needsBank = this.formTarget.selectedOptions[0]?.dataset.needsBank === "true"
    const bank = this.fieldTarget.querySelector("input")
    this.fieldTarget.hidden = !needsBank
    bank.required = needsBank
    if (!needsBank) bank.value = ""
  }

  fillPaymentOf() {
    const text = this.invoiceTarget.selectedOptions[0]?.dataset.paymentOf
    const box = this.paymentOfTarget
    if (!text || (box.value && box.value !== this.filled)) return
    box.value = this.filled = text
  }
}
