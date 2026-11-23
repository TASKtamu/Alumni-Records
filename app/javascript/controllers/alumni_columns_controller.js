import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "table",
    "button",
    "label",
    "icon",
    "checkbox",
    "selectAll",
    "reviewForm",
    "reviewSubmit"
  ]

  connect() {
    this.updateSelection()
  }

  toggle() {
    const collapsed = this.tableTarget.classList.toggle("actions-collapsed")

    this.labelTarget.textContent = collapsed ? "Show actions" : "Hide actions"
    this.iconTarget.textContent = collapsed ? "\u2228" : "\u2227"
    this.buttonTarget.setAttribute("aria-expanded", String(!collapsed))

    if (this.hasReviewFormTarget) {
      this.reviewFormTarget.hidden = collapsed
    }
  }

  toggleAll() {
    const allSelected = this.checkboxTargets.every(checkbox => checkbox.checked)

    this.checkboxTargets.forEach(checkbox => {
      checkbox.checked = !allSelected
    })

    this.updateSelection()
  }

  updateSelection() {
    if (!this.hasReviewSubmitTarget) return

    const anySelected = this.checkboxTargets.some(checkbox => checkbox.checked)
    const allSelected = this.checkboxTargets.length > 0 &&
                        this.checkboxTargets.every(checkbox => checkbox.checked)

    this.reviewSubmitTarget.disabled = !anySelected

    if (this.hasSelectAllTarget) {
      this.selectAllTarget.textContent = allSelected ? "Clear all" : "Select all"
      this.selectAllTarget.setAttribute("aria-pressed", String(allSelected))
    }
  }
}
