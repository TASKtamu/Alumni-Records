import { Controller } from "@hotwired/stimulus"

// T5-24: Switches the Manage Fields preview between the members' and the
// executives' columns, and updates it as columns are toggled. Both sets are
// in the form, so one save keeps both.
export default class extends Controller {
  static targets = ["table", "audience"]

  connect() {
    this.render()
  }

  render() {
    const audience = this.audienceTarget.value
    this.tableTarget.classList.toggle("preview-member", audience === "member")

    this.element.querySelectorAll("input[data-column]").forEach((box) => {
      const active = box.dataset.audience === audience
      box.closest("label").hidden = !active
      if (!active) return

      this.tableTarget
        .querySelectorAll(`th[data-column="${box.dataset.column}"], td[data-column="${box.dataset.column}"]`)
        .forEach((cell) => cell.classList.toggle("is-hidden", !box.checked))
    })
  }
}
