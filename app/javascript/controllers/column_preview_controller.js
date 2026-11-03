import { Controller } from "@hotwired/stimulus"

// T5-24: Updates the Manage Fields preview as columns are toggled, and shows it
// the way a member or an executive would see the directory.
export default class extends Controller {
  static targets = ["table", "audience"]

  connect() {
    this.render()
  }

  render() {
    this.tableTarget.classList.toggle("preview-member", this.audienceTarget.value === "member")

    this.element.querySelectorAll("input[data-column]").forEach((box) => {
      this.tableTarget
        .querySelectorAll(`th[data-column="${box.dataset.column}"], td[data-column="${box.dataset.column}"]`)
        .forEach((cell) => cell.classList.toggle("is-hidden", !box.checked))
    })
  }
}
