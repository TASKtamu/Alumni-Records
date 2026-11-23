
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["table", "button", "label", "icon"]

  toggle() {
    const collapsed = this.tableTarget.classList.toggle("actions-collapsed")

    this.labelTarget.textContent = collapsed ? "Show actions" : "Hide actions"
    this.iconTarget.textContent = collapsed ? "\u2228" : "\u2227"
    this.buttonTarget.setAttribute("aria-expanded", String(!collapsed))
  }
}
