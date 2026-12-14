import { Controller } from "@hotwired/stimulus"

// Report export: sends the ticked columns as columns[]=key and remembers them for this report.
export default class extends Controller {
  static targets = ["box", "link"]
  static values = { key: String }

  connect() {
    const saved = JSON.parse(localStorage.getItem(this.storageKey) || "null")
    if (Array.isArray(saved) && saved.length) this.boxTargets.forEach((b) => { b.checked = saved.includes(b.value) })
  }

  go(event) {
    const ticked = this.boxTargets.filter((b) => b.checked).map((b) => b.value)
    if (!ticked.length) {
      event.preventDefault()
      alert("Tick at least one column.")
      return
    }
    localStorage.setItem(this.storageKey, JSON.stringify(ticked))
    const url = new URL(this.linkTarget.href, window.location.origin)
    url.searchParams.delete("columns[]")
    ticked.forEach((key) => url.searchParams.append("columns[]", key))
    this.linkTarget.href = url.toString()
  }

  get storageKey() { return `report-columns:${this.keyValue}` }
}
