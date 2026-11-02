import { Controller } from "@hotwired/stimulus"

// T5-13: Tag chips on the alumnus form. Existing tags are submitted as ids;
// names that match no existing tag are submitted as new tag names and created
// when the alumnus is saved. The x on a chip removes it before saving.
export default class extends Controller {
  static targets = ["list", "input"]
  static values = { options: Array }

  keydown(event) {
    if (event.key === "Enter" || event.key === ",") {
      event.preventDefault()
      this.add()
    }
  }

  add() {
    this.inputTarget.value
      .split(",")
      .map((name) => name.trim().replace(/\s+/g, " "))
      .filter((name) => name.length > 0)
      .forEach((name) => this.addChip(name))

    this.inputTarget.value = ""
    this.inputTarget.focus()
  }

  remove(event) {
    event.currentTarget.closest("li").remove()
  }

  addChip(name) {
    const lowered = name.toLowerCase()
    const alreadyAdded = Array.from(this.listTarget.children).some(
      (chip) => chip.dataset.name.toLowerCase() === lowered
    )
    if (alreadyAdded) return

    const existing = this.optionsValue.find(([, tagName]) => tagName.toLowerCase() === lowered)
    const label = existing ? existing[1] : name

    const chip = document.createElement("li")
    chip.className = "tag-chip"
    chip.dataset.name = label
    chip.append(`${label} `)

    const button = document.createElement("button")
    button.type = "button"
    button.className = "tag-remove"
    button.setAttribute("aria-label", `Remove tag ${label}`)
    button.dataset.action = "tag-picker#remove"
    button.innerHTML = "&times;"
    chip.append(button)

    const hidden = document.createElement("input")
    hidden.type = "hidden"
    hidden.name = existing ? "alumnus[tag_ids][]" : "alumnus[new_tag_names][]"
    hidden.value = existing ? existing[0] : name
    chip.append(hidden)

    this.listTarget.append(chip)
  }
}
